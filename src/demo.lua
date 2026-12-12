local group = WoWUnit.Group:New('WoWUnit Preview')
tinsert(WoWUnit.children, group)

local function AddTest(name, func)
	local test = WoWUnit.Test:New(name, func)
	tinsert(group.children, test)
	return test
end

local passing = AddTest('Inventory keeps matching item IDs', function()
	WoWUnit.AreEqual(6948, 6948)
end)

local slot
local failing = AddTest('Inventory reports the expected bag slot', function()
	WoWUnit.AreEqual({bag = 2, slot = 4}, {bag = 2, slot = slot})
end)

local stack = AddTest('Inventory reports the expected stack size', function()
	WoWUnit.AreEqual(20, 19)
end)

AddTest('Inventory loads the bank on demand', nop)

local itemCount = 3
local mixed = AddTest('Inventory count is consistent across runs', function()
	WoWUnit.AreEqual(3, itemCount)
end)

passing()
stack()
for observedSlot = 5, 7 do
	slot = observedSlot
	failing()
end

mixed()
itemCount = 2
mixed()
