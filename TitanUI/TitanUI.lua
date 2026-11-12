-- Titan UI WotLK backport for Titan Panel 4.3.8 based fork.
-- Provides Reload UI, Titan configuration shortcuts, diagnostics and a small
-- user-maintained slash-command launcher without modern Blizzard Menu APIs.

local TITAN_UI_ID = "UI"
local ARTWORK = "Interface\\AddOns\\TitanUI\\Artwork\\TitanReload"

local function EnsureCommands()
    if type(TitanUI_User_Slash) ~= "table" then
        TitanUI_User_Slash = {
            { command = "reload", notes = "Reload WoW UI", show = true },
            { command = "titanpanel reset", notes = "Reset Titan Panel", show = true },
        }
    end
    return TitanUI_User_Slash
end

local function CleanCommand(text)
    text = tostring(text or "")
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    text = string.gsub(text, "^/+", "")
    return text
end

local function RunSlash(command)
    command = CleanCommand(command)
    if command == "" then return end
    local edit = ChatFrame1EditBox or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
    if edit then
        edit:SetText("/" .. command)
        ChatEdit_SendText(edit, 0)
    else
        DEFAULT_CHAT_FRAME:AddMessage("|cffffd700Titan UI|r: Unable to find the chat edit box.")
    end
end

local function OpenTitanConfig()
    if InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory("Titan Panel")
        InterfaceOptionsFrame_OpenToCategory("Titan Panel")
    elseif LibStub then
        local dlg = LibStub("AceConfigDialog-3.0", true)
        if dlg then dlg:Open("Titan Panel Bars") end
    end
end

local function PrintEnabledAddOns()
    local names = {}
    for i = 1, GetNumAddOns() do
        local name, title, _, enabled = GetAddOnInfo(i)
        if enabled then table.insert(names, title or name or ("#" .. i)) end
    end
    table.sort(names)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd700Titan UI|r: Enabled addons (" .. table.getn(names) .. ")")
    local line = ""
    for _, name in ipairs(names) do
        local add = (line == "" and "" or ", ") .. name
        if string.len(line) + string.len(add) > 180 then
            DEFAULT_CHAT_FRAME:AddMessage(line)
            line = name
        else
            line = line .. add
        end
    end
    if line ~= "" then DEFAULT_CHAT_FRAME:AddMessage(line) end
end

local function PrintBindings()
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd700Titan UI|r: Bound keys")
    local shown = 0
    for i = 1, GetNumBindings() do
        local command, category, key1, key2 = GetBinding(i)
        if command and (key1 or key2) then
            local text = tostring(command) .. ": " .. tostring(key1 or "")
            if key2 then text = text .. ", " .. tostring(key2) end
            DEFAULT_CHAT_FRAME:AddMessage(text)
            shown = shown + 1
        end
    end
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd700Titan UI|r: " .. shown .. " bound commands shown.")
end

local function PrintCommands()
    local cmds = EnsureCommands()
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd700Titan UI|r commands:")
    DEFAULT_CHAT_FRAME:AddMessage("/titanui add command | description")
    DEFAULT_CHAT_FRAME:AddMessage("/titanui del number")
    DEFAULT_CHAT_FRAME:AddMessage("/titanui list   /titanui addons   /titanui binds   /titanui config   /titanui reload")
    for i, entry in ipairs(cmds) do
        DEFAULT_CHAT_FRAME:AddMessage(i .. ". /" .. tostring(entry.command or "") .. " - " .. tostring(entry.notes or ""))
    end
end

local function SlashHandler(msg)
    msg = tostring(msg or "")
    local cmd, rest = string.match(msg, "^(%S+)%s*(.-)%s*$")
    cmd = string.lower(cmd or "")
    if cmd == "reload" then
        ReloadUI()
    elseif cmd == "config" then
        OpenTitanConfig()
    elseif cmd == "addons" then
        PrintEnabledAddOns()
    elseif cmd == "binds" then
        PrintBindings()
    elseif cmd == "list" or cmd == "" then
        PrintCommands()
    elseif cmd == "add" then
        local raw, notes = string.match(rest or "", "^(.-)%s*|%s*(.*)$")
        raw = CleanCommand(raw or rest)
        if raw == "" then
            DEFAULT_CHAT_FRAME:AddMessage("|cffffd700Titan UI|r: Usage: /titanui add command | description")
            return
        end
        table.insert(EnsureCommands(), { command = raw, notes = notes ~= "" and notes or "Custom command", show = true })
        DEFAULT_CHAT_FRAME:AddMessage("|cffffd700Titan UI|r: Added /" .. raw)
    elseif cmd == "del" then
        local n = tonumber(rest)
        if n and EnsureCommands()[n] then
            local old = table.remove(EnsureCommands(), n)
            DEFAULT_CHAT_FRAME:AddMessage("|cffffd700Titan UI|r: Removed /" .. tostring(old.command or ""))
        else
            DEFAULT_CHAT_FRAME:AddMessage("|cffffd700Titan UI|r: Unknown command number. Use /titanui list.")
        end
    else
        DEFAULT_CHAT_FRAME:AddMessage("|cffffd700Titan UI|r: Unknown option. Use /titanui list.")
    end
