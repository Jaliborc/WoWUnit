local ADDON = ...
local ADDON_ICON = C_AddOns.GetAddOnMetadata(ADDON, 'IconAtlas')
local COLLAPSE_TEXTURE = 'Interface\\Buttons\\UI-%sButton-Up'
local ISSUE_ICON = 'perks-dropdown-clear'
local NUM_VISIBLE_BUTTONS = 16
local STATUSES = {'Idle', 'Passed', 'Mixed', 'Failed'}
local COLORS = {
	GRAY_FONT_COLOR,
	GREEN_FONT_COLOR,
	YELLOW_FONT_COLOR,
	RED_FONT_COLOR
}


--[[ Startup ]]--

function WoWUnit:OnEvent(event)
	if event == 'PLAYER_LOGIN' then
		self:OnLoad()
	end

	C_Timer.NewTicker(0.1, function()
		self:RunTests(event)
		if self:IsShown() then
			self:UpdateList()
		end

		self:UpdateStatus()
	end, 5)
end

function WoWUnit:OnLoad()
	WoWUnit_SV = WoWUnit_SV or {}
	tinsert(UISpecialFrames, 'WoWUnit')

	local view = CreateScrollBoxListLinearView(0, 0, 0, 0, 2)
	view:SetElementExtent(24)
	view:SetElementInitializer('WoWUnitButtonTemplate', self.InitButton)

	ScrollUtil.InitScrollBoxListWithScrollBar(self.Scroll, self.ScrollBar, view)
	ScrollUtil.RegisterAlternateRowBehavior(self.Scroll, function(button, alternate)
		button.Stripe:SetShown(alternate and not button.entry.children)
	end)

	self.numLogs = 0
	self.MinimapButton:OnLoad()
	self.MinimapButton:SetStatus(ADDON_ICON, 0, GRAY_FONT_COLOR)
	self.CloseButton:HookScript('OnEnter', function() PlaySound(286132) end)
	self:HookScript('OnShow', self.OnShow)
	self.OnLoad = nop

	if AddonCompartmentFrame then
		AddonCompartmentFrame:RegisterAddon {
			icon = ADDON_ICON,
			text = 'WoWUnit', keepShownOnClick = true, notCheckable = true,
			func = function() WoWUnit:SetShown(not WoWUnit:IsShown()) end
		}
	end
end

--[[ Interaction ]]--

function WoWUnit:OnShow()
	self:SortRegistry()
	self:UpdateList()
	self:UpdateStatus()
end

function WoWUnit:OnClick(entry)
	if entry.children then
		local collapsed = not WoWUnit_SV[entry.name]
		WoWUnit_SV[entry.name] = collapsed or nil
		PlaySound(collapsed and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		self:UpdateList()

	elseif #entry.errors > 0 then
		if not entry.log then
			self.numLogs = self.numLogs + 1
			entry.log = CreateFrame('Frame', 'WoWUnitLog' .. self.numLogs, UIParent, 'WoWUnitLogTemplate')
		end

		entry.log.Content:SetText(entry.errors[1])
		entry.log:Raise()
		entry.log:Show()

		self.SetPanelTitle(entry.log, entry.name)
		PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
	end
end


--[[ Registry ]]--

function WoWUnit:SortRegistry()
	sort(self.children)
	for _, group in ipairs(self.children) do
		sort(group.children)
	end
end

function WoWUnit:ListRegistry()
	local entries = {}
	for _, group in ipairs(self.children) do
		tinsert(entries, group)
		if not WoWUnit_SV[group.name] then
			for _, test in ipairs(group.children) do
				tinsert(entries, test)
			end
		end
	end

	return entries
end


--[[ Update ]]--

function WoWUnit:UpdateStatus()
	local status, passed, completed = 1, 0, 0
	for _, group in ipairs(self.children) do
		for _, test in ipairs(group.children) do
			local result = test:Status()

			status = math.max(status, result)
			completed = completed + (result >= 2 and 1 or 0)
			passed    = passed    + (result == 2 and 1 or 0)
		end
	end

	local percent = completed > 0 and math.floor(passed * 100 / completed + 0.5) or 0
	local allPassed = completed > 0 and passed == completed
	local atlas = allPassed and ADDON_ICON or ISSUE_ICON

	self:SetPanelTitle(('|A:%s:14:14|a Unit Tests'):format(atlas))
	self.MinimapButton:SetStatus(atlas, allPassed and 100 or math.min(percent, 99), COLORS[status])
end

function WoWUnit:UpdateList()
	local entries = self:ListRegistry()
	local previous = self.entries
	local changed = not previous or #entries ~= #previous
	if not changed then
		for i, entry in ipairs(entries) do
			if entry ~= previous[i] then
				changed = true
				break
			end
		end
	end

	if changed then
		self.entries = entries
		self.Scroll:SetDataProvider(CreateDataProvider(entries), ScrollBoxConstants.RetainScrollPosition)
		self.Empty:SetShown(#entries == 0)
	else
		self.Scroll:ForEachFrame(self.UpdateButton)
	end
end


--[[ Children ]]--

function WoWUnit.InitButton(button, entry)
	local isHeader = entry.children ~= nil
	button.Name:SetFontObject(isHeader and GameFontNormal or GameFontHighlightSmall)
	button.Name:SetPoint('LEFT', isHeader and 25 or 36, 0)
	button.Name:SetJustifyH('LEFT')
	button.Name:SetText(entry.name)
	button.GroupBackground:SetShown(isHeader)
	button.Collapse:SetShown(isHeader)
	button.entry = entry

	WoWUnit.UpdateButton(button)
end

function WoWUnit.UpdateButton(button)
	local entry = button.entry
	local status, count = entry:Status()
	local color = COLORS[status]
	local label = STATUSES[status]

	button.Bar:SetStatusBarColor(color.r * 0.28, color.g * 0.28, color.b * 0.28)
	button.Bar.Text:SetText(entry.children and status == 4 and ('%d %s'):format(count, label) or label)

	if entry.children then
		button.Collapse:SetTexture(COLLAPSE_TEXTURE:format(WoWUnit_SV[entry.name] and 'Plus' or 'Minus'))
	end
end

function WoWUnit.SetPanelTitle(frame, title)
	if frame.SetTitle then
		frame:SetTitle(title)
	else
		frame.TitleText:SetText(title)
	end
end


--[[ Run ]]--

dump = DevTools_Dump
WoWUnit:RegisterEvent('PLAYER_LOGIN')
WoWUnit:SetScript('OnEvent', WoWUnit.OnEvent)