-- What playing an Evoker should do, and what it shouldn't do to anyone else. Runs in both suites: on a
-- short imitation of ToME (unit, see support/imitation.lua) and on ToME itself (integration, see
-- support/tome.lua).

local lu = require "vendor.luaunit"

local function near(actual, expected, message) lu.assertAlmostEquals(actual, expected, 0.001, message) end

-- ToME returns a table, true, false or nil for whether an actor has something.
local function assertSome(value, message) lu.assertTrue(value and true or false, message) end
local function assertNone(value, message) lu.assertFalse(value and true or false, message) end

-- Each demon, with what Demon Unity raises and the talents Improved Summoning teaches it.
local demons = {
	{tid = "T_WK_SUMMON_DEMON_IMP", bonus = "spellspeed", learns = {"T_FLAMESHOCK", "T_FIRE_STORM", "T_BURNING_HEX"}},
	{tid = "T_WK_SUMMON_DEMON_DUATHEDLEN", bonus = "resists", learns = {"T_SHADOW_COMBAT", "T_SHADOW_GRASP", "T_SHADOW_VEIL"}},
	{tid = "T_WK_SUMMON_DEMON_URUIVELLAS", bonus = "mindpower", learns = {"T_RUSH", "T_DRAINING_ASSAULT", "T_BLINDSIDE"}},
}
local IMP = demons[1].tid

