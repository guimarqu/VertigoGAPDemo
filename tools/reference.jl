# Reference values computed without Vertigo: the compact model solved by HiGHS.

using HiGHS
using JuMP

"""
    solve_compact(inst) -> Float64

The optimal cost, from the compact MIP. For small instances.
"""
solve_compact(inst) = _solve_with_highs(build_model(inst))

"""
    solve_compact_lp(inst) -> Float64

The value of the linear relaxation of the compact model.
"""
function solve_compact_lp(inst)
    model = build_model(inst)
    relax_integrality(model)
    return _solve_with_highs(model)
end

function _solve_with_highs(model)
    set_optimizer(model, HiGHS.Optimizer)
    set_silent(model)
    optimize!(model)
    if termination_status(model) != OPTIMAL
        error("compact model: $(termination_status(model))")
    end
    return objective_value(model)
end
