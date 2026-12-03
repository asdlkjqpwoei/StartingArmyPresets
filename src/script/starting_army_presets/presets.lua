local presets = {
	default_budget = 8000,
	max_units = 19,
	max_budget = 2147483647
}

local registry_key = "starting_army_presets_v1"

local function escape_character(character)
	return string.format("%%%02X", string.byte(character))
end

local function unescape_character(code)
	return string.char(tonumber(code, 16))
end

local function escape(key)
	return (string.gsub(key, "[^%w_%-]", escape_character))
end

local function unescape(key)
	return (string.gsub(key, "%%(%x%x)", unescape_character))
end

function presets.parse_budget(input)
	if type(input) == "string" and not string.match(input, "^%s*%d+%s*$") then
		return nil
	end

	local amount = tonumber(input)
	if not amount or amount < 0 or amount > presets.max_budget or amount ~= math.floor(amount) then
		return nil
	end

	return amount
end

function presets.copy(units)
	local copy = {}
	for index, key in ipairs(units) do
		copy[index] = key
	end
	return copy
end

function presets.equal(first, second)
	if #first ~= #second then
		return false
	end

	for index, key in ipairs(first) do
		if key ~= second[index] then
			return false
		end
	end
	return true
end

function presets.decode(value)
	local data = { budget = presets.default_budget, armies = {} }
	if type(value) ~= "string" then
		return data
	end

	local budget, entries = string.match(value, "^1|(%d+)|(.*)$")
	budget = presets.parse_budget(budget)
	if not budget then
		return data
	end

	data.budget = budget
	for entry in string.gmatch(entries, "[^;]+") do
		local faction, encoded_units = string.match(entry, "^([^=]+)=(.+)$")
		if faction then
			local army = {}
			for unit in string.gmatch(encoded_units, "[^,]+") do
				army[#army + 1] = unescape(unit)
			end

			if #army > 0 and #army <= presets.max_units then
				data.armies[unescape(faction)] = army
			end
		end
	end
	return data
end

function presets.encode(data)
	local entries = {}
	for faction, army in pairs(data.armies) do
		if #army > 0 then
			local units = {}
			for index, key in ipairs(army) do
				units[index] = escape(key)
			end
			entries[#entries + 1] = escape(faction) .. "=" .. table.concat(units, ",")
		end
	end

	table.sort(entries)
	return "1|" .. tostring(data.budget) .. "|" .. table.concat(entries, ";")
end

function presets.load(storage)
	return presets.decode(storage:svr_load_registry_string(registry_key))
end

function presets.save(storage, data)
	local encoded = presets.encode(data)
	storage:svr_save_registry_string(registry_key, encoded)
	return storage:svr_load_registry_string(registry_key) == encoded
end

function presets.spent(army, roster)
	local spent = 0
	for _, key in ipairs(army) do
		local entry = roster[key]
		if not entry then
			return nil
		end
		spent = spent + entry.cost
	end
	return spent
end

function presets.can_add(army, roster, budget, slots, key)
	local unit = roster[key]
	if not unit then
		return false, "missing"
	end

	if #army >= slots then
		return false, "full"
	end

	local spent = presets.spent(army, roster)
	if not spent then
		return false, "missing"
	end

	if spent + unit.cost > budget then
		return false, "over_budget"
	end

	return true
end

return presets
