# Checker of a GAP solution, from the instance data alone.

"""
    check_solution(inst, x; tol = 1e-6) -> Int

Return the cost of the solution `x`, a machine × task matrix of 0/1 values,
recomputed in integers.

Throws an error if a value is not 0 or 1 up to `tol`, if a task is not done by
exactly one machine, or if a capacity is exceeded.
"""
function check_solution(inst, x; tol = 1e-6)
    if size(x) != size(inst.cost)
        error("$(inst.name): the solution has size $(size(x)), not $(size(inst.cost))")
    end
    if any(value -> min(abs(value), abs(value - 1)) > tol, x)
        error("$(inst.name): the solution is not binary")
    end
    assigned = x .> 0.5
    machines, tasks = axes(inst.cost)
    for t in tasks
        nb_machines = count(assigned[:, t])
        if nb_machines != 1
            error("$(inst.name): task $t is done by $nb_machines machines")
        end
    end
    for k in machines
        load = sum(inst.weight[k, t] for t in tasks if assigned[k, t]; init = 0)
        if load > inst.capacity[k]
            error("$(inst.name): machine $k carries $load, above its capacity $(inst.capacity[k])")
        end
    end
    return sum(inst.cost[assigned])
end
