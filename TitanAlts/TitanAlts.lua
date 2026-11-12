-- Titan Alts WotLK backport for the Titan Panel 4.3.8 based fork.
-- Uses only APIs available on the 3.3.5 client and keeps its own small DB.

local TITAN_ALTS_ID = "Alts"
local ARTWORK = "Interface\\AddOns\\TitanAlts\\Artwork\\"

local function RealmName()
    if GetRealmName then return GetRealmName() or "Unknown" end
    return GetCVar("realmName") or "Unknown"
end

local function PlayerKey()
    return (UnitName("player") or "Unknown") .. "@" .. RealmName()
end

local function EnsureDB()
    TitanAltsData = TitanAltsData or {}
    return TitanAltsData
end

local function MoneyText(copper)
    copper = tonumber(copper) or 0
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local coin = copper % 100
    return string.format("%dg %02ds %02dc", gold, silver, coin)
end

local function LastSeenText(ts)
    if not ts or ts <= 0 then return "Unknown" end
    local age = math.max(0, time() - ts)
    if age < 60 then return "now" end
    if age < 3600 then return math.floor(age / 60) .. "m" end
    if age < 86400 then return math.floor(age / 3600) .. "h" end
    return math.floor(age / 86400) .. "d"
end

local function AverageEquippedItemLevel()
    local total, count = 0, 0
    -- Equipment slots 1-18. Shirt (4) is cosmetic and is ignored.
    for slot = 1, 18 do
        if slot ~= 4 then
            local link = GetInventoryItemLink("player", slot)
            if link then
                local _, _, _, itemLevel = GetItemInfo(link)
                if itemLevel and itemLevel > 0 then
                    total = total + itemLevel
                    count = count + 1
                end
            end
        end
    end
    if count == 0 then return 0 end
    return math.floor((total / count) + 0.5)
end

local function CurrentSyncLabel(key)
    if not TitanSettings then return "-" end
    if TitanSettings.ForkSyncAllProfile and TitanSettings.Players and TitanSettings.Players[TitanSettings.ForkSyncAllProfile] then
        return "All -> " .. TitanSettings.ForkSyncAllProfile
    end
    if TitanSettings.ForkProfileSync and TitanSettings.ForkProfileSync[key]
    and TitanSettings.Players and TitanSettings.Players[TitanSettings.ForkProfileSync[key]] then
        return TitanSettings.ForkProfileSync[key]
    end
    return "-"
end

local function Snapshot()
    local db = EnsureDB()
    local key = PlayerKey()
    local className, classFile = UnitClass("player")
    local faction = UnitFactionGroup("player") or "Neutral"
    local xp, xpMax = UnitXP("player") or 0, UnitXPMax("player") or 0
    local rested = GetXPExhaustion and GetXPExhaustion() or 0
    db[key] = db[key] or {}
    local d = db[key]
    d.name = UnitName("player") or "Unknown"
    d.realm = RealmName()
    d.class = classFile or className or ""
    d.className = className or ""
    d.faction = faction
    d.level = UnitLevel("player") or 0
    d.money = GetMoney() or 0
    d.zone = GetZoneText() or ""
    d.subZone = GetSubZoneText() or ""
    d.xp = xp
    d.xpMax = xpMax
    d.rested = rested or 0
    d.itemLevel = AverageEquippedItemLevel()
    d.lastSeen = time()
    d.sync = CurrentSyncLabel(key)
    TitanPanelButton_UpdateButton(TITAN_ALTS_ID)
end

local function ClassColor(d, text)
    if not TitanGetVar(TITAN_ALTS_ID, "UseClassColors") then return text end
    local c = d and d.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[d.class]
    if not c then return text end
    return string.format("|cff%02x%02x%02x%s|r", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5), text)
end

local function SortedKeys()
    local out = {}
    local realm = RealmName()
    for key, d in pairs(EnsureDB()) do
        if type(d) == "table" and (TitanGetVar(TITAN_ALTS_ID, "ShowAllRealms") or d.realm == realm) then
            table.insert(out, key)
        end
    end
    table.sort(out, function(a, b)
        local da, db = TitanAltsData[a], TitanAltsData[b]
        if (da.realm or "") ~= (db.realm or "") then return (da.realm or "") < (db.realm or "") end
        if (da.level or 0) ~= (db.level or 0) then return (da.level or 0) > (db.level or 0) end
        return (da.name or a) < (db.name or b)
    end)
    return out
end

