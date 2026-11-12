-- Titan Panel WotLK fork: profile import/export, Sync / Sync All, and fork help.
-- Backported conceptually from modern Titan Panel while retaining the
-- original 3.3.5 AceConfig / SavedVariables architecture.

local AceConfig = LibStub("AceConfig-3.0")
local AceConfigDialog = LibStub("AceConfigDialog-3.0")
local AceConfigRegistry = LibStub("AceConfigRegistry-3.0")
local AceSerializer = LibStub("AceSerializer-3.0")
local LibDeflate = LibStub("LibDeflate")

local EXPORT_PREFIX = "TITANWOTLK1:"
local exportSelection = {}
local exportText = ""
local importText = ""
local overwriteExisting = false
local statusText = "Ready."
local syncTarget = nil
local syncAllTarget = nil

local function CurrentProfileKey()
	local player = UnitName("player") or "Unknown"
	local realm = GetCVar("realmName") or "Unknown"
	return player .. "@" .. realm
end

local function PrintStatus(msg)
	statusText = msg or ""
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage("|cffffd700Titan Panel|r: " .. statusText)
	end
	AceConfigRegistry:NotifyChange("Titan Panel Fork Profiles")
	AceConfigRegistry:NotifyChange("Titan Panel Fork Sync")
end

local function SafeCopy(value, seen)
	local t = type(value)
	if t == "string" or t == "number" or t == "boolean" or t == "nil" then
		return value
	elseif t ~= "table" then
		return nil
	end

	seen = seen or {}
	if seen[value] then
		return nil
	end
	seen[value] = true

	local out = {}
	for k, v in pairs(value) do
		local kt = type(k)
		if kt == "string" or kt == "number" or kt == "boolean" then
			local copy = SafeCopy(v, seen)
			if copy ~= nil then
				out[k] = copy
			end
		end
	end
	seen[value] = nil
	return out
end

function TitanFork_CopyProfile(value)
	return SafeCopy(value)
end

local function EncodeExport(payload)
	local serialized = AceSerializer:Serialize(payload)
	if not serialized then return nil, "Could not serialize profile data." end
	local compressed = LibDeflate:CompressDeflate(serialized, { level = 9 })
	if not compressed then return nil, "Could not compress profile data." end
	local encoded = LibDeflate:EncodeForPrint(compressed)
	if not encoded then return nil, "Could not encode profile data." end
	return EXPORT_PREFIX .. encoded
end

local function DecodeImport(text)
	if type(text) ~= "string" then return nil, "Import data is not text." end
	text = string.gsub(text, "^%s+", "")
	text = string.gsub(text, "%s+$", "")
	if string.sub(text, 1, string.len(EXPORT_PREFIX)) ~= EXPORT_PREFIX then
		return nil, "This is not a Titan Panel WotLK profile export string."
	end
	local encoded = string.sub(text, string.len(EXPORT_PREFIX) + 1)
	local compressed = LibDeflate:DecodeForPrint(encoded)
	if not compressed then return nil, "The export string could not be decoded." end
	local serialized = LibDeflate:DecompressDeflate(compressed)
	if not serialized then return nil, "The export string could not be decompressed." end
	local ok, payload = AceSerializer:Deserialize(serialized)
	if not ok or type(payload) ~= "table" then
		return nil, "The export string could not be deserialized."
	end
	if payload.format ~= 1 or payload.addon ~= "TitanPanel_WotLK_ProfileExport" or type(payload.profiles) ~= "table" then
		return nil, "The export data has an unsupported format."
	end
	return payload
end

local function GetProfileValues()
	local values = {}
	if TitanSettings and TitanSettings.Players then
		for key, profile in pairs(TitanSettings.Players) do
			if type(key) == "string" and type(profile) == "table" then
				values[key] = key
			end
		end
	end
	return values
end

local function GetSyncValues()
	local values = {}
	local current = CurrentProfileKey()
	if TitanSettings and TitanSettings.Players then
		for key, profile in pairs(TitanSettings.Players) do
			if type(key) == "string" and type(profile) == "table" and key ~= current then
				values[key] = key
			end
		end
	end
	return values
