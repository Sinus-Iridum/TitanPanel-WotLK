-- Titan Post WotLK backport for Titan Panel 4.3.8 based fork.
local TITAN_POST_ID = "Post"
local SECONDS_PER_DAY = 86400
local expiryWarnDays = 7

local function PlayerKey()
	return (UnitName("player") or "Unknown") .. "@" .. (GetCVar("realmName") or "Unknown")
end

local function EnsureDB()
	TitanPostData = TitanPostData or {}
	return TitanPostData
end

local function ScanMailbox()
	local db = EnsureDB()
	local key = PlayerKey()
	local numItems, totalItems = GetInboxNumItems()
	numItems = numItems or 0
	totalItems = totalItems or numItems
	local read = 0
	local earliest = nil
	for i = 1, numItems do
		local _, _, _, _, _, _, daysLeft, _, wasRead = GetInboxHeaderInfo(i)
		if wasRead then read = read + 1 end
		if daysLeft then
			local expires = time() + (daysLeft * SECONDS_PER_DAY)
			if not earliest or expires < earliest then earliest = expires end
		end
	end
	db[key] = db[key] or {}
	local d = db[key]
	d.name = UnitName("player") or key
	d.realm = GetCVar("realmName") or ""
	d.total = totalItems
	d.read = read
	d.unread = math.max(0, totalItems - read)
	d.nextExpiry = earliest or 0
	d.lastUpdate = time()
	TitanPanelButton_UpdateButton(TITAN_POST_ID)
end

local function FormatAge(ts)
	if not ts or ts == 0 then return "Never" end
	local delta = math.max(0, time() - ts)
	if delta < 3600 then return math.floor(delta / 60) .. "m ago" end
	if delta < SECONDS_PER_DAY then return math.floor(delta / 3600) .. "h ago" end
	return math.floor(delta / SECONDS_PER_DAY) .. "d ago"
end

local function DaysRemaining(ts)
	if not ts or ts == 0 then return nil end
	return math.floor((ts - time()) / SECONDS_PER_DAY)
end

function TitanPanelPostButton_OnLoad(self)
	EnsureDB()
	self.registry = {
		id = TITAN_POST_ID,
		category = "Built-ins",
		version = TITAN_VERSION,
		menuText = "Post",
		buttonTextFunction = "TitanPanelPostButton_GetButtonText",
		tooltipTitle = "Mail",
		tooltipTextFunction = "TitanPanelPostButton_GetTooltipText",
		icon = "Interface\\AddOns\\TitanPost\\artwork\\Mail",
		iconWidth = 16,
		controlVariables = {
			ShowIcon = true,
			ShowLabelText = true,
			ShowRegularText = false,
			ShowColoredText = true,
			DisplayOnRightSide = true,
		},
		savedVariables = {
			ShowIcon = 1,
			ShowLabelText = 1,
			ShowColoredText = 1,
			DisplayOnRightSide = false,
			ShowAllRealms = false,
		},
	}
	self:RegisterEvent("PLAYER_ENTERING_WORLD")
	self:RegisterEvent("MAIL_SHOW")
	self:RegisterEvent("MAIL_INBOX_UPDATE")
	self:RegisterEvent("MAIL_CLOSED")
	self:RegisterEvent("UPDATE_PENDING_MAIL")
end

function TitanPanelPostButton_OnEvent(self, event)
	if event == "MAIL_SHOW" or event == "MAIL_INBOX_UPDATE" then
		ScanMailbox()
	else
		TitanPanelButton_UpdateButton(TITAN_POST_ID)
	end
end

function TitanPanelPostButton_GetButtonText()
	local d = EnsureDB()[PlayerKey()]
	local text
	if d and d.lastUpdate and d.lastUpdate > 0 then
		text = tostring(d.read or 0) .. "/" .. tostring(d.total or 0)
	else
		text = "N/A"
	end
	if HasNewMail and HasNewMail() then text = text .. " +" end
	if d and d.nextExpiry and d.nextExpiry > 0 then
		local days = DaysRemaining(d.nextExpiry)
		if days and days <= expiryWarnDays and days >= 0 then text = text .. " !" end
	end
	return "Mail: ", text
end

function TitanPanelPostButton_GetTooltipText()
	local db = EnsureDB()
	local currentRealm = GetCVar("realmName") or ""
	local out = TitanUtils_GetGoldText("Tracked mail") .. "\n"
	local keys = {}
	for key, d in pairs(db) do
		if TitanGetVar(TITAN_POST_ID, "ShowAllRealms") or d.realm == currentRealm then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	if table.getn(keys) == 0 then
		out = out .. "Open a mailbox once to record mail information.\n"
	else
		for _, key in ipairs(keys) do
			local d = db[key]
			local counts = tostring(d.read or 0) .. "/" .. tostring(d.total or 0)
			local expiry = ""
			local days = DaysRemaining(d.nextExpiry)
			if days and days >= 0 then
				expiry = "  expires in " .. days .. "d"
			end
			out = out .. TitanUtils_GetHighlightText(key) .. "\t" .. counts .. expiry .. "\n"
			out = out .. "  last mailbox: " .. FormatAge(d.lastUpdate) .. "\n"
		end
	end
	out = out .. "\n" .. TitanUtils_GetGreenText("Counts update when that character opens a mailbox.")
	return out
end

function TitanPanelRightClickMenu_PreparePostMenu()
	TitanPanelRightClickMenu_AddTitle("Post")
	local info = {}
	info.text = "Show characters from all realms"
	info.func = function() TitanToggleVar(TITAN_POST_ID, "ShowAllRealms") end
	info.checked = TitanGetVar(TITAN_POST_ID, "ShowAllRealms")
	info.keepShownOnClick = 1
	UIDropDownMenu_AddButton(info)
	TitanPanelRightClickMenu_AddSpacer()
	TitanPanelRightClickMenu_AddToggleIcon(TITAN_POST_ID)
	TitanPanelRightClickMenu_AddToggleLabelText(TITAN_POST_ID)
	TitanPanelRightClickMenu_AddToggleColoredText(TITAN_POST_ID)
	TitanPanelRightClickMenu_AddSpacer()
	TitanPanelRightClickMenu_AddCommand("Hide", TITAN_POST_ID, TITAN_PANEL_MENU_FUNC_HIDE)
end
