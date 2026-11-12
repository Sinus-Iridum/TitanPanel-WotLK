-- Global variables 
TitanSettings = nil;
TitanPlayerSettings = nil;
TitanPluginSettings = nil;
TitanPanelSettings = nil;

TitanPluginToBeRegistered = {}
TitanPluginToBeRegisteredNum = 0

TitanPluginRegisteredNum = 0

TitanPluginAttempted = {}
TitanPluginAttemptedNum = 0

TitanPluginExtras = {}
TitanPluginExtrasNum = 0

TitanPluginLocation = {"Bar", "AuxBar"}
for i = 1, 10 do
	table.insert(TitanPluginLocation, string.format("Short%02d", i))
end
TitanPluginSide = {"Left", "Right"}
TitanPluginRow = {"Main", "Double"}

local _G = getfenv(0);
local L = LibStub("AceLocale-3.0"):GetLocale("Titan", true)
local media = LibStub("LibSharedMedia-3.0")
-- Titan Panel Default SavedVars Table
local TITAN_PANEL_SAVED_VARIABLES = {
	Buttons = {"Coords", "XP", "GoldTracker", "Clock", "Volume", "AutoHide", "Bag", "AuxAutoHide", "Repair"},
	Location = {"Bar", "Bar", "Bar", "Bar", "Bar", "Bar", "Bar", "AuxBar", "Bar"},
	Rows = {"Main", "Main", "Main", "Main", "Main", "Main", "Main", "Main", "Main"},
	TexturePath = "Interface\\AddOns\\Titan\\Artwork\\",
	Transparency = 0.7,
	AuxTransparency = 0.7,
	Scale = 1,
	ButtonSpacing = 20,
	TooltipTrans = 1,
	TooltipFont = 1,
	DisableTooltipFont = 1,
	FontName = "Friz Quadrata TT",
	FrameStrata = "DIALOG",
	FontSize = 10,
	ScreenAdjust = false,
	LogAdjust = false,
	MinimapAdjust = false,
	BagAdjust = 1,
	TicketAdjust = 1,
	AutoHide = false,
	Position = 1,
	DoubleBar = 1,
	ButtonAlign = 1,
	BothBars = false,
	AuxScreenAdjust = false,
	AuxAutoHide = false,
	AuxDoubleBar = 1,
	AuxButtonAlign = 1,
	LockButtons = false,
	VersionShown = 1,
	ToolTipsShown = 1,
	HideTipsInCombat = false,
	TooltipTimeout = 0
};

-- v1.03.000: modern-style floating Short Bars, stored as flat panel values so
-- old Titan's first-level saved-variable synchronizer can manage them safely.
for i = 1, 10 do
	local key = string.format("Short%02d", i)
	TITAN_PANEL_SAVED_VARIABLES[key .. "Show"] = false
	TITAN_PANEL_SAVED_VARIABLES[key .. "X"] = ((i - 1) % 5) * 30 - 60
	TITAN_PANEL_SAVED_VARIABLES[key .. "Y"] = -120 - (math.floor((i - 1) / 5) * 42)
	TITAN_PANEL_SAVED_VARIABLES[key .. "Width"] = 260
	TITAN_PANEL_SAVED_VARIABLES[key .. "Scale"] = 1
	TITAN_PANEL_SAVED_VARIABLES[key .. "Alpha"] = 0.7
	TITAN_PANEL_SAVED_VARIABLES[key .. "Align"] = 1
	TITAN_PANEL_SAVED_VARIABLES[key .. "HideCombat"] = false
	TITAN_PANEL_SAVED_VARIABLES[key .. "HidePvP"] = false
	TITAN_PANEL_SAVED_VARIABLES[key .. "SkinPath"] = "" -- blank follows the global Titan skin
	TITAN_PANEL_SAVED_VARIABLES[key .. "ColorR"] = 1
	TITAN_PANEL_SAVED_VARIABLES[key .. "ColorG"] = 1
	TITAN_PANEL_SAVED_VARIABLES[key .. "ColorB"] = 1
	TITAN_PANEL_SAVED_VARIABLES[key .. "PluginOffsetY"] = 0
