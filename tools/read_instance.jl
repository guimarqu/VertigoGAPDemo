# Readers of the instance formats of the literature. Needs `GAPInstance`.

using JSON

"""
    read_instance(path) -> GAPInstance

Read an instance: a `.json` file in the format of GAPLIB, or any other file in
the text format of OR-Library, also used by Yagiura.

Throws an error if the dimensions do not match or if a value is not an integer.
"""
function read_instance(path)
    return endswith(path, ".json") ? _read_gaplib_json(path) : _read_orlib_text(path)
end

# An object with `name`, `numserv` (machines), `numcli` (tasks), `cost` and
# `req` (one array of tasks per machine), and `cap` (one value per machine).
function _read_gaplib_json(path)
    data = JSON.parsefile(path)
    inst = GAPInstance(
        data["name"],
        _machine_by_task(data["cost"]), _machine_by_task(data["req"]), Int.(data["cap"])
    )
    return _checked(inst, data["numserv"], data["numcli"], path)
end

# The numbers of machines and tasks, the costs, the weights (both machine by
# machine), then the capacities.
function _read_orlib_text(path)
    numbers = parse.(Int, split(read(path, String)))
    nb_machines, nb_tasks = numbers[1], numbers[2]
    block = nb_machines * nb_tasks
    if length(numbers) != 2 + 2block + nb_machines
        error("$path: $(length(numbers)) numbers do not match $nb_machines machines " *
              "and $nb_tasks tasks")
    end
    matrix(first) = permutedims(reshape(numbers[first:first+block-1], nb_tasks, nb_machines))
    return GAPInstance(
        basename(path), matrix(3), matrix(3 + block), numbers[end-nb_machines+1:end]
    )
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
