# Command line: solve one instance by branch-and-price. Assembles the model, the
# pricer and the settings; `tools/bench.jl` uses the same `solve`.

using HiGHS
using Vertigo

include("model.jl")
include("decomposition.jl")
include("pricers/knapsack_dp.jl")
include("tools/read_instance.jl")
include("tools/check_solution.jl")
include("tools/complete_runs.jl")
include("tools/reference.jl")

# ── Settings ──────────────────────────────────────────────────────────────────

"""
    Settings(; pricer, alpha, subgradient, branching, time_limit, log)

How to solve an instance:
- `pricer`: `"vertigo"` (`KnapsackPricer`), `"dp"` (`pricers/knapsack_dp.jl`) or
  `"mip"` (HiGHS)
- `alpha`: Wentges smoothing of the duals, in [0, 1)
- `subgradient`: most iterations of the subgradient warm start
- `branching`: `"fractional"` or `"strong"`
- `time_limit`: in seconds
- `log`: whether to print the logs of Vertigo
"""
@kwdef struct Settings
    pricer::String = "vertigo"
    alpha::Float64 = 0.5
    subgradient::Int = 0
    branching::String = "fractional"
    time_limit::Float64 = Inf
    log::Bool = false
end

function _colgen_config(settings; time_limit = settings.time_limit)
    return ColGenConfig(;
        smoothing_alpha = settings.alpha,
        subgradient_iterations = settings.subgradient,
        # The default, 1000, stops before convergence on 200 tasks and 5
        # machines: the root value is then no bound. Only time stops it here.
        max_cg_iterations = 1_000_000,
        time_limit,
        silent = !settings.log
    )
end

function _branching_rule(settings)
    rules = Dict(
        "fractional" => Vertigo.Branching.MostFractionalBranching(),
        "strong" => Vertigo.Branching.MultiPhaseStrongBranching()
    )
    return rules[settings.branching]
end

function _branch_and_price_config(settings, strategy)
    return BranchCutPriceConfig(
        # The limit is on the search alone: one on each column generation run
        # could cut a node in the middle.
        colgen = _colgen_config(settings; time_limit = Inf),
        branching_strategy = strategy,
        time_limit = settings.time_limit,
        log_level = settings.log ? 1 : 0
    )
end

function _set_pricers!(decomposition, model, inst, pricer)
    if pricer == "vertigo"
        for id in subproblem_ids(decomposition)
            set_pricer!(decomposition, id, KnapsackPricer(decomposition, id))
        end
    elseif pricer == "dp"
        set_dp_pricers!(decomposition, model, inst)
    elseif pricer != "mip"
        throw(ArgumentError("unknown pricer $pricer"))
    end
    return nothing
end

# ── Solve ─────────────────────────────────────────────────────────────────────

"""
    solve_root(inst, settings) -> NamedTuple

Column generation alone, the root node: `is_complete`, whether it converged, and
`lp`, the value of the master LP, or `nothing` if it did not.
"""
function solve_root(inst, settings)
    elapsed = @elapsed run = _run_vertigo(inst, settings, _colgen_config(settings))
    # Past the limit, not even the status `optimal` can be trusted: see
    # `tools/complete_runs.jl`.
    output = run.optimizer.output
    is_complete = elapsed < settings.time_limit && output.status == Vertigo.ColGen.optimal
    return (; is_complete, lp = is_complete ? output.master_lp_obj : nothing)
end

"""
    solve(inst, settings) -> NamedTuple

Branch-and-price:
- `status`: the status of Vertigo, as a string
- `cost`, `x`: the solution and its cost as recomputed by `check_solution`
- `bound`: the proven lower bound
- `root_lp`: the value of the master LP at the root
- `nodes`: the number of nodes evaluated

A missing value is `nothing`. If the time runs out in the root node, nothing is
proved: the status is `"TIME_LIMIT"`, without a bound nor a root value.

Throws an error if the solution is infeasible or if Vertigo reports another cost.
"""
function solve(inst, settings)
    strategy = CompleteRuns(_branching_rule(settings))
    config = _branch_and_price_config(settings, strategy)
    optimizer, x = _run_vertigo(inst, settings, config)
    output = optimizer.output
    is_proved = strategy.is_root_complete[]
    cost, solution = _checked_solution(inst, optimizer, x)
    return (;
        status = is_proved ? string(output.status) : "TIME_LIMIT",
        cost, x = solution,
        bound = is_proved && isfinite(output.best_dual_bound) ? output.best_dual_bound : nothing,
        root_lp = is_proved ? output.root_lp_value : nothing,
        nodes = output.nodes_explored
    )
