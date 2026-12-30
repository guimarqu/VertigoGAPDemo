# How the model of `model.jl` splits, for the branch-and-price of Vertigo.

using Vertigo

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
