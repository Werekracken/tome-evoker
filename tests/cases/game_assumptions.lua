-- What the addon takes for granted about ToME and evoker_behavior.lua doesn't cover. Runs in the
-- integration suite only, and fails where the game or Ashes of Urh'Rok isn't installed. Run it after every
-- ToME update.

local lu = require "vendor.luaunit"
local gamecode = require "support.gamecode"
local tome = require "support.tome"

local tests = {}

function tests.test_every_tree_an_evoker_has_exists()
	tome.world()
	local trees = require("engine.interface.ActorTalents").talents_types_def
	local missing = {}
	for tree in pairs(require("engine.Birther"):getBirthDescriptor("subclass", "Evoker").talents_types) do
		if not trees[tree] then table.insert(missing, tree) end
	end
	lu.assertEquals(missing, {})
end

function tests.test_every_demon_arrives_armed_and_armored()
	local world = tome.world()
	local evoker = world.player("Defiler", "Evoker", 10, 10)
	evoker:learnTalent("T_WK_SUMMON_DEMON", true, 4)
	for tid, slots in pairs{
		T_WK_SUMMON_DEMON_IMP = {"MAINHAND", "BODY", "FINGER"},
		T_WK_SUMMON_DEMON_DUATHEDLEN = {"MAINHAND", "OFFHAND", "BODY"},
		T_WK_SUMMON_DEMON_URUIVELLAS = {"MAINHAND", "HANDS", "BODY"},
	} do
		evoker.energy.value, evoker.talents_cd = 1000, {}
		local demon = evoker:useTalent(tid).summon
		for _, slot in ipairs(slots) do lu.assertNotNil(demon:getInven(slot)[1], tid.." "..slot) end
	end
end

function tests.test_abyssal_shield_blocks_damage_for_vim()
	local world = tome.world()
	local evoker = world.player("Defiler", "Evoker", 10, 10)
	local foe = world.actor({faction = "enemies"}, 11, 10)
	local DamageType = require "engine.DamageType"
	local function hit()
		evoker.life, evoker.vim = evoker.max_life, 50
		DamageType:get(DamageType.FIRE).projector(foe, 10, 10, DamageType.FIRE, 20)
		return evoker.max_life - evoker.life
	end
	local unprotected = hit()
	evoker:learnTalent("T_WK_ABYSSAL_SHIELD", true)
	evoker.energy.value = 1000
	evoker:useTalent("T_WK_ABYSSAL_SHIELD")
	lu.assertTrue(hit() < unprotected)
	lu.assertTrue(evoker.vim < 50)
end

function tests.test_every_image_the_addon_names_exists()
	gamecode.need("ashes", "gfx")
	local images = {}
	for _, archive in ipairs{"gfx", "ashes"} do
		for path in gamecode.list(archive):gmatch("data/gfx/([^\n]+%.png)") do images[path:gsub("^shockbolt/", "")] = true end
	end
	local missing, checked = {}, 0
	for _, path in ipairs{
		"data/timed_effects.lua", "data/talents/corruptions/demon-summons.lua", "data/talents/corruptions/diabolical.lua",
	} do
		local f = assert(io.open(path))
		for image in f:read("*a"):gmatch('image%s*=%s*"([^"]+%.png)"') do
			local own = io.open("overload/data/gfx/"..image)
			if own then own:close() elseif not images[image] then table.insert(missing, image) end
			checked = checked + 1
		end
		f:close()
	end
	lu.assertEquals(missing, {})
	lu.assertTrue(checked > 0)
end

return tests
