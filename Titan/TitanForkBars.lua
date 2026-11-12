-- Titan Panel WotLK fork: modern-style Short Bars and destination helpers.
-- Designed for the 3.3.5 / Titan 4.3.8 core without replacing legacy bars.

local AceConfig = LibStub("AceConfig-3.0")
local AceConfigDialog = LibStub("AceConfigDialog-3.0")
local AceConfigRegistry = LibStub("AceConfigRegistry-3.0")

local SHORT_COUNT = 10
local SHORT_PREFIX = "Short"
local SHORT_FRAME_PREFIX = "TitanPanelShort"
local SHORT_HEIGHT = 24

local function Key(i)
	return string.format("Short%02d", i)
end

local function FrameName(location)
	return "TitanPanel" .. location .. "Button"
end

function TitanForkBars_IsShort(location)
	return type(location) == "string" and string.match(location, "^Short%d%d$") ~= nil
end

function TitanForkBars_GetFrame(location)
	if not TitanForkBars_IsShort(location) then return nil end
	return _G[FrameName(location)]
end

function TitanForkBars_GetScale(location)
	if not TitanPanelSettings or not TitanForkBars_IsShort(location) then return 1 end
	return tonumber(TitanPanelSettings[location .. "Scale"]) or 1
end

function TitanForkBars_GetAlign(location)
	if not TitanPanelSettings or not TitanForkBars_IsShort(location) then return 1 end
	return tonumber(TitanPanelSettings[location .. "Align"]) or 1
end

function TitanForkBars_GetWidth(location)
	if not TitanPanelSettings or not TitanForkBars_IsShort(location) then return 260 end
	return tonumber(TitanPanelSettings[location .. "Width"]) or 260
end

function TitanForkBars_GetPluginOffsetY(location)
	if not TitanPanelSettings or not TitanForkBars_IsShort(location) then return 0 end
	return tonumber(TitanPanelSettings[location .. "PluginOffsetY"]) or 0
end

local function GetShortSkinPath(location)
	local own = TitanPanelSettings and TitanPanelSettings[location .. "SkinPath"] or ""
	if own and own ~= "" then return own end
	return (TitanPanelGetVar and TitanPanelGetVar("TexturePath")) or "Interface\\AddOns\\Titan\\Artwork\\"
end

local function GetSkinValues()
	local values = { [""] = "Use global Titan skin" }
	if TitanSkins then
		for _, skin in pairs(TitanSkins) do
			if type(skin) == "table" and skin.path then values[skin.path] = skin.name or skin.path end
		end
	end
	return values
end

function TitanForkBars_IsEnabled(location)
	return TitanPanelSettings and TitanForkBars_IsShort(location) and TitanPanelSettings[location .. "Show"] == true
end

local function IsPvPZone()
	if IsInInstance then
		local inInstance, instanceType = IsInInstance()
		return inInstance and (instanceType == "pvp" or instanceType == "arena")
	end
	local pvpType = GetZonePVPInfo and GetZonePVPInfo() or nil
	return pvpType == "arena"
end

function TitanForkBars_ShouldShow(location)
	if not TitanForkBars_IsEnabled(location) then return false end
	if TitanPanelSettings[location .. "HideCombat"] and InCombatLockdown and InCombatLockdown() then
		return false
	end
	if TitanPanelSettings[location .. "HidePvP"] and IsPvPZone() then
		return false
	end
	return true
end

local function ClampFrame(frame)
	if not frame then return end
	local left, right, top, bottom = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	if not left or not right or not top or not bottom or not sw or not sh then return end
	local dx, dy = 0, 0
	if left < 0 then dx = -left end
	if right > sw then dx = sw - right end
	if bottom < 0 then dy = -bottom end
	if top > sh then dy = sh - top end
	if dx ~= 0 or dy ~= 0 then
		local cx, cy = frame:GetCenter()
		local ux, uy = UIParent:GetCenter()
		if cx and cy and ux and uy then
			frame:ClearAllPoints()
			frame:SetPoint("CENTER", UIParent, "CENTER", (cx - ux) + dx, (cy - uy) + dy)
		end
	end
end

local function SavePosition(frame, location)
	if not TitanPanelSettings or not frame then return end
	ClampFrame(frame)
	local cx, cy = frame:GetCenter()
	local ux, uy = UIParent:GetCenter()
	if cx and cy and ux and uy then
		TitanPanelSettings[location .. "X"] = math.floor((cx - ux) + 0.5)
		TitanPanelSettings[location .. "Y"] = math.floor((cy - uy) + 0.5)
	end
end

local ApplyFrame

local function CreateShortBar(location)
	if _G[FrameName(location)] then return _G[FrameName(location)] end
	local frame = CreateFrame("Button", FrameName(location), UIParent)
	frame:SetFrameStrata("DIALOG")
	frame:SetHeight(SHORT_HEIGHT)
	frame:SetWidth(260)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)
	frame:RegisterForDrag("LeftButton")

	local bg = frame:CreateTexture(FrameName(location) .. "Background", "BACKGROUND")
	bg:SetAllPoints(frame)
	frame._TitanForkBackground = bg
	frame._TitanForkLocation = location

	frame:SetScript("OnDragStart", function(self)
		if IsShiftKeyDown() and not (InCombatLockdown and InCombatLockdown()) then
			self:StartMoving()
			self._TitanForkMoving = true
		end
	end)
	frame:SetScript("OnDragStop", function(self)
		if self._TitanForkMoving then
			self:StopMovingOrSizing()
			self._TitanForkMoving = nil
			SavePosition(self, self._TitanForkLocation)
		end
	end)
	frame:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" and AceConfigDialog then
			AceConfigDialog:SetDefaultSize("Titan Panel Short Bars", 560, 560)
			AceConfigDialog:Open("Titan Panel Short Bars")
		end
	end)
	frame:SetScript("OnMouseWheel", function(self, delta)
		if not IsShiftKeyDown() or not TitanPanelSettings then return end
		local step = IsControlKeyDown() and 10 or 1
		local key = self._TitanForkLocation .. "Width"
		local width = tonumber(TitanPanelSettings[key]) or 260
		width = math.max(120, math.min(900, width + (delta * step)))
		TitanPanelSettings[key] = width
		ApplyFrame(self._TitanForkLocation)
		if TitanPanel_InitPanelButtons then TitanPanel_InitPanelButtons() end
		AceConfigRegistry:NotifyChange("Titan Panel Short Bars")
	end)

	return frame
end

ApplyFrame = function(location)
	local frame = CreateShortBar(location)
	if not TitanPanelSettings then
		frame:Hide()
		return
	end
	local scale = tonumber(TitanPanelSettings[location .. "Scale"]) or 1
	local width = tonumber(TitanPanelSettings[location .. "Width"]) or 260
	local alpha = tonumber(TitanPanelSettings[location .. "Alpha"]) or 0.7
	local x = tonumber(TitanPanelSettings[location .. "X"]) or 0
	local y = tonumber(TitanPanelSettings[location .. "Y"]) or -120
	frame:SetScale(scale)
	frame:SetFrameStrata((TitanPanelGetVar and TitanPanelGetVar("FrameStrata")) or "DIALOG")
	frame:SetWidth(width)
	frame:SetHeight(SHORT_HEIGHT)
	frame:SetAlpha(alpha)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
	if frame._TitanForkBackground then
		local path = GetShortSkinPath(location)
		frame._TitanForkBackground:SetTexture(path .. "TitanPanelBackgroundTop0")
		frame._TitanForkBackground:SetVertexColor(
			tonumber(TitanPanelSettings[location .. "ColorR"]) or 1,
			tonumber(TitanPanelSettings[location .. "ColorG"]) or 1,
			tonumber(TitanPanelSettings[location .. "ColorB"]) or 1)
	end
	if TitanForkBars_ShouldShow(location) then frame:Show() else frame:Hide() end
end

function TitanForkBars_ApplyVisibility()
	if not TitanPanelSettings then return end
	for i = 1, SHORT_COUNT do
		local location = Key(i)
		local frame = TitanForkBars_GetFrame(location)
		local show = TitanForkBars_ShouldShow(location)
		if frame then
			if show then frame:Show() else frame:Hide() end
		end
		if TitanPanelSettings.Buttons then
			for _, id in ipairs(TitanPanelSettings.Buttons) do
				if TitanUtils_GetWhichBar(id) == location then
					local button = TitanUtils_GetButton(id)
					if button then
						if show then button:Show() else button:Hide() end
					end
				end
			end
		end
	end
end

function TitanForkBars_ApplyAll()
	for i = 1, SHORT_COUNT do ApplyFrame(Key(i)) end
	TitanForkBars_ApplyVisibility()
end

function TitanForkBars_GetDestinationLabel(location, row)
	if location == "Bar" then
		return row == "Double" and "Top 2" or "Top 1"
	elseif location == "AuxBar" then
		return row == "Double" and "Bottom 2" or "Bottom 1"
	elseif TitanForkBars_IsShort(location) then
		return "Short Bar " .. string.sub(location, -2)
	end
	return tostring(location or "Top 1")
end