end
-- Set Titan Version var for backwards compatibility
TITAN_VERSION = GetAddOnMetadata("Titan", "Version") or L["TITAN_NA"]
-- trim version if exists
local fullversion = GetAddOnMetadata("Titan", "Version")
if fullversion then
	local pos = string.find(fullversion, " -", 1, true);
	if pos then
		TITAN_VERSION = string.sub(fullversion,1,pos-1);
	end
end

function TitanVariables_InitTitanSettings()
	if (not TitanSettings) then
		TitanSettings = {};
	end
	
	TitanSettings.Version = TITAN_VERSION;
	TITAN_PANEL_SELECTED = "Bar";
end

function TitanVariables_InitDetailedSettings()
	if (not TitanPlayerSettings) then
		TitanVariables_InitPlayerSettings();
		if (TitanPlayerSettings) then
						
			-- Syncronize Plugins/Panel settings
			TitanVariables_SyncPluginSettings();
			TitanVariables_SyncPanelSettings();
			TitanVariables_ExtraPluginSettings()
--			TitanVariables_HandleLDB();
		end					
	end	
end

--[[
function TitanVariables_HandleLDB()
	-- Handle LDB
	local plugin, index, id;
	for index, id in pairs(TitanPluginsIndex) do
		plugin = TitanUtils_GetPlugin(id);		 			
		if plugin.ldb == "launcher" and TitanGetVar(id, "DisplayOnRightSide") then
			local button = TitanUtils_GetButton(id);
			local buttonText = _G[button:GetName().."Text"];
			if not TitanGetVar(id, "ShowIcon") then
				TitanToggleVar(id, "ShowIcon");	
			end
			TitanPanelButton_UpdateButton(id);
			if buttonText then
				buttonText:SetText("")
				button:SetWidth(16);
				TitanPlugins[id].buttonTextFunction = nil;
				_G["TitanPanel"..id.."ButtonText"] = nil;
				local found = nil;
				for index, _ in ipairs(TITAN_PANEL_NONMOVABLE_PLUGINS) do
					if id == TITAN_PANEL_NONMOVABLE_PLUGINS[index] then
						found = true;
					end
				end
				if not found then table.insert(TITAN_PANEL_NONMOVABLE_PLUGINS, id); end
				if button:IsVisible() then
					TitanPanel_RemoveButton(id);
					TitanPanel_AddButton(id);
				end
			end
		elseif plugin.ldb == "launcher" and not TitanGetVar(id, "DisplayOnRightSide") then
			local button = TitanUtils_GetButton(id);
			local buttonText = _G[button:GetName().."Text"];
			if not buttonText then
				TitanPlugins[id].buttonTextFunction = "TitanLDBShowText";
				button:CreateFontString("TitanPanel"..id.."ButtonText", "OVERLAY", "GameFontNormalSmall")
				buttonText = _G[button:GetName().."Text"];
				buttonText:SetJustifyH("LEFT");
				-- set font for the fontstring
				local currentfont = media:Fetch("font", TitanPanelGetVar("FontName"))
				buttonText:SetFont(currentfont, TitanPanelGetVar("FontSize"));
				local index;
				local found = nil;
				for index, _ in ipairs(TITAN_PANEL_NONMOVABLE_PLUGINS) do
					if id == TITAN_PANEL_NONMOVABLE_PLUGINS[index] then
						found = index;
					end
				end
				if found then 
					table.remove(TITAN_PANEL_NONMOVABLE_PLUGINS, found); 
				end
				if button:IsVisible() then
					TitanPanel_RemoveButton(id);
					TitanPanel_AddButton(id);
				end
			end
		end
	end
	-- /Handle LDB
end
--]]

