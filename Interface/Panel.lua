local ADDON = ...
local ADDON_ICON = C_AddOns.GetAddOnMetadata(ADDON, 'IconAtlas')
local ISSUE_ICON = 'perks-dropdown-clear'
local STATUSES = {'Idle', 'Passed', 'Mixed', 'Failed'}
local SUMMARY_FILL = 'Interface\\AddOns\\WoWUnit\\Art\\bar'
local DETAIL_BUTTON_TEMPLATE = (WOW_PROJECT_ID == WOW_PROJECT_MAINLINE or WOW_PROJECT_ID == 18)
	and 'SharedButtonTemplate' or 'UIPanelButtonTemplate'
local SUMMARY_ORDER = {2, 3, 4, 1}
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

	local list = self.List
	ScrollUtil.InitScrollBoxListWithScrollBar(list.Scroll, list.ScrollBar, view)

	self:InitErrorDetails()
	self:InitSummary()
	self:SetPanelTitle(('|A:%s:14:14|a Unit Tests'):format(ADDON_ICON))

	self.MinimapButton:OnLoad()
	self.MinimapButton:SetStatus(ADDON_ICON, 0, GRAY_FONT_COLOR)
	self.CloseButton:HookScript('OnEnter', function() PlaySound(286132) end)
	self:HookScript('OnShow', self.OnShow)
	self:HookScript('OnHide', self.CloseErrorCopy)
	self.OnLoad = nop

	if AddonCompartmentFrame then
		AddonCompartmentFrame:RegisterAddon {
			icon = ADDON_ICON,
			text = 'WoWUnit', keepShownOnClick = true, notCheckable = true,
			func = function() WoWUnit:SetShown(not WoWUnit:IsShown()) end
		}
	end
end

function WoWUnit:InitErrorDetails()
	local detail = self.ErrorDetails
	local footer = self.ErrorFooter

	local function NewButton(parent, label, point, x,y, width, onClick)
		local button = CreateFrame('Button', nil, parent, DETAIL_BUTTON_TEMPLATE)
		button:SetText(label)
		button:SetSize(width, 24)
		button:SetPoint(point, x,y)
		button:SetScript('OnClick', onClick)
		return button
	end

	detail.Back = NewButton(detail, 'Back to tests', 'TOPLEFT', 0,0, 105, function() self:HideErrorDetails() end)
	footer.Newer = NewButton(footer, 'Newer', 'LEFT', 0,-1, 88, function() self:StepError(-1) end)
	footer.Older = NewButton(footer, 'Older', 'RIGHT', 0,-1, 88, function() self:StepError(1) end)

	local message = detail.Message
	message.Content:GetFontString():SetSpacing(3)
	local copyText = message.CopyText
	copyText:RegisterCallback('OnEscapePressed', function() self:CloseErrorCopy() end, self)
	copyText:RegisterCallback('OnFocusLost', function() self:CloseErrorCopy() end, self)
	copyText:RegisterCallback('OnTextChanged', function(_, edit, changed)
		if changed then
			edit:SetText(copyText.original)
			edit:HighlightText()
		end
	end, self)

	local check = detail.CopyCheck
	local animation = check:CreateAnimationGroup()
	local fade = animation:CreateAnimation('Alpha')
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0)
	fade:SetDuration(0.6)
	local scale = animation:CreateAnimation('Scale')
	scale:SetScaleFrom(0.7, 0.7)
	scale:SetScaleTo(1.5, 1.5)
	scale:SetDuration(0.6)
	animation:SetScript('OnFinished', function()
		check:Hide()
		if not copyText:IsShown() then
			detail.CopyHint:SetText('Click message to select all')
		end
	end)

	copyText:RegisterCallback('OnKeyDown', function(_, edit, key)
		if key == 'C' and IsControlKeyDown() and edit:HasFocus() then
			edit:HighlightText()
			check:Show()
			animation:Restart()
			PlaySound(SOUNDKIT.TUTORIAL_POPUP)
			C_Timer.After(0, function()
				if edit:HasFocus() then
					self:CloseErrorCopy()
					detail.CopyHint:SetText('Copied')
				end
			end)
		end
	end, self)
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
		self:ShowErrorDetails(entry)
	end
end

function WoWUnit:ShowErrorDetails(test)
	local detail = self.ErrorDetails
	detail.test = test
	detail.fromOldest = nil
	detail.Header.Name:SetText(test.name)
	self.List:Hide()
	ButtonFrameTemplate_ShowButtonBar(self)
	self.Inset:SetPoint('BOTTOMRIGHT', self, 'BOTTOMRIGHT', -4, PANEL_INSET_BOTTOM_BUTTON_OFFSET)
	detail:Show()
	self.ErrorFooter:Show()
	self:UpdateErrorDetails()
	PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
end

function WoWUnit:HideErrorDetails()
	local detail = self.ErrorDetails
	self:CloseErrorCopy()
	detail:Hide()
	self.ErrorFooter:Hide()
	detail.test, detail.text = nil, nil
	ButtonFrameTemplate_HideButtonBar(self)
	self.Inset:SetPoint('BOTTOMRIGHT', self, 'BOTTOMRIGHT', -26, 4)
	self.List:Show()
	PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
end

function WoWUnit:UpdateErrorDetails()
	local detail = self.ErrorDetails
	local footer = self.ErrorFooter
	local test = detail.test
	if not test then
		return
	end

	local count = #test.errors
	local index = detail.fromOldest and count - detail.fromOldest + 1 or 1
	local status = test:Status()
	local r, g, b = COLORS[status]:GetRGB()
	detail.Header.Accent:SetColorTexture(r, g, b)
	detail.Header.Status:SetTextColor(r, g, b)
	detail.Header.Status:SetText(STATUSES[status])
	footer.Position:SetText(('Error %d of %d'):format(index, count))
	footer.Newer:SetShown(count > 1)
	footer.Older:SetShown(count > 1)
	footer.Newer:SetEnabled(index > 1)
	footer.Older:SetEnabled(index < count)

	local text = tostring(test.errors[index])
	if text ~= detail.text then
		self:CloseErrorCopy()
		detail.text = text
		detail.Message.Content:SetText(text)
	end
end

function WoWUnit:StepError(delta)
	local detail = self.ErrorDetails
	local count = #detail.test.errors
	local index = (detail.fromOldest and count - detail.fromOldest + 1 or 1) + delta
	-- New failures are prepended. Counting from the oldest keeps the selected error stable.
	detail.fromOldest = index > 1 and count - index + 1 or nil
	self:CloseErrorCopy()
	self:UpdateErrorDetails()
end

function WoWUnit:SelectErrorText()
	local detail = self.ErrorDetails
	local message = detail.Message
	local copyText = message.CopyText
	copyText.original = detail.text:gsub('|n', '\n'):gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')
	detail.CopyCheck:Hide()
	message.Content:Hide()
	copyText:Show()
	copyText:SetText(copyText.original)
	copyText:SetFocus()
	copyText:GetEditBox():HighlightText()
	detail.CopyHint:SetText('Press Ctrl+C to copy')
end

function WoWUnit:CloseErrorCopy()
	local detail = self.ErrorDetails
	local message = detail.Message
	if message.CopyText:IsShown() then
		message.CopyText:Hide()
		message.CopyText:ClearFocus()
		message.Content:Show()
		detail.CopyHint:SetText('Click message to select all')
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

	self:SetPanelTitle(('|A:%s:14:14|a Unit Tests'):format(atlas))
	self.MinimapButton:SetStatus(atlas, allPassed and 100 or math.min(percent, 99), COLORS[status])
	if self:IsShown() then
		self:UpdateSummary(counts, completed + counts[1])
		self:UpdateErrorDetails()
	end
end

