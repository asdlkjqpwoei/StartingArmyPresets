cmake_minimum_required(VERSION 3.25)
project(StartingArmyPresets VERSION 1.0.0 LANGUAGES NONE)

find_package(Python3 3.8 REQUIRED COMPONENTS Interpreter)

set(pack_source "${CMAKE_CURRENT_SOURCE_DIR}/src")
set(pack_dir "${CMAKE_CURRENT_BINARY_DIR}/dist")
set(pack_file "${pack_dir}/starting_army_presets.pack")
set(pack_tool "${CMAKE_CURRENT_SOURCE_DIR}/tools/pack.py")
set(manager_art "${CMAKE_CURRENT_SOURCE_DIR}/art/mod-manager.png")
set(workshop_art "${CMAKE_CURRENT_SOURCE_DIR}/art/steam-workshop.png")
set(manager_preview "${pack_dir}/starting_army_presets.png")
set(workshop_preview "${pack_dir}/workshop/starting_army_presets.png")

file(GLOB_RECURSE pack_inputs CONFIGURE_DEPENDS "${pack_source}/*.lua" "${pack_source}/*.twui.xml")
add_custom_command(
	OUTPUT "${pack_file}"
	COMMAND "${Python3_EXECUTABLE}" "${pack_tool}" "${pack_source}" "${pack_file}"
	DEPENDS "${pack_tool}" ${pack_inputs}
	VERBATIM
)
add_custom_command(
	OUTPUT "${manager_preview}" "${workshop_preview}"
	COMMAND "${CMAKE_COMMAND}" -E make_directory "${pack_dir}/workshop"
	COMMAND "${CMAKE_COMMAND}" -E copy "${manager_art}" "${manager_preview}"
	COMMAND "${CMAKE_COMMAND}" -E copy "${workshop_art}" "${workshop_preview}"
	DEPENDS "${manager_art}" "${workshop_art}"
	VERBATIM
)
add_custom_target(pack ALL DEPENDS "${pack_file}" "${manager_preview}" "${workshop_preview}")

add_custom_target(prepare_tw_lua
	COMMAND "${Python3_EXECUTABLE}" -B "${CMAKE_CURRENT_SOURCE_DIR}/tools/prepare_tw_lua.py"
		--pack "${pack_file}"
		--mod-list "${PROJECT_NAME}.tw-lua-mods.txt"
	DEPENDS pack
	VERBATIM
	USES_TERMINAL
)

include(CTest)
if(BUILD_TESTING)
	add_custom_target(check
		COMMAND "${CMAKE_CTEST_COMMAND}" --build-config "$<CONFIG>" --output-on-failure
		DEPENDS pack
		VERBATIM
		USES_TERMINAL
	)
	find_program(WH3_LUA_EXECUTABLE NAMES lua5.1 lua51 lua DOC "Lua interpreter for the mod tests")
	if(WH3_LUA_EXECUTABLE)
		add_test(NAME PresetsAndBudget COMMAND "${WH3_LUA_EXECUTABLE}" tests/presets.lua)
		add_test(NAME PresetPersistence
			COMMAND "${WH3_LUA_EXECUTABLE}" tests/storage.lua "${CMAKE_CURRENT_BINARY_DIR}/preset-persistence-test.txt"
		)
		add_test(NAME OpeningCampaign COMMAND "${WH3_LUA_EXECUTABLE}" tests/campaign.lua)
		add_test(NAME FrontendControls COMMAND "${WH3_LUA_EXECUTABLE}" tests/frontend.lua CN)
		add_test(NAME FrontendTraditionalChinese COMMAND "${WH3_LUA_EXECUTABLE}" tests/frontend.lua ZH)
		add_test(NAME FrontendEnglish COMMAND "${WH3_LUA_EXECUTABLE}" tests/frontend.lua EN)
		add_test(NAME FrontendLanguageFallback COMMAND "${WH3_LUA_EXECUTABLE}" tests/frontend.lua FR)
		set_tests_properties(
			PresetsAndBudget PresetPersistence OpeningCampaign FrontendControls FrontendTraditionalChinese
			FrontendEnglish FrontendLanguageFallback PROPERTIES
			WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
		)
	else()
		message(STATUS "Lua interpreter not found. Set WH3_LUA_EXECUTABLE to enable the Lua tests.")
	endif()
	add_test(NAME PackStructure COMMAND "${Python3_EXECUTABLE}" "${pack_tool}" "${pack_source}" "${pack_file}" --verify)
endif()

install(FILES "${pack_file}" "${manager_preview}" DESTINATION ".")
install(FILES "${workshop_preview}" DESTINATION "workshop")
