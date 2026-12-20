# Ablation on the type C: the pricers at the root, then the settings of the
# search. Times are only comparable within one run, on an idle machine.
#
# usage: julia --project=. tools/ablation.jl [SECONDS]      per solve, default 60

include("bench.jl")

const CONFIGURATIONS = [
    # name, settings other than the pricer and the time limit
    ("baseline", (; alpha = 0.0)),                           # most-fractional branching, nothing else
    ("smoothing", (; alpha = 0.5)),                          # baseline + Wentges smoothing
    ("+ subgradient", (; alpha = 0.5, subgradient = 100)),   # smoothing + subgradient warm start
    ("+ strong", (; alpha = 0.5, branching = "strong")),     # smoothing + strong branching
]

function compare_pricers(instances, time_limit)
    println("\nRoot column generation\n\n| Instance | Pricer | Status | LP | Time |\n|---|---|---|---|---|")
    for inst in instances, pricer in ("mip", "dp", "vertigo")
        time_s = @elapsed root = solve_root(inst, Settings(; pricer, alpha = 0.0, time_limit))
        @printf("| %s | %s | %s | %s | %.2f s |\n",
            inst.name, pricer, root.is_complete ? "converged" : "time limit", _cell(root.lp), time_s)
        flush(stdout)
    end
    return nothing
end

function compare_searches(instances, best_known, time_limit)
    println("\nBranch-and-price\n")
    println("| Instance | Configuration | Status | Bound | Cost | BKS | Nodes | Time |")
    println("|---|---|---|---|---|---|---|---|")
    for inst in instances, (name, options) in CONFIGURATIONS
        row = bench_instance(inst, best_known[inst.name], Settings(; time_limit, options...), (;))
        println("| ", join((inst.name, name, row.status, _cell(row.dual_bound),
            _cell(row.primal_bound), _cell(row.bks), row.nodes,
            @sprintf("%.1f s", row.time_s)), " | "), " |")
        flush(stdout)
    end
    return nothing
end

function ablation_main(args)
    time_limit = isempty(args) ? 60.0 : parse(Float64, only(args))
    best_known = read_best_known()
    instances = [read_instance(joinpath(INSTANCES, "gaplib", "gapc_$i.json")) for i in 0:5]
    example = read_instance(joinpath(INSTANCES, "example.json"))
    for pricer in ("mip", "dp", "vertigo")    # compiles
        solve_root(example, Settings(; pricer))
    end
    for (_, options) in CONFIGURATIONS
        solve(read_instance(joinpath(INSTANCES, "gaplib_small", "gap1_0.json")), Settings(; options...))
    end
    compare_pricers(instances, time_limit)
    compare_searches(instances, best_known, time_limit)
    return nothing
end

if abspath(PROGRAM_FILE) == @__FILE__
    ablation_main(ARGS)
end
