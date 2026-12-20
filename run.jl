# Command line: solve one instance by branch-and-price and compare it with the
# compact MIP.

using HiGHS
using Vertigo

include("model.jl")
include("tools/read_instance.jl")
include("tools/reference.jl")

const USAGE = """
usage: julia --project=. run.jl INSTANCE [--log]

  INSTANCE    a JSON file in the format of GAPLIB
  --log       print the column generation and branch-and-price logs
"""

# A decomposition is used by one run only: each run builds its own.
function solve_root(inst; log)
    decomposition = decompose(build_model(inst))
    optimizer = Vertigo.Optimizer(decomposition, _silent_highs(), ColGenConfig(silent = !log))
    MOI.optimize!(optimizer)
    return optimizer.output
end

function solve(inst; log)
    decomposition = decompose(build_model(inst))
    config = BranchCutPriceConfig(log_level = log ? 1 : 0)
    optimizer = Vertigo.Optimizer(decomposition, _silent_highs(), config)
    MOI.optimize!(optimizer)
    return optimizer.output
end

_silent_highs() = optimizer_with_attributes(HiGHS.Optimizer, MOI.Silent() => true)

function main(args)
    paths = filter(!startswith("-"), args)
    flags = filter(startswith("-"), args)
    if length(paths) != 1 || !issubset(flags, ["--log"])
        print(USAGE)
        return 1
    end
    log = "--log" in flags
    inst = read_instance(only(paths))
    println(inst.name, ": ", size(inst.cost, 1), " machines, ", size(inst.cost, 2), " tasks")

    optimum = solve_compact(inst)
    println("compact           LP ", solve_compact_lp(inst), "  optimum ", optimum)
    root = solve_root(inst; log)
    println("root col gen      LP ", root.master_lp_obj, "  bound ", root.incumbent_dual_bound)
    elapsed = @elapsed output = solve(inst; log)
    cost = isnothing(output.incumbent) ? Inf : output.incumbent.obj_value
    println("branch-and-price  ", output.status, "  cost ", cost, "  bound ",
        output.best_dual_bound, "  ", output.nodes_explored, " nodes  ",
        round(elapsed; digits = 1), " s")
    if abs(cost - optimum) > 1e-6
        println("branch-and-price disagrees with the compact model")
        return 1
    end
    return 0
end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(main(ARGS))
end
