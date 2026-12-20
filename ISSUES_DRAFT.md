# Issue drafts for Vertigo.jl

Found with Vertigo bf376be. Nothing was filed. None blocks the demo.

## 1. examples/gap: `beas_15_5_0.json` in `instances.zip` is another instance

**Reproduction**

```sh
unzip -p examples/gap/instances.zip beas_15_5_0.json | head -c 60
# {"name":"beas_50_10_0","numcli":50,"numserv":10,"cost":[[24,
```

The file is `beas_50_10_0` (10 machines, 50 tasks, optimum 798), byte for byte
the one GAPLIB serves under that name. `instances_metadata.json` says 5
machines, 15 tasks and optimum 223, the values of the real `beas_15_5_0`. The
file in `examples/gap/instances/` is the right one.

**Expected**: the archive holds `beas_50_10_0.json`, with its metadata, and the
right `beas_15_5_0.json`.

## 2. examples/gap: some optima of `instances_metadata.json` are not optimal

The metadata copies the column `opt` of GAPLIB. Seven values of type E are above
the optimum proved by Posta, Ferland and Michelon (CIRRELT-2011-17, table 3):

| Instance | Metadata | Proved optimum |
|---|---|---|
| e05200 | 24931 | 24930 |
| e10400 | 45748 | 45746 |
| e15900 | 102426 | 102421 |
| e20400 | 44879 | 44877 |
| e201600 | 180659 | 180645 |
| e30900 | 100433 | 100427 |
| e401600 | 178307 | 178293 |

`arica` is also wrong: the metadata says 5011, but the optimum of the file is
5013, according to both HiGHS (zero gap) and Vertigo. GAPLIB publishes an LP
value of 4986.7 for it, and the LP value of its file is 4989.99.

**Expected**: the proved optima, so that a right answer is not reported with a
gap, nor a wrong one as optimal.

## 3. docs: the warning "Strong branching fails with HiGHS 1.29" looks outdated

`docs/src/algorithms/branching.md` says that `MultiPhaseStrongBranching` stops at
the first probe with HiGHS.jl 1.29. With HiGHS.jl 1.29.1 and Vertigo bf376be it
runs to the end on `gap1_0` and `gapc_0`, and finds the optimum.

**Reproduction**: `julia --project=. run.jl instances/gaplib_small/gap1_0.json --branching strong --check`

**Expected**: the example of the page is executed, and the warning removed.

## 4. Expose the time spent at the root node in `BPOutput`

`BPOutput.root_lp_value` gives the root value but not when it was reached. A
benchmark has to run column generation a second time to know the root time.

**Expected**: a field `root_time`, in seconds, next to `root_lp_value`.

## Already filed: #227, wrong status or bound at the time limit

Not a new draft. Seen here too, with the model of `slow_root_bound` in
`test/runtests.jl`, which is feasible with an optimum of 1e6: without the guard,
time limits of 0.5 to 0.8 s give a bound of `Inf`. The limits depend on the machine.

One more symptom for that issue: `BPOutput.root_lp_value` is then the value of a
restricted master that has not converged, which is not a bound either.

In this demo, `tools/complete_runs.jl` is the guard, copied from
VertigoRosteringDemo. Remove it once #227 is fixed.
