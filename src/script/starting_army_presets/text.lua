local english = {
	title = "Custom Starting Army",
	edit = "Edit Army",
	save = "Save Preset",
	clear = "Clear Preset",
	close = "Close",
	empty = "No preset",
	draft = "Unsaved changes",
	saved = "Preset saved",
	cleared = "Preset cleared",
	remaining = "Remaining budget  %s / %d",
	slots = "Units  %d / %d",
	budget_field = "Budget",
	new_budget = "Apply Budget",
	reset_help = "Changing the budget clears all presets.",
	reset_done = "Budget updated. All presets cleared.",
	bad_budget = "Enter a whole number from 0 to 2,147,483,647.",
	over_budget = "Not enough budget.",
	full = "The army is full.",
	missing = "Remove unavailable units before saving.",
	unavailable = "N/A",
	load_failed = "Could not load starting army presets.",
	write_failed = "Could not save the preset or budget.",
	instructions = "Click a unit to add it. Click a card in the preset to remove it.",
	preview = "Preset Army",
	all = "All Units",
	other = "Other Units",
	empty_roster = "No matching units."
}

local simplified_chinese = {
	title = "自定义初始部队",
	edit = "编辑部队",
	save = "保存预设",
	clear = "清空预设",
	close = "关闭",
	empty = "暂无预设",
	draft = "有未保存的更改",
	saved = "已保存预设",
	cleared = "已清空预设",
	remaining = "剩余预算  %s / %d",
	slots = "%d / %d 支部队",
	budget_field = "新预算",
	new_budget = "应用新预算",
	reset_help = "更改预算会清空所有势力的预设。",
	reset_done = "预算已更新，所有预设已清空。",
	bad_budget = "请输入 0 至 2,147,483,647 之间的整数。",
	over_budget = "预算不足。",
	full = "部队已满。",
	missing = "部分兵种已不可用，请移除后再保存。",
	unavailable = "不可用",
	load_failed = "无法读取初始部队预设。",
	write_failed = "预设或预算保存失败。",
	instructions = "点击兵牌加入预设，点击预览中的兵牌即可移除。",
	preview = "预设部队",
	all = "全部兵种",
	other = "其他兵种",
	empty_roster = "没有符合条件的兵种。"
}

local traditional_chinese = {
	title = "自訂初始部隊",
	edit = "編輯部隊",
	save = "儲存預設",
	clear = "清空預設",
	close = "關閉",
	empty = "尚無預設",
	draft = "有未儲存的變更",
	saved = "已儲存預設",
	cleared = "已清空預設",
	remaining = "剩餘預算  %s / %d",
	slots = "%d / %d 支部隊",
	budget_field = "新預算",
	new_budget = "套用新預算",
	reset_help = "更改預算會清空所有勢力的預設。",
	reset_done = "預算已更新，所有預設已清空。",
	bad_budget = "請輸入 0 至 2,147,483,647 之間的整數。",
	over_budget = "預算不足。",
	full = "部隊已滿。",
	missing = "部分兵種已無法使用，請先移除再儲存。",
	unavailable = "不可用",
	load_failed = "無法讀取初始部隊預設。",
	write_failed = "無法儲存預設或預算。",
	instructions = "點選兵牌加入預設，點選預覽中的兵牌即可移除。",
	preview = "預設部隊",
	all = "全部兵種",
	other = "其他兵種",
	empty_roster = "沒有符合條件的兵種。"
}

-- The game uses CN for Simplified Chinese and ZH for Traditional Chinese.
local chinese_locales = {
	cn = simplified_chinese,
	schinese = simplified_chinese,
	zh_cn = simplified_chinese,
	zh_sg = simplified_chinese,
	zh_hans = simplified_chinese,
	zh_hans_cn = simplified_chinese,
	zh_hans_sg = simplified_chinese,
	zh = traditional_chinese,
	tchinese = traditional_chinese,
	zh_tw = traditional_chinese,
	zh_hk = traditional_chinese,
	zh_mo = traditional_chinese,
	zh_hant = traditional_chinese,
	zh_hant_tw = traditional_chinese,
	zh_hant_hk = traditional_chinese,
	zh_hant_mo = traditional_chinese
}

local function for_language(language)
	if type(language) ~= "string" then
		return english
	end

	local code = string.lower(language):match("^%s*(.-)%s*$"):gsub("-", "_")
	return chinese_locales[code] or english
end

return { for_language = for_language }
