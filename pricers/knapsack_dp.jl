# Pricer of one machine: the 0-1 knapsack, by dynamic programming.
#
#   min sum_t rc[t] z[t]   s.t.   sum_t w[t] z[t] <= Q,   z binary
#
# where rc[t] is the reduced cost of task t. Only tasks with a negative reduced
# cost are worth taking.
#
# Complexity: O(nQ) time and bits of memory, for n tasks and capacity Q.
# Reference: Bellman's recursion, as in Martello & Toth, Knapsack Problems,
# Wiley, 1990, section 2.6.
#
# It is the textbook algorithm, kept to compare with the `KnapsackPricer` of
# Vertigo, which settles most tasks by a bound before its dynamic program.

"""
    solve_knapsack_dp(costs, weights, capacity) -> (values, value)

Return the 0/1 value of every task in a knapsack of minimum cost, and its cost.
Weights are positive integers; `capacity` is a non-negative integer.
"""
function solve_knapsack_dp(costs, weights, capacity)
    gain = zeros(capacity + 1)                        # gain[q + 1]: best with capacity q
    is_taken = falses(capacity + 1, length(costs))    # whether that best takes task t
    for t in eachindex(costs)
        if costs[t] < 0
            for q in capacity:-1:weights[t]
                candidate = gain[q - weights[t] + 1] - costs[t]
                if candidate > gain[q + 1]
                    gain[q + 1] = candidate
                    is_taken[q + 1, t] = true
                end
            end
        end
    end

    values = zeros(length(costs))
    room = capacity
    for t in reverse(eachindex(costs))
        if is_taken[room + 1, t]
            values[t] = 1.0
            room -= weights[t]
        end
    end
    return values, sum(costs .* values)
end

"""
    set_dp_pricers!(decomposition, model, inst)

Price every machine of the GAP with [`solve_knapsack_dp`](@ref).
"""
function set_dp_pricers!(decomposition, model, inst)
    for k in axes(inst.cost, 1)
        weights, capacity = inst.weight[k, :], inst.capacity[k]
        set_pricer!(decomposition, model[:x][k, :]) do query
            values, value = solve_knapsack_dp(query.costs, weights, capacity)
            return OracleAnswer([values], value)
        end
    end
    return nothing
end
