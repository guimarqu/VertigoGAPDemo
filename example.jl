# A tiny instance, solved by branch-and-price: 6 tasks for 3 machines.
#
#   julia --project=. example.jl

using HiGHS

include("model.jl")
include("decomposition.jl")

function main()
    cost = [10 12 13 14 15 17
            21 22 23 24 25 28
            31 32 33 34 35 36]
    # On a given machine, every task has the same weight.
    weight = repeat([6, 4, 2], 1, 6)
    capacity = [10, 10, 10]
    model = build_model(GAPInstance("toy", cost, weight, capacity))

    # HiGHS solves the master problem and the knapsack of each machine.
    highs = optimizer_with_attributes(HiGHS.Optimizer, "output_flag" => false)
    config = BranchCutPriceConfig(colgen = ColGenConfig(silent = true), log_level = 0)
    set_optimizer(model, Vertigo.Optimizer(decompose(model), highs, config))
    optimize!(model)

    println("Cheapest assignment: ", round(Int, objective_value(model)))
    for k in axes(cost, 1)
        tasks = [t for t in axes(cost, 2) if value(model[:x][k, t]) > 0.5]
        println("Machine ", k, " does tasks ", join(tasks, ", "))
    end
    return nothing
end

main()
