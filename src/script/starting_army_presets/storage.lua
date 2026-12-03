local presets = require("script.starting_army_presets.presets")

local storage = {}
local filename = "starting_army_presets.txt"
local legacy_key = "starting_army_presets_v1"

function storage.path()
	local appdata = os.getenv("APPDATA")
	if appdata and appdata ~= "" then
		return appdata .. "/The Creative Assembly/Warhammer3/scripts/" .. filename
	end

	return filename
end

local function decode_record(record)
	if type(record) ~= "string" or record == "" then
		return nil
	end

	local data = presets.decode(record)
	if presets.encode(data) == record then
		return data
	end
end

local function read_file(path)
	local file, problem, code = io.open(path, "rb")
	if not file then
		if code == 2 or (problem and string.find(problem, "No such file", 1, true)) then
			return nil
		end
		return nil, problem or "Cannot open " .. path
	end

	local contents, read_error = file:read("*a")
	file:close()
	local record = contents and string.match(contents, "^(.*)\r\n$")
	local data = decode_record(record)
	if not data then
		return nil, read_error or "Invalid preset file " .. path
	end
	return data
end

local function read_profile(path)
	local data, problem = read_file(path)
	if data then
		return data, false
	end

	local backup, backup_problem = read_file(path .. ".bak")
	return backup, backup ~= nil, problem or backup_problem
end

function storage.load(path, registry)
	local data, _, problem = read_profile(path)
	if data then
		return data
	end

	if problem then
		return nil, problem
	end

	local ok, old = pcall(registry.svr_load_registry_string, registry, legacy_key)
	return (ok and decode_record(old)) or presets.decode(nil)
end

local function write_file(path, record)
	local file, problem = io.open(path, "wb")
	if not file then
		return false, problem or "Cannot open " .. path
	end

	local written, write_error = file:write(record .. "\r\n")
	local closed, close_error = file:close()
	if not written or not closed then
		return false, write_error or close_error or "Cannot write " .. path
	end

	local data, read_error = read_file(path)
	if not data or presets.encode(data) ~= record then
		return false, read_error or "Could not verify " .. path
	end
	return true
end

function storage.save(path, data, expected)
	local current, recovered, problem = read_profile(path)
	if not current and problem then
		return false, problem
	end

	if current and presets.encode(current) ~= expected then
		return false, "The preset file changed since it was opened"
	end

	-- Keep the last complete snapshot while writing the next one.
	if not recovered then
		local ok, backup_error = write_file(path .. ".bak", expected)
		if not ok then
			return false, backup_error
		end
	end

	return write_file(path, presets.encode(data))
end

return storage
