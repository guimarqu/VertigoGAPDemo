using JSON
using JuMP
using HiGHS
using Vertigo

# ── Instance ──────────────────────────────────────────────────────────────────

struct GAPInstance
    name::String
    cost::Matrix{Float64}      # machine × task
    weight::Matrix{Float64}    # machine × task
    capacity::Vector{Float64}  # per machine
end

"""
    read_instance(path) -> GAPInstance

Read an instance in the JSON format of GAPLIB: an object with `name`,
`numserv` (machines), `numcli` (tasks), `cost` and `req` (one array of tasks
per machine), and `cap` (one value per machine).
"""
function read_instance(path)
    data = JSON.parsefile(path)
    machine_by_task(key) = reduce(vcat, permutedims(Float64.(row)) for row in data[key])
    inst = GAPInstance(
        data["name"], machine_by_task("cost"), machine_by_task("req"), Float64.(data["cap"])
    )
    expected = (data["numserv"], data["numcli"])
    if size(inst.cost) != expected || size(inst.weight) != expected ||
       length(inst.capacity) != expected[1]
        error("$path: the data does not match $(expected[1]) machines and $(expected[2]) tasks")
    end
    return inst
end

# ── Compact formulation ───────────────────────────────────────────────────────

"""
    compact_model(inst) -> Model

The compact GAP model: `x[k, t]` assigns task `t` to machine `k`. Every task
is assigned once, within the capacity of each machine, at minimum cost.
"""
function compact_model(inst)
    machines, tasks = axes(inst.cost)
    model = Model(HiGHS.Optimizer)
    set_silent(model)
    @variable(model, x[k in machines, t in tasks], Bin)
    @constraint(model, assign[t in tasks], sum(x[k, t] for k in machines) == 1)
    @constraint(model, knapsack[k in machines],
        sum(inst.weight[k, t] * x[k, t] for t in tasks) <= inst.capacity[k])
    @objective(model, Min, sum(inst.cost[k, t] * x[k, t] for k in machines, t in tasks))
    return model
end

"""
    machine_decomposition(inst) -> DWReformulation

The compact model decomposed by machine: one knapsack subproblem per machine,
the assignment of the tasks in the master.
"""
function machine_decomposition(inst)
    model = compact_model(inst)
    decomp, _ = @dantzig_wolfe model begin
        x[k, _] => subproblem(k)
        knapsack[k] => subproblem(k)
        assign[_] => master()
    end
    return decomp
end

# ── Command line ──────────────────────────────────────────────────────────────

const USAGE = """
usage: julia --project=. gap.jl INSTANCE [--log]

  INSTANCE    a JSON file in the format of instances/
  --log       print the column generation and branch-and-price logs
"""

function parse_args(args)
    flags = filter(startswith("-"), args)
    paths = filter(!startswith("-"), args)
    if "-h" in flags || "--help" in flags
        print(USAGE)
        exit(0)
    end
    if length(paths) != 1 || !issubset(flags, ["--log"])
        print(USAGE)
        exit(1)
    end
    return only(paths), "--log" in flags
end

function (@main)(args)
    path, log = parse_args(args)
    inst = read_instance(path)
    println(inst.name, ": ", size(inst.cost, 1), " machines, ", size(inst.cost, 2), " tasks")

    compact = compact_model(inst)
    optimize!(compact)
    termination_status(compact) == OPTIMAL || error("compact model: $(termination_status(compact))")
    relax = compact_model(inst)
    relax_integrality(relax)
    optimize!(relax)
    println(rpad("compact", 18), "LP ", rpad(objective_value(relax), 22), "IP ", objective_value(compact))

    root = run_col_gen(machine_decomposition(inst), ColGenConfig(silent=!log))
    println(rpad("root col gen", 18), rpad(string(root.status), 19),
        "LP ", rpad(something(root.master_lp_obj, "-"), 22),
        "dual bound ", something(root.incumbent_dual_bound, "-"))

    ws = BranchCutPriceWorkspace(machine_decomposition(inst), BranchCutPriceConfig(log_level=log ? 1 : 0))
    elapsed = @elapsed bp = run_branch_and_price(ws)
    incumbent = bp.incumbent === nothing ? nothing : bp.incumbent.obj_value
    println(rpad("branch-and-price", 18), rpad(string(bp.status), 19),
        "IP ", rpad(something(incumbent, "-"), 22),
        "dual bound ", rpad(bp.best_dual_bound, 22),
        bp.nodes_explored, " nodes, ", round(elapsed; digits=1), " s")

    if incumbent === nothing || abs(incumbent - objective_value(compact)) > 1e-6
        println("branch-and-price disagrees with the compact model")
        return 1
    end
    return 0
end
