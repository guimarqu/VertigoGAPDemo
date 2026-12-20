# Agent report: demo 03, VertigoGAPDemo

Branch `bks-bench`, Vertigo bf376be, Julia 1.12.2, HiGHS.jl 1.29.1. Nothing was pushed.

## 1. Status of each step

| Step | Status | Note |
|---|---|---|
| 0.1 Review | done | `REVIEW.md`, committed before any change |
| 0.2 Restructuring | done | separate commit, before any new feature |
| 0.3 Same values as before | done | a test compares LP, root and optimum of the 5 instances to 1e-9, with each pricer |
| 0.4 Problem and example | done | `toy`, as `instances/example.json` |
| 1 Instances and BKS | done | 173 GAPLIB instances, plus 18 large C and D of Yagiura |
| 2 Pricers | done | `KnapsackPricer`, own DP, HiGHS MIP |
| 3 Settings | done | 4 configurations on type C; one run on a shared machine |
| 4 Bench | partial | `quick` done; `full` is for the orchestrator |
| 5 Root gap by type | partial | 26 of the 39 roots of types A to E, from a pass of 20 s per instance |

Tests: 1290 pass, 0 fail, including time limits from 0 to the full solve time on 5
cases, and 14 short limits on a model where Vertigo alone gives a bound of `Inf`.

Choices made without asking:

- GAPLIB has one C instance of size 100 × 5, not three. `quick` takes the three C
  instances with 100 tasks (5, 10 and 20 machines).
- The C and D instances with 400 to 1600 tasks are not in GAPLIB. They are a
  separate set, `large`, downloaded from a Web Archive snapshot of Yagiura's page.
- `max_cg_iterations` is raised to 1 000 000. With the default of 1000, the root
  of `gapc_1` stops before converging, and its value is then no bound.
- Smoothing 0.5 is the default: without it, the root of `gapc_1` does not converge in 60 s.
- No cuts: inequalities valid for a single knapsack cannot improve this master.

## 2. Quick set

`results/20261220T170331Z-quick.md`, with the time-limit guard. Times are indicative: the machine was shared.

Settings: `Settings("vertigo", 0.5, 0, "fractional", 60.0, false)`

| Family | n × m | Solved | Root gap to BKS | Final gap | Gap to BKS | Time |
|---|---|---|---|---|---|---|
| C | 100 × 5 | 1/1 | 0.069 % | 0.000 % | 0.000 % | 3.1 s |
| C | 100 × 10 | 1/1 | 0.153 % | 0.000 % | 0.000 % | 6.0 s |
| C | 100 × 20 | 1/1 | 0.107 % | 0.000 % | 0.000 % | 1.6 s |
| orlib | 15 × 5 | 5/5 | 0.077 % | 0.000 % | 0.000 % | 0.0 s |
| orlib | 20 × 5 | 5/5 | 0.218 % | 0.000 % | 0.000 % | 0.0 s |
| orlib | 25 × 5 | 5/5 | – | 0.000 % | – | 0.1 s |
| orlib | 30 × 5 | 5/5 | – | 0.000 % | – | 0.0 s |

### Ablation on type C, 60 s per solve

The search was run again with the guard. The root table is from before it; none of
its converged rows is near the limit. Times vary by a factor of two between runs.

Root column generation

| Instance | Pricer | Status | LP | Time |
|---|---|---|---|---|
| gapc_0 | mip | optimal | 1929.667 | 42.04 s |
| gapc_0 | dp | optimal | 1929.667 | 3.04 s |
| gapc_0 | vertigo | optimal | 1929.667 | 2.71 s |
| gapc_1 | mip | time_limit | 3673.962 | 60.07 s |
| gapc_1 | dp | time_limit | 3540.079 | 60.09 s |
| gapc_1 | vertigo | time_limit | 3546.754 | 60.13 s |
| gapc_2 | mip | optimal | 1399.857 | 23.23 s |
| gapc_2 | dp | optimal | 1399.857 | 1.67 s |
| gapc_2 | vertigo | optimal | 1399.857 | 1.47 s |
| gapc_3 | mip | time_limit | 2863.015 | 60.13 s |
| gapc_3 | dp | optimal | 2803.949 | 34.34 s |
| gapc_3 | vertigo | optimal | 2803.949 | 33.21 s |
| gapc_4 | mip | optimal | 1241.667 | 10.93 s |
| gapc_4 | dp | optimal | 1241.667 | 0.68 s |
| gapc_4 | vertigo | optimal | 1241.667 | 0.69 s |
| gapc_5 | mip | time_limit | 2390.216 | 60.17 s |
| gapc_5 | dp | optimal | 2390.171 | 8.25 s |
| gapc_5 | vertigo | optimal | 2390.171 | 8.36 s |

Branch-and-price, with the guard

