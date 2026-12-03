package.path = "src/?.lua;" .. package.path

local presets = require("script.starting_army_presets.presets")
local catalog = require("script.starting_army_presets.catalog")
local listeners, callbacks, factions, members, commands = {}, {}, {}, {}, {}
local registry, save, player, turn, delayed, attackers

local function exists()
	return false
end

local function noop()
end

local function make_list(items)
	local list = {}
	function list:num_items()
		return #items
	end

	function list:item_at(index)
		return items[index + 1]
	end
	return list
end

local function make_faction(name, human)
	local faction = { key = name, human = human, lords = {}, is_null_interface = exists, is_dead = exists }
	function faction:name()
		return self.key
	end

	function faction:is_human()
		return self.human
	end

	function faction:character_list()
		return make_list(self.lords)
	end

	function faction:faction_leader()
		return self.lords[1]
	end

	factions[name] = faction
	return faction
end

local function unit(key, has_character)
	local entry = {}
	function entry:unit_key()
		return key
	end

	function entry:has_unit_commander()
		return has_character
	end

	return entry
end

local function make_lord(faction, id, unique, battles)
	local character = { owner = faction, is_null_interface = exists, battles = battles or 0 }
	local entries = { unit("lord", true), unit("hero", true), unit("starter", false) }
	local force = {}
	local member = { is_null_interface = exists }
	local details = {}

	function character:has_military_force()
		return true
	end

	function character:command_queue_index()
		return id
	end

	function character:military_force()
		return force
	end

	function character:family_member()
		return member
	end

	function character:faction()
		return self.owner
	end

	function character:character_details()
		return details
	end

	function character:character_subtype_key()
		return "lord_" .. id
	end

	function character:battles_fought()
		return self.battles
	end

	function details:is_unique()
		return unique
	end

	function force:general_character()
		return character
	end

	function force:unit_list()
		return make_list(entries)
	end

	function force:command_queue_index()
		return id + 100
	end

	function member:character()
		return character
	end

	function member:command_queue_index()
		return id + 200
	end

	members[id + 200] = member
	faction.lords[#faction.lords + 1] = character
	return character
end

local function read_campaign_context()
end

core = {}
common = { get_context_value = read_campaign_context }
out = noop
function core:add_listener(_, event, condition, action)
	listeners[event] = { condition = condition, action = action }
end

local storage = {}

function storage.path()
	return "campaign-presets"
end

function storage.load(path, reader)
	assert(path == "campaign-presets" and reader == core)
	return presets.decode(registry)
end

package.loaded["script.starting_army_presets.storage"] = storage

local function world()
	local interface = {}
	function interface:faction_by_key(key)
		return factions[key]
	end
	return interface
end

cm = {}

function cm:model()
	return { world = world }
end

function cm:get_local_faction()
	return player
end

function cm:get_family_member_by_cqi(id)
	return members[id]
end

function cm:char_lookup_str(character)
	return character:command_queue_index()
end

function cm:turn_number()
	return turn
end

function cm:remove_unit_from_character(id, key)
	commands[#commands + 1] = { "remove", id, key }
end

function cm:grant_unit_to_character(id, key)
	commands[#commands + 1] = { "grant", id, key }
end

function cm:add_first_tick_callback_sp_new(action)
	callbacks.new = action
end

function cm:add_first_tick_callback_sp_each(action)
	callbacks.resume = action
end

function cm:add_saving_game_callback(action)
	callbacks.save = action
end

function cm:add_loading_game_callback(action)
	callbacks.load = action
end

function cm:save_named_value(_, value)
	save = value
end

function cm:load_named_value(_, default)
	return save or default
end

function cm:callback(action)
	delayed = action
end

function cm:pending_battle_cache_num_attackers()
	return #attackers
end

function cm:pending_battle_cache_get_attacker(index)
	return 0, attackers[index]
end

function cm:pending_battle_cache_num_defenders()
	return 0
end

function catalog.unit_cost(resolve, source, key)
	assert(resolve == common.get_context_value)
	if source .. "_unit" == key then
		return 250
	end
end

local function trigger(event, args)
	local listener = listeners[event]
	if listener.condition(args) then
		listener.action(args)
	end
end

local function confederate(source, destination)
	local context = {}
	function context:faction()
		return source
	end

	function context:confederation()
		return destination
	end

	trigger("FactionJoinsConfederation", context)
end

local function run_pending()
	local action = delayed
	delayed = nil
	if action then
		action()
	end
end

local function player_turn_end()
	local context = {}
	function context:faction()
		return player
	end

	trigger("FactionTurnEnd", context)
end

local function operations_for(id)
	local count = 0
	for _, operation in ipairs(commands) do
		if operation[2] == id then
			count = count + 1
		end

		assert(operation[3] ~= "lord" and operation[3] ~= "hero")
	end
	return count
end

player = make_faction("human", true)
local source = make_faction("source", false)
local no_preset = make_faction("no_preset", false)
local ai = make_faction("ai", false)
local delayed_source = make_faction("late", false)
local player_lord = make_lord(player, 1, true)
local eligible = make_lord(source, 2, true)
local generic = make_lord(source, 3, false)
local fought = make_lord(source, 4, true, 1)
local reinforced = make_lord(source, 5, true)
local absent = make_lord(no_preset, 6, true)
local late = make_lord(delayed_source, 7, true)

registry = presets.encode({
	budget = 8000,
	armies = { human = { "human_unit", "human_unit" }, source = { "source_unit" }, late = { "late_unit" } }
})
turn = 1
dofile("src/script/campaign/mod/starting_army_presets_campaign.lua")
callbacks.new()
assert(operations_for(1) == 3 and #commands == 3)
assert(commands[1][1] == "remove" and commands[1][3] == "starter")
assert(commands[2][1] == "grant" and commands[2][3] == "human_unit")
assert(player_lord.owner == player)

confederate(source, ai)
assert(delayed == nil)
confederate(no_preset, player)
assert(delayed == nil and operations_for(6) == 0)
absent.owner = player

attackers = { 105 }
trigger("BattleCompleted")
confederate(source, player)
eligible.owner = player
generic.owner = player
fought.owner = player
reinforced.owner = player
run_pending()
assert(operations_for(2) == 2)
assert(operations_for(3) == 0 and operations_for(4) == 0 and operations_for(5) == 0)

callbacks.save()
dofile("src/script/campaign/mod/starting_army_presets_campaign.lua")
callbacks.load()
callbacks.resume()
confederate(source, player)
run_pending()
assert(operations_for(2) == 2)

late.owner = player
turn = 2
confederate(delayed_source, player)
assert(delayed == nil and operations_for(7) == 0)
turn = 1
player_turn_end()
confederate(delayed_source, player)
assert(delayed == nil and operations_for(7) == 0)

commands = {}
registry = presets.encode({ budget = 249, armies = { human = { "human_unit" } } })
callbacks.new()
assert(#commands == 0)
registry = presets.encode({ budget = 8000, armies = { human = { "removed_mod" } } })
callbacks.new()
assert(#commands == 0)
registry = presets.encode({ budget = 8000, armies = {} })
callbacks.new()
assert(#commands == 0)
