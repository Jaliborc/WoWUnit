local Panel = WoWUnit2:NewModule('Panel', WoWUnit2Panel)

local IS_MAINLINE = WOW_PROJECT_ID == WOW_PROJECT_MAINLINE or WOW_PROJECT_ID == 18
local COPY_HINT = 'Click message to select all'
local SUMMARY_ORDER = {2, 3, 4, 1}
local STATUS = {
	{name = 'Idle', color = LIGHTGRAY_FONT_COLOR, tooltip = GRAY_FONT_COLOR},
	{name = 'Passed', color = DIM_GREEN_FONT_COLOR, tooltip = GREEN_FONT_COLOR},
	{name = 'Mixed', color = NORMAL_FONT_COLOR, tooltip = YELLOW_FONT_COLOR},
	{name = 'Failed', color = DIM_RED_FONT_COLOR, tooltip = RED_FONT_COLOR}
}

local function errorIndex(detail, count)
	return detail.fromOldest and count - detail.fromOldest + 1 or 1
end


--[[ Startup ]]--

function Panel:OnLoad()
	tinsert(UISpecialFrames, self:GetName())
	ButtonFrameTemplate_HideButtonBar(self)
	ButtonFrameTemplate_HidePortrait(self)
	ButtonFrameTemplate_HideAttic(self)

	local view = CreateScrollBoxListLinearView(0, 4, 0, 0, 1)
	view:SetElementExtentCalculator(function(_, entry) return entry.children and 38 or 28 end)
	view:SetElementInitializer('WoWUnit2ButtonTemplate', self.LoadButton)
	ScrollUtil.InitScrollBoxListWithScrollBar(self.List.Scroll, self.List.ScrollBar, view)

	if not IS_MAINLINE then
		self:SetSize(420, 510)
	end

	self:LoadSummary()
	self:LoadDetails()
	self:UpdateStatus()

	self.Inset:SetPoint('TOPLEFT', self.Summary, 'BOTTOMLEFT', -10, -4)
	self.CloseButton:HookScript('OnEnter', function() PlaySound(286132) end)
	self:RegisterSignal('RAN_TESTS', 'UpdateStatus')
	self:HookScript('OnHide', self.OnHide)
	self:HookScript('OnShow', self.OnShow)
end

function Panel:LoadSummary()
	local summary = self.Summary
	local spacing = summary.Track:GetWidth() / #SUMMARY_ORDER

	summary.Segments = {}
	for index, status in ipairs(SUMMARY_ORDER) do
		local r, g, b = STATUS[status].color:GetRGB()
		local segment = summary:CreateTexture(nil, 'ARTWORK', 'WWoWUnit2BarTemplate', 1)
		segment:SetVertexColor(r, g, b)

		local mask = summary:CreateMaskTexture()
		mask:SetTexture('Interface\\Buttons\\WHITE8X8', 'CLAMPTOBLACKADDITIVE', 'CLAMPTOBLACKADDITIVE')
		segment:AddMaskTexture(mask)

		local label = summary:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
		label:SetPoint('TOPLEFT', summary.Track, 'BOTTOMLEFT', (index - 1) * spacing, -9)
		label:SetJustifyH('LEFT')
		label:SetTextColor(r, g, b)

		segment.Mask, segment.Label = mask, label
		summary.Segments[status] = segment
	end

	summary:SetScript('OnShow', function()
		for _, segment in ipairs(summary.Segments) do
			if segment:IsShown() then
				segment.FillAnimation:Play()
			end
		end
	end)

	summary:SetScript('OnHide', function()
		for _, segment in ipairs(summary.Segments) do
			segment.FillAnimation:Stop()
		end
	end)
end

function Panel:LoadDetails()
	local detail = self.Details
	detail.CopyHint:SetText(COPY_HINT)

	local back = CreateFrame('Button', nil, detail, IS_MAINLINE and 'SharedButtonTemplate' or 'UIPanelButtonTemplate')
	back:SetScript('OnClick', function() self:SetErrorDetails() end)
	back:SetPoint('TOPLEFT', self, 'TOPLEFT', 16, -36)
	back:SetSize(84, 24)
	back:SetText(BACK)

	local message = detail.Message
	local errorText = message.Content:GetFontString()
	errorText:SetSpacing(3)
	errorText:SetTextColor(0.56, 0.64, 0.74)

	local copyText = message.CopyText
	copyText:RegisterCallback('OnEscapePressed', self.OnHide, self)
	copyText:RegisterCallback('OnFocusLost', self.OnHide, self)
	copyText:RegisterCallback('OnTextChanged', function(_, edit, changed)
		if changed then
			edit:SetText(copyText.original)
			edit:HighlightText()
		end
	end, self)

	local check = detail.CopyCheck
	local animation = detail.CopyAnimation
	animation:SetScript('OnFinished', function()
		check:Hide()
		if not copyText:IsShown() then
			detail.CopyHint:SetText(COPY_HINT)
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
					self:OnHide()
					detail.CopyHint:SetText('Copied')
				end
			end)
		end
	end, self)
