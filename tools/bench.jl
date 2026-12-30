# Benchmark: branch-and-price against the best known solutions of `benchmark/bks.csv`.

using Dates
using JSON
using Printf

include("../run.jl")

const INSTANCES = normpath(@__DIR__, "..", "instances")
const RESULTS = normpath(@__DIR__, "..", "results")

const BENCH_USAGE = """
usage: julia --project=. tools/bench.jl --set quick|full|large [options]

  --set quick         gap1 to gap4 of OR-Library, and the type C with 100 tasks
  --set full          all of GAPLIB, smallest instances first
  --set large         types C and D of Yagiura with 400 to 1600 tasks
  --family F,G        only these families of the set (column `set` of bks.csv)
  --threads 1         only 1 is supported
$SETTINGS_USAGE, per instance (default: 60 for quick, 1800 otherwise)

The sets full and large need tools/fetch_instances.sh first.
"""

# Up to this number of tasks, the compact MIP also solves the instance.
const MAX_TASKS_FOR_COMPACT = 60

# ── Best known solutions ──────────────────────────────────────────────────────

# An empty cell of the file is `nothing`: no published value was found.
struct BestKnown
    family::String
    cost::Union{Nothing,Float64}
    is_optimal::Union{Nothing,Bool}
    lower_bound::Union{Nothing,Float64}
end

"""
    read_best_known() -> Dict{String,BestKnown}

Read `benchmark/bks.csv`, by instance name. Its cells hold no comma.
"""
function read_best_known()
    value(T, cell) = isempty(cell) ? nothing : parse(T, cell)
    rows = [split(line, ",") for line in eachline(joinpath(@__DIR__, "..", "benchmark", "bks.csv"))]
    return Dict(
        String(row[1]) => BestKnown(
            row[2], value(Float64, row[3]), value(Bool, row[4]), value(Float64, row[5])
        ) for row in rows[2:end]
    )
end

# ── Sets ──────────────────────────────────────────────────────────────────────

function instance_paths(set)
    small = joinpath(INSTANCES, "gaplib_small")
    if set == "quick"
        return filter(path -> occursin(r"^gap[1-4c]_", basename(path)), readdir(small; join = true))
    elseif set == "full"
        # GAPLIB itself, and the one instance that its archive misses.
        return [_fetched("gaplib"); joinpath(small, "beas_15_5_0.json")]
    elseif set == "large"
        return _fetched("yagiura")
    end
    throw(ArgumentError("unknown set $set"))
end

function _fetched(folder)
    path = joinpath(INSTANCES, folder)
    if !isdir(path)
        error("$path is missing: run tools/fetch_instances.sh")
    end
    return readdir(path; join = true)
end

# ── One instance ──────────────────────────────────────────────────────────────

const COLUMNS = [
    :instance, :n, :m, :status, :time_s, :root_lp, :root_time_s, :dual_bound,
    :primal_bound, :bks, :bks_optimal, :gap_pct, :gap_to_bks_pct, :nodes,
    :vertigo_version, :julia_version, :cpu,
]

# Relative difference in percent, or `nothing` if it is not defined.
function _gap_pct(value, reference, base)
    if isnothing(value) || isnothing(reference) || base == 0
        return nothing
    end
    return 100 * (value - reference) / base
end

function bench_instance(inst, known, settings, machine)
    time_s = @elapsed result = solve(inst, settings)
    cost, dual_bound = result.cost, result.bound
    _check_against_references(inst, known, result.status, cost, dual_bound)

    nb_machines, nb_tasks = size(inst.cost)
    return (;
        instance = inst.name, n = nb_tasks, m = nb_machines,
        status = result.status, time_s,
        root_lp = result.root_lp,
        root_time_s = nothing,    # not exposed by Vertigo
        dual_bound, primal_bound = cost,
        bks = known.cost, bks_optimal = known.is_optimal,
        gap_pct = isnothing(cost) ? nothing : _gap_pct(cost, dual_bound, cost),
        gap_to_bks_pct = isnothing(known.cost) ? nothing : _gap_pct(cost, known.cost, known.cost),
        nodes = result.nodes, machine...
    )
end

# Throws an error if the result contradicts a published bound or the compact MIP.
function _check_against_references(inst, known, status, cost, dual_bound)
    if !isnothing(cost) && !isnothing(known.lower_bound) && cost < known.lower_bound - 1e-6
        error("$(inst.name): the cost $cost is below the published bound $(known.lower_bound)")
    end
    if !isnothing(dual_bound) && !isnothing(known.cost) && dual_bound > known.cost + 1e-6
        error("$(inst.name): the bound $dual_bound is above the published cost $(known.cost)")
    end
    if status == "OPTIMAL" && size(inst.cost, 2) <= MAX_TASKS_FOR_COMPACT
        optimum = solve_compact(inst)
        if abs(cost - optimum) > 1e-6
            error("$(inst.name): branch-and-price finds $cost, the compact MIP $optimum")
        end
    end
    return nothing
end

function failed_row(inst, known, machine)
    nb_machines, nb_tasks = size(inst.cost)
    missing_values = NamedTuple(column => nothing for column in COLUMNS)
    return merge(missing_values, (;
        instance = inst.name, n = nb_tasks, m = nb_machines, status = "ERROR",
        bks = known.cost, bks_optimal = known.is_optimal, machine...
    ))
end