end

function _checked_solution(inst, optimizer, x)
    incumbent = optimizer.output.incumbent
    if isnothing(incumbent)
        return nothing, nothing
    end
    solution = [MOI.get(optimizer, MOI.VariablePrimal(), x[k, t])
                for k in axes(x, 1), t in axes(x, 2)]
    cost = check_solution(inst, solution)
    if abs(cost - incumbent.obj_value) > 1e-6
        error("$(inst.name): Vertigo reports a cost of $(incumbent.obj_value), " *
              "the solution costs $cost")
    end
    return cost, solution
end

# A decomposition is used by one run only: each run builds its own.
function _run_vertigo(inst, settings, config)
    model = build_model(inst)
    decomposition = decompose(model)
    _set_pricers!(decomposition, model, inst, settings.pricer)
    highs = optimizer_with_attributes(
        HiGHS.Optimizer, MOI.Silent() => true, "threads" => 1
    )
    optimizer = Vertigo.Optimizer(decomposition, highs, config)
    MOI.optimize!(optimizer)
    return (; optimizer, x = model[:x])
end

# ── Command line ──────────────────────────────────────────────────────────────

# Joined by hand: a triple-quoted string would lose its indentation.
const SETTINGS_USAGE = join([
    "  --pricer P          vertigo (default), dp or mip",
    "  --alpha A           Wentges smoothing, in [0, 1) (default: 0.5)",
    "  --subgradient N     most iterations of the subgradient warm start (default: 0)",
    "  --branching B       fractional (default) or strong",
    "  --time-limit S      seconds for branch-and-price",
], "\n")

const USAGE = """
usage: julia --project=. run.jl INSTANCE [options]

  INSTANCE            a GAPLIB .json file, or a text file of OR-Library
  --check             also solve the compact MIP, and fail if the optima differ
  --log               print the logs of Vertigo
$SETTINGS_USAGE
"""

"""
    parse_options(args, flags) -> (positional, options)

Split the command line: `--name value` pairs, the `flags` that take no value,
and the rest.
"""
function parse_options(args, flags)
    positional = String[]
    options = Dict{String,String}()
    remaining = collect(args)
    while !isempty(remaining)
        arg = popfirst!(remaining)
        if arg in flags
            options[arg] = "true"
        elseif startswith(arg, "--") && !isempty(remaining)
            options[arg] = popfirst!(remaining)
        else
            push!(positional, arg)
        end
    end
    return positional, options
end

# Takes its options out of `options`: what is left is unknown.
function pop_settings!(options; time_limit)
    return Settings(
        pricer = pop!(options, "--pricer", "vertigo"),
        alpha = parse(Float64, pop!(options, "--alpha", "0.5")),
        subgradient = parse(Int, pop!(options, "--subgradient", "0")),
        branching = pop!(options, "--branching", "fractional"),
        time_limit = parse(Float64, pop!(options, "--time-limit", string(time_limit))),
        log = haskey(options, "--log") && pop!(options, "--log") == "true"
    )
end

function main(args)
    if "--help" in args
        print(USAGE)
        return 0
    end
    paths, options = parse_options(args, ["--check", "--log"])
    checks = !isnothing(pop!(options, "--check", nothing))
    settings = pop_settings!(options; time_limit = Inf)
    if length(paths) != 1 || !isempty(options)
        print(USAGE)
        return 1
    end

    inst = read_instance(only(paths))
    println(inst.name, ": ", size(inst.cost, 1), " machines, ", size(inst.cost, 2), " tasks")
    elapsed = @elapsed result = solve(inst, settings)
    println("status      ", result.status, " in ", round(elapsed; digits = 1), " s, ",
        result.nodes, " nodes")
    println("root LP     ", something(result.root_lp, "not converged"))
    println("bound       ", something(result.bound, "none proved"))
    println("cost        ", something(result.cost, "no solution"))
    if !isnothing(result.x) && size(inst.cost, 2) <= 40
        for k in axes(inst.cost, 1)
            println("machine ", k, "   tasks ", join(findall(>(0.5), result.x[k, :]), " "))
        end
    end
    if checks
        optimum = solve_compact(inst)
        println("compact     LP ", solve_compact_lp(inst), ", optimum ", optimum)
        if isnothing(result.cost) || abs(result.cost - optimum) > 1e-6
            println("branch-and-price disagrees with the compact model")
            return 1
        end
    end
    return 0
end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(main(ARGS))
end