| Instance | Configuration | Status | Bound | Cost | BKS | Nodes | Time |
|---|---|---|---|---|---|---|---|
| gapc_0 | baseline | OPTIMAL | 1931 | 1931 | 1931 | 5 | 6.6 s |
| gapc_0 | smoothing | OPTIMAL | 1931 | 1931 | 1931 | 11 | 3.1 s |
| gapc_0 | + subgradient | OPTIMAL | 1931 | 1931 | 1931 | 143 | 44.4 s |
| gapc_0 | + strong | OPTIMAL | 1931 | 1931 | 1931 | 7 | 6.1 s |
| gapc_1 | baseline | TIME_LIMIT |  |  | 3456 | 1 | 60.1 s |
| gapc_1 | smoothing | TIME_LIMIT | 3455 |  | 3456 | 14 | 62.7 s |
| gapc_1 | + subgradient | TIME_LIMIT | 3455 |  | 3456 | 20 | 61.6 s |
| gapc_1 | + strong | TIME_LIMIT | 3455 |  | 3456 | 3 | 61.9 s |
| gapc_2 | baseline | OPTIMAL | 1402 | 1402 | 1402 | 45 | 3.3 s |
| gapc_2 | smoothing | OPTIMAL | 1402 | 1402 | 1402 | 101 | 6.0 s |
| gapc_2 | + subgradient | OPTIMAL | 1402 | 1402 | 1402 | 11 | 0.8 s |
| gapc_2 | + strong | OPTIMAL | 1402 | 1402 | 1402 | 11 | 3.3 s |
| gapc_3 | baseline | TIME_LIMIT | 2804 | 2808 | 2806 | 62 | 60.3 s |
| gapc_3 | smoothing | TIME_LIMIT | 2804 | 2816 | 2806 | 65 | 60.1 s |
| gapc_3 | + subgradient | TIME_LIMIT | 2804 | 2809 | 2806 | 157 | 60.1 s |
| gapc_3 | + strong | TIME_LIMIT | 2804 |  | 2806 | 17 | 61.7 s |
| gapc_4 | baseline | OPTIMAL | 1243 | 1243 | 1243 | 27 | 1.6 s |
| gapc_4 | smoothing | OPTIMAL | 1243 | 1243 | 1243 | 45 | 1.6 s |
| gapc_4 | + subgradient | OPTIMAL | 1243 | 1243 | 1243 | 17 | 0.6 s |
| gapc_4 | + strong | OPTIMAL | 1243 | 1243 | 1243 | 23 | 2.8 s |
| gapc_5 | baseline | OPTIMAL | 2391 | 2391 | 2391 | 135 | 22.3 s |
| gapc_5 | smoothing | OPTIMAL | 2391 | 2391 | 2391 | 29 | 6.2 s |
| gapc_5 | + subgradient | OPTIMAL | 2391 | 2391 | 2391 | 393 | 47.4 s |
| gapc_5 | + strong | TIME_LIMIT | 2391 | 2401 | 2391 | 55 | 61.2 s |

### What the guard changed (Vertigo #227)

`tools/complete_runs.jl` is a copy from VertigoRosteringDemo, commit 6a2ac0d. The
runs behind the published tables were done again.

- **No result was wrong.** No solved instance, cost or quick result changed, and no
  earlier bound was above a published cost.
- 13 instances of the 20 s pass lose their bound, because the root was cut. These
  bounds were only in `results/`, not in the README.
- **README, root gap of type D**: 5/6 roots and 0.076 % become 6/6 and 0.066 %. The
  root of `gapd_1` now converges, just before the limit.
- **README, ablation**: solved instances go from 3, 4, 2, 3 to 4, 4, 4, 3. The cause is
  the load of the machine, not the guard. Smoothing stays the default because it makes
  the root of `gapc_1` converge, no longer because it solves more instances.

## 3. BKS

191 instances in `instances/bks.csv`: **112 with a sourced value** (95 proven
optimal, 17 open or not stated optimal), **79 without**:

- `gap3` to `gap7`, `gap10`, `gap11`: 35. OR-Library only gives the maximisation optima.
- `gamma`: 30, and `yag`: 12. GAPLIB publishes nothing.
- `arica` and `romagna`: 2. The published values do not match the files.

Conventions checked by computation: the LP value of every GAPLIB instance that
publishes one matches, except `arica` and `romagna`; the 60 maximisation optima of
OR-Library are found again on the GAPLIB files; the published solution of `d15900`
is feasible and costs 55404.

## 4. Limits of Vertigo met

| Limit | Issue |
|---|---|
| A known solution cannot be combined with a pricer (not used here) | #182, open; read, not reproduced |
| Wrong status or bound when the time limit falls inside column generation | #227; reproduced, guarded by `tools/complete_runs.jl` |
| The root time is not reported | new, draft 4 |
| `beas_15_5_0` in `examples/gap/instances.zip` is another instance | new, draft 1 |
| Eight wrong optima in `examples/gap/instances_metadata.json` | new, draft 2 |
| The docs say strong branching fails with HiGHS 1.29; it works here | new, draft 3 |

## 5. Full set

```sh
cd ~/vertigo-demos/VertigoGAPDemo
tools/fetch_instances.sh
JULIA_NUM_THREADS=1 taskset -c 19 julia --project=. tools/bench.jl --set full --threads 1 --time-limit 1800
```

At most about 39 h, with `--set large` adding up to 9 h. This counts 1800 s for
each of the 28 instances not solved in the 20 s pass, and for each of the 50
`gamma`, `yag`, `romagna` and `FAPGAP` instances, which were never run. Together
the two sets can use the whole 48 h budget of all demos.

The literature alone takes at most about 14 h:

```sh
... tools/bench.jl --set full --family orlib,homemade,beas,A,B,C,D,E --time-limit 1800
```

With the guard, a run ends after the node under way, so each instance can exceed its
1800 s by one node. The overrun was 9 s at most in the 20 s pass, but is not bounded.

Results are written after each instance, so a run can be stopped without losing them.

## 6. To check first

1. The BKS of the open D instances: the latest source found is from 2015.
2. `d401600`: Yagiura et al. publish 97105, Posta et al. a lower bound of 97106.
   They contradict each other; 97106 is used, and marked optimal.
3. The seven E optima where the proven values replace those of GAPLIB.
4. The licence of `example.json`, `arica` and `beas_15_5_0`, which were already public:
   GAPLIB states none. The 23 others have the data of OR-Library (MIT), compared file by file.
5. Expect few solved D and E instances. Most runs of 20 s end without any feasible
   solution, so the missing piece looks like a primal heuristic more than the bound.
