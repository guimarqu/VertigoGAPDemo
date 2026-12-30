# The only link between the benchmark and the model: a JSON file of GAPLIB in,
# the unsolved model out.

import JSON

include("model.jl")

function build_model(instance_path::String)
    data = JSON.parsefile(instance_path)
    # GAPLIB stores one array of tasks per machine.
    machine_by_task(rows) = [Int(rows[k][t]) for k in eachindex(rows), t in eachindex(rows[1])]
    return build_model(GAPInstance(
        data["name"], machine_by_task(data["cost"]), machine_by_task(data["req"]),
        Int.(data["cap"])
    ))
end