end

local function CurrentSyncTarget()
	local current = CurrentProfileKey()
	if TitanSettings and TitanSettings.ForkProfileSync then
		local target = TitanSettings.ForkProfileSync[current]
		if target and TitanSettings.Players and TitanSettings.Players[target] then return target end
	end
	return nil
end

local function CurrentSyncAllTarget()
	if TitanSettings and TitanSettings.ForkSyncAllProfile
	and TitanSettings.Players and TitanSettings.Players[TitanSettings.ForkSyncAllProfile] then
		return TitanSettings.ForkSyncAllProfile
	end
	return nil
end

local function EffectiveProfileKey()
	return (TitanSettings and TitanSettings.ActiveProfile) or CurrentSyncAllTarget() or CurrentSyncTarget() or CurrentProfileKey()
end

local function ApplyCurrentProfileNow(reason)
	if InCombatLockdown and InCombatLockdown() then
		return false, "Profile changes cannot be applied during combat. Try again after combat."
	end
	if not TitanVariables_InitPlayerSettings or not TitanPanel_ApplyProfileRuntime then
		return false, "Titan's live profile application system is not ready."
	end
	TitanVariables_InitPlayerSettings()
	return TitanPanel_ApplyProfileRuntime(reason)
end

function TitanFork_IsProfileProtected(key)
	if not key or not TitanSettings then return false end
	if key == CurrentProfileKey() or key == EffectiveProfileKey() then return true end
	if TitanSettings.ForkSyncAllProfile == key then return true end
	if TitanSettings.ForkProfileSync then
		for _, target in pairs(TitanSettings.ForkProfileSync) do
			if target == key then return true end
		end
	end
	return false
end

function TitanFork_ProfileProtectedMessage(key)
	return "Profile '" .. tostring(key) .. "' is currently active or used by Profile Sync. Clear the Sync relationship before deleting it."
end

local function SetCharacterSync(target)
	if not TitanSettings or not TitanSettings.Players then return false, "Titan profiles are not initialized yet." end
	if InCombatLockdown and InCombatLockdown() then
		return false, "Profile Sync cannot be changed during combat. Try again after combat."
	end
	local current = CurrentProfileKey()
	TitanSettings.ForkProfileSync = TitanSettings.ForkProfileSync or {}
	if target and target ~= "" then
		if target == current then return false, "A character cannot sync to its own profile." end
		if not TitanSettings.Players[target] then return false, "The selected Sync profile no longer exists." end
	end

	local previous = TitanSettings.ForkProfileSync[current]
	if not target or target == "" then
		TitanSettings.ForkProfileSync[current] = nil
	else
		TitanSettings.ForkProfileSync[current] = target
	end

	local ok, message = ApplyCurrentProfileNow("Character Sync")
	if not ok then
		TitanSettings.ForkProfileSync[current] = previous
		TitanVariables_InitPlayerSettings()
		TitanPanel_ApplyProfileRuntime("Previous profile")
		return false, message
	end
	if not target or target == "" then
		return true, "Character Sync cleared. This character's own profile is now active unless Sync All is enabled."
	end
	return true, "This character is now using " .. target .. ". Changes are applied immediately."
end

local function SetSyncAll(target)
	if not TitanSettings or not TitanSettings.Players then return false, "Titan profiles are not initialized yet." end
	if InCombatLockdown and InCombatLockdown() then
		return false, "Sync All cannot be changed during combat. Try again after combat."
	end
	if target and target ~= "" and not TitanSettings.Players[target] then
		return false, "The selected Sync All profile no longer exists."
	end

	local previous = TitanSettings.ForkSyncAllProfile
	if not target or target == "" then
		TitanSettings.ForkSyncAllProfile = nil
	else
		TitanSettings.ForkSyncAllProfile = target
	end

	local ok, message = ApplyCurrentProfileNow("Sync All")
	if not ok then
		TitanSettings.ForkSyncAllProfile = previous
		TitanVariables_InitPlayerSettings()
		TitanPanel_ApplyProfileRuntime("Previous profile")
		return false, message
	end
	if not target or target == "" then
		return true, "Sync All cleared. Per-character settings and Sync relationships are preserved and applied immediately."
	end
	return true, "Sync All now uses " .. target .. ". Changes are applied immediately."