function WoWUnit:InitSummary()
	local summary = self.List.Summary
	summary.Segments, summary.Masks, summary.Labels = {}, {}, {}

	local animation = summary:CreateAnimationGroup()
	animation:SetLooping('REPEAT')
	summary.FillAnimation = animation

	for _, status in ipairs(SUMMARY_ORDER) do
		local r, g, b = COLORS[status]:GetRGB()
		local segment = summary:CreateTexture(nil, 'ARTWORK', nil, 1)
		segment:SetTexture(SUMMARY_FILL)
		segment:SetVertexColor(r, g, b)
		segment:SetAllPoints(summary.Track)
		segment:Hide()

		local mask = summary:CreateMaskTexture()
		mask:SetTexture('Interface\\Buttons\\WHITE8X8', 'CLAMPTOBLACKADDITIVE', 'CLAMPTOBLACKADDITIVE')
		segment:AddMaskTexture(mask)

		local flipbook = animation:CreateAnimation('FlipBook')
		flipbook:SetTarget(segment)
		flipbook:SetDuration(2)
		-- The exported sheet has a two-column grid with 60 used cells.
		flipbook:SetFlipBookColumns(2)
		flipbook:SetFlipBookRows(32)
		flipbook:SetFlipBookFrames(60)

		local label = summary:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
		label:SetJustifyH('LEFT')
		label:SetTextColor(r, g, b)

		summary.Segments[status], summary.Masks[status], summary.Labels[status] = segment, mask, label
	end

	summary:HookScript('OnShow', function()
		if summary.hasTests then
			animation:Play()
		end
	end)
	summary:HookScript('OnHide', function() animation:Stop() end)
end

function WoWUnit:UpdateSummary(counts, total)
	local summary = self.List.Summary
	local groups = #self.children
	summary.Total:SetText(('%d %s'):format(total, total == 1 and 'test' or 'tests'))
	summary.Groups:SetText(('%d %s'):format(groups, groups == 1 and 'group' or 'groups'))

	local width = summary.Track:GetWidth()
	local offset = 0
	for index, status in ipairs(SUMMARY_ORDER) do
		local count = counts[status]
		local segment, mask, label = summary.Segments[status], summary.Masks[status], summary.Labels[status]
		segment:SetShown(count > 0)
		if count > 0 then
			local segmentWidth = width * count / total
			mask:SetPoint('TOPLEFT', summary.Track, 'TOPLEFT', offset, 0)
			mask:SetPoint('BOTTOMLEFT', summary.Track, 'BOTTOMLEFT', offset, 0)
			mask:SetWidth(segmentWidth)
			offset = offset + segmentWidth
		end

		label:SetPoint('TOPLEFT', summary.Track, 'BOTTOMLEFT', (index - 1) * width / #SUMMARY_ORDER, -9)
		label:SetText(('%d %s'):format(count, STATUSES[status]))
		label:SetAlpha(count > 0 and 1 or 0.78)
	end

	summary.hasTests = total > 0
	local animation = summary.FillAnimation
	if not summary.hasTests then
		animation:Stop()
	elseif summary:IsVisible() and not animation:IsPlaying() then
		animation:Play()
	end
end

function WoWUnit:UpdateList()
	local list = self.List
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
		list.Scroll:SetDataProvider(CreateDataProvider(entries), ScrollBoxConstants.RetainScrollPosition)
		list.Empty:SetShown(#entries == 0)
		list.Columns:SetShown(#entries > 0)
	else
		list.Scroll:ForEachFrame(self.UpdateButton)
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
	local r, g, b = COLORS[status]:GetRGB()
	local label = STATUSES[status]
	local hasDetails = not group and #entry.errors > 0

	button.Badge:SetColorTexture(r, g, b, status == 1 and 0.09 or 0.13)
	button.Status:SetTextColor(r, g, b)
	button.Status:SetText(group and status >= 3 and ('%d %s'):format(count, label) or label)
	button.Details:SetShown(hasDetails)
	button.Highlight:SetAlpha((group or hasDetails) and 0.32 or 0)
	if group then
		local collapsed = WoWUnit_SV[entry.name]
		button.Disclosure:SetAtlas(collapsed and 'common-button-list-plus' or 'common-button-list-minus')
		button.Disclosure:SetHeight(collapsed and 13 or 4)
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
