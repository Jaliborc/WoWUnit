local ADDON, Addon = ...
local WoWUnit2 = LibStub('WildAddon-1.1'):NewAddon('WoWUnit2', Addon)
local Enabled, Events, Replaces = true, {}, {}
local NONE = WoWUnit2.None


--[[ Startup ]]--

function WoWUnit2:OnLoad()
	WoWUnit_SV = WoWUnit_SV or {}

	if AddonCompartmentFrame then
		AddonCompartmentFrame:RegisterAddon {
			icon = self.Icon, text = 'WoWUnit2',
			keepShownOnClick = true, notCheckable = true,
			func = self.Toggle
		}
	end
end

function WoWUnit2:Toggle()
	WoWUnit2.Panel:SetShown(not WoWUnit2.Panel:IsShown())
end


--[[ Registry ]]--

function WoWUnit2:NewGroup(name, ...)
	if not self:HasGroup(name) then
		local group = self.Group:New(name)
		tinsert(self.children, group)

		if ... then
			for i = 1, select('#', ...) do
				self:AddToEvent(group, select(i, ...))
			end
		else
			self:AddToEvent(group, 'PLAYER_LOGIN')
		end

		return group
	end
end

function WoWUnit2:HasGroup(name)
	return FindInTableIf(self.children, function(g) return g.name == name end)
end

function WoWUnit2:AddToEvent(group, event)
	if not Events[event] then
		Events[event] = {}
		self:RegisterEvent(event, 'RunTests', event)
	end
	tinsert(Events[event], group)
end

function WoWUnit2:RunTests(event)
	C_Timer.NewTicker(0.1, function()
		for _, group in ipairs(Events[event] or NONE) do
			group()
		end

		self:SendSignal('RAN_TESTS')
	end, 5)
end


--[[ Mocking ]]--

local function Pack(...)
	return {n = select('#', ...), ...}
end

local function Store(value)
	return value == nil and NONE or value
end

local function Extract(value)
	if value ~= NONE then
		return value
	end
end

function WoWUnit2.Replace(table, key, replace)
	if replace == nil then
		table, key, replace = _G, table, key
	end

	Replaces[table] = Replaces[table] or {}
	if Replaces[table][key] == nil then
		Replaces[table][key] = Store(table[key])
	end

	table[key] = replace
end

function WoWUnit2.Return(target, ...)
	if type(target) == 'string' then
		return WoWUnit2.Return(_G, target, ...)
	end

	local key = ...
	local values = Pack(select(2, ...))
	WoWUnit2.Replace(target, key, function()
		return unpack(values, 1, values.n)
	end)
end

function WoWUnit2.ClearReplaces()
	for table, keys in pairs(Replaces) do
		for key, original in pairs(keys) do
			table[key] = Extract(original)
		end
	end

	wipe(Replaces)
end


--[[ Spy ]]--

local Spy = {}
Spy.__index = Spy

function Spy:Never()
	if #self > 0 then
		Raise(format('Expected no calls, got %d', #self))
	end
end

function Spy:CalledOnce()
	if #self ~= 1 then
		Raise(format('Expected one call, got %d', #self))
	end
end

function Spy:CalledWith(...)
	local expected = Pack(...)
	for _, args in ipairs(self) do
		if not Difference(expected, args) then
			return
		end
	end

	for i = 1, expected.n do
		expected[i] = tostring(expected[i])
	end
	Raise(format('Expected a call with (%s), got %d calls', table.concat(expected, ', '), #self))
end

function WoWUnit2.Spy(target, key)
	if type(target) == 'string' then
		target, key = _G, target
	end

	local calls = setmetatable({}, Spy)
	WoWUnit2.Replace(target, key, function(...)
		tinsert(calls, Pack(...))
	end)
	return calls
end


--[[ Control ]]--

function WoWUnit2.Enable()
	Enabled = true
end

function WoWUnit2.Disable()
	Enabled = false
end

function WoWUnit2.Enabled()
	return Enabled
end


--[[ Assertions ]]--

local function Raise(message)
	error('|n|n' .. HIGHLIGHT_FONT_COLOR_CODE .. message .. FONT_COLOR_CODE_CLOSE, 3)
end

local function IsTable(value)
	return type(value) == 'table'
end

local function Difference(a, b)
	if rawequal(a, b) then
		return
	elseif IsTable(a) and IsTable(b) then
		for key, value in pairs(a) do
			local path, a, b = Difference(value, b[key])
			if path then
				return "." .. key .. path, a, b
			end
		end

		for key, value in pairs(b) do
			if a[key] == nil then
				return "." .. key, nil, value
			end
		end

	elseif a ~= b then
		return "", a, b
	end
end

function WoWUnit2.AreEqual(a, b)
	local path, a, b = Difference(a, b)
	if path then
		local message = format('Expected %s|nGot %s', tostring(a), tostring(b))
		if path ~= "" then
			message = format('Tables differ at "%s"|n', path:sub(2)) .. message
		end

		Raise(message)
	end
end

function WoWUnit2.IsTrue(value)
	if not value then
		Raise(format('Expected some value, got %s', tostring(value)))
	end
end

function WoWUnit2.IsFalse(value)
	if value then
		Raise(format('Expected no value, got %s', tostring(value)))
	end
end

WoWUnit2.children = {}
WoWUnit2.Exists = WoWUnit2.IsTrue
WoWUnit2.Icon = C_AddOns.GetAddOnMetadata(ADDON, 'IconAtlas')
WoWUnit = WoWUnit2 -- backwards support

setmetatable(WoWUnit, {__call = WoWUnit.NewGroup})
dump = DevTools_Dump