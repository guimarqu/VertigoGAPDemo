# Vertigo GAP demo

Branch-and-price for the generalized assignment problem (GAP) with
[Vertigo.jl](https://github.com/guimarqu/Vertigo.jl), measured against the best
known solutions (BKS) of the literature.

## The problem

Tasks have to be given to machines. Each task goes to exactly one machine. It
uses some of the capacity of that machine, and has a cost; both depend on the
machine. The goal is the cheapest assignment in which no machine exceeds its
capacity. The problem is NP-hard, and so is finding any feasible assignment.

With `c[k,t]` the cost and `w[k,t]` the weight of task `t` on machine `k`, and
`Q[k]` the capacity of machine `k`:

```math
\begin{aligned}
\min\ & \sum_{k,t} c_{kt}\, x_{kt} \\
\text{s.t.}\ & \sum_k x_{kt} = 1 && \forall t \quad \text{(assign)} \\
& \sum_t w_{kt}\, x_{kt} \le Q_k && \forall k \quad \text{(knapsack)} \\
& x_{kt} \in \{0,1\}
\end{aligned}
```

## An example

`instances/example.json` is the instance `toy` of GAPLIB: 3 machines of capacity
10, and 6 tasks. On a given machine, all tasks have the same weight.

| | Weight of a task | Cost of task 1 | 2 | 3 | 4 | 5 | 6 | Tasks that fit |
|---|---|---|---|---|---|---|---|---|
| Machine 1 | 6 | **10** | 12 | 13 | 14 | 15 | 17 | 1 |
| Machine 2 | 4 | 21 | **22** | 23 | 24 | **25** | 28 | 2 |
| Machine 3 | 2 | 31 | 32 | **33** | **34** | 35 | **36** | 5 |

The optimal assignment, in bold, costs 10 + 22 + 25 + 33 + 34 + 36 = **160**.

It can be checked by hand. Everything on machine 3 would cost 201. Moving a task
from machine 3 to machine 2 saves at most 10. Moving one to machine 1 saves at
most 21. Machine 1 takes one task and machine 2 takes two, so at most
21 + 10 + 10 = 41 can be saved, and 201 - 41 = 160. Other assignments also cost
160: Vertigo may print one of them.

| Bound | Value |
|---|---|
| LP relaxation of the compact model | 141.67 |
| Column generation at the root | 160 |

Column generation only uses whole sets of tasks: machine 1 does one task, where
the LP relaxation lets it do 10/6 of a task.

```sh
julia --project=. run.jl instances/example.json --check
```

## The model

From [`model.jl`](model.jl):

```julia
# x[k, t] = 1 if machine k does task t
@variable(model, x[k in machines, t in tasks], Bin)
# every task is done by exactly one machine
@constraint(model, assign[t in tasks], sum(x[k, t] for k in machines) == 1)
# the tasks of a machine fit in its capacity
@constraint(model, knapsack[k in machines],
    sum(w[k, t] * x[k, t] for t in tasks) <= Q[k])
@objective(model, Min, sum(c[k, t] * x[k, t] for k in machines, t in tasks))

decomposition, _ = @dantzig_wolfe model begin
    x[k, _]     => subproblem(k)
    knapsack[k] => subproblem(k)
    assign[_]   => master()
end
```

A column is the set of tasks given to one machine. Pricing a machine is a 0-1
knapsack: among the tasks of negative reduced cost, take those that pay the most.
The machines differ, so each one has its own subproblem. Branching is on `x[k, t]`.

## Run

Julia 1.11 or later, and a checkout of Vertigo.jl in `../Vertigo`.

```sh
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. run.jl instances/gaplib_small/gap1_0.json --check
julia --project=. test/runtests.jl
```

`--check` also solves the compact MIP with HiGHS, and fails if the optima differ.
`--help` lists the settings. Every solution is checked against the data of the
instance before it is printed.

## Pricers and cuts

| Pricer | Where | Algorithm |
|---|---|---|
| `vertigo` (default) | `KnapsackPricer` of Vertigo | settles most tasks by a bound, then dynamic programming |
| `dp` | [`pricers/knapsack_dp.jl`](pricers/knapsack_dp.jl) | textbook dynamic programming in O(nQ), Martello & Toth (1990) |
| `mip` | HiGHS | the subproblem model, as a MIP |

There are no cuts. The master already optimises over the convex hull of each
knapsack, so an inequality that is valid for a single knapsack, such as a cover
inequality, cannot cut off its solution.

## Instances and BKS

| Set | Instances | Where |
|---|---|---|
| `quick` | `gap1` to `gap4` of OR-Library, and the type C with 100 tasks: 23 | committed |
| `full` | [GAPLIB](http://astarte.csr.unibo.it/gapdata/gapinstances.html): 173 | `tools/fetch_instances.sh` |
| `large` | types C and D of Yagiura with 400 to 1600 tasks: 18 | `tools/fetch_instances.sh` |

GAPLIB has a single type C instance of size 100 × 5. The quick set takes the
three type C instances with 100 tasks, on 5, 10 and 20 machines. GAPLIB also
lists `beas_15_5_1` to `beas_15_5_4`, but their links are dead.

**Licence.** The 23 instances of the quick set have exactly the data of
[OR-Library](https://people.brunel.ac.uk/~mastjjb/jeb/orlib/legal.html), which is
under the MIT licence: see [`ORLIB_LICENSE.txt`](instances/ORLIB_LICENSE.txt).
`example.json`, `arica` and `beas_15_5_0` are GAPLIB's own, and were already in this
repository. GAPLIB and Yagiura state no licence, so the rest is downloaded from
frozen URLs and checked by sha256.

**Conventions.** All data are integers, and the cost is minimised. OR-Library
gives the optima of `gap1` to `gap12` as a *maximisation*. GAPLIB keeps the same
numbers and minimises. Maximising its 60 files gives the 60 optima of OR-Library:
the data are the same, but the two optima cannot be compared.

**Sources.** [`instances/bks.csv`](instances/bks.csv) gives the source of each value.

- Types C, D and E: proven optima and lower bounds of Posta, Ferland and Michelon
  ([CIRRELT-2011-17](https://www.cirrelt.ca/DocumentsTravail/CIRRELT-2011-17.pdf)),
  and better solutions of the open instances by Sadykov et al.
  ([SBPO 2015](https://www.math.u-bordeaux.fr/~rsadykov/papers/Sadykov_etall_SBPO15.pdf))
  and Yagiura, Ibaraki and Glover (EJOR 169, 2006). No later source was found, so
  an instance marked open may have been closed since.
- The others: the table of GAPLIB.

Some published values need care:

- GAPLIB marks as optimal seven values of type E that are above the proven optima
  (`e05200`, `e10400`, `e15900`, `e20400`, `e201600`, `e30900`, `e401600`). The
  proven ones are used here.
- GAPLIB publishes 5011 for `arica`, but the optimum of the file it serves is
  5013. The published LP value is not the one of the file either, and the same
  holds for `romagna`. Both are left without a BKS.
- No optimum in minimisation was found for `gap3` to `gap7`, `gap10` and `gap11`,
  nor any value for the `gamma` and most `yag` instances. Their BKS is empty.
- Sadykov et al. print 54404 for `d15900`, a misprint of 55404: the assignment in
  their table 2 is feasible and costs 55404.
- For `d401600`, Yagiura et al. report 97105, below the bound of 97106 proven by
  Posta et al. The two cannot both hold. The BKS here is the 97106 of Sadykov et al.

## Results

```sh
julia --project=. tools/bench.jl --set quick      # below 10 minutes
tools/fetch_instances.sh
julia --project=. tools/bench.jl --set full       # 1800 s per instance
```

Each run writes to `results/` a detailed table, one line per instance, and a
summary by family and size. A result that contradicts a published bound, or the
compact MIP up to 60 tasks, is an error.

Quick set, on aarch64 (Cortex-X925), Julia 1.12.2, HiGHS.jl 1.29.1, Vertigo
bf376be, one thread, 60 s per instance: the 23 instances are solved, and the 13
that have a published BKS reach it.

| Family | n × m | Solved | Root gap to BKS | Final gap | Time |
|---|---|---|---|---|---|
| OR-Library gap1 | 15 × 5 | 5/5 | 0.077 % | 0 % | pending full bench |
| OR-Library gap2 | 20 × 5 | 5/5 | 0.218 % | 0 % | pending full bench |
| OR-Library gap3 | 25 × 5 | 5/5 | no BKS | 0 % | pending full bench |
| OR-Library gap4 | 30 × 5 | 5/5 | no BKS | 0 % | pending full bench |
| C | 100 × 5 | 1/1 | 0.069 % | 0 % | pending full bench |
| C | 100 × 10 | 1/1 | 0.153 % | 0 % | pending full bench |
| C | 100 × 20 | 1/1 | 0.107 % | 0 % | pending full bench |
| all others | | pending full bench | | | |

### Root gap by type

The distance from the root LP value to the BKS is the number to read for the
types D and E, which are known to be hard for branch-and-price. This is a first
pass of 20 s per instance. It only has the roots that converge in that time.

| Type | Roots converged | Mean root gap | Largest |
|---|---|---|---|
| A | 5/6 | 0.000 % | 0.000 % |
| B | 5/6 | 0.060 % | 0.226 % |
| C (up to 200 tasks) | 5/6 | 0.087 % | 0.153 % |
| D (up to 200 tasks) | 6/6 | 0.066 % | 0.143 % |
| E | 5/15 | 0.045 % | 0.078 % |

The gaps are small for every type. On D and E the difficulty is elsewhere: no
instance is solved in 20 s, and most runs end without a feasible solution. No
root with 400 tasks or more converges in that time, and only one of the five with
5 machines and 200 tasks does (`gapd_1`, at the very end of the time limit).

Vertigo may stop column generation once the bound and the LP value round to the
same integer, so a root LP value can be above the exact one by less than 1.

### Which settings?

`tools/ablation.jl` compares the pricers at the root, then four configurations of
the search, on the six type C instances of GAPLIB, with 60 s per solve. The
machine was shared: do not read small differences.

**Pricers**, without smoothing. Both dynamic programs converge on 5 of the 6
roots, HiGHS on 3. On these three, they are over ten times faster than HiGHS.
Between the two, there is no clear difference.

**Search**, with `KnapsackPricer`:

| Configuration | Solved | Remark |
|---|---|---|
| most-fractional branching alone | 4/6 | the root of 200 × 5 does not converge: no bound |
| smoothing 0.5 (default) | 4/6 | the root of 200 × 5 converges, bound 3455 for a BKS of 3456 |
| smoothing 0.5 and subgradient warm start | 4/6 | as above; slower on two of the four solved |
| smoothing 0.5 and strong branching | 3/6 | as above; fewer nodes, but slower ones |

The number of solved instances does not separate the first three: an earlier run,
with more load on the machine, gave 3, 4, 2 and 3. Smoothing is the default because
it makes the root of 200 × 5 converge. It is a reasonable setting, not a proven one.

### This demo or `examples/gap`?

Vertigo.jl has its own GAP runner in `examples/gap/`. It compares Vertigo with
itself, from one commit to the next, to catch regressions. This demo compares
Vertigo with the literature: sourced BKS, root gaps, checked solutions.

## Known limits

| What | Why | Tracked in |
|---|---|---|
| The column `root_time_s` of the benchmark is empty | Vertigo does not report the time spent at the root | draft 4 of [`ISSUES_DRAFT.md`](ISSUES_DRAFT.md) |
| No bound, no root LP value and no proof when the time runs out at the root | Vertigo can drop a feasible node, or report a wrong bound or a false `OPTIMAL`, when the limit falls inside column generation. [`tools/complete_runs.jl`](tools/complete_runs.jl) lets the limit stop the search between two nodes only | [#227](https://github.com/guimarqu/Vertigo.jl/issues/227) |
| A known solution cannot start the search | external solutions fail with a pricer set by `set_pricer!` | [#182](https://github.com/guimarqu/Vertigo.jl/issues/182) |
| A run can exceed its time limit | after the root, the node under way is always finished, with its strong branching probes: that is the price of the guard above. At the root, Vertigo checks the time between iterations only (9 s late on 1600 tasks and 80 machines) | #227 |

## License

MIT, see [LICENSE](LICENSE).

The instances keep the terms of their authors, see "Instances and BKS".
