package.path = "src/?.lua;" .. package.path

local presets = require("script.starting_army_presets.presets")

local registry
local registry_storage = {}

function registry_storage:svr_save_registry_string(_, value)
	registry = value
end

function registry_storage:svr_load_registry_string()
	return registry
end

assert(presets.load(registry_storage).budget == 8000)
assert(next(presets.load(registry_storage).armies) == nil)
assert(presets.parse_budget(" 0 ") == 0)
assert(presets.parse_budget("12456") == 12456)
assert(presets.parse_budget("4e3") == nil)
assert(presets.parse_budget("-1") == nil)
assert(presets.parse_budget("7.5") == nil)
assert(presets.parse_budget("2147483648") == nil)
assert(presets.decode("0|250|some_data").budget == 8000)

local data = {
	budget = 8000,
	armies = {
		faction_a = { "one", "another,%|;=with spaces", "one" },
		faction_b = { "two" },
		faction_c = {}
	}
}
assert(presets.save(registry_storage, data))

local restored = presets.load(registry_storage)
assert(presets.equal(data.armies.faction_a, restored.armies.faction_a))
assert(presets.equal(data.armies.faction_b, restored.armies.faction_b))
assert(restored.armies.faction_c == nil)
assert(presets.encode(restored) == registry)

local roster = { one = { cost = 4000 }, two = { cost = 4001 }, free = { cost = 0 } }
assert(presets.can_add({}, roster, 8000, 19, "one"))
assert(presets.can_add({ "one" }, roster, 8000, 19, "one"))
assert(not presets.can_add({ "one" }, roster, 8000, 19, "two"))
assert(not presets.can_add({}, roster, 8000, 19, "other_faction"))
assert(not presets.can_add({ "removed_mod" }, roster, 8000, 19, "one"))
assert(not presets.can_add({ "one" }, roster, 8000, 1, "free"))
assert(presets.can_add({}, roster, 0, 19, "free"))

local army = presets.copy(restored.armies.faction_a)
table.remove(army, 2)
assert(presets.spent(army, roster) == 8000)
table.remove(army, 1)
assert(presets.spent(army, roster) == 4000)
assert(#restored.armies.faction_a == 3)

assert(presets.save(registry_storage, { budget = 5600, armies = {} }))
assert(presets.load(registry_storage).budget == 5600)
assert(next(presets.load(registry_storage).armies) == nil)
