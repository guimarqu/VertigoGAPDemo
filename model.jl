# The generalized assignment problem (GAP): the model and its decomposition.

using JuMP
using Vertigo

struct GAPInstance
    name::String
    cost::Matrix{Int}      # c[k, t]: cost of task t on machine k
    weight::Matrix{Int}    # w[k, t]: capacity units task t uses on machine k
    capacity::Vector{Int}  # Q[k]: capacity units of machine k
end

"""
    build_model(inst) -> Model

The compact model, without a solver: assign every task to one machine, within
the capacities, at minimum cost.
"""
function build_model(inst)
    c, w, Q = inst.cost, inst.weight, inst.capacity
    machines, tasks = axes(c)

    model = Model()
    # x[k, t] = 1 if machine k does task t
    @variable(model, x[k in machines, t in tasks], Bin)
    # every task is done by exactly one machine
    @constraint(model, assign[t in tasks], sum(x[k, t] for k in machines) == 1)
    # the tasks of a machine fit in its capacity
    @constraint(model, knapsack[k in machines],
        sum(w[k, t] * x[k, t] for t in tasks) <= Q[k])
    @objective(model, Min, sum(c[k, t] * x[k, t] for k in machines, t in tasks))
    return model
end

"""
    decompose(model) -> DWReformulation

One subproblem per machine: its variables and its knapsack. Only the assignment
of the tasks links the machines, so it stays in the master.
"""
function decompose(model)
    decomposition, _ = @dantzig_wolfe model begin
        x[k, _]     => subproblem(k)
        knapsack[k] => subproblem(k)
        assign[_]   => master()
    end
    return decomposition
end