function TitanPanelAltsButton_OnLoad(self)
    EnsureDB()
    self.registry = {
        id = TITAN_ALTS_ID,
        category = "Built-ins",
        version = TITAN_VERSION,
        menuText = "Alts",
        buttonTextFunction = "TitanPanelAltsButton_GetButtonText",
        tooltipTitle = "Characters / Alts",
        tooltipTextFunction = "TitanPanelAltsButton_GetTooltipText",
        icon = ARTWORK .. "Alts",
        iconWidth = 16,
        controlVariables = {
            ShowIcon = true,
            ShowLabelText = true,
            ShowRegularText = false,
            ShowColoredText = false,
            DisplayOnRightSide = true,
        },
        savedVariables = {
            ShowIcon = 1,
            ShowLabelText = 1,
            DisplayOnRightSide = false,
            ShowAllRealms = false,
            UseClassColors = true,
            ShowItemLevel = true,
        },
    }
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:RegisterEvent("PLAYER_MONEY")
    self:RegisterEvent("PLAYER_LEVEL_UP")
    self:RegisterEvent("PLAYER_XP_UPDATE")
    self:RegisterEvent("UPDATE_EXHAUSTION")
    self:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    self:RegisterEvent("ZONE_CHANGED")
    self:RegisterEvent("UNIT_INVENTORY_CHANGED")
end

function TitanPanelAltsButton_OnEvent(self, event, arg1)
    if event ~= "UNIT_INVENTORY_CHANGED" or arg1 == "player" then Snapshot() end
end

function TitanPanelAltsButton_GetButtonText()
    local count = table.getn(SortedKeys())
    return "Alts: ", TitanUtils_GetHighlightText(tostring(count))
end

function TitanPanelAltsButton_GetTooltipText()
    Snapshot()
    local keys = SortedKeys()
    local current = PlayerKey()
    local out = ""
    if table.getn(keys) == 0 then
        return "No character snapshots have been recorded yet."
    end
    for _, key in ipairs(keys) do
        local d = TitanAltsData[key]
        local name = ClassColor(d, d.name or key)
        if key == current then name = name .. TitanUtils_GetGreenText(" *") end
        local zone = d.zone or ""
        if d.subZone and d.subZone ~= "" and d.subZone ~= zone then zone = zone .. " / " .. d.subZone end
        local xpText = "-"
        if (d.level or 0) < 80 and (d.xpMax or 0) > 0 then
            xpText = string.format("%.1f%%", ((d.xp or 0) / d.xpMax) * 100)
        end
        out = out .. name .. "  L" .. tostring(d.level or "?")
        if TitanGetVar(TITAN_ALTS_ID, "ShowItemLevel") and (d.itemLevel or 0) > 0 then
            out = out .. "  i" .. tostring(d.itemLevel)
        end
        out = out .. "\n"
        out = out .. "  " .. (d.realm or "") .. "\t" .. MoneyText(d.money) .. "\n"
        out = out .. "  " .. zone .. "\tXP " .. xpText .. "\n"
        if d.sync and d.sync ~= "-" then out = out .. "  Titan Sync: " .. d.sync .. "\n" end
        local seen = LastSeenText(d.lastSeen)
        out = out .. "  Seen: " .. seen .. (seen == "now" and "" or " ago") .. "\n"
    end
    out = out .. "\n" .. TitanUtils_GetGreenText("* current character. Data updates while each character is logged in.")
    return out
end

function TitanPanelRightClickMenu_PrepareAltsMenu()
    TitanPanelRightClickMenu_AddTitle("Alts")
    local info = {}
    info.text = "Show all realms"
    info.func = function() TitanToggleVar(TITAN_ALTS_ID, "ShowAllRealms"); TitanPanelButton_UpdateButton(TITAN_ALTS_ID) end
    info.checked = TitanGetVar(TITAN_ALTS_ID, "ShowAllRealms")
    info.keepShownOnClick = 1
    UIDropDownMenu_AddButton(info)

    info = {}
    info.text = "Use class colors"
    info.func = function() TitanToggleVar(TITAN_ALTS_ID, "UseClassColors") end
    info.checked = TitanGetVar(TITAN_ALTS_ID, "UseClassColors")
    info.keepShownOnClick = 1
    UIDropDownMenu_AddButton(info)

    info = {}
    info.text = "Show equipped item level"
    info.func = function() TitanToggleVar(TITAN_ALTS_ID, "ShowItemLevel") end
    info.checked = TitanGetVar(TITAN_ALTS_ID, "ShowItemLevel")
    info.keepShownOnClick = 1
    UIDropDownMenu_AddButton(info)

    TitanPanelRightClickMenu_AddSpacer()
    TitanPanelRightClickMenu_AddToggleIcon(TITAN_ALTS_ID)
    TitanPanelRightClickMenu_AddToggleLabelText(TITAN_ALTS_ID)
    TitanPanelRightClickMenu_AddSpacer()
    TitanPanelRightClickMenu_AddCommand("Hide", TITAN_ALTS_ID, TITAN_PANEL_MENU_FUNC_HIDE)
end
