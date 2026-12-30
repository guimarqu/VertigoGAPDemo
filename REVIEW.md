# Review of the demo before restructuring

State reviewed: commit a4652ba (`gap.jl` only). Run on aarch64, Julia 1.12.2,
HiGHS.jl 1.29.1, Vertigo bf376be. Nothing was changed for this review.

## README commands, replayed

All five instances run and exit with code 0.

| Instance | Compact LP | Root col. gen. | Optimum | Nodes (README) | Nodes (now) |
|---|---|---|---|---|---|
| toy | 141.67 | 160 | 160 | 7 | **1** |
| gap1_0 | 254.36 | 260 | 261 | 3 | 3 |
| beas_15_5_0 | 223 | 223 | 223 | 1 | 1 |
| gap2_0 | 269.28 | 277 | 277 | 1 | 1 |
| arica | 4989.99 | 5013 | 5013 | 1 | 1 |

Every value matches the README except the node count of `toy`. The README was
measured with an older Vertigo (8945b4a). Times are not compared: the machines
differ.

## Findings

| # | Class | Finding |
|---|---|---|
| 1 | bug | `compact_model` keeps the default relative MIP gap of HiGHS, 1e-4. From a cost of 10 000 on, "optimal" can be off by 1, and the check against branch-and-price then compares with a wrong reference. The five small instances are not affected. |
| 2 | bug | The branch-and-price solution is never checked. Only its value is compared with the compact model; the assignment is not read. |
| 3 | bug | GAPLIB publishes 5011 (LP 4986.7) for `arica`, but the JSON file it serves has LP 4989.99 and optimum 5013 (HiGHS and Vertigo agree). The README shows 5013 without saying that the published value differs. |
| 4 | debt | No BKS and no source: the demo compares with HiGHS only, which does not scale to the large instances. |
| 5 | debt | One file holds the reader, the model, the decomposition, the reference and the command line. |
| 6 | debt | No test. |
| 7 | debt | Pricing uses the HiGHS MIP solver although Vertigo ships `KnapsackPricer`. |
| 8 | debt | Weights and capacities are read as `Float64` and never checked to be integers, which a knapsack dynamic program needs. |
| 9 | debt | No time limit on the compact model or on branch-and-price. |
| 10 | cosmetic | `toy` takes 1 node, not 7. |
| 11 | cosmetic | Links point to `nablarise/Vertigo.jl`; the repository is `guimarqu/Vertigo.jl`. |
| 12 | cosmetic | README and code say `compact_model` / `machine_decomposition`, the layout wants `build_model` / `decompose`. |

**Dead code:** none.

**Workarounds:** none, and no Vertigo issue is cited. The statuses the old
issue #63 made wrong are right here (`OPTIMAL`, finite bounds).

**README against code:** the model and the decomposition shown are those of the
code. Only findings 3, 10 and 11 differ.

**Readability of the model:** the notation `x[k, t]`, `assign`, `knapsack` is
clear. Two things get in the way: a solver is attached inside the model
function, and the decomposition function builds the model itself, so the reader
cannot see "a model, then its decomposition".

## Found on the way, outside this repository

`examples/gap/instances.zip` of Vertigo holds a `beas_15_5_0.json` that is in
fact `beas_50_10_0` (10 machines, 50 tasks, optimum 798), with the metadata of
the 15-task instance (optimum 223). The copy in this demo is the right one.
