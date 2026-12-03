local presets = require("script.starting_army_presets.presets")
local catalog = require("script.starting_army_presets.catalog")
local storage = require("script.starting_army_presets.storage")

local save_key = "starting_army_presets_opening_v1"
local state
local callback_pending = false

local function exists(interface)
	return interface and not interface:is_null_interface()
end

local function log(message)
	out("[Starting Army Presets] " .. message)
end

local function commands_army(character)
	if not exists(character) or not character:has_military_force() then
		return false
	end

	local general = character:military_force():general_character()
	return exists(general) and general:command_queue_index() == character:command_queue_index()
end

local function force_units(character)
	local units = character:military_force():unit_list()
	local protected, protected_keys, soldiers = 0, {}, {}
	for index = 0, units:num_items() - 1 do
		local unit = units:item_at(index)
		if unit:has_unit_commander() then
			protected = protected + 1
			protected_keys[unit:unit_key()] = true
		else
			soldiers[#soldiers + 1] = unit:unit_key()
		end
	end
	for _, key in ipairs(soldiers) do
		if protected_keys[key] then
			return nil
		end
	end

	return math.max(1, protected), soldiers
end

local function replace_army(character, source, units)
	if not commands_army(character) or character:faction():name() ~= state.player
		or not character:faction():is_human() or not units or #units == 0 then
		return
	end

	local protected, soldiers = force_units(character)
	if not protected then
		log("Could not identify the character's unit unambiguously for " .. source)
		return
	end

	if #units + protected > presets.max_units + 1 then
		log("Preset exceeds the open army slots for " .. source)
		return
	end

	local remaining = state.budget
	for _, key in ipairs(units) do
		local cost = catalog.unit_cost(common.get_context_value, source, key)
		if not cost or cost > remaining then
			log("Preset has unavailable units or exceeds the budget for " .. source)
			return
		end
		remaining = remaining - cost
	end

	local family = character:family_member()
	local id = exists(family) and "family_" .. family:command_queue_index()
		or "character_" .. character:command_queue_index()
	if state.handled[id] then
		return
	end

	state.handled[id] = true
	local lookup = cm:char_lookup_str(character)
	for _, key in ipairs(soldiers) do
		cm:remove_unit_from_character(lookup, key)
	end

	for _, key in ipairs(units) do
		cm:grant_unit_to_character(lookup, key)
	end
	log("Applied " .. #units .. " units from " .. source .. " to " .. character:character_subtype_key())
end

local function remember_starting_lords(source, faction)
	local leaders = {}
	local characters = faction:character_list()
	for index = 0, characters:num_items() - 1 do
		local character = characters:item_at(index)
		if commands_army(character) and character:character_details():is_unique() then
			local family = character:family_member()
			if exists(family) then
				leaders[#leaders + 1] = {
					family = family:command_queue_index(),
					force = character:military_force():command_queue_index()
				}
			end
		end
	end
	state.origins[source] = leaders
end

local function opening_turn()
	return state and not state.closed and cm:turn_number() == state.turn
end

local function apply_confederations()
	callback_pending = false
	if not opening_turn() then
		return
	end

	local pending = state.pending
	state.pending = {}
	for source in pairs(pending) do
		for _, leader in ipairs(state.origins[source]) do
			local member = cm:get_family_member_by_cqi(leader.family)
			if exists(member) then
				local character = member:character()
				if commands_army(character) and character:battles_fought() == 0
					and character:military_force():command_queue_index() == leader.force
					and not state.battled[tostring(leader.force)] then
					replace_army(character, source, state.armies[source])
				end
			end
		end
	end
end

local function schedule_confederations()
	if not callback_pending then
		callback_pending = true
		cm:callback(apply_confederations, 0.1)
	end
end

local function is_player_confederation(context)
	if not opening_turn() then
		return false
	end

	local receiver = context:confederation()
	local source = context:faction():name()
	return receiver:is_human() and receiver:name() == state.player and state.origins[source] ~= nil
end

local function on_confederation(context)
	state.pending[context:faction():name()] = true
	schedule_confederations()
end

local function on_battle_completed()
	for index = 1, cm:pending_battle_cache_num_attackers() do
		local _, force = cm:pending_battle_cache_get_attacker(index)
		if force and force > 0 then
			state.battled[tostring(force)] = true
		end
	end

	for index = 1, cm:pending_battle_cache_num_defenders() do
		local _, force = cm:pending_battle_cache_get_defender(index)
		if force and force > 0 then
			state.battled[tostring(force)] = true
		end
	end
end

local function is_player_turn_end(context)
	return opening_turn() and context:faction():name() == state.player
end

local function close_opening_turn()
	if next(state.pending) then
		apply_confederations()
	end

	state.closed = true
	state.origins = {}
	state.pending = {}
	state.battled = {}
end

local function new_campaign()
	local player = cm:get_local_faction(true)
	if not exists(player) or not player:is_human() then
		return
	end

	local data, problem = storage.load(storage.path(), core)
	if not data then
		log("Could not load presets. " .. problem)
		return
	end

	local player_key = player:name()
	state = {
		player = player_key,
		turn = cm:turn_number(),
		budget = data.budget,
		armies = data.armies,
		origins = {},
		handled = {},
		battled = {},
		pending = {},
		closed = false
	}

	for source in pairs(state.armies) do
		if source ~= player_key then
			local faction = cm:model():world():faction_by_key(source)
			if exists(faction) and not faction:is_dead() then
				remember_starting_lords(source, faction)
			end
		end
	end

	replace_army(player:faction_leader(), player_key, state.armies[player_key])
end

local function save_campaign(context)
	if state then
		cm:save_named_value(save_key, state, context)
	end
end

local function load_campaign(context)
	state = cm:load_named_value(save_key, false, context)
end

local function resume_campaign()
	if opening_turn() and next(state.pending) then
		schedule_confederations()
	end
end

core:add_listener("StartingArmyPresetsConfederation", "FactionJoinsConfederation", is_player_confederation, on_confederation, true)
core:add_listener("StartingArmyPresetsBattle", "BattleCompleted", opening_turn, on_battle_completed, true)
core:add_listener("StartingArmyPresetsTurnEnd", "FactionTurnEnd", is_player_turn_end, close_opening_turn, true)

cm:add_first_tick_callback_sp_new(new_campaign)
cm:add_first_tick_callback_sp_each(resume_campaign)
cm:add_loading_game_callback(load_campaign)
cm:add_saving_game_callback(save_campaign)
