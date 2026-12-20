using Random
using Test

include("../tools/bench.jl")

const SMALL = joinpath(INSTANCES, "gaplib_small")
const PRICERS = ["vertigo", "dp", "mip"]

# Values of the demo before it was split into files (commit a4652ba).
const BEFORE = [
    # path, compact LP, root column generation, optimum
    ("example.json", 141.66666666666666, 160.0, 160.0),
    ("gaplib_small/gap1_0.json", 254.35771655880353, 260.0, 261.0),
    ("gaplib_small/beas_15_5_0.json", 223.0, 223.0, 223.0),
    ("gaplib_small/gap2_0.json", 269.27630237300707, 277.0, 277.0),
    ("gaplib_small/arica.json", 4989.994327850255, 5013.0, 5013.0),
]

# The best value of a knapsack of minimum cost, by enumeration.
function enumerate_knapsack(costs, weights, capacity)
    best = 0.0
    for set in 0:2^length(costs)-1
        items = [i for i in eachindex(costs) if isodd(set >> (i - 1))]
        if sum(weights[items]) <= capacity
            best = min(best, sum(costs[items]))
        end
    end
    return best
end

function solve_knapsack_mip(costs, weights, capacity)
    model = Model(HiGHS.Optimizer)
    set_silent(model)
    set_attribute(model, "mip_rel_gap", 0.0)
    @variable(model, z[eachindex(costs)], Bin)
    @constraint(model, sum(weights .* z) <= capacity)
    @objective(model, Min, sum(costs .* z))
    optimize!(model)
    @assert termination_status(model) == OPTIMAL
    return objective_value(model)
end

@testset "GAP demo" begin
    @testset "values before the restructuring: $path, $pricer" for
            (path, lp, root, optimum) in BEFORE, pricer in PRICERS
        inst = read_instance(joinpath(INSTANCES, path))
        settings = Settings(; pricer, alpha = 0.0)
        @test solve_compact_lp(inst) ≈ lp atol = 1e-9
        @test solve_compact(inst) ≈ optimum atol = 1e-9
        @test solve_root(inst, settings).master_lp_obj ≈ root atol = 1e-9
        result = solve(inst, settings)
        @test string(result.output.status) == "OPTIMAL"
        @test result.cost == optimum
    end

    @testset "example of the README" begin
        inst = read_instance(joinpath(INSTANCES, "example.json"))
        x = zeros(3, 6)
        for (t, k) in enumerate([1, 2, 3, 3, 2, 3])
            x[k, t] = 1
        end
        @test check_solution(inst, x) == 160
    end

    @testset "checker rejects a wrong solution" begin
        inst = read_instance(joinpath(INSTANCES, "example.json"))
        x = zeros(3, 6)
        x[3, 1:5] .= 1
        @test_throws "task 6 is done by 0 machines" check_solution(inst, x)
        x[3, 6] = 1
        @test_throws "machine 3 carries 12" check_solution(inst, x)
        x[3, 6] = 0.5
        @test_throws "not binary" check_solution(inst, x)
    end

    @testset "knapsack dynamic program" begin
        rng = Xoshiro(1)
        for _ in 1:200
            nb_tasks = rand(rng, 1:9)
            costs = 10 .* randn(rng, nb_tasks)
            weights = rand(rng, 1:12, nb_tasks)
            capacity = rand(rng, 0:30)
            values, value = solve_knapsack_dp(costs, weights, capacity)
            @test sum(weights .* values) <= capacity
            @test value ≈ sum(costs .* values) atol = 1e-9
            @test value ≈ enumerate_knapsack(costs, weights, capacity) atol = 1e-9
        end
        for _ in 1:20
            costs = 10 .* randn(rng, 40)
            weights = rand(rng, 5:25, 40)
            _, value = solve_knapsack_dp(costs, weights, 120)
            @test value ≈ solve_knapsack_mip(costs, weights, 120) atol = 1e-6
        end
    end

    @testset "readers" begin
        mktempdir() do dir
            path = joinpath(dir, "text")
            write(path, " 2 3\n 1 2 3\n 4 5 6\n 7 8 9\n 1 2 3\n 10 11\n")
            inst = read_instance(path)
            @test inst.cost == [1 2 3; 4 5 6]
            @test inst.weight == [7 8 9; 1 2 3]
            @test inst.capacity == [10, 11]

            write(path, "2 3 1 2")
            @test_throws "do not match" read_instance(path)

            fractional = joinpath(dir, "fractional.json")
            write(fractional, """{"name":"f","numcli":1,"numserv":1,
                "cost":[[1]],"req":[[1.5]],"cap":[2]}""")
            @test_throws InexactError read_instance(fractional)
        end
    end

    @testset "best known solutions" begin
        best_known = read_best_known()
        @test best_known["gap1_0"].cost == 261
        @test best_known["gapd_5"].is_optimal == false
        @test isnothing(best_known["gap3_0"].cost)
        for (name, known) in best_known
            if known.is_optimal == true
                @test known.cost == known.lower_bound
            end
        end
        for path in readdir(SMALL; join = true)
            @test haskey(best_known, read_instance(path).name)
        end
    end

    @testset "strong branching and root settings keep the optimum" begin
        inst = read_instance(joinpath(SMALL, "gap1_0.json"))
        for settings in (
            Settings(branching = "strong"), Settings(), Settings(subgradient = 50)
        )
            @test solve(inst, settings).cost == 261
        end
    end
end
