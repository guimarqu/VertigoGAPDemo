# Vertigo GAP demo

Branch-and-price for the generalized assignment problem (GAP) with
[Vertigo.jl](https://github.com/nablarise/Vertigo.jl). The compact model is
written in JuMP and decomposed by machine with `@dantzig_wolfe`. The script
checks branch-and-price against the compact MIP solved by HiGHS, and fails if
they disagree.

## The model

Machines `k` and tasks `t`. Each task goes to exactly one machine. Task `t`
uses `weight[k, t]` of the capacity of machine `k`, and costs `cost[k, t]`
there. The total cost is minimised.

```julia
@variable(model, x[k in machines, t in tasks], Bin)
@constraint(model, assign[t in tasks], sum(x[k, t] for k in machines) == 1)
@constraint(model, knapsack[k in machines], sum(weight[k, t] * x[k, t] for t in tasks) <= capacity[k])
@objective(model, Min, sum(cost[k, t] * x[k, t] for k in machines, t in tasks))

decomp, _ = @dantzig_wolfe model begin
    x[k, _] => subproblem(k)
    knapsack[k] => subproblem(k)
    assign[_] => master()
end
```

A column is the set of tasks given to one machine. The machines differ, so
each has its own subproblem: a 0-1 knapsack, solved as a MIP by HiGHS.

## Requirements

- Julia 1.11 or later.
- A checkout of Vertigo.jl next to this one, in `../Vertigo`, on `main`.
  `Project.toml` points at it by path.

## Run

```sh
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. run.jl instances/gaplib_small/gap1_0.json
julia --project=. run.jl instances/gaplib_small/gap1_0.json --log
```

`--log` prints the column generation and branch-and-price logs.

## Results

On an Apple M3 Pro, Julia 1.12, HiGHS.jl 1.29.1, Vertigo.jl 8945b4a. The time
is that of branch-and-price, and includes Julia compilation.

| Instance | Machines | Tasks | Compact LP | Root column generation | Optimum | Nodes | Time |
|---|---|---|---|---|---|---|---|
| toy | 3 | 6 | 141.67 | 160 | 160 | 7 | 2.1 s |
| gap1_0 | 5 | 15 | 254.36 | 260 | 261 | 3 | 2.7 s |
| beas_15_5_0 | 5 | 15 | 223 | 223 | 223 | 1 | 1.2 s |
| gap2_0 | 5 | 20 | 269.28 | 277 | 277 | 1 | 1.6 s |
| arica | 5 | 40 | 4989.99 | 5013 | 5013 | 1 | 4.8 s |

## Instances

The instances come from
[GAPLIB](http://astarte.csr.unibo.it/gapdata/gapinstances.html), in its JSON
format: `numserv` machines, `numcli` tasks, `cost` and `req` with one array of
tasks per machine, and `cap` with one capacity per machine.
