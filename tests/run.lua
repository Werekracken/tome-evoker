-- Runs one of the test suites: luajit tests/run.lua unit|integration [LuaUnit options]
-- Run it from the repo root. See TESTING.md. The suites run separately because loading ToME, for the
-- integration suite, replaces some of Lua's own functions.

package.path = "./tests/?.lua;"..package.path
local lu = require "vendor.luaunit"

local evoker_behavior = require "cases.evoker_behavior"
local suites = {
	unit = function()
		return {evoker_behavior = evoker_behavior(require("support.imitation").world), loading = require "cases.loading"}
	end,
	integration = function()
		return {
			evoker_behavior = evoker_behavior(require("support.tome").world),
			game_assumptions = require "cases.game_assumptions",
		}
	end,
}

-- LuaUnit reads its own options from arg, so take the suite name out of it.
local suite = table.remove(arg, 1)
if not suites[suite] then
	io.stderr:write("Usage: luajit tests/run.lua unit|integration [LuaUnit options]\n")
	os.exit(1)
end
for name, tests in pairs(suites[suite]()) do
	_G["Test_"..suite.."_"..name] = tests -- LuaUnit finds tests as globals named Test...
end
os.exit(lu.LuaUnit.run())