# The version of Vertigo that runs, with its commit when it is a local checkout.
function vertigo_version()
    version, folder = string(pkgversion(Vertigo)), pkgdir(Vertigo)
    if ispath(joinpath(folder, ".git"))
        commit = readchomp(`git -C $folder describe --always --dirty --exclude "*"`)
        return "$version+$commit"
    end
    return version
end

function describe_machine()
    return (;
        vertigo_version = vertigo_version(),
        julia_version = string(VERSION),
        cpu = "$(Sys.CPU_NAME) ($(Sys.ARCH))"
    )
end

# ── Output ────────────────────────────────────────────────────────────────────

_cell(::Nothing) = ""
_cell(x::AbstractFloat) = @sprintf("%.6g", x) |> text -> abs(x) < 1e5 ? text : @sprintf("%.2f", x)
_cell(x) = string(x)

function write_results(rows, path)
    open(path * ".csv", "w") do io
        println(io, join(COLUMNS, ","))
        for row in rows
            println(io, join((_cell(row[column]) for column in COLUMNS), ","))
        end
    end
    open(path * ".json", "w") do io
        JSON.print(io, [Dict(pairs(row)) for row in rows], 2)
    end
    return nothing
end

"""
    summary_table(rows, best_known) -> String

A Markdown table with one line per family and size. The root gap is the distance
from the root LP value to the BKS; a mean leaves out the instances where the
value is missing, and counts the others in parentheses.
"""
function summary_table(rows, best_known)
    groups = Dict{Any,Vector{eltype(rows)}}()
    for row in rows
        push!(get!(groups, (best_known[row.instance].family, row.n, row.m), eltype(rows)[]), row)
    end
    lines = [
        "| Family | n × m | Solved | Root gap to BKS | Final gap | Gap to BKS | Time |",
        "|---|---|---|---|---|---|---|",
    ]
    for key in sort(collect(keys(groups)))
        family, n, m = key
        group = groups[key]
        nb_solved = count(row -> row.status == "OPTIMAL", group)
        root_gaps = [isnothing(row.bks) ? nothing : _gap_pct(row.bks, row.root_lp, row.bks)
                     for row in group]
        push!(lines, string(
            "| $family | $n × $m | $nb_solved/$(length(group)) | ",
            _mean_cell(root_gaps, "%.3f %%"), " | ",
            _mean_cell([row.gap_pct for row in group], "%.3f %%"), " | ",
            _mean_cell([row.gap_to_bks_pct for row in group], "%.3f %%"), " | ",
            _mean_cell([row.time_s for row in group], "%.1f s"), " |"
        ))
    end
    return join(lines, "\n")
end

function _mean_cell(values, format)
    known = filter(!isnothing, values)
    if isempty(known)
        return "–"
    end
    # Adding 0.0 turns the -0.0 of a rounding error into 0.0.
    average = round(sum(known) / length(known); digits = 3) + 0.0
    mean = Printf.format(Printf.Format(format), average)
    return length(known) == length(values) ? mean : "$mean ($(length(known)))"
end

function print_row(row)
    @printf("%-16s %5d × %-3d %-12s %8s s   root %-9s bound %-9s cost %-8s bks %-8s nodes %s\n",
        row.instance, row.n, row.m, row.status, _cell(row.time_s), _cell(row.root_lp),
        _cell(row.dual_bound), _cell(row.primal_bound), _cell(row.bks), _cell(row.nodes))
    flush(stdout)
    return nothing
end

# ── Main ──────────────────────────────────────────────────────────────────────

# Solve `instances`, write the files after each one, and return the rows. An
# error on an instance is printed, and the run goes on.
function run_bench(instances, best_known, settings, path)
    machine = describe_machine()
    solve(read_instance(joinpath(INSTANCES, "example.json")), settings)    # compiles
    rows = NamedTuple[]
    for inst in instances
        known = best_known[inst.name]
        row = try
            bench_instance(inst, known, settings, machine)
        catch err
            if err isa InterruptException
                rethrow()
            end
            showerror(stderr, err, catch_backtrace())
            println(stderr)
            failed_row(inst, known, machine)
        end
        push!(rows, row)
        print_row(row)
        write_results(rows, path)
    end
    return rows
end

function bench_main(args)
    if "--help" in args
        print(BENCH_USAGE)
        return 0
    end
    rest, options = parse_options(args, ["--log"])
    set = pop!(options, "--set", "quick")
    families = pop!(options, "--family", nothing)
    threads = pop!(options, "--threads", "1")
    settings = pop_settings!(options; time_limit = set == "quick" ? 60 : 1800)
    if !isempty(rest) || !isempty(options) || threads != "1" || !(set in ("quick", "full", "large"))
        print(BENCH_USAGE)
        return 1
    end

    best_known = read_best_known()
    instances = [read_instance(path) for path in instance_paths(set)]
    if !isnothing(families)
        wanted = split(families, ",")
        filter!(inst -> best_known[inst.name].family in wanted, instances)
    end
    sort!(instances; by = inst -> length(inst.cost))

    mkpath(RESULTS)
    stamp = Dates.format(now(UTC), "yyyymmddTHHMMSSZ")
    path = joinpath(RESULTS, "$stamp-$set")
    println("$(length(instances)) instances, $settings")
    rows = run_bench(instances, best_known, settings, path)

    table = summary_table(rows, best_known)
    write(path * ".md", "Settings: `$settings`\n\n$table\n")
    println("\n", table, "\n\nresults: $path.{csv,json,md}")
    return any(row -> row.status == "ERROR", rows) ? 1 : 0
end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(bench_main(ARGS))
end
