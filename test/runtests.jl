using Test

include("../run.jl")

const INSTANCES = joinpath(@__DIR__, "..", "instances")

# Values of the demo before it was split into files (commit a4652ba).
const BEFORE = [
    # path, compact LP, root column generation, optimum
    ("example.json", 141.66666666666666, 160.0, 160.0),
    ("gaplib_small/gap1_0.json", 254.35771655880353, 260.0, 261.0),
    ("gaplib_small/beas_15_5_0.json", 223.0, 223.0, 223.0),
    ("gaplib_small/gap2_0.json", 269.27630237300707, 277.0, 277.0),
    ("gaplib_small/arica.json", 4989.994327850255, 5013.0, 5013.0),
]

@testset "same values as before the restructuring: $path" for (path, lp, root, optimum) in BEFORE
    inst = read_instance(joinpath(INSTANCES, path))
    @test solve_compact_lp(inst) ≈ lp atol = 1e-9
    @test solve_compact(inst) ≈ optimum atol = 1e-9
    @test solve_root(inst; log = false).master_lp_obj ≈ root atol = 1e-9
    output = solve(inst; log = false)
    @test output.status == Vertigo.BranchCutPrice.OPTIMAL
    @test output.incumbent.obj_value ≈ optimum atol = 1e-9
end
