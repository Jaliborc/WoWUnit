local ADDON = ...
local ADDON_ICON = C_AddOns.GetAddOnMetadata(ADDON, 'IconAtlas')
local ISSUE_ICON = 'perks-dropdown-clear'
local STATUSES = {'Idle', 'Passed', 'Mixed', 'Failed'}
local SUMMARY_ORDER = {2, 3, 4, 1}
local RESULT_COLORS = {
	{0.65, 0.69, 0.75},
	{0.46, 0.86, 0.68},
	{0.99, 0.77, 0.41},
	{1.00, 0.55, 0.52}
}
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

	local view = CreateScrollBoxListLinearView(0, 4, 0, 0, 1)
	view:SetElementExtentCalculator(function(_, entry)
		return entry.children and 38 or 28
	end)
	view:SetElementInitializer('WoWUnitButtonTemplate', self.InitButton)

	ScrollUtil.InitScrollBoxListWithScrollBar(self.Scroll, self.ScrollBar, view)
	self.ScrollBar:ClearAllPoints()
	self.ScrollBar:SetPoint('TOPRIGHT', self.Inset, 'TOPRIGHT', 15, -3)
	self.ScrollBar:SetPoint('BOTTOMRIGHT', self.Inset, 'BOTTOMRIGHT', 15, 7)
	ScrollUtil.AddManagedScrollBarVisibilityBehavior(self.Scroll, self.ScrollBar)
	self:InitSummary()
	self:SetPanelTitle('Unit Tests')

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
	local counts = {0, 0, 0, 0}
	local status = 1
	for _, group in ipairs(self.children) do
		for _, test in ipairs(group.children) do
			local result = test:Status()
			status = math.max(status, result)
			counts[result] = counts[result] + 1
		end
	end

	local passed = counts[2]
	local completed = passed + counts[3] + counts[4]
	local percent = completed > 0 and math.floor(passed * 100 / completed + 0.5) or 0
	local allPassed = completed > 0 and passed == completed
	local atlas = allPassed and ADDON_ICON or ISSUE_ICON

	self.MinimapButton:SetStatus(atlas, allPassed and 100 or math.min(percent, 99), COLORS[status])
	if self:IsShown() then
		self:UpdateSummary(counts, completed + counts[1])
	end
end

function WoWUnit:InitSummary()
	local summary = self.Summary
	summary.Segments, summary.Labels = {}, {}

	for _, status in ipairs(SUMMARY_ORDER) do
		local r, g, b = unpack(RESULT_COLORS[status])
		local segment = summary:CreateTexture(nil, 'ARTWORK', nil, 1)
		segment:SetColorTexture(r, g, b)

		local label = summary:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
		label:SetJustifyH('LEFT')
		label:SetTextColor(r, g, b)

		summary.Segments[status], summary.Labels[status] = segment, label
	end
end

function WoWUnit:UpdateSummary(counts, total)
	local summary = self.Summary
	local groups = #self.children
	summary.Total:SetText(('%d %s'):format(total, total == 1 and 'test' or 'tests'))
	summary.Groups:SetText(('%d %s'):format(groups, groups == 1 and 'group' or 'groups'))

	local width = summary.Track:GetWidth()
	local offset = 0
	for index, status in ipairs(SUMMARY_ORDER) do
		local count = counts[status]
		local segment, label = summary.Segments[status], summary.Labels[status]
		segment:SetShown(count > 0)
		if count > 0 then
			local segmentWidth = width * count / total
			segment:SetPoint('TOPLEFT', summary.Track, 'TOPLEFT', offset, 0)
			segment:SetPoint('BOTTOMLEFT', summary.Track, 'BOTTOMLEFT', offset, 0)
			segment:SetWidth(segmentWidth)
			offset = offset + segmentWidth
		end

		label:SetPoint('TOPLEFT', summary.Track, 'BOTTOMLEFT', (index - 1) * width / #SUMMARY_ORDER, -9)
		label:SetText(('%d %s'):format(count, STATUSES[status]))
		label:SetAlpha(count > 0 and 1 or 0.78)
	end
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
		self.Columns:SetShown(#entries > 0)
	else
		self.Scroll:ForEachFrame(self.UpdateButton)
	end
end


--[[ Children ]]--

function WoWUnit.InitButton(button, entry)
	local group = entry.children ~= nil
	local y = group and -3 or 0
	button.Name:SetFontObject(group and GameFontNormal or GameFontHighlight)
	button.Name:SetTextColor(group and 0.98 or 0.82, group and 0.88 or 0.85, group and 0.72 or 0.90)
	button.Name:SetPoint('LEFT', group and 38 or 42, y)
	button.Name:SetPoint('RIGHT', group and -189 or -124, y)
	button.Name:SetText(entry.name)
	button.GroupBackground:SetShown(group)
	button.GroupRule:SetShown(group)
	button.Disclosure:SetShown(group)
	button.DisclosureHorizontal:SetShown(group)
	button.Guide:SetShown(not group)
	button.Branch:SetShown(not group)
	button.TestCount:SetShown(group)
	button.Badge:SetPoint('RIGHT', -29, y)
	button.entry = entry

	WoWUnit.UpdateButton(button)
end

function WoWUnit.UpdateButton(button)
	local entry = button.entry
	local group = entry.children ~= nil
	local status, count = entry:Status()
	local r, g, b = unpack(RESULT_COLORS[status])
	local label = STATUSES[status]
	local hasDetails = not group and #entry.errors > 0

	button.Badge:SetColorTexture(r, g, b, status == 1 and 0.09 or 0.13)
	button.Signal:SetColorTexture(r, g, b)
	button.Status:SetTextColor(r, g, b)
	button.Status:SetText(group and status >= 3 and ('%d %s'):format(count, label) or label)
	button.DisclosureVertical:SetShown(group and WoWUnit_SV[entry.name] and true or false)
	button.Details:SetShown(hasDetails)
	button.Highlight:SetAlpha((group or hasDetails) and 1 or 0)
	if group then
		local total = #entry.children
		button.TestCount:SetText(('%d %s'):format(total, total == 1 and 'test' or 'tests'))
	end
end

function WoWUnit.OnButtonEnter(button)
	local entry = button.entry
	if not entry then
		return
	end

	local hasDetails = not entry.children and #entry.errors > 0
	if entry.children or hasDetails then
		PlaySound(hasDetails and 286119 or 286132)
	end

	if hasDetails or button.Name:IsTruncated() then
		GameTooltip:SetOwner(button, 'ANCHOR_LEFT')
		GameTooltip:SetText(entry.name)
		if hasDetails then
			GameTooltip:AddLine('Click to view error details', 0.74, 0.78, 0.83)
		end
		GameTooltip:Show()
	end
end

function WoWUnit.OnButtonLeave(button)
	if GameTooltip:IsOwned(button) then
		GameTooltip:Hide()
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