end

local function CountSelected()
	local n = 0
	for key, selected in pairs(exportSelection) do
		if selected and TitanSettings and TitanSettings.Players and TitanSettings.Players[key] then
			n = n + 1
		end
	end
	return n
end

local function BuildExport()
	if not TitanSettings or type(TitanSettings.Players) ~= "table" then
		PrintStatus("Titan profiles are not initialized yet.")
		return
	end

	local profiles = {}
	local count = 0
	for key, selected in pairs(exportSelection) do
		if selected and type(TitanSettings.Players[key]) == "table" then
			profiles[key] = SafeCopy(TitanSettings.Players[key])
			count = count + 1
		end
	end

	if count == 0 then
		PrintStatus("Select at least one profile to export.")
		return
	end

	local payload = {
		format = 1,
		addon = "TitanPanel_WotLK_ProfileExport",
		original_version = GetAddOnMetadata("Titan", "Version") or "",
		fork_version = GetAddOnMetadata("Titan", "X-Fork-Version") or "",
		created_by = "Sinus_Iridum",
		profiles = profiles,
	}

	local encoded, err = EncodeExport(payload)
	if not encoded then
		PrintStatus(err)
		return
	end
	exportText = encoded
	PrintStatus("Export created for " .. count .. " profile(s). Copy the text below and keep it somewhere safe.")
end

local function DoImport()
	local payload, err = DecodeImport(importText)
	if not payload then
		PrintStatus(err)
		return false
	end

	if not TitanSettings then TitanSettings = {} end
	if type(TitanSettings.Players) ~= "table" then TitanSettings.Players = {} end

	-- Validate and normalize every profile before writing anything. Older
	-- exports may omit Panel / Plugins, but malformed nested values are skipped.
	local accepted = {}
	local invalid = 0
	for key, profile in pairs(payload.profiles) do
		if type(key) ~= "string" or key == "" or string.len(key) > 200
		or not string.find(key, "@", 1, true) or type(profile) ~= "table" then
			invalid = invalid + 1
		else
			local copy = SafeCopy(profile)
			if type(copy) ~= "table" then
				invalid = invalid + 1
			else
				if copy.Panel == nil then copy.Panel = {} end
				if copy.Plugins == nil then copy.Plugins = {} end
				local valid = type(copy.Panel) == "table" and type(copy.Plugins) == "table"
				if valid then
					for _, field in ipairs({ "Buttons", "Location", "Rows" }) do
						if copy.Panel[field] ~= nil and type(copy.Panel[field]) ~= "table" then valid = false end
					end
				end
				if valid then
					for pluginId, settings in pairs(copy.Plugins) do
						if type(pluginId) ~= "string" or type(settings) ~= "table" then valid = false; break end
					end
				end
				if valid then accepted[key] = copy else invalid = invalid + 1 end
			end
		end
	end

	local activeKey = TitanSettings.ActiveProfile or CurrentProfileKey()
	local activeBackup = nil
	local activeWillBeReplaced = overwriteExisting
		and type(accepted[activeKey]) == "table"
		and type(TitanSettings.Players[activeKey]) == "table"
	if activeWillBeReplaced and InCombatLockdown and InCombatLockdown() then
		PrintStatus("The import includes the active profile. Leave combat before overwriting it; no profiles were changed.")
		return false
	end
	if activeWillBeReplaced then activeBackup = SafeCopy(TitanSettings.Players[activeKey]) end

	local added, replaced, skipped = 0, 0, 0
	for key, profile in pairs(accepted) do
		if TitanSettings.Players[key] and not overwriteExisting then
			skipped = skipped + 1
		else
			if TitanSettings.Players[key] then replaced = replaced + 1 else added = added + 1 end
			TitanSettings.Players[key] = profile
		end
	end

	if added + replaced == 0 then
		PrintStatus("Nothing was imported. Existing: " .. skipped .. ", invalid: " .. invalid .. ".")
		return false
	end

	local applyNote = ""
	if activeWillBeReplaced then
		TitanVariables_InitPlayerSettings()
		local applied, applyMessage = TitanPanel_ApplyProfileRuntime("Imported active profile")
		if applied then
			applyNote = " Active profile applied immediately."
		else
			-- Roll back only the active-profile replacement; unrelated imported
			-- profiles remain available. This prevents bad data from leaving the
			-- current Titan UI half-rebuilt.
			if type(activeBackup) == "table" then
				TitanSettings.Players[activeKey] = activeBackup
				if replaced > 0 then replaced = replaced - 1 end
				TitanVariables_InitPlayerSettings()
				TitanPanel_ApplyProfileRuntime("Previous profile")
				applyNote = " Active profile overwrite was rolled back because live refresh failed: " .. tostring(applyMessage)
			else
				applyNote = " Active profile was imported, but live refresh failed: " .. tostring(applyMessage) .. " Use /reload only as a fallback."
			end
		end
	end

	if TitanPanel_RefreshProfileOptions then TitanPanel_RefreshProfileOptions() end
	PrintStatus("Imported " .. (added + replaced) .. " profile(s): " .. added .. " new, " .. replaced .. " replaced, " .. skipped .. " skipped, " .. invalid .. " invalid." .. applyNote)
	return true
