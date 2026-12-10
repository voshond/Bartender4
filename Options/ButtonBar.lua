--[[
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
local _, Bartender4 = ...
local L = LibStub("AceLocale-3.0"):GetLocale("Bartender4")

local Bar = Bartender4.Bar.prototype
local ButtonBar = Bartender4.ButtonBar.prototype

local lsmlist = AceGUIWidgetLSMlists

--[[===================================================================================
	Bar Options
===================================================================================]]--

-- option utilty functions
local optGetter, optSetter
do
	local getBar, optionMap, callFunc
	local barregistry = Bartender4.Bar.barregistry
	-- maps option keys to function names
	optionMap = {
		rows = "Rows",
		padding = "Padding",
		zoom = "Zoom",
		macrotext = "HideMacroText",
		hotkey = "HideHotkey",
		equipped = "HideEquipped",
		border = "HideBorder",
		vgrowth = "VGrowth",
		hgrowth = "HGrowth",
	}

	-- retrieves a valid bar object from the barregistry table
	function getBar(id)
		local bar = barregistry[tostring(id)]
		assert(bar, ("Invalid bar id in options table. (%s)"):format(id))
		return bar
	end

	-- calls a function on the bar
	function callFunc(bar, type, option, ...)
		local func = type .. (optionMap[option] or option)
		assert(bar[func], ("Invalid get/set function %s in bar %s."):format(func, bar.id))
		return bar[func](bar, ...)
	end

	-- universal function to get a option
	function optGetter(info)
		local bar = getBar(info[2])
		local option = info[#info]
		return callFunc(bar, "Get", option)
	end

	-- universal function to set a option
	function optSetter(info, ...)
		local bar = getBar(info[2])
		local option = info[#info]
		return callFunc(bar, "Set", option, ...)
	end
end

-- the framed style options, mapped to the keys of the skin config
local skinGetter, skinSetter, skinHidden, skinDisabled
do
	local barregistry = Bartender4.Bar.barregistry
	local skinMap = {
		style = "Style",
		width = "Width",
		height = "Height",
		padding = "Padding",
		crop = "Crop",
		border = "Border",
		borderSize = "BorderSize",
		borderColor = "BorderColor",
		background = "Background",
		backgroundInset = "BackgroundInset",
		backgroundColor = "BackgroundColor",
	}

	function skinGetter(info)
		return barregistry[info[2]]:GetSkinOption(skinMap[info[#info]])
	end

	function skinSetter(info, ...)
		barregistry[info[2]]:SetSkinOption(skinMap[info[#info]], ...)
	end

	function skinHidden(info)
		local bar = barregistry[info[2]]
		return not (bar and bar:SupportsFramed())
	end

	function skinDisabled(info)
		return not barregistry[info[2]]:IsFramed()
	end
end

function ButtonBar:GetOptionObject()
	local obj = Bar.GetOptionObject()
	local otbl_general = {
		padding = {
			order = 40,
			type = "range",
			name = L["Padding"],
			desc = L["Configure the padding of the buttons."],
			softMin = -10, softMax = 20, bigStep = 1,
			set = optSetter,
			get = optGetter,
		},
		rows = {
			order = 70,
			name = L["Rows"],
			desc = L["Number of rows."],
			type = "range",
			min = 1, max = 12, step = 1,
			set = optSetter,
			get = optGetter,
		},
		vgrowth = {
			order = 75,
			name = L["Vertical Growth"],
			desc = L["Vertical growth direction for this bar."],
			type = "select",
			values = {UP = L["Up"], DOWN = L["Down"]},
			set = optSetter,
			get = optGetter,
		},
		hgrowth = {
			order = 76,
			name = L["Horizontal Growth"],
			desc = L["Horizontal growth direction for this bar."],
			type = "select",
			values = {LEFT = L["Left"], RIGHT = L["Right"], BOTH = L["Both"]},
			set = optSetter,
			get = optGetter,
		},
		hidedesc = {
			order = 80,
			name = L["Button Look"],
			type = "header",
		},
		macrotext = {
			order = 81,
			type = "toggle",
			name = L["Hide Macro Text"],
			desc = L["Hide the Macro Text on the buttons of this bar."],
			set = optSetter,
			get = optGetter,
		},
		hotkey = {
			order = 82,
			type = "toggle",
			name = L["Hide Hotkey"],
			desc = L["Hide the Hotkey on the buttons of this bar."],
			set = optSetter,
			get = optGetter,
		},
		equipped = {
			order = 83,
			type = "toggle",
			name = L["Hide Equipped Border"],
			desc = L["Hide the inner border indicating the equipped status on the buttons of this bar."],
			set = optSetter,
			get = optGetter,
		},
		zoom = {
			order = 85,
			name = L["Zoom"],
			type = "toggle",
			desc = L["Toggle Button Zoom\nFor more style options you need to install Masque"],
			get = optGetter,
			set = optSetter,
			hidden = function() return LibStub("Masque", true) and true or false end,
		},
	}
	obj:AddElementGroup("general", otbl_general)

	local skin_cat = {
		type = "group",
		name = L["Button Style"],
		order = 28,
		hidden = skinHidden,
		args = {
			style = {
				order = 1,
				type = "select",
				name = L["Style"],
				desc = L["Framed draws a border and a background around the icon, and crops the icon to the size of the button."],
				values = { default = L["Default"], framed = L["Framed"] },
				set = skinSetter,
				get = skinGetter,
			},
			nl1 = {
				order = 2,
				type = "description",
				name = "",
			},
			width = {
				order = 10,
				type = "range",
				name = L["Button Width"],
				desc = L["The width of the buttons on this bar."],
				min = 10, max = 100, step = 1,
				set = skinSetter,
				get = skinGetter,
				disabled = skinDisabled,
			},
			height = {
				order = 11,
				type = "range",
				name = L["Button Height"],
				desc = L["The height of the buttons on this bar."],
				min = 10, max = 100, step = 1,
				set = skinSetter,
				get = skinGetter,
				disabled = skinDisabled,
			},
			padding = {
				order = 12,
				type = "range",
				name = L["Icon Padding"],
				desc = L["The space between the edge of the button and the icon."],
				min = 0, max = 16, step = 1,
				set = skinSetter,
				get = skinGetter,
				disabled = skinDisabled,
			},
			crop = {
				order = 13,
				type = "range",
				name = L["Icon Crop"],
				desc = L["How much of the edge of the icon is cut off."],
				min = 0, max = 0.4, step = 0.01, isPercent = true,
				set = skinSetter,
				get = skinGetter,
				disabled = skinDisabled,
			},
			border = {
				order = 20,
				type = "select",
				name = L["Border"],
				dialogControl = "LSM30_Border",
				values = lsmlist.border,
				set = skinSetter,
				get = skinGetter,
				disabled = skinDisabled,
			},
			borderSize = {
				order = 21,
				type = "range",
				name = L["Border Size"],
				min = 1, max = 32, step = 1,
				set = skinSetter,
				get = skinGetter,
				disabled = skinDisabled,
			},
			borderColor = {
				order = 22,
				type = "color",
				name = L["Border Color"],
				hasAlpha = true,
				set = skinSetter,
				get = skinGetter,
				disabled = skinDisabled,
			},
			background = {
				order = 30,
				type = "select",
				name = L["Background"],
				dialogControl = "LSM30_Background",
				values = lsmlist.background,
				set = skinSetter,
				get = skinGetter,
				disabled = skinDisabled,
			},
			backgroundInset = {
				order = 31,
				type = "range",
				name = L["Background Inset"],
				desc = L["How far the background is pulled in from the edge of the button, so it does not show outside of rounded borders."],
				min = 0, max = 16, step = 1,
				set = skinSetter,
				get = skinGetter,
				disabled = skinDisabled,
			},
			backgroundColor = {
				order = 32,
				type = "color",
				name = L["Background Color"],
				hasAlpha = true,
				set = skinSetter,
				get = skinGetter,
				disabled = skinDisabled,
			},
		},
	}
	obj:NewCategory("skin", skin_cat)

	return obj
end