function TitanVariables_InitPlayerSettings() 
	-- Titan should not be nil
	if (not TitanSettings) then
		return;
	end
	
	-- Init TitanSettings.Players
	if (not TitanSettings.Players ) then
		TitanSettings.Players = {};
	end
	
	local playerName = UnitName("player");
	local serverName = GetCVar("realmName");
	-- Do nothing if player name is not available
	if (playerName == nil or playerName == UNKNOWNOBJECT or playerName == UKNOWNBEING) then
		return;
	end

	if (TitanSettings.Players[playerName] and not TitanSettings[playerName .. "@" .. serverName]) then
		TitanSettings.Players[playerName.."@"..serverName] = TitanSettings.Players[playerName];
		TitanSettings.Players[playerName]=nil;
	end
	
	-- Init TitanPlayerSettings
	if (not TitanSettings.Players[playerName.."@"..serverName]) then
		TitanSettings.Players[playerName.."@"..serverName] = {};
		TitanSettings.Players[playerName.."@"..serverName].Plugins = {};
		TitanSettings.Players[playerName.."@"..serverName].Panel = {};
	end	
	
	-- v1.03.000 profile Sync / Sync All. The character's own table is never
	-- overwritten; Titan's live pointers are redirected to the selected shared
	-- profile. Clearing sync returns to the character's preserved settings.
	local currentKey = playerName.."@"..serverName
	TitanSettings.ForkProfileSync = TitanSettings.ForkProfileSync or {}
	local effectiveKey = currentKey
	local globalKey = TitanSettings.ForkSyncAllProfile
	local perToonKey = TitanSettings.ForkProfileSync[currentKey]

	if globalKey and globalKey ~= "" then
		if TitanSettings.Players[globalKey] then
			effectiveKey = globalKey
		else
			TitanSettings.ForkSyncAllProfile = nil
		end
	elseif perToonKey and perToonKey ~= "" and perToonKey ~= currentKey then
		if TitanSettings.Players[perToonKey] then
			effectiveKey = perToonKey
		else
			TitanSettings.ForkProfileSync[currentKey] = nil
		end
	end

	local effective = TitanSettings.Players[effectiveKey]
	if not effective.Plugins then effective.Plugins = {} end
	if not effective.Panel then effective.Panel = {} end

	TitanPlayerSettings = effective;
	TitanPluginSettings = TitanPlayerSettings["Plugins"];
	TitanPanelSettings = TitanPlayerSettings["Panel"];

	TitanSettings.Player = currentKey
	TitanSettings.ActiveProfile = effectiveKey

end

function TitanVariables_SyncPluginSettings()
	-- Init each and every plugin
	for id, plugin in pairs(TitanPlugins) do
		if (plugin and plugin.savedVariables) then
			-- Init savedVariables table
			if (not TitanPluginSettings[id]) then
				TitanPluginSettings[id] = {};
			end					
			
			-- Synchronize registered and saved variables
			TitanVariables_SyncRegisterSavedVariables(plugin.savedVariables, TitanPluginSettings[id]);			
		else
			-- Remove plugin savedVariables table if there's one
			if (TitanPluginSettings[id]) then
				TitanPluginSettings[id] = nil;
			end								
		end
	end
end

local function TitanRegisterExtra(id) 
		TitanPluginExtrasNum = TitanPluginExtrasNum + 1
		TitanPluginExtras[TitanPluginExtrasNum] = 
			{num=TitanPluginExtrasNum, 
			id     = (id or "?"), 
			}
end

function TitanVariables_ExtraPluginSettings()
	-- Get the saved plugins that are not loaded
	for id, plugin in pairs(TitanPluginSettings) do
		if (id and TitanUtils_IsPluginRegistered(id)) then
		else
			TitanRegisterExtra(id)								
		end
	end
end

local function TitanVariables_ProfilePluginToRight(id, pluginSettings)
	-- Reproduce Titan's legacy right-side classification while migrating an old
	-- profile that does not yet have explicit double-row assignments.
	if pluginSettings and pluginSettings[id] and pluginSettings[id].DisplayOnRightSide then
		return true
	end
	if TitanPanelButton_IsIcon and TitanPanelButton_IsIcon(id) then
		return true
	end
	for _, pluginId in ipairs(TITAN_PANEL_NONMOVABLE_PLUGINS or {}) do
		if pluginId == id then
			return true
		end
	end
	return false
end

