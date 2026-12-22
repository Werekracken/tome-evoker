-- The addon loads: init.lua turns on each of its parts, and its hook adds the class, but only with Ashes of
-- Urh'Rok. Runs in the unit suite only.

local lu = require "vendor.luaunit"
local engine = require "support.engine"
local imitation = require "support.imitation"

local tests = {}

function tests.test_every_part_of_the_addon_is_turned_on()
	local init = engine.init()
	-- ToME ignores a folder that init.lua doesn't turn on, without any error.
	for _, part in ipairs{"data", "hooks", "overload", "superload"} do
		lu.assertTrue(init[part], part.." isn't turned on in init.lua")
	end
end

function tests.test_the_class_can_be_chosen_with_ashes_and_nothing_is_added_without_it()
	local with = imitation.load()
	lu.assertEquals(with.choices, {Evoker = "allow"})
	lu.assertNotNil(with.births.Evoker)

	local without = imitation.load{no_ashes = true}
	lu.assertEquals(without.files, {})
	lu.assertEquals(without.talents.T_PANIC.hate, 1)
end

return tests