--- newWorld: returns a new empty level, from support/imitation.lua or support/tome.lua.
return function(newWorld)
	local tests = {}

	local function newEvoker(world)
		local evoker = world.player("Defiler", "Evoker", 10, 10)
		evoker:forceLevelup(20)
		evoker.life = evoker.max_life
		return evoker
	end

	-- Use a talent, or turn a sustained one off, once it's ready.
	local function use(world, actor, tid)
		actor.energy.value, actor.talents_cd = 1000, {}
		local ret = actor:useTalent(tid)
		world.endTurn()
		return ret
	end

	local function summon(world, evoker, tid)
		evoker.vim = evoker.max_vim
		if not evoker:knowTalent(tid) then evoker:learnTalent("T_WK_SUMMON_DEMON", true, 4) end
		assertSome(use(world, evoker, tid), tid)
		return assert(evoker:isTalentActive(tid), tid.." isn't active").summon
	end

	local function bonuses(actor)
		return {
			spellspeed = actor.combat_spellspeed, resists = actor.resists.all or 0, mindpower = actor.combat_mindpower,
			max_life = actor.max_life, movement = actor.movement_speed, armor = actor.combat_armor,
		}
	end
	local function assertBonuses(actor, expected, message)
		for name, value in pairs(bonuses(actor)) do near(value, expected[name], (message or "").." "..name) end
	end

	-- The class

	function tests.test_a_new_evoker_starts_with_an_imp_and_vim_in_the_searing_halls()
		local evoker = newWorld().player("Defiler", "Evoker", 10, 10)
		for _, tid in ipairs{"T_WK_DEMONIC_PULSE", IMP, "T_WILLFUL_TORMENTER", "T_VIM_POOL"} do
			lu.assertTrue(evoker:knowTalent(tid), tid)
		end
		lu.assertFalse(evoker:knowTalent("T_HATE_POOL"))
		evoker:class_start_check()
		lu.assertEquals(evoker.starting_zone, "ashes-urhrok+searing-halls")
	end

	function tests.test_every_tooltip_can_be_built()
		local world = newWorld()
		local evoker, built = newEvoker(world), 0
		for tid, t in pairs(world.talents) do
			if type(tid) == "string" and tid:match("^T_WK_") then
				lu.assertIsString(t.info(evoker, t), tid) -- fails if its text and values don't match up
				built = built + 1
			end
		end
		lu.assertEquals(built, 11)
	end

	-- Summoning

	function tests.test_each_demon_serves_its_summoner_until_dismissed_and_only_one_at_a_time()
		local world = newWorld()
		local evoker = newEvoker(world)
		evoker:learnTalent("T_WK_DEMON_UNITY", true, 3)
		local before, vim, last = bonuses(evoker), evoker.max_vim, nil
		for _, demon in ipairs(demons) do
			evoker.life = 100
			local m = summon(world, evoker, demon.tid)
			lu.assertEquals(evoker.life, 50, demon.tid)
			lu.assertEquals(evoker.max_vim, vim - 40, demon.tid)
			assertSome(world.game.level:hasEntity(m), demon.tid)
			lu.assertEquals(m.level, evoker.level, demon.tid)
			lu.assertTrue(m:reactionToward(evoker) > 0, demon.tid)
			assertSome(world.game.party:hasMember(m), demon.tid)
			lu.assertEquals(m.exp_worth, 0, demon.tid)

			if last then
				lu.assertTrue(last.dead, demon.tid)
				lu.assertNil(world.game.level:hasEntity(last), demon.tid)
			end
			for _, other in ipairs(demons) do
				lu.assertEquals(not not evoker:isTalentActive(other.tid), other == demon, demon.tid)
				local value = bonuses(evoker)[other.bonus]
				if other == demon then lu.assertTrue(value > before[other.bonus], other.bonus)
				else near(value, before[other.bonus], other.bonus) end
			end
			last = m
		end

		use(world, evoker, demons[3].tid)
		lu.assertTrue(last.dead)
		assertBonuses(evoker, before)
		lu.assertEquals(evoker.max_vim, vim)
	end

	function tests.test_a_demon_that_dies_can_be_summoned_again()
		local world = newWorld()
		local evoker = newEvoker(world)
		local demon = summon(world, evoker, IMP)
		demon:die(world.actor({faction = "enemies"}, 20, 20))
		world.endTurn()
		assertNone(evoker:isTalentActive(IMP))
		lu.assertNotIs(summon(world, evoker, IMP), demon)
	end

	function tests.test_points_in_summon_demon_and_improved_summoning_unlock_at_1_3_and_5()
		local world = newWorld()
		local evoker = newEvoker(world)
		local function known() -- how many of the demons
			local n = 0
			for _, demon in ipairs(demons) do if evoker:knowTalent(demon.tid) then n = n + 1 end end
			return n
		end
		for points, expected in ipairs{1, 1, 2, 2, 3} do
			if points > 1 then evoker:learnTalent("T_WK_SUMMON_DEMON", true) end
			lu.assertEquals(known(), expected, points.." points")
		end
		for points = 1, 5 do
			evoker:learnTalent("T_WK_IMPROVED_SUMMONING", true)
			for _, demon in ipairs(demons) do
				local m = summon(world, evoker, demon.tid)
				for i, tid in ipairs(demon.learns) do
					lu.assertEquals(m:knowTalent(tid) and true or false, points >= i * 2 - 1, tid.." at "..points)
				end
			end
		end
		evoker:unlearnTalent("T_WK_SUMMON_DEMON", 3)
		lu.assertEquals(known(), 1)
	end

	function tests.test_a_demon_levels_up_with_its_summoner()
		local world = newWorld()
		local evoker = newEvoker(world)
		for _, demon in ipairs(demons) do
			local m = summon(world, evoker, demon.tid)
			local toughness = m.combat_def + m.combat_armor
			local weapon_combat = m:getTalentLevelRaw("T_WEAPON_COMBAT")
			evoker:forceLevelup(evoker.level + 10)
			lu.assertEquals(m.level, evoker.level, demon.tid)
			lu.assertEquals(m.size_category, evoker.level / 10, demon.tid)
			lu.assertEquals(m:getTalentLevelRaw("T_WEAPON_COMBAT"), weapon_combat + 1, demon.tid)
			-- The dúathedlen relies on dodging and shadows instead.
			lu.assertEquals(m.combat_def + m.combat_armor - toughness, demon == demons[2] and 0 or 2, demon.tid)
		end
	end

	function tests.test_a_demon_returns_to_its_summoner_and_leaves_with_them()
		local world = newWorld()
		local evoker = newEvoker(world)
		local demon = summon(world, evoker, IMP)
		demon:move(15, 10, true)
		demon:check("on_act")
		lu.assertEquals(demon.x, 15)
		demon:move(25, 10, true)
		demon:check("on_act")
		lu.assertTrue(math.abs(demon.x - evoker.x) <= 5)
		lu.assertFalse(demon.dead or false)

		world.game.level:removeEntity(evoker) -- such as by taking the stairs
		demon:check("on_act")
		world.endTurn()
		lu.assertTrue(demon.dead)
	end

	-- Vim

	function tests.test_a_demon_halves_the_vim_its_summoner_gains_and_nothing_else()
		local world = newWorld()
		local evoker = newEvoker(world)
		local other = world.actor({faction = "enemies", vim = 50, max_vim = 200}, 20, 20)
		other:learnTalent("T_VIM_POOL", true)
		local function change(actor, amount)
			actor.vim = 50
			actor:incVim(amount)
			return actor.vim - 50
		end
		near(change(evoker, 10), 10)
		for _, demon in ipairs(demons) do
			summon(world, evoker, demon.tid)
			near(change(evoker, 10), 5, demon.tid)
			near(change(evoker, -10), -10, demon.tid)
		end
		near(change(other, 10), 10)
		use(world, evoker, demons[3].tid)
		near(change(evoker, 10), 10)
	end

	function tests.test_demon_kills_give_a_quarter_of_the_vim_of_a_kill_of_your_own()
		local world = newWorld()
		local evoker = newEvoker(world)
		local function kill(killer, victim)
			evoker.vim = 10
			world.actor(victim, 20, 20):die(killer)
			world.endTurn()
			return evoker.vim - 10
		end
		local own = kill(evoker, {faction = "enemies", rank = 3})
		lu.assertTrue(own > 0)
		local demon = summon(world, evoker, IMP)
		near(kill(demon, {faction = "enemies", rank = 3}), own / 4)
		near(kill(demon, {faction = evoker.faction, rank = 3}), 0)
		local other_summon = world.actor({faction = evoker.faction, summoner = evoker}, 12, 12)
		near(kill(other_summon, {faction = "enemies", rank = 3}), 0)
	end

	function tests.test_darkness_and_fears_cost_an_evoker_vim_and_everyone_else_hate()
		local world = newWorld()
		local evoker = newEvoker(world)
		local doomed = world.player("Afflicted", "Doomed", 20, 20)
		local function cost(t, resource, actor)
			local value = t[resource]
			return type(value) == "function" and value(actor, t) or value
		end
		for _, tid in ipairs{"T_CREEPING_DARKNESS", "T_DARK_TORRENT", "T_DARK_TENDRILS", "T_INSTILL_FEAR", "T_PANIC"} do
			local t = world.talents[tid]
			lu.assertTrue(cost(t, "vim", evoker) > 0, tid)
			lu.assertEquals(cost(t, "hate", evoker), 0, tid)
			lu.assertEquals(cost(t, "vim", doomed), 0, tid)
			lu.assertTrue(cost(t, "hate", doomed) > 0, tid)
			evoker:learnTalent(tid, true)
			doomed:learnTalent(tid, true)
		end
		lu.assertFalse(evoker:knowTalent("T_HATE_POOL"))
		lu.assertFalse(doomed:knowTalent("T_VIM_POOL"))
		lu.assertTrue(doomed:knowTalent("T_HATE_POOL"))

		for _, actor in ipairs{evoker, doomed} do
			actor.vim, actor.hate = 50, 50
			lu.assertTrue(use(world, actor, "T_PANIC"))
		end
		lu.assertEquals(evoker.vim, 40)
		lu.assertEquals(evoker.hate, 50)
		lu.assertEquals(doomed.vim, 50)
		lu.assertTrue(doomed.hate < 50)
	end

	-- The other talents

	function tests.test_demonic_pulse_dazes_foes_and_speeds_up_the_demon()
		local world = newWorld()
		local evoker = newEvoker(world)
		local demon = summon(world, evoker, IMP)
		local foe = world.actor({faction = "enemies"}, 12, 10)
		local immune = world.actor({faction = "enemies", stun_immune = 1}, 10, 12)
		local friend = world.actor({faction = evoker.faction}, 8, 10)
		evoker.life = 100
		lu.assertTrue(use(world, evoker, "T_WK_DEMONIC_PULSE"))
		assertSome(foe:hasEffect("EFF_DAZED"))
		assertSome(demon:hasEffect("EFF_HASTE"))
		for _, actor in ipairs{evoker, friend, immune} do
			assertNone(actor:hasEffect("EFF_DAZED"))
			assertNone(actor:hasEffect("EFF_HASTE"))
		end
		lu.assertEquals(evoker.life, 90)
		lu.assertTrue(evoker.die_at < 0)
	end

	function tests.test_flame_fury_burns_only_foes()
		local world = newWorld()
		local evoker = newEvoker(world)
		evoker:learnTalent("T_WK_FLAME_FURY", true)
		local foe = world.actor({faction = "enemies"}, 11, 10)
		local friend = world.actor({faction = evoker.faction}, 8, 10)
		local foe_life, friend_life = foe.life, friend.life
		evoker.life = 100
		lu.assertTrue(use(world, evoker, "T_WK_FLAME_FURY"))
		lu.assertTrue(foe.life < foe_life)
		lu.assertEquals(friend.life, friend_life)
		lu.assertEquals(evoker.life, 90)
	end

	function tests.test_sacrificing_life_never_heals_an_evoker_below_0_life()
		local world = newWorld()
		local evoker = newEvoker(world)
		evoker:learnTalent("T_WK_FLAME_FURY", true)
		for _, tid in ipairs{IMP, "T_WK_DEMONIC_PULSE", "T_WK_FLAME_FURY"} do
			evoker.life = -5
			assertSome(use(world, evoker, tid), tid)
			lu.assertEquals(evoker.life, -5, tid)
		end
	end

	function tests.test_demon_portal_swaps_places_heals_and_protects_or_costs_nothing()
		local world = newWorld()
		local evoker = newEvoker(world)
		evoker:learnTalent("T_WK_DEMON_PORTAL", true)
		evoker.vim = 100
		assertNone(use(world, evoker, "T_WK_DEMON_PORTAL")) -- no demon
		local demon = summon(world, evoker, IMP)
		demon:move(29, 10, true)
		evoker.vim = 100
		assertNone(use(world, evoker, "T_WK_DEMON_PORTAL")) -- too far away
		lu.assertEquals(evoker.x, 10)
		lu.assertEquals(evoker.vim, 100)

		demon:move(12, 11, true)
		evoker.life, demon.life = 1, 1
		lu.assertTrue(use(world, evoker, "T_WK_DEMON_PORTAL"))
		lu.assertEquals({evoker.x, evoker.y, demon.x, demon.y}, {12, 11, 10, 10})
		lu.assertIs(world.at(12, 11), evoker)
		lu.assertIs(world.at(10, 10), demon)
		lu.assertEquals(evoker.vim, 85)
		for _, actor in ipairs{evoker, demon} do
			lu.assertTrue(actor.life > 1)
			assertSome(actor:hasEffect("EFF_OUT_OF_PHASE"))
		end
	end

	function tests.test_speed_demon_is_shared_with_allies_and_leaves_nothing_behind()
		local world = newWorld()
		local evoker = newEvoker(world)
		evoker:learnTalent("T_WK_SPEED_DEMON", true)
		local demon = summon(world, evoker, IMP)
		local foe = world.actor({faction = "enemies"}, 12, 10)
		local bystander = world.actor({faction = evoker.faction}, 8, 10)
		local before, demon_before = bonuses(evoker), bonuses(demon)
		local foe_before = bonuses(foe)

		use(world, evoker, "T_WK_SPEED_DEMON")
		local speed = evoker.movement_speed - before.movement
		lu.assertTrue(speed > 0)
		lu.assertTrue(evoker.combat_mindpower > before.mindpower)
		near(evoker.max_life, before.max_life * 0.9)
		near(demon.movement_speed - demon_before.movement, speed)
		assertBonuses(foe, foe_before)
		assertNone(bystander:hasEffect("EFF_WK_SPEED_DEMON"))

		-- Each turn it reaches allies who arrived later, and isn't added twice to the others.
		local sentry = world.actor({faction = evoker.faction, summoner = evoker}, 8, 8)
		demon:hasEffect("EFF_WK_SPEED_DEMON").dur = 1
		evoker:fireTalentCheck("callbackOnActBase")
		assertSome(sentry:hasEffect("EFF_WK_SPEED_DEMON"))
		lu.assertEquals(demon:hasEffect("EFF_WK_SPEED_DEMON").dur, 2)
		near(demon.movement_speed - demon_before.movement, speed)

		use(world, evoker, "T_WK_SPEED_DEMON")
		assertBonuses(evoker, before)
		assertBonuses(demon, demon_before)
		assertNone(sentry:hasEffect("EFF_WK_SPEED_DEMON"))
	end

	function tests.test_abyssal_shield_protects_while_it_is_on()
		local world = newWorld()
		local evoker = newEvoker(world)
		evoker:learnTalent("T_WK_ABYSSAL_SHIELD", true)
		local before = bonuses(evoker)
		use(world, evoker, "T_WK_ABYSSAL_SHIELD")
		lu.assertTrue(evoker.combat_armor > before.armor)
		lu.assertTrue(evoker:attr("demonblood_def") > 0) -- ToME's own damage code uses this
		use(world, evoker, "T_WK_ABYSSAL_SHIELD")
		assertBonuses(evoker, before)
		assertNone(evoker:attr("demonblood_def"))
	end

	function tests.test_an_evoker_is_offered_cursed_aura_once_on_finding_an_item_to_curse()
		local world = newWorld()
		local evoker = newEvoker(world)
		evoker:move(11, 10, true)
		lu.assertTrue(evoker.chooseCursedAuraTree)
		world.dropWeapon(12, 10)
		local someone = world.actor({faction = evoker.faction, chooseCursedAuraTree = true}, 12, 11)
		someone:move(12, 10, true)
		lu.assertTrue(someone.chooseCursedAuraTree)
		someone:move(20, 20, true)
		evoker:move(12, 10, true)
		lu.assertNil(evoker.chooseCursedAuraTree)
	end

	return tests
end