end

StaticPopupDialogs["TITAN_WOTLK_IMPORT_PROFILES"] = {
	text = "Import Titan Panel profiles?\n\nImported profile data is written into TitanSettings. Existing profiles are only replaced when 'Overwrite existing profiles' is enabled. If the currently active profile is replaced, Titan will rebuild its bars immediately without reloading the UI.",
	button1 = ACCEPT,
	button2 = CANCEL,
	OnAccept = function()
		DoImport()
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
}

local profileOptions = {
	name = "Profiles: Import / Export",
	type = "group",
	args = {
		intro = {
			order = 1, type = "description", width = "full",
			name = "Portable profile strings backported from modern Titan Panel. The export contains complete Titan profile data, including this fork's explicit double-bar row assignments.\n\nSelect one or more profiles, create an export, then copy the generated text. Importing does not replace an existing profile unless you explicitly enable overwrite. Replacing the active profile rebuilds Titan immediately without a UI reload.",
		},
		select_header = { order = 10, type = "header", name = "Profiles to export" },
		profiles = {
			order = 11, type = "multiselect", name = "", width = "full",
			values = GetProfileValues,
			get = function(info, key) return exportSelection[key] == true end,
			set = function(info, key, value) exportSelection[key] = value and true or nil end,
		},
		select_current = {
			order = 12, type = "execute", name = "Select Current",
			func = function()
				exportSelection = {}
				local key = CurrentProfileKey()
				if TitanSettings and TitanSettings.Players and TitanSettings.Players[key] then exportSelection[key] = true end
				PrintStatus("Selected current profile: " .. key)
			end,
		},
		select_all = {
			order = 13, type = "execute", name = "Select All",
			func = function()
				exportSelection = {}
				for key in pairs(GetProfileValues()) do exportSelection[key] = true end
				PrintStatus("Selected all available profiles (" .. CountSelected() .. ").")
			end,
		},
		clear = {
			order = 14, type = "execute", name = "Clear Selection",
			func = function() exportSelection = {}; PrintStatus("Export selection cleared.") end,
		},
		export_header = { order = 20, type = "header", name = "Export" },
		export_button = { order = 21, type = "execute", name = "Create Export", func = BuildExport },
		export_box = {
			order = 22, type = "input", name = "Export string", width = "full", multiline = 8,
			get = function() return exportText end,
			set = function(info, value) exportText = value or "" end,
		},
		import_header = { order = 30, type = "header", name = "Import" },
		import_box = {
			order = 31, type = "input", name = "Import string", width = "full", multiline = 8,
			get = function() return importText end,
			set = function(info, value) importText = value or "" end,
		},
		overwrite = {
			order = 32, type = "toggle", name = "Overwrite existing profiles",
			desc = "Off by default for safety. When disabled, imported profiles whose names already exist are skipped.",
			get = function() return overwriteExisting end,
			set = function(info, value) overwriteExisting = value and true or false end,
		},
		import_button = {
			order = 33, type = "execute", name = "Import Profiles",
			func = function()
				if importText == "" then PrintStatus("Paste an export string into the Import box first."); return end
				StaticPopup_Show("TITAN_WOTLK_IMPORT_PROFILES")
			end,
		},
		status_header = { order = 40, type = "header", name = "Status" },
		status = { order = 41, type = "description", width = "full", name = function() return statusText end },
	},
}

