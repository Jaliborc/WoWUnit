local Button = WoWUnitMinimapButton
WoWUnit.MinimapButton = Button


--[[ Startup ]]--

function Button:OnLoad()
	self.angle = WoWUnit_SV.__minimapAngle or math.rad(225)
	self:SetScript('OnClick', self.OnClick)
	self:SetScript('OnEnter', self.OnEnter)
	self:SetScript('OnLeave', self.OnLeave)
	self:SetScript('OnDragStart', self.OnDragStart)
	self:SetScript('OnDragStop', self.OnDragStop)
	self:RegisterForDrag('LeftButton')
	self:UpdatePosition()

	Minimap:HookScript('OnSizeChanged', function() self:UpdatePosition() end)
end

--[[ Interaction ]]--

function Button:OnClick()
	WoWUnit:SetShown(not WoWUnit:IsShown())
end

function Button:OnEnter()
	PlaySound(286132)
	self:ShowTooltip()
end

function Button:ShowTooltip()
	GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
	GameTooltip:SetText('WoWUnit')
	GameTooltip:AddLine(('%d%% tests passed'):format(self.percent), self.color:GetRGB())
	GameTooltip:Show()
end

function Button:OnLeave()
	if GameTooltip:IsOwned(self) then
		GameTooltip:Hide()
	end
end

function Button:OnDragStart()
	self:OnLeave()
	self:SetScript('OnUpdate', self.OnDragUpdate)
end

function Button:OnDragStop()
	self:OnDragUpdate()
	self:SetScript('OnUpdate', nil)
	
	WoWUnit_SV.__minimapAngle = self.angle
end

function Button:OnDragUpdate()
	local centerX, centerY = Minimap:GetCenter()
	local cursorX, cursorY = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()

	self.angle = math.atan2(cursorY / scale - centerY, cursorX / scale - centerX)
	self:UpdatePosition()
end


--[[ Update ]]--

function Button:UpdatePosition()
	local radius = math.min(Minimap:GetSize()) / 2
	self:SetPoint('CENTER', Minimap, 'CENTER', math.cos(self.angle) * radius, math.sin(self.angle) * radius)
end

function Button:SetStatus(atlas, percent, color)
	self.Icon:SetAtlas(atlas)
	self.percent, self.color = percent, color
		
	if GameTooltip:IsOwned(self) then
		self:ShowTooltip()
	end
end