function TitanForkBars_GetDestination(id)
	local location = TitanUtils_GetWhichBar(id) or "Bar"
	if TitanForkBars_IsShort(location) then return location end
	local row = TitanUtils_GetWhichRow(id)
	if location == "AuxBar" then return row == "Double" and "AuxBar2" or "AuxBar" end
	return row == "Double" and "Bar2" or "Bar"
end

function TitanForkBars_SetDestination(id, destination)
	if not TitanPanel_IsPluginShown(id) then return end
	if destination == "Bar" then
		TitanUtils_SetWhichBar(id, "Bar")
		TitanUtils_SetWhichRow(id, "Main")
	elseif destination == "Bar2" then
		if TitanPanelGetVar("DoubleBar") ~= 2 then TitanPanelSetVar("DoubleBar", 2) end
		TitanUtils_SetWhichBar(id, "Bar")
		TitanUtils_SetWhichRow(id, "Double")
	elseif destination == "AuxBar" then
		if not TitanPanelGetVar("BothBars") then TitanPanelSetVar("BothBars", true) end
		TitanUtils_SetWhichBar(id, "AuxBar")
		TitanUtils_SetWhichRow(id, "Main")
	elseif destination == "AuxBar2" then
		if not TitanPanelGetVar("BothBars") then TitanPanelSetVar("BothBars", true) end
		if TitanPanelGetVar("AuxDoubleBar") ~= 2 then TitanPanelSetVar("AuxDoubleBar", 2) end
		TitanUtils_SetWhichBar(id, "AuxBar")
		TitanUtils_SetWhichRow(id, "Double")
	elseif TitanForkBars_IsShort(destination) then
		TitanPanelSettings[destination .. "Show"] = true
		TitanUtils_SetWhichBar(id, destination)
		TitanUtils_SetWhichRow(id, "Main")
	end
	if TitanPanelBarButton_DisplayBarsWanted then TitanPanelBarButton_DisplayBarsWanted() end
	TitanPanel_InitPanelButtons()
end

function TitanForkBars_GetDestinationValues()
	local values = {
		Bar = "Top 1",
		Bar2 = "Top 2",
		AuxBar = "Bottom 1",
		AuxBar2 = "Bottom 2",
	}
	for i = 1, SHORT_COUNT do
		local k = Key(i)
		values[k] = "Short Bar " .. string.format("%02d", i)
	end
	return values
end

function TitanForkBars_GetTooltipAnchor(location)
	local frame = TitanForkBars_GetFrame(location)
	if not frame then return "ABOVE" end
	local _, cy = frame:GetCenter()
	local _, uy = UIParent:GetCenter()
	if cy and uy and cy > uy then return "BELOW" end
	return "ABOVE"
end

function TitanForkBars_Reset(location)
	if not TitanPanelSettings or not TitanForkBars_IsShort(location) then return end
	local n = tonumber(string.sub(location, -2)) or 1
	TitanPanelSettings[location .. "X"] = ((n - 1) % 5) * 30 - 60
	TitanPanelSettings[location .. "Y"] = -120 - (math.floor((n - 1) / 5) * 42)
	TitanPanelSettings[location .. "Width"] = 260
	TitanPanelSettings[location .. "Scale"] = 1
	TitanPanelSettings[location .. "Alpha"] = 0.7
	TitanPanelSettings[location .. "Align"] = 1
	TitanPanelSettings[location .. "HideCombat"] = false
	TitanPanelSettings[location .. "HidePvP"] = false
	TitanPanelSettings[location .. "SkinPath"] = ""
	TitanPanelSettings[location .. "ColorR"] = 1
	TitanPanelSettings[location .. "ColorG"] = 1
	TitanPanelSettings[location .. "ColorB"] = 1
	TitanPanelSettings[location .. "PluginOffsetY"] = 0
	TitanForkBars_ApplyAll()
	TitanPanel_InitPanelButtons()
end

-- Create frames immediately; SavedVariables are applied later on PLAYER_ENTERING_WORLD.
for i = 1, SHORT_COUNT do CreateShortBar(Key(i)):Hide() end

local shortOptions = {
	name = "Short Bars",
	type = "group",
	args = {
		intro = {
			order = 1, type = "description", width = "full",
			name = "Ten independent floating Titan bars backported for WotLK. Enable a bar here, then assign plugins to it from Titan Panel > Plugins > <plugin> > Destination. Hold SHIFT and drag the empty part of a Short Bar to move it. SHIFT + mouse wheel resizes by 1 pixel; CTRL + SHIFT + wheel resizes by 10. Right-click an empty Short Bar to reopen this page.",
		},
	}
}

for i = 1, SHORT_COUNT do
	local location = Key(i)
	local order = 100 + (i * 20)
	shortOptions.args[location] = {
		order = order,
		type = "group",
		name = "Short Bar " .. string.format("%02d", i),
		inline = true,
		args = {
			show = {
				order = 1, type = "toggle", name = "Show",
				get = function() return TitanPanelSettings and TitanPanelSettings[location .. "Show"] == true end,
				set = function(_, v) TitanPanelSettings[location .. "Show"] = v and true or false; TitanForkBars_ApplyAll(); TitanPanel_InitPanelButtons() end,
			},
			width = {
				order = 2, type = "range", name = "Width", min = 120, max = 900, step = 5,
				get = function() return TitanPanelSettings and TitanPanelSettings[location .. "Width"] or 260 end,
				set = function(_, v) TitanPanelSettings[location .. "Width"] = v; TitanForkBars_ApplyAll(); TitanPanel_InitPanelButtons() end,
			},
			scale = {
				order = 3, type = "range", name = "Scale", min = 0.65, max = 1.5, step = 0.05,
				get = function() return TitanPanelSettings and TitanPanelSettings[location .. "Scale"] or 1 end,
				set = function(_, v) TitanPanelSettings[location .. "Scale"] = v; TitanForkBars_ApplyAll(); TitanPanel_InitPanelButtons() end,
			},
			alpha = {
				order = 4, type = "range", name = "Transparency", min = 0, max = 1, step = 0.05,
				get = function() return TitanPanelSettings and TitanPanelSettings[location .. "Alpha"] or 0.7 end,
				set = function(_, v) TitanPanelSettings[location .. "Alpha"] = v; TitanForkBars_ApplyAll() end,
			},
			align = {
				order = 5, type = "select", name = "Left-side alignment",
				values = { [1] = "Left", [2] = "Center" },
				get = function() return TitanPanelSettings and TitanPanelSettings[location .. "Align"] or 1 end,
				set = function(_, v) TitanPanelSettings[location .. "Align"] = v; TitanPanel_InitPanelButtons() end,
			},
			skin = {
				order = 6, type = "select", name = "Skin",
				values = GetSkinValues,
				get = function() return TitanPanelSettings and TitanPanelSettings[location .. "SkinPath"] or "" end,
				set = function(_, v) TitanPanelSettings[location .. "SkinPath"] = v or ""; TitanForkBars_ApplyAll() end,
			},
			color = {
				order = 7, type = "color", name = "Background tint",
				get = function() return TitanPanelSettings[location .. "ColorR"] or 1, TitanPanelSettings[location .. "ColorG"] or 1, TitanPanelSettings[location .. "ColorB"] or 1 end,
				set = function(_, r, g, b) TitanPanelSettings[location .. "ColorR"] = r; TitanPanelSettings[location .. "ColorG"] = g; TitanPanelSettings[location .. "ColorB"] = b; TitanForkBars_ApplyAll() end,
			},
			yoff = {
				order = 8, type = "range", name = "Plugin vertical offset", min = -8, max = 8, step = 1,
				get = function() return TitanPanelSettings and TitanPanelSettings[location .. "PluginOffsetY"] or 0 end,
				set = function(_, v) TitanPanelSettings[location .. "PluginOffsetY"] = v; TitanPanel_InitPanelButtons() end,
			},
			hidecombat = {
				order = 9, type = "toggle", name = "Hide in combat",
				get = function() return TitanPanelSettings and TitanPanelSettings[location .. "HideCombat"] == true end,
				set = function(_, v) TitanPanelSettings[location .. "HideCombat"] = v and true or false; TitanForkBars_ApplyVisibility() end,
			},
			hidepvp = {
				order = 10, type = "toggle", name = "Hide in battlegrounds / arenas",
				get = function() return TitanPanelSettings and TitanPanelSettings[location .. "HidePvP"] == true end,
				set = function(_, v) TitanPanelSettings[location .. "HidePvP"] = v and true or false; TitanForkBars_ApplyVisibility() end,
			},
			reset = {
				order = 11, type = "execute", name = "Reset position / size",
				func = function() TitanForkBars_Reset(location) end,
			},
		}
	}
end

AceConfig:RegisterOptionsTable("Titan Panel Short Bars", shortOptions)
AceConfigDialog:AddToBlizOptions("Titan Panel Short Bars", "Short Bars", "Titan Panel")

local eventFrame = CreateFrame("Frame", "TitanPanelForkShortBarEvents", UIParent)
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("ZONE_CHANGED")
eventFrame:SetScript("OnEvent", function()
	if TitanPanelSettings then
		TitanForkBars_ApplyAll()
		if TitanPanel_InitPanelButtons then TitanPanel_InitPanelButtons() end
		AceConfigRegistry:NotifyChange("Titan Panel Short Bars")
	end
end)