end

function TitanPanelUIButton_OnLoad(self)
    EnsureCommands()
    self.registry = {
        id = TITAN_UI_ID,
        category = "Built-ins",
        version = TITAN_VERSION,
        menuText = "UI",
        buttonTextFunction = "TitanPanelUIButton_GetButtonText",
        tooltipTitle = "Titan UI",
        tooltipTextFunction = "TitanPanelUIButton_GetTooltipText",
        icon = ARTWORK,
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
            DisplayOnRightSide = true,
        },
    }
    SLASH_TITANUIWOTLK1 = "/titanui"
    SlashCmdList["TITANUIWOTLK"] = SlashHandler
end

function TitanPanelUIButton_GetButtonText()
    return "UI"
end

function TitanPanelUIButton_GetTooltipText()
    local realm = GetRealmName and GetRealmName() or GetCVar("realmName") or "Unknown"
    return "Server\t" .. TitanUtils_GetHighlightText(realm) .. "\n\n"
        .. TitanUtils_GetGreenText("Left Click: Reload UI") .. "\n"
        .. TitanUtils_GetGreenText("Shift + Left Click: Open Titan configuration") .. "\n"
        .. TitanUtils_GetGreenText("Right Click: Utilities and custom commands") .. "\n\n"
        .. "Slash management: /titanui list"
end

function TitanPanelUIButton_OnClick(self, button)
    if button == "LeftButton" then
        if IsShiftKeyDown() then OpenTitanConfig() else ReloadUI() end
    else
        TitanPanelButton_OnClick(self, button)
    end
end

function TitanPanelRightClickMenu_PrepareUIMenu()
    local level = UIDROPDOWNMENU_MENU_LEVEL or 1
    if level == 2 and UIDROPDOWNMENU_MENU_VALUE == "TitanUICustom" then
        TitanPanelRightClickMenu_AddTitle("Custom Commands", 2)
        for i, entry in ipairs(EnsureCommands()) do
            if entry.show ~= false and entry.command and entry.command ~= "" then
                local info = {}
                info.text = "/" .. entry.command .. ((entry.notes and entry.notes ~= "") and (" - " .. entry.notes) or "")
                info.func = function() RunSlash(entry.command) end
                UIDropDownMenu_AddButton(info, 2)
            end
        end
        return
    end

    TitanPanelRightClickMenu_AddTitle("Titan UI")
    local info = {}
    info.text = "Reload UI"
    info.func = ReloadUI
    UIDropDownMenu_AddButton(info)

    info = {}
    info.text = "Open Titan configuration"
    info.func = OpenTitanConfig
    UIDropDownMenu_AddButton(info)

    info = {}
    info.text = "Print enabled addons"
    info.func = PrintEnabledAddOns
    UIDropDownMenu_AddButton(info)

    info = {}
    info.text = "Print bound keys"
    info.func = PrintBindings
    UIDropDownMenu_AddButton(info)

    info = {}
    info.text = "Custom slash commands"
    info.hasArrow = 1
    info.value = "TitanUICustom"
    UIDropDownMenu_AddButton(info)

    TitanPanelRightClickMenu_AddSpacer()
    TitanPanelRightClickMenu_AddToggleIcon(TITAN_UI_ID)
    TitanPanelRightClickMenu_AddToggleLabelText(TITAN_UI_ID)
    TitanPanelRightClickMenu_AddSpacer()
    TitanPanelRightClickMenu_AddCommand("Hide", TITAN_UI_ID, TITAN_PANEL_MENU_FUNC_HIDE)
end