end

function Panel:LoadButton(entry)
	local group = entry.children ~= nil
	local y = group and -3 or 0

	self.Name:SetText(entry.name)
	self.Name:SetAlpha(group and 1 or 0.86)
	self.Name:SetPoint('LEFT', group and 38 or 42, y)
	self.Name:SetPoint('RIGHT', group and -189 or -124, y)
	self.Highlight:SetPoint('TOPLEFT', 0, group and -6 or 0)
	self.Badge:SetPoint('RIGHT', -29, y)
	self.GroupBackground:SetShown(group)
	self.GroupRule:SetShown(group)
	self.Disclosure:SetShown(group)
	self.Branch:SetShown(not group)
	self.TestCount:SetShown(group)
	self.Guide:SetShown(not group)
	self.entry = entry

	if group then
		local hasAtlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo('common-button-list-plus')
		local collapsed = WoWUnit_SV[entry.name]
		local disclosure = self.Disclosure

		if hasAtlas then
			disclosure:SetAtlas(collapsed and 'common-button-list-plus' or 'common-button-list-minus')
			disclosure:SetSize(13, collapsed and 13 or 4)
		else
			disclosure:SetTexture(format('Interface\\Buttons\\UI-%sButton-Up', collapsed and 'Plus' or 'Minus'))
			disclosure:SetTexCoord(0, 1, 0, 1)
			disclosure:SetSize(20, 20)
		end

		self.TestCount:SetFormattedText('%d |4test:tests;', #entry.children)
	end

	Panel.UpdateButton(self)
end


--[[ Interaction ]]--

function Panel:OnShow()
	self.List.registrySize = nil
	self:UpdateStatus()
end

function Panel:OnHide()
	local message = self.Details.Message
	if message.CopyText:IsShown() then
		message.CopyText:Hide()
		message.CopyText:ClearFocus()
		message.Content:Show()
		self.Details.CopyHint:SetText(COPY_HINT)
	end
end

function Panel:OnClick(entry)
	if entry.children then
		local collapsed = not WoWUnit_SV[entry.name]
		WoWUnit_SV[entry.name] = collapsed or nil
		PlaySound(collapsed and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		self:UpdateList()

	elseif #entry.errors > 0 then
		self:SetErrorDetails(entry)
	end
end

function Panel:OnButtonEnter()
	local entry = self.entry
	if not entry then
		return
	end

	local hasDetails = not entry.children and #entry.errors > 0
	if entry.children or hasDetails then
		PlaySound(hasDetails and 286119 or 286132)
	end

	if hasDetails or self.Name:IsTruncated() then
		GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
		GameTooltip:SetText(entry.name)
		if hasDetails then
			GameTooltip:AddLine(tostring(entry.errors[1]), 0.74, 0.78, 0.83, true)
		end
		GameTooltip:Show()
	end
end

function Panel:OnButtonLeave()
	if GameTooltip:IsOwned(self) then
		GameTooltip:Hide()
	end
end


--[[ Actions ]]--

function Panel:SetErrorDetails(test)
	local detail = self.Details
	detail.test, detail.text, detail.fromOldest = test, nil, nil
	detail:SetShown(test ~= nil)

	self:OnHide()
	self.List:SetShown(not test)
	self.Summary:SetShown(not test)
	self.ErrorFooter:SetShown(test ~= nil)

	if test then
		self.Inset:SetPoint('TOPLEFT', self, 'TOPLEFT', 4, -69)
		self.Details.Header.Name:SetText(test.name)
		self:UpdateDetails()
	else
		self.Inset:SetPoint('TOPLEFT', self.Summary, 'BOTTOMLEFT', -10, -4)
	end

	PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
end

function Panel:StepError(delta)
	local count = #self.Details.test.errors
	local index = errorIndex(self.Details, count) + delta

	self.Details.fromOldest = index > 1 and count - index + 1 or nil
	self:UpdateDetails()
	self:OnHide()

	PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
end

function Panel:SelectErrorText()
	local detail = self.Details
	local message = detail.Message
	local copyText = message.CopyText

	copyText.original = detail.text:gsub('|n', '\n'):gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')
	copyText:Show()
	copyText:SetText(copyText.original)
	copyText:SetFocus()
	copyText:GetEditBox():HighlightText()

	detail.CopyHint:SetText('Press Ctrl+C to copy')
	detail.CopyCheck:Hide()
	message.Content:Hide()
end

function Panel:SortRegistry()
	sort(WoWUnit.children)
	for _, group in ipairs(WoWUnit.children) do
		sort(group.children)
	end
end


--[[ Update ]]--

function Panel:UpdateStatus()
	local counts = {0, 0, 0, 0}
	for _, group in ipairs(WoWUnit.children) do
		for _, test in ipairs(group.children) do
			local result = test:Status()
			counts[result] = counts[result] + 1
		end
	end

	local status = counts[4] > 0 and 4 or counts[3] > 0 and 3 or counts[2] > 0 and 2 or 1
	local passed = counts[2]
	local completed = passed + counts[3] + counts[4]
	local percent = completed > 0 and floor(passed * 100 / completed + 0.5) or 0
	local allPassed = completed > 0 and passed == completed
	local atlas = status == 4 and 'perks-dropdown-clear' or WoWUnit.Icon

	local title = self.TitleText or self.TitleContainer.TitleText
	title:SetFormattedText('|A:%s:16:16:0:1|a Unit Tests', atlas)

	if self:IsShown() then
		local total = completed + counts[1]
		local size = total + #WoWUnit.children

		if self.List.registrySize ~= size then
			self.List.registrySize = size
			self:SortRegistry()
			self:UpdateList()
		else
			self.List.Scroll:ForEachFrame(self.UpdateButton)
		end

		self:UpdateSummary(counts, total)
		self:UpdateDetails()
	end

	WoWUnit.MinimapButton:SetStatus(atlas, allPassed and 100 or min(percent, 99), STATUS[status].tooltip)
end

function Panel:UpdateSummary(counts, total)
	local summary = self.Summary
	summary.Total:SetFormattedText('%d |4test:tests;', total)
	summary.Groups:SetFormattedText('%d |4group:groups;', #WoWUnit.children)

	local width = summary.Track:GetWidth()
	local offset = 0
	for _, status in ipairs(SUMMARY_ORDER) do
		local count = counts[status]
		local segment = summary.Segments[status]
		local mask, label = segment.Mask, segment.Label
		segment:SetShown(count > 0)
		if count == 0 then
			segment.FillAnimation:Stop()
		else
			if summary:IsVisible() and not segment.FillAnimation:IsPlaying() then
				segment.FillAnimation:Play()
			end
			local segmentWidth = width * count / total
			mask:SetPoint('TOPLEFT', summary.Track, 'TOPLEFT', offset, 0)
			mask:SetPoint('BOTTOMLEFT', summary.Track, 'BOTTOMLEFT', offset, 0)
			mask:SetWidth(segmentWidth)
			offset = offset + segmentWidth
		end

		label:SetText(('%d %s'):format(count, STATUS[status].name))
		label:SetAlpha(count > 0 and 1 or 0.78)
	end
end

function Panel:UpdateList()
	local entries = {}
	for _, group in ipairs(WoWUnit.children) do
		tinsert(entries, group)
		if not WoWUnit_SV[group.name] then
			for _, test in ipairs(group.children) do
				tinsert(entries, test)
			end
		end
	end

	self.List.Scroll:SetDataProvider(CreateDataProvider(entries), ScrollBoxConstants.RetainScrollPosition)
	self.List.Columns:SetShown(#entries > 0)
	self.List.Empty:SetShown(#entries == 0)
end

function Panel:UpdateDetails()
	local detail = self.Details
	local footer = self.ErrorFooter
	local test = detail.test
	if not test then
		return
	end

	local count = #test.errors
	local index = errorIndex(detail, count)
	local status = STATUS[test:Status()]
	local r, g, b = status.color:GetRGB()
	footer.Position:SetFormattedText('Error %d of %d', index, count)
	detail.Header.Accent:SetColorTexture(r, g, b)
	detail.Header.Status:SetTextColor(r, g, b)
	detail.Header.Status:SetText(status.name)
	footer.Older:SetEnabled(index < count)
	footer.Newer:SetEnabled(index > 1)

	local text = tostring(test.errors[index])
	if text ~= detail.text then
		self:OnHide()
		detail.text = text
		detail.Message.Content:SetText(text)
	end
end

function Panel:UpdateButton()
	local entry = self.entry
	local group = entry.children ~= nil
	local status, count = entry:Status()
	local result = STATUS[status]
	local r, g, b = result.color:GetRGB()
	local hasDetails = not group and #entry.errors > 0

	self.Status:SetTextColor(r, g, b)
	self.Status:SetText(group and status >= 3 and ('%d %s'):format(count, result.name) or result.name)
	self.Badge:SetColorTexture(r, g, b, status == 1 and 0.12 or 0.21)
	self.Highlight:SetAlpha((group or hasDetails) and 0.32 or 0)
	self.Details:SetShown(hasDetails)
end
