# Readers of the instance formats of the literature. Needs `GAPInstance`.

using JSON

"""
    read_instance(path) -> GAPInstance

Read an instance in the JSON format of GAPLIB: an object with `name`,
`numserv` (machines), `numcli` (tasks), `cost` and `req` (one array of tasks
per machine), and `cap` (one value per machine).

Throws an error if the dimensions do not match or if a value is not an integer.
"""
function read_instance(path)
    data = JSON.parsefile(path)
    inst = GAPInstance(
        data["name"],
        _machine_by_task(data["cost"]), _machine_by_task(data["req"]), Int.(data["cap"])
    )
    return _checked(inst, data["numserv"], data["numcli"], path)
end

# `Int` throws an `InexactError` on a fractional value.
_machine_by_task(rows) = reduce(vcat, permutedims(Int.(row)) for row in rows)

function _checked(inst, nb_machines, nb_tasks, path)
    expected = (nb_machines, nb_tasks)
    if size(inst.cost) != expected || size(inst.weight) != expected ||
       length(inst.capacity) != nb_machines
        error("$path: the data does not match $nb_machines machines and $nb_tasks tasks")
    end
    return inst
end
