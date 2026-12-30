# Vertigo GAP demo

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

## Instances and BKS

- **Instances**: [GAPLIB](http://astarte.csr.unibo.it/gapdata/gapinstances.html), and the large instances of
  Yagiura. 25 of them are in this repository; 23 of these have the data of the
  [OR-Library](https://people.brunel.ac.uk/~mastjjb/jeb/orlib/gapinfo.html), under the
  [MIT licence](instances/ORLIB_LICENSE.txt). The others are downloaded.
- **BKS**, types C, D and E: Posta, Ferland and Michelon (2011),
  [CIRRELT-2011-17](https://www.cirrelt.ca/DocumentsTravail/CIRRELT-2011-17.pdf), Sadykov et al. (2015),
  [SBPO](https://www.math.u-bordeaux.fr/~rsadykov/papers/Sadykov_etall_SBPO15.pdf), and Yagiura, Ibaraki and
  Glover, EJOR 169, 2006.
- **BKS**, other instances: the table of GAPLIB. Those without a published value are left empty.

The values are in [`benchmark/bks.csv`](benchmark/bks.csv), each with its source.