local syncOptions = {
	name = "Profiles: Sync",
	type = "group",
	args = {
		intro = {
			order = 1, type = "description", width = "full",
			name = "Backported Sync / Sync All behavior. Sync links this character to another Titan profile so future Titan changes are written directly to that shared profile. Sync All makes every character, including newly seen characters, use one shared profile. Your characters' own unsynced profile data is preserved and returns when Sync is cleared. Switching or clearing either relationship is applied immediately without reloading the UI.",
		},
		statusHeader = { order = 5, type = "header", name = "Current state" },
		status = {
			order = 6, type = "description", width = "full",
			name = function()
				local c = CurrentProfileKey()
				local one = CurrentSyncTarget() or "None"
				local all = CurrentSyncAllTarget() or "None"
				local active = EffectiveProfileKey()
				return "Character: " .. c .. "\nSync: " .. one .. "\nSync All: " .. all .. "\nEffective profile: " .. active .. "\n\nSync All takes precedence while enabled; clearing it reveals any per-character Sync that was already configured."
			end,
		},
		oneHeader = { order = 10, type = "header", name = "Sync this character" },
		oneTarget = {
			order = 11, type = "select", name = "Profile",
			values = GetSyncValues,
			get = function() return syncTarget or CurrentSyncTarget() end,
			set = function(_, v) syncTarget = v end,
		},
		oneApply = {
			order = 12, type = "execute", name = "Sync This Character",
			disabled = function() return (InCombatLockdown and InCombatLockdown()) or not (syncTarget or CurrentSyncTarget()) end,
			func = function()
				local target = syncTarget or CurrentSyncTarget()
				local ok, msg = SetCharacterSync(target)
				PrintStatus(msg)
			end,
		},
		oneClear = {
			order = 13, type = "execute", name = "Clear Character Sync",
			disabled = function() return (InCombatLockdown and InCombatLockdown()) or CurrentSyncTarget() == nil end,
			func = function()
				local ok, msg = SetCharacterSync(nil)
				syncTarget = nil
				PrintStatus(msg)
			end,
		},
		allHeader = { order = 20, type = "header", name = "Sync All characters" },
		allTarget = {
			order = 21, type = "select", name = "Shared profile",
			values = GetProfileValues,
			get = function() return syncAllTarget or CurrentSyncAllTarget() end,
			set = function(_, v) syncAllTarget = v end,
		},
		allApply = {
			order = 22, type = "execute", name = "Sync All",
			disabled = function() return (InCombatLockdown and InCombatLockdown()) or not (syncAllTarget or CurrentSyncAllTarget()) end,
			func = function()
				local target = syncAllTarget or CurrentSyncAllTarget()
				local ok, msg = SetSyncAll(target)
				PrintStatus(msg)
			end,
		},
		allClear = {
			order = 23, type = "execute", name = "Clear Sync All",
			disabled = function() return (InCombatLockdown and InCombatLockdown()) or CurrentSyncAllTarget() == nil end,
			func = function()
				local ok, msg = SetSyncAll(nil)
				syncAllTarget = nil
				PrintStatus(msg)
			end,
		},
	},
}