function TitanVariables_EnsurePanelRows(panelSettings, pluginSettings)
	-- v1.01.000: old Titan profiles inferred the second row from odd/even
	-- ordering. Convert that *current visual result* into explicit saved rows
	-- exactly once, so later removals/reorders cannot reshuffle other plugins.
	if not panelSettings then return end

	local buttons = panelSettings.Buttons or {}
	local locations = panelSettings.Location or {}

	-- If Rows already exists, preserve every explicit assignment and only fill
	-- holes. This also initializes brand-new profiles after defaults are synced.
	if panelSettings.Rows then
		for i = 1, table.getn(buttons) do
			if panelSettings.Rows[i] ~= "Double" then
				panelSettings.Rows[i] = "Main"
			end
		end
		return
	end

	panelSettings.Rows = {}
	local leftCount = { Bar = 0, AuxBar = 0 }
	for i, id in ipairs(buttons) do
		local bar = locations[i] or "Bar"
		local row = "Main"
		local isRight = TitanVariables_ProfilePluginToRight(id, pluginSettings)
		local isDouble = (bar == "AuxBar") and (panelSettings.AuxDoubleBar == 2) or (panelSettings.DoubleBar == 2)

		-- Legacy Titan alternated only left-side plugins. Right-side plugins were
		-- always anchored on the main lane.
		if not isRight then
			leftCount[bar] = (leftCount[bar] or 0) + 1
			if isDouble and mod(leftCount[bar], 2) == 0 then
				row = "Double"
			end
		end
		panelSettings.Rows[i] = row
	end
end

function TitanVariables_SyncPanelSettings() 
	-- Preserve an old profile's visual layout before the registered defaults add
	-- the new Rows field. Then fill rows again after defaults initialize a fresh
	-- profile whose Buttons table did not exist yet.
	TitanVariables_EnsurePanelRows(TitanPanelSettings, TitanPluginSettings)
	TitanVariables_SyncRegisterSavedVariables(TITAN_PANEL_SAVED_VARIABLES, TitanPanelSettings);
	TitanVariables_EnsurePanelRows(TitanPanelSettings, TitanPluginSettings)
end

function TitanVariables_SyncRegisterSavedVariables(registeredVariables, savedVariables)
	if (registeredVariables and savedVariables) then
		-- Init registeredVariables
		for index, value in pairs(registeredVariables) do
			if (not TitanUtils_TableContainsIndex(savedVariables, index)) then
				savedVariables[index] = value;
			end
		end
					
		-- Remove out-of-date savedVariables
		for index, value in pairs(savedVariables) do
			if (not TitanUtils_TableContainsIndex(registeredVariables, index)) then
				savedVariables[index] = nil;
			end
		end
	end
end

function TitanGetVar(id, var)
	if (id and var and TitanPluginSettings and TitanPluginSettings[id]) then		
		-- compatibility check
		if TitanPluginSettings[id][var] == "Titan Nil" then TitanPluginSettings[id][var] = false end
		return TitanUtils_Ternary(TitanPluginSettings[id][var] == false, nil, TitanPluginSettings[id][var]);
	end
end

function TitanVarExists(id, var)
	-- We need to check for existance not true!
	-- If the value is nil then it will not exist...
	if (id and var and TitanPluginSettings and TitanPluginSettings[id] 
	and (TitanPluginSettings[id][var] or TitanPluginSettings[id][var] == false) ) then
		return true
	else
		return false
	end
end

function TitanSetVar(id, var, value)
	if (id and var and TitanPluginSettings and TitanPluginSettings[id]) then		
		TitanPluginSettings[id][var] = TitanUtils_Ternary(value, value, false);		
	end
end

function TitanGetVarTable(id, var, position)
	if (id and var and TitanPluginSettings and TitanPluginSettings[id]) then		
		-- compatibility check
		if TitanPluginSettings[id][var][position] == "Titan Nil" then TitanPluginSettings[id][var][position] = false end
		return TitanUtils_Ternary(TitanPluginSettings[id][var][position] == false, nil, TitanPluginSettings[id][var][position]);
	end
end

function TitanSetVarTable(id, var, position, value)
	if (id and var and TitanPluginSettings and TitanPluginSettings[id]) then		
		TitanPluginSettings[id][var][position] = TitanUtils_Ternary(value, value, false);
	end
end

function TitanToggleVar(id, var)
	if (id and var and TitanPluginSettings and TitanPluginSettings[id]) then
		TitanSetVar(id, var, TitanUtils_Toggle(TitanGetVar(id, var)));
	end
end

