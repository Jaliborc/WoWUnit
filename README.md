
![Preview](https://jaliborc.com/media/addons/large/wowunit.webp)

[![Install](https://img.shields.io/badge/install-curseforge-f16436)](https://www.curseforge.com/wow/addons/pettracker)
[![Patreon](https://img.shields.io/badge/news-patreon-ff424d)](https://www.patreon.com/jaliborc)
[![Community](https://img.shields.io/badge/community-discord-5865F2)](https://bit.ly/discord-jaliborc)

# WoWUnit2 :microscope:
WoWUnit2 allows you to easily write unit tests for your World of Warcraft addons and provides an interface to monitor them. Unit tests can be run at game events. Also provides methods for temporarily mocking variables.

## Example
Define a function on a test group to register it. This group runs at login. If the function throws an error, WoWUnit records it as a test failure.

```lua
local Tests = WoWUnit2('MyTests')

function Tests:TestAddition()
    assert(1 + 1 == 2)
end
```

## Assertions and Mocking Helpers

Let's assume we define the following functions in our addon:
```lua
Numbers = function() return 1, 2, 3 end
Realm = function() return GetRealmName() .. '!' end
```

You can use helpers provided by WoWUnit2 to check results and mock dependencies:

```lua
local AreEqual, Exists, Replace = WoWUnit2.AreEqual, WoWUnit2.Exists, WoWUnit2.Replace
local Tests = WoWUnit2('MyAddonName', 'PLAYER_UPDATE', 'MONEY_UPDATE')
-- tests will run at game startup, PLAYER_UPDATE and MONEY_UPDATE events

function Tests:PassingTest()
    AreEqual({1,2,3}, {Numbers()})
    Exists(true)
end

function Tests:FaillingTest()
    AreEqual('Apple', 'Pie')
    Exists(false)
end

function Tests:MockingTest()
    Replace('GetRealmName', function() return 'Horseshoe' end)
    AreEqual('Horseshoe!', Realm())
end
```

## Integration
The easiest way to integrate unit testing into your addon is to add `## OptionalDeps: WoWUnit` to your `.toc` file. Then, check for WoWUnit2 in your code before running tests:

```lua
if WoWUnit2 then
    local Tests = WoWUnit2('MyTests')
    ... etc
end
```

A unit test group can also be created with `WoWUnit2:NewGroup(name, event1, event2, ...)`. The event arguments are optional. The group runs on the events you list and defaults to `PLAYER_LOGIN` when you omit them.

## Helpers API
WoWUnit2 provides optional functions that make comparing values, mocking dependencies, and controlling whether the current test is enabled simpler:

|Name|Description|
|:--|:--|
| AreEqual(a, b) | Checks wether `a` and `b` match. Throws a fail status if not. |
| IsTrue(value) | Checks wether `value` passes an if statement. Throws a fail status if not. |
| Exists(value) | Same as above. |
| IsFalse(value) | Checks wether `value` fails an if statement. Throws a fail status if not. |
| Replace([table,] name, replace) | Temporarly replaces `table[name]` or global `name` with `replace` while the unit test is running. |
| Return([table,] name, ...) | Replaces a function with one that returns the supplied values on every call, preserving all `nil` values. |
| Spy([table,] name) | Replaces a function with a recorder that suppresses the original and returns no values. Returns the spy to the test. |
| ClearReplaces() | Resets all replacements, including spies and return values. Runs automatically after each test, even on failure. |
| Enable() | Enables the current unit test (enabled by default). |
| Disable() | Disables the current unit test. |

## To Devs
If you use this tool, please list WoWUnit2 as a tool you used in development on the CurseForge dependencies system. It's a big help! 👍