local helpOptions = {
	name = "Fork Help",
	type = "group",
	args = {
		about = {
			order = 1, type = "description", width = "full",
			name = "Titan Panel WotLK fork\nMaintainer: Sinus_Iridum\n\nThis fork keeps Titan Panel 4.3.8.30300 as the compatibility-facing base and backports selected newer Titan features without replacing the original Version metadata.",
		},
		rows = {
			order = 10, type = "description", width = "full",
			name = "Explicit double-bar rows\nPlugins on a double top/bottom bar remember whether they belong to the Main or Double row. Removing another plugin no longer makes the remaining plugins alternate into different rows. Use the plugin configuration page to choose Main row or Double row directly.",
		},
		profiles = {
			order = 20, type = "description", width = "full",
			name = "Profiles\nImport / Export creates portable compressed profile strings. Profiles: Sync provides persistent Sync and Sync All relationships without overwriting the character's own stored settings. Saving, loading, importing, changing Sync, and resetting now apply live without a routine UI reload.",
		},
		bars = {
			order = 25, type = "description", width = "full",
			name = "Destinations and Short Bars\nPlugin configuration now exposes exact Top 1 / Top 2 / Bottom 1 / Bottom 2 destinations plus ten floating Short Bars. Short Bars are configured under Titan Panel > Short Bars and can be SHIFT-dragged by their empty background.",
		},
		compat = {
			order = 30, type = "description", width = "full",
			name = "Compatibility\nThe original ## Version and ## Interface fields remain unchanged. Fork releases are tracked separately with X-Fork-Version metadata.",
		},
	},
}

local changesOptions = {
	name = "Recent Changes",
	type = "group",
	args = {
		changes = {
			order = 1, type = "description", width = "full",
			name = "v1.04.000\n- Added live profile application for Save, Load, Import, Sync, Sync All, and Reset; routine profile operations no longer require /reload.\n- Added guarded profile refresh, profile-list rebuilding, and active-profile import handling.\n\nv1.03.000\n- Added persistent Profile Sync and Sync All.\n- Added ten movable / resizable Short Bars with exact plugin destinations.\n- Added tooltip hide delay and modern WotLK plugin backports (Post, UI, Alts).\n- Added Repair gray-item selling controls.\n- Kept the v1.01 explicit-row model as the compatibility layer for Top 2 / Bottom 2.\n\nv1.02.000\n- Backported portable profile Import / Export using AceSerializer and LibDeflate.\n- Added safe collision handling; existing profiles are not overwritten by default.\n- Added in-game Fork Help and Recent Changes pages.\n- Preserves explicit double-bar row data in exported profiles.\n\nv1.01.000\n- Added explicit persistent Main / Double row assignment for double bars.\n- Existing profiles migrate their old alternating layout once, then remain stable.\n\nv1.00.000\n- Hardened plugin ordering and drag/drop behavior.\n- Added protection for the empty AceLocale lookup warning seen during plugin registration.",
		},
	},
}

AceConfig:RegisterOptionsTable("Titan Panel Fork Profiles", profileOptions)
AceConfig:RegisterOptionsTable("Titan Panel Fork Sync", syncOptions)
AceConfig:RegisterOptionsTable("Titan Panel Fork Help", helpOptions)
AceConfig:RegisterOptionsTable("Titan Panel Fork Changes", changesOptions)
AceConfigDialog:AddToBlizOptions("Titan Panel Fork Profiles", "Profiles: Import / Export", "Titan Panel")
AceConfigDialog:AddToBlizOptions("Titan Panel Fork Sync", "Profiles: Sync", "Titan Panel")
AceConfigDialog:AddToBlizOptions("Titan Panel Fork Help", "Fork Help", "Titan Panel")
AceConfigDialog:AddToBlizOptions("Titan Panel Fork Changes", "Recent Changes", "Titan Panel")