function TitanPanelGetVar(var)
	if (var and TitanPanelSettings) then		
		if TitanPanelSettings[var] == "Titan Nil" then TitanPanelSettings[var] = false end		
		return TitanUtils_Ternary(TitanPanelSettings[var] == false, nil, TitanPanelSettings[var]);
	end
end

function TitanPanelSetVar(var, value)
	if (var and TitanPanelSettings) then		
		TitanPanelSettings[var] = TitanUtils_Ternary(value, value, false);
	end
end

function TitanPanelToggleVar(var)
	if (var and TitanPanelSettings) then
		TitanPanelSetVar(var, TitanUtils_Toggle(TitanPanelGetVar(var)));
	end
end

--[[
function TitanVariables_AppendNonMovableButtons(buttons)
	if ( buttons and type(buttons) == "table" ) then		
		for index, id in TITAN_PANEL_NONMOVABLE_PLUGINS do
			if ( not TitanUtils_TableContainsValue(buttons, id) ) then
				table.insert(buttons, id);
			end
		end
	end
	return buttons;
end
--]]

function TitanVariables_GetPanelStrata(value)
	-- obligatory check
	if not value then value = "DIALOG" end

	local index, id;
	local indexpos = 5 -- DIALOG
	local StrataTypes = {"BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG"}
	TitanPanelBarButton:SetFrameStrata(value)
	TitanPanelAuxBarButton:SetFrameStrata(value)

	for index in ipairs(StrataTypes) do
		if value == StrataTypes[index] then
			indexpos = index
			break
		end
	end
	
	-- return the string value
	return StrataTypes[indexpos + 1]
end

function TitanVariables_SetPanelStrata(value)
	strata = TitanVariables_GetPanelStrata(value)
	for index, id in pairs(TitanPluginsIndex) do
		local button = TitanUtils_GetButton(id);
		button:SetFrameStrata(strata)
	end
end

function TitanVariables_UseSettings(value)
	-- Legacy Titan profile loading means "copy this preset into the profile I
	-- am currently using", not "make the preset itself the active profile".
	-- Preserve that behavior, but replace the complete saved data and run the
	-- same live rebuild used by Sync / Sync All and profile imports.
	if not value or not TitanSettings or not TitanSettings.Players then
		return false, "The selected Titan profile does not exist."
	end
	if InCombatLockdown and InCombatLockdown() then
		return false, "Profiles cannot be loaded during combat. Try again after combat."
	end
	local source = TitanSettings.Players[value]
	if type(source) ~= "table" then
		return false, "The selected Titan profile is invalid."
	end

	local targetKey = TitanSettings.ActiveProfile or TitanSettings.Player
	if not targetKey or type(TitanSettings.Players[targetKey]) ~= "table" then
		return false, "The active Titan profile could not be found."
	end
	local target = TitanSettings.Players[targetKey]
	local snapshot = TitanFork_CopyProfile and TitanFork_CopyProfile(source)
	local previous = TitanFork_CopyProfile and TitanFork_CopyProfile(target)
	if type(snapshot) ~= "table" or type(previous) ~= "table" then
		return false, "The selected or active Titan profile could not be copied safely."
	end

	-- Keep the active profile's root table identity stable (Sync may point
	-- several characters at it), while replacing its contents completely so
	-- settings absent from the selected preset do not leak from the old one.
	for key in pairs(target) do target[key] = nil end
	for key, entry in pairs(snapshot) do target[key] = entry end
	if type(target.Plugins) ~= "table" then target.Plugins = {} end
	if type(target.Panel) ~= "table" then target.Panel = {} end

	TitanPlayerSettings = target
	TitanPluginSettings = target.Plugins
	TitanPanelSettings = target.Panel

	if TitanPanel_ApplyProfileRuntime then
		local applied, message = TitanPanel_ApplyProfileRuntime("Profile " .. tostring(value))
		if applied then return true end
		-- Restore the previous live data if the imported preset cannot be
		-- rendered by the current plugin set.
		for key in pairs(target) do target[key] = nil end
		for key, entry in pairs(previous) do target[key] = entry end
		TitanPlayerSettings = target
		TitanPluginSettings = target.Plugins or {}
		TitanPanelSettings = target.Panel or {}
		TitanPanel_ApplyProfileRuntime("Previous profile")
		return false, message
	end
	return false, "The live profile refresh routine is not available."
end