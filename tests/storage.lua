package.path = "src/?.lua;" .. package.path

local presets = require("script.starting_army_presets.presets")
local storage = require("script.starting_army_presets.storage")
local path = assert(arg[1])
local backup_path = path .. ".bak"
os.remove(path)
os.remove(backup_path)

local registry = {}
local legacy
function registry:svr_load_registry_string(key)
	assert(key == "starting_army_presets_v1")
	return legacy
end

local function write(path, contents)
	local file = assert(io.open(path, "wb"))
	assert(file:write(contents))
	assert(file:close())
end

local function cannot_read_legacy()
	error("File-backed presets should bypass the registry")
end

local function open_profile()
	local data = assert(storage.load(path, registry))
	return presets.encode(data)
end

local defaults = presets.encode({ budget = 8000, armies = {} })
assert(open_profile() == defaults)
legacy = "1|12000|faction_a=small_legacy_preset"
assert(open_profile() == legacy)

local library = { budget = 12000, armies = {} }
for number = 1, 12 do
	local army = {}
	for slot = 1, presets.max_units do
		army[slot] = string.format("faction_%d_unit_%d", number, slot)
	end
	library.armies["faction_" .. number] = army
end
local long_record = presets.encode(library)
assert(#long_record > 2000)
assert(storage.save(path, library, legacy))

registry.svr_load_registry_string = cannot_read_legacy
assert(open_profile() == long_record)
assert(not storage.save(path, { budget = 1, armies = {} }, defaults))
assert(open_profile() == long_record)

write(path, string.sub(long_record, 1, #long_record - 12))
assert(open_profile() == legacy)
assert(storage.save(path, library, legacy))
assert(open_profile() == long_record)

local reset = { budget = 6200, armies = {} }
assert(storage.save(path, reset, long_record))
assert(open_profile() == "1|6200|")

write(path, "corrupt\r\n")
write(backup_path, "also corrupt\r\n")
local data, problem = storage.load(path, registry)
assert(data == nil and type(problem) == "string")
assert(not storage.save(path, reset, defaults))
assert(storage.load(path, registry) == nil)

os.remove(path)
os.remove(backup_path)
