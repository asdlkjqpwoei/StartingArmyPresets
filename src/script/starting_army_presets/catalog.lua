local catalog = {}

function catalog.quote(value)
	value = string.gsub(value, "\\", "\\\\")
	value = string.gsub(value, '"', '\\"')
	return '"' .. value .. '"'
end

local function record(type_name, key)
	return "DatabaseRecordContext(" .. catalog.quote(type_name) .. ", " .. catalog.quote(key) .. ")"
end

local function membership(faction_key, unit)
	return record("CcoFactionRecord", faction_key) .. ".IsUnitPossibleToRecruit(" .. unit .. ")"
end

local function available(unit)
	local group = unit .. ".UiUnitGroupContext.ParentGroup.Key"
	return unit .. ".IsOwned && " .. unit .. ".IsNaval == false && "
		.. group .. ' != "commander" && ' .. group .. ' != "heroes_agents"'
end

function catalog.unit_cost(get_context_value, faction_key, unit_key)
	local unit = record("CcoMainUnitRecord", unit_key)
	local valid = get_context_value("IsContextValid(" .. unit .. ") && "
		.. membership(faction_key, unit) .. " && " .. available(unit))

	if valid ~= true then
		return nil
	end

	local cost = get_context_value(unit .. ".BaseCost")
	if type(cost) == "number" and cost >= 0 and cost == math.floor(cost) then
		return cost
	end
end

local function sort_groups(a, b)
	if a.order ~= b.order then
		return a.order > b.order
	end
	return a.name < b.name
end

local function sort_units(a, b)
	if a.cost ~= b.cost then
		return a.cost < b.cost
	end

	if a.name ~= b.name then
		return a.name < b.name
	end
	return a.key < b.key
end

function catalog.roster(get_context_value, faction_key, other_label)
	local roster, groups, by_group = {}, {}, {}
	local list = 'DatabaseRecords("CcoMainUnitRecord").Filter((unit) => '
		.. membership(faction_key, "unit") .. " && " .. available("unit") .. ")"
	local count = get_context_value(list .. ".Size") or 0

	for index = 0, count - 1 do
		local key = get_context_value(list .. ".At(" .. index .. ").Key")
		if type(key) == "string" and key ~= "" then
			local unit = record("CcoMainUnitRecord", key)
			local cost = get_context_value(unit .. ".BaseCost")
			if type(cost) == "number" and cost >= 0 and cost == math.floor(cost) then
				local order = get_context_value(unit .. ".ParentGroupSortOrder") or 0
				local name = get_context_value(unit .. ".CategoryParentTooltip")
				if not name or name == "" then
					name = other_label
				end

				local group = by_group[name]
				if not group then
					group = { name = name, order = order, units = {} }
					by_group[name] = group
					groups[#groups + 1] = group
				end

				local entry = {
					key = key,
					cost = cost,
					name = get_context_value(unit .. ".Name") or key,
					icon = get_context_value(unit .. ".IconPath")
				}
				roster[key] = entry
				group.units[#group.units + 1] = entry
			end
		end
	end

	table.sort(groups, sort_groups)
	for _, group in ipairs(groups) do
		table.sort(group.units, sort_units)
	end

	return roster, groups
end

return catalog
