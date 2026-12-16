-- Cancel Demon Summons
local function cancelDemonSummons(self, id)
	local forms = {self.T_WK_SUMMON_DEMON_IMP, self.T_WK_SUMMON_DEMON_DUATHEDLEN, self.T_WK_SUMMON_DEMON_URUIVELLAS}
	for i, t in ipairs(forms) do
		if self:isTalentActive(t) then
			self:forceUseTalent(t, {ignore_energy=true})
		end
		-- Put other demon summons on cooldown
		if id and id ~= t then
			if self:knowTalent(t) then
				self:startTalentCooldown(t)
			end
		end
	end
end

-- Set up our act function so we don't run all over the map
local function setupAct(self)
	self.on_act = function(self) -- luacheck: ignore 432
		local tid = self.summoning_tid
		if not game.level:hasEntity(self.summoner) or self.summoner.dead or not self.summoner:isTalentActive(tid) then
			game:onTickEnd(function()self:die(self)end)
		end
		if game.level:hasEntity(self.summoner) and core.fov.distance(self.x, self.y, self.summoner.x, self.summoner.y) > 10 then
			local x, y = util.findFreeGrid(self.summoner.x, self.summoner.y, 5, true, {[engine.Map.ACTOR]=true})
			if not x then
				return
			end
			-- Clear it's targeting on teleport
			self:setTarget(nil)
			self:move(x, y, true)
			game.level.map:particleEmitter(x, y, 1, "generic_teleport", {rm=225, rM=255, gm=225, gM=255, bm=225, bM=255, am=35, aM=90})
		end
	end
end

-- And our die function to make sure our sustain is disabled properly
local function setupDie(self)
	self.on_die = function(self) -- luacheck: ignore 432
		local tid = self.summoning_tid
		game:onTickEnd(function()
			if self.summoner:isTalentActive(tid) then
				self.summoner:forceUseTalent(tid, {ignore_energy=true})
			end
		end)
		-- Pass our summoner back as the target if we're controlled...  to prevent super cheese.
		if game.player == self then
			local tg = {type="ball", radius=10}
			self:project(tg, self.x, self.y, function(tx, ty)
				local target = game.level.map(tx, ty, engine.Map.ACTOR)
				if target and target.ai_target.actor == self then
					target:setTarget(self.summoner)
				end
			end)
		end
	end
end

-- Level of a demon's Improved Summoning talent: the first is learned with 1
-- point in Improved Summoning, the second with 3 and the third with 5.
local function improvedSummoningLevel(self, offset)
	if self:getTalentLevelRaw(self.T_WK_IMPROVED_SUMMONING) < offset + 1 then return 0 end
	return math.floor(self:getTalentLevel(self.T_WK_IMPROVED_SUMMONING)) - offset
end

-- Sacrifice part of the summoner's current life; below 0 life (unlife) this would heal instead
local function payLife(self, fraction)
	if self.life > 0 then self.life = self.life * (1 - fraction) end
end

-- Draw the demon at a size that matches its size category. Each sprite is drawn
-- full size at its wk_native_size (the imp only at huge); every size step away from it
-- scales the sprite by 15%, up to wk_max_scale. Nekarcos's Visible Size
-- Categories addon scales every actor itself, so when it is loaded it does the
-- scaling instead and is only told to update.
local function updateDemonSprite(m)
	if m.nekaSizeScaling then
		m:nekaSizeScaling()
		return
	end
	local scale = util.bound(1 + 0.15 * (m.size_category - (m.wk_native_size or 3)), 0.3, m.wk_max_scale or 2)
	-- Scaled sprites grow from their top-left corner: keep them centred with
	-- their feet on the demon's tile.
	local function place(d)
		d.display_scale = scale
		d.display_x = (1 - scale) / 2
		d.display_y = 1 - (d.display_h or 1) * scale
	end
	if m.add_mos then
		for _, d in ipairs(m.add_mos) do place(d) end
	else
		place(m)
	end
	m:removeAllMOs()
	if m.x and game.level then game.level.map:updateMap(m.x, m.y) end
end

-- Bring the level-based parts of a demon up to its current level, as if it had
-- just been summoned: size, talents that scale every 10 levels, and the
-- defense or armor it gets every 5 levels.
local function updateDemonLevelBonuses(m)
	m.size_category = math.max(1, math.floor(m.level/10))
	if m.wk_sprite_size ~= m.size_category then
		m.wk_sprite_size = m.size_category
		updateDemonSprite(m)
	end
	for tid, extra in pairs(m.wk_level_talents or {}) do
		local want = math.ceil(m.level/10) + extra
		local have = m:getTalentLevelRaw(tid)
		if want > have then m:learnTalent(tid, true, want - have) end
	end
	local bonus = math.floor(m.level/5)
	if m.wk_level_def then
		m.combat_def = m.combat_def + bonus - (m.wk_def_bonus or 0)
		m.wk_def_bonus = bonus
	end
	if m.wk_level_armor then
		m.combat_armor = m.combat_armor + bonus - (m.wk_armor_bonus or 0)
		m.wk_armor_bonus = bonus
	end
end

-- Keep the active demon at its summoner's level (registered while its sustain is active)
local function demonLevelup(self, t, new_level)
	local p = self:isTalentActive(t.id)
	local m = p and p.summon
	if not m or m.dead then return end
	m.max_level = self.max_level
	m:forceLevelup(new_level)
	updateDemonLevelBonuses(m)
end

-- Kills by the active demon give its summoner half the vim of their own kills
-- (Willpower * 0.5 + 1, times the victim's rank); the demon takes the rest as
-- its due (registered while its sustain is active). The demon's due on all vim
-- gain (superload/mod/class/Actor.lua) then halves this again, to a quarter.
local DEMON_KILL_VIM_SHARE = 0.5
local function demonKillVim(self, t, src, victim)
	local p = self:isTalentActive(t.id)
	if not p or p.summon ~= src or not self:knowTalent(self.T_VIM_POOL) then return end
	if not victim or self:reactionToward(victim) > 0 then return end
	local gain = (self:getWil() * 0.5 + 1) * (victim.rank or 1) * DEMON_KILL_VIM_SHARE
	-- On tick end, like the game's own vim on kill, so a talent's cost is paid first
	game:onTickEnd(function()
		local before = self:getVim()
		self:incVim(gain)
		local got = self:getVim() - before
		if got >= 1 then
			game.logPlayer(self, _t"%s feeds you vim from its latest victim. (+%d vim)", src:getName():capitalize(), got)
		end
	end)
end

-- Build our demon
local function setupSummonedDemon(self, m, x, y, t)
	-- Set up some basic stuff
	m.display = "p"
	m.blood_color = colors.BLACK
	m.type = "demon"
	m.subtype = "summoned"
	m.demon = 1

	m.summoner_gain_exp=true
	m.faction = self.faction
	m.no_inventory_access = true
	m.rank = 2
	m.infravision = 10
	m.lite = 1
	m.no_breath = 1
	m.move_others = true
	m.fear_immune = 1

	-- Less tedium
	m.life_regen = 1
	m.stamina_regen = 1
	m.mana_regen = 1
	m.vim_regen = 1

	-- Make sure we don't gain anything from leveling
	m.autolevel = "none"
	m.unused_stats = 0
	m.unused_talents = 0
	m.unused_generics = 0
	m.unused_talents_types = 0
	m.exp_worth = 0
	m.no_points_on_levelup = true
	m.silent_levelup = true
	m.level_range = {self.level, self.level}

	-- Try to use stored AI talents to preserve tweaking over multiple summons
	m.ai_talents = self.stored_ai_talents and self.stored_ai_talents[m.name] or {}
	m.save_hotkeys = true

	-- Add them to the party
	if game.party:hasMember(self) then
		m.remove_from_party_on_death = true
		game.party:addMember(m, {
			control="no",
			type="demon",
			title=_t"demon",
			orders = {target=true, leash=true, anchor=true, talents=true},
		})
	end

	-- Build our act and die functions
	m.summoning_tid = t.id
	setupAct(m); setupDie(m)

	-- Add the demon to the level
	m:resolve() m:resolve(nil, true)
	m.max_level = self.max_level
	m:forceLevelup(self.level)
	updateDemonLevelBonuses(m)
	-- Keep the zone from raising the demon to its own level (zone level, plus up to 2) when it is added
	m._actor_adjust_level_applied = true
	game.zone:addEntity(game.level, m, "actor", x, y)
	game.level.map:particleEmitter(x, y, 1, "generic_teleport", {rm=225, rM=255, gm=225, gM=255, bm=225, bM=255, am=35, aM=90})

	-- Summons never flee
	m.ai_tactic = m.ai_tactic or {}
	m.ai_tactic.escape = 0
	if m.name == "summoned demon imp" then
		m.ai_tactic.safe_range = 2
	end

	self:attr("summoned_times", 99)
end

-- demon-summons
newTalent{
	name = "Summon Demon: Imp",
	short_name = "WK_SUMMON_DEMON_IMP",
	type = {"corruption/other", 1},
	image = "talents/wk_imp.png",
	points = 5,
	require = demons_req1,
	sustain_vim = 40,
	mode = "sustained",
	no_sustain_autoreset = true,
	cooldown = 5,
	range = 10,
	no_unlearn_last = true,
	callbackOnLevelup = demonLevelup,
	callbackOnSummonKill = demonKillVim,
	getStatBonus = function(self) local t = self:getTalentFromId(self.T_WK_SUMMON_DEMON) return t.getStatBonus(self, t) end,
	activate = function(self, t)
		cancelDemonSummons(self, t.id)

		-- Find space
		local x, y = util.findFreeGrid(self.x, self.y, 5, true, {[Map.ACTOR]=true})
		if not x then
			game.logPlayer(self, _t"Not enough space to summon!")
			return
		end

		-- Do our stat bonuses here so we only roll for crit once
		local stat_bonus = math.floor(self:spellCrit(t.getStatBonus(self, t)))

		local NPC = require "mod.class.NPC"
		local m = NPC.new{ _no_upvalues_check=true,
			name = _t"summoned demon imp", summoner = self,
			power_source = {arcane=true},
			color=colors.DARK_RED, image = "npc/demon_minor_fire_imp.png", wk_native_size = 5, wk_max_scale = 1,
			shader = "shadow_simulacrum",
			shader_args = { color = {0.4, 0.0, 0.0}, base = 0.7, time_factor = 10000 },
			desc = _t[[A summoned demon imp. It appears ready for battle.]],
			body = { INVEN = 10, MAINHAND = 1, BODY = 1, FINGER = 2},
			movement_speed = self.movement_speed,
			global_speed_base = self.global_speed,
			ai = "summoned", ai_real = "tactical",
			ai_state = { ai_move="move_complex", talent_in=1, ally_compassion=10 },
			ai_tactic = resolvers.tactic("melee"),
			size_category = math.max(1, math.floor(self.level/10)),
			max_life = resolvers.rngavg(70,80),
			life_rating = 10,
			combat_armor = 0, combat_def = 0, wk_level_def = true,
			wk_level_talents = {[Talents.T_LIGHT_ARMOUR_TRAINING]=0, [Talents.T_STAFF_MASTERY]=0, [Talents.T_WEAPON_COMBAT]=0, [Talents.T_FLAME]=0},
			inc_stats = {
				cun = stat_bonus / 2,
				mag = stat_bonus,
				wil = stat_bonus / 2,
			},
			resists = {[DamageType.FIRE] = 100},
			resolvers.talents{
				[Talents.T_LIGHT_ARMOUR_TRAINING]= math.ceil(self.level/10),
				[Talents.T_STAFF_MASTERY]= math.ceil(self.level/10),
				[Talents.T_WEAPON_COMBAT]= math.ceil(self.level/10), -- Combat Accuracy

				[Talents.T_FLAME]= math.ceil(self.level/10),

				[Talents.T_FLAMESHOCK]= improvedSummoningLevel(self, 0),
				[Talents.T_FIRE_STORM]= improvedSummoningLevel(self, 2),
				[Talents.T_BURNING_HEX]= improvedSummoningLevel(self, 4),
			},
			resolvers.inscription("RUNE:_CONTROLLED_PHASE_DOOR", {cooldown=10, range=5, dur=5, power=15}),
			resolvers.equip{
				{type="weapon", subtype="staff", autoreq=true, forbid_power_source={antimagic=true}, ego_chance = math.ceil(-100+(40*self:getTalentLevelRaw(self.T_WK_IMPROVED_SUMMONING))), not_properties = {"unique"} },
				{type="armor", subtype="cloth", autoreq=true, forbid_power_source={antimagic=true}, ego_chance = math.ceil(-100+(40*self:getTalentLevelRaw(self.T_WK_IMPROVED_SUMMONING))), not_properties = {"unique"} },
				{type="jewelry", subtype="ring", autoreq=true, forbid_power_source={antimagic=true}, ego_chance = math.ceil(-100+(40*self:getTalentLevelRaw(self.T_WK_IMPROVED_SUMMONING))), not_properties = {"unique"} },
				{type="jewelry", subtype="ring", autoreq=true, forbid_power_source={antimagic=true}, ego_chance = math.ceil(-100+(40*self:getTalentLevelRaw(self.T_WK_IMPROVED_SUMMONING))), not_properties = {"unique"} },
			},
			resolvers.sustains_at_birth(),
		}

		setupSummonedDemon(self, m, x, y, t)
		game:playSoundNear(self, "talents/spell_generic")

		payLife(self, 0.5)

		local ret = {
			summon = m
		}
		if self:knowTalent(self.T_WK_DEMON_UNITY) then
			local tal = self:getTalentFromId(self.T_WK_DEMON_UNITY)
			ret.speed = self:addTemporaryValue("combat_spellspeed", tal.getSpeedPower(self, tal)/100)
		end
		return ret
	end,
	deactivate = function(self, t, p) -- luacheck: ignore 212
		if p.summon and p.summon.summoner == self then
			p.summon:die(p.summon)
		end
		if p.speed then self:removeTemporaryValue("combat_spellspeed", p.speed) end
		return true
	end,
	info = function(self, t)
		local stat = t.getStatBonus(self)
		return ([[Summons a fire-casting imp by sacrificing 50%% of your current life. The imp knows Flame, has a Controlled Phase Door rune, and has +%d Magic, +%d Cunning, and +%d Willpower.
		Activating this talent will put all other demon summons on cooldown.
		The stat bonuses will improve with your Spellpower.]]):tformat(stat, stat/2, stat/2)
	end,
}

newTalent{
	name = "Summon Demon: Dúathedlen",
	short_name = "WK_SUMMON_DEMON_DUATHEDLEN",
	type = {"corruption/other", 1},
	image = "talents/wk_duathedlen.png",
	points = 5,
	require = demons_req1,
	sustain_vim = 40,
	mode = "sustained",
	no_sustain_autoreset = true,
	cooldown = 5,
	range = 10,
	no_unlearn_last = true,
	callbackOnLevelup = demonLevelup,
	callbackOnSummonKill = demonKillVim,
	getStatBonus = function(self) local t = self:getTalentFromId(self.T_WK_SUMMON_DEMON) return t.getStatBonus(self, t) end,
	activate = function(self, t)
		cancelDemonSummons(self, t.id)

		-- Find space
		local x, y = util.findFreeGrid(self.x, self.y, 5, true, {[Map.ACTOR]=true})
		if not x then
			game.logPlayer(self, _t"Not enough space to summon!")
			return
		end

		-- Do our stat bonuses here so we only roll for crit once
		local stat_bonus = math.floor(self:spellCrit(t.getStatBonus(self, t)))

		local NPC = require "mod.class.NPC"
		local m = NPC.new{ _no_upvalues_check=true,
			name = _t"summoned demon dúathedlen", summoner = self,
			power_source = {arcane=true},
			color=colors.DARK_GREY, image="invis.png", add_mos = {{image="npc/demon_major_duathedlen.png", display_h=2, display_y=-1}}, wk_native_size = 3,
			shader = "shadow_simulacrum",
			shader_args = { color = {0.1, 0.1, 0.1}, base = 0.9, time_factor = 10000 },
			desc = _t[[A summoned shadow demon shrouded in shadows. It wields daggers and appears ready for battle.]],
			body = { INVEN = 10, MAINHAND = 1, OFFHAND = 1, BODY = 1},
			movement_speed = self.movement_speed,
			global_speed_base = self.global_speed,
			ai = "summoned", ai_real = "tactical",
			ai_state = { ai_move="move_complex", talent_in=3, ally_compassion=10 },
			ai_tactic = resolvers.tactic("melee"),
			size_category = math.max(1, math.floor(self.level/10)),
			max_life = resolvers.rngavg(100,120),
			life_rating = 13,
			combat_armor = 0, combat_def = 0,
			wk_level_talents = {[Talents.T_LIGHT_ARMOUR_TRAINING]=0, [Talents.T_WEAPON_COMBAT]=0, [Talents.T_KNIFE_MASTERY]=0, [Talents.T_DARK_VISION]=0, [Talents.T_SHADOWSTEP]=0, [Talents.T_COUNTER_ATTACK]=0},
			inc_stats = {
				mag = stat_bonus / 2,
				cun = stat_bonus / 2,
				dex = stat_bonus,
			},

			resists = {[DamageType.DARKNESS] = 100},

			resolvers.talents{
				[Talents.T_LIGHT_ARMOUR_TRAINING]= math.ceil(self.level/10),
				[Talents.T_WEAPON_COMBAT]= math.ceil(self.level/10), -- Combat Accuracy
				[Talents.T_KNIFE_MASTERY] = math.ceil(self.level/10),
				[Talents.T_DARK_VISION] = math.ceil(self.level/10),

				[Talents.T_SHADOWSTEP]= math.ceil(self.level/10),
				[Talents.T_COUNTER_ATTACK]= math.ceil(self.level/10),


				[Talents.T_SHADOW_COMBAT]= improvedSummoningLevel(self, 0),
				[Talents.T_SHADOW_GRASP]= improvedSummoningLevel(self, 2),
				[Talents.T_SHADOW_VEIL]= improvedSummoningLevel(self, 4),
			},
			resolvers.equip{
				{type="weapon", subtype="dagger", autoreq=true, forbid_power_source={antimagic=true}, ego_chance = math.ceil(-100+(40*self:getTalentLevelRaw(self.T_WK_IMPROVED_SUMMONING))), not_properties = {"unique"} },
				{type="weapon", subtype="dagger", autoreq=true, forbid_power_source={antimagic=true}, ego_chance = math.ceil(-100+(40*self:getTalentLevelRaw(self.T_WK_IMPROVED_SUMMONING))), not_properties = {"unique"} },
				{type="armor", subtype="light", autoreq=true, forbid_power_source={antimagic=true}, ego_chance = math.ceil(-100+(40*self:getTalentLevelRaw(self.T_WK_IMPROVED_SUMMONING))), not_properties = {"unique"} },
			},
			resolvers.sustains_at_birth(),
		}

		setupSummonedDemon(self, m, x, y, t)
		game:playSoundNear(self, "talents/spell_generic")

		payLife(self, 0.5)

		local ret = {
			summon = m
		}
		if self:knowTalent(self.T_WK_DEMON_UNITY) then
			local tal = self:getTalentFromId(self.T_WK_DEMON_UNITY)
			ret.resist = self:addTemporaryValue("resists", {all= tal.getDefensePower(self, tal)})
		end
		return ret
	end,
	deactivate = function(self, t, p) -- luacheck: ignore 212
		if p.summon and p.summon.summoner == self then
			p.summon:die(p.summon)
		end
		if p.resist then self:removeTemporaryValue("resists", p.resist) end
		return true
	end,
	info = function(self, t)
		local stat = t.getStatBonus(self)
		return ([[Summons a shadow demon by sacrificing 50%% of your current life. The dúathedlen can see through shadows, knows Shadowstep and Counter Attack, and has +%d Dexterity, +%d Cunning, and +%d Magic.
		Activating this talent will put all other demon summons on cooldown.
		The stat bonuses will improve with your Spellpower.]]):tformat(stat, stat/2, stat/2)
	end,
}

newTalent{
	name = "Summon Demon: Uruivellas",
	short_name = "WK_SUMMON_DEMON_URUIVELLAS",
	type = {"corruption/other", 1},
	image = "talents/wk_uruivellas.png",
	points = 5,
	require = demons_req1,
	sustain_vim = 40,
	mode = "sustained",
	no_sustain_autoreset = true,
	cooldown = 5,
	range = 10,
	no_unlearn_last = true,
	callbackOnLevelup = demonLevelup,
	callbackOnSummonKill = demonKillVim,
	getStatBonus = function(self) local t = self:getTalentFromId(self.T_WK_SUMMON_DEMON) return t.getStatBonus(self, t) end,
	activate = function(self, t)
		cancelDemonSummons(self, t.id)

		-- Find space
		local x, y = util.findFreeGrid(self.x, self.y, 5, true, {[Map.ACTOR]=true})
		if not x then
			game.logPlayer(self, _t"Not enough space to summon!")
			return
		end

		-- Do our stat bonuses here so we only roll for crit once
		local stat_bonus = math.floor(self:spellCrit(t.getStatBonus(self, t)))

		local NPC = require "mod.class.NPC"
		local m = NPC.new{ _no_upvalues_check=true,
			name = _t"summoned demon uruivellas", summoner = self,
			power_source = {arcane=true},
			color=colors.DARK_GREEN, image="invis.png", add_mos = {{image="npc/demon_major_uruivellas.png", display_h=2, display_y=-1}}, wk_native_size = 5,
			shader = "shadow_simulacrum",
			shader_args = { color = {0.3, 0.3, 0.0}, base = 0.3, time_factor = 10000 },
			desc = _t[[A summoned minotaur-like demon wielding a large rusty axe in both hands and clad in soiled heavy armor. It appears ready for battle.]],
			body = { INVEN = 10, MAINHAND = 1, HANDS = 1, BODY = 1},
			movement_speed = self.movement_speed,
			global_speed_base = self.global_speed,
			ai = "summoned", ai_real = "tactical",
			ai_state = { ai_move="move_complex", talent_in=3, ally_compassion=10 },
			ai_tactic = resolvers.tactic("melee"),
			size_category = math.max(1, math.floor(self.level/10)),
			max_life = resolvers.rngavg(150,170),
			life_rating = 16,
			combat_armor = 0, combat_def = 0, wk_level_armor = true,
			wk_level_talents = {[Talents.T_ARMOUR_TRAINING]=1, [Talents.T_WEAPON_COMBAT]=0, [Talents.T_WEAPONS_MASTERY]=0, [Talents.T_RUIN]=0, [Talents.T_ACID_BLOOD]=0},
			inc_stats = {
				str = stat_bonus,
				mag = stat_bonus / 2,
				con = stat_bonus / 2,
			},

			resists = {[DamageType.BLIGHT] = 100},

			resolvers.talents{
				[Talents.T_ARMOUR_TRAINING]= 1 + math.ceil(self.level/10),
				[Talents.T_WEAPON_COMBAT]= math.ceil(self.level/10), -- Combat Accuracy
				[Talents.T_WEAPONS_MASTERY]= math.ceil(self.level/10),

				[Talents.T_RUIN]= math.ceil(self.level/10),
				[Talents.T_ACID_BLOOD]= math.ceil(self.level/10),

				[Talents.T_RUSH]= improvedSummoningLevel(self, 0),
				[Talents.T_DRAINING_ASSAULT]= improvedSummoningLevel(self, 2),
				[Talents.T_BLINDSIDE]= improvedSummoningLevel(self, 4),

			},
			resolvers.equip{
				{type="weapon", subtype="battleaxe", autoreq=true, forbid_power_source={antimagic=true}, ego_chance = math.ceil(-100+(40*self:getTalentLevelRaw(self.T_WK_IMPROVED_SUMMONING))), not_properties = {"unique"} },
				{type="armor", subtype="heavy", autoreq=true, forbid_power_source={antimagic=true}, ego_chance = math.ceil(-100+(40*self:getTalentLevelRaw(self.T_WK_IMPROVED_SUMMONING))), not_properties = {"unique"} },
				{type="armor", subtype="hands", autoreq=true, forbid_power_source={antimagic=true}, ego_chance = math.ceil(-100+(40*self:getTalentLevelRaw(self.T_WK_IMPROVED_SUMMONING))), not_properties = {"unique"} },
			},
			resolvers.sustains_at_birth(),
		}

		setupSummonedDemon(self, m, x, y, t)
		game:playSoundNear(self, "talents/spell_generic")

		payLife(self, 0.5)

		local ret = {
			summon = m
		}
		if self:knowTalent(self.T_WK_DEMON_UNITY) then
			local tal = self:getTalentFromId(self.T_WK_DEMON_UNITY)
			ret.power = self:addTemporaryValue("combat_mindpower", tal.getOffensePower(self, tal))
		end
		return ret
	end,
	deactivate = function(self, t, p) -- luacheck: ignore 212
		if p.summon and p.summon.summoner == self then
			p.summon:die(p.summon)
		end
		if p.power then self:removeTemporaryValue("combat_mindpower", p.power) end
		return true
	end,
	info = function(self, t)
		local stat = t.getStatBonus(self)
		return ([[Summons a strong minotaur-like demon by sacrificing 50%% of your current life. The uruivellas has Acid Blood, knows Ruin, and has +%d Strength, +%d Magic, and +%d Constitution.
		Activating this talent will put all other demon summons on cooldown.
		The stat bonuses will improve with your Spellpower.]]):tformat(stat, stat/2, stat/2)
	end,
}

newTalent{
	name = "Summon Demon",
	short_name = "WK_SUMMON_DEMON",
	type = {"corruption/demon-summons", 1},
	image = "talents/wk_summon_demon.png",
	points = 5,
	require = demons_req1,
	mode = "passive",
	range = 10,
	unlearn_on_clone = true,
	getStatBonus = function(self, t) return self:combatTalentSpellDamage(t, 5, 100) end,
	on_learn = function(self, t)
		if self:getTalentLevelRaw(t) >= 1 and not self:knowTalent(self.T_WK_SUMMON_DEMON_IMP) then
			self:learnTalent(self.T_WK_SUMMON_DEMON_IMP, true)
		end
		if self:getTalentLevelRaw(t) >= 3 and not self:knowTalent(self.T_WK_SUMMON_DEMON_DUATHEDLEN) then
			self:learnTalent(self.T_WK_SUMMON_DEMON_DUATHEDLEN, true)
		end
		if self:getTalentLevelRaw(t) >= 5 and not self:knowTalent(self.T_WK_SUMMON_DEMON_URUIVELLAS) then
			self:learnTalent(self.T_WK_SUMMON_DEMON_URUIVELLAS, true)
		end
	end,
	on_unlearn = function(self, t)
		if self:getTalentLevelRaw(t) < 1 and self:knowTalent(self.T_WK_SUMMON_DEMON_IMP) then
			self:unlearnTalent(self.T_WK_SUMMON_DEMON_IMP)
		end
		if self:getTalentLevelRaw(t) < 3 and self:knowTalent(self.T_WK_SUMMON_DEMON_DUATHEDLEN) then
			self:unlearnTalent(self.T_WK_SUMMON_DEMON_DUATHEDLEN)
		end
		if self:getTalentLevelRaw(t) < 5 and self:knowTalent(self.T_WK_SUMMON_DEMON_URUIVELLAS) then
			self:unlearnTalent(self.T_WK_SUMMON_DEMON_URUIVELLAS)
		end
	end,
	info = function(self, t)
		local bonus = t.getStatBonus(self, t)
		local range = self:getTalentRange(t)
		return([[Lets you summon a demon by sacrificing 50%% of your current life. Your demon's primary stat is improved by %d and its two secondary stats by %d.
		At talent level 1 you may summon a fiery imp, at level 3 a shadowy dúathedlen, and at level 5 a grotesque uruivellas.
		Your demon is always your level, and it takes its due: while it is summoned, all vim you gain is halved. Its kills give you vim too, a quarter of what your own kill would. If it gets more than %d tiles away from you, it rematerializes near you.
		Only one demon may be summoned at a time. The stat bonuses will improve with your Spellpower.]]):tformat(bonus, bonus/2, range)
	end,
}

newTalent{
	name = "Demon Unity", short_name = "WK_DEMON_UNITY",
	type = {"corruption/demon-summons", 2},
	image = "talents/wk_unity.png",
	points = 5,
	require = demons_req2,
	mode = "passive",
	getSpeedPower = function(self, t) return self:combatTalentSpellDamage(t, 5, 15) end,
	getDefensePower = function(self, t) return self:combatTalentSpellDamage(t, 1, 10) end,
	getOffensePower = function(self, t) return self:combatTalentSpellDamage(t, 10, 30) end,
	info = function(self, t)
		local speed = t.getSpeedPower(self, t)
		local defense = t.getDefensePower(self, t)
		local offense = t.getOffensePower(self, t)
		return([[While your imp is summoned you gain %d%% spell speed, while your dúathedlen is summoned %d%% to all resistances, and while your uruivellas is summoned %d Mindpower.
		(Takes effect when you summon the demon.)
		These bonuses scale with your Spellpower.]]):tformat(speed, defense, offense)
	end,
}

newTalent{
	name = "Flame Fury", short_name = "WK_FLAME_FURY",
    image = "talents/wk_flame_fury.png",
	type = {"corruption/demon-summons", 3},
	points = 5,
	require = demons_req3,
	vim = 10,
	cooldown = 10,
	tactical = { ATTACKAREA = 2, DISABLE = 2, ESCAPE = 2 },
	direct_hit = true,
	requires_target = true,
	range = 0,
	radius = function(self, t) return math.floor(self:combatTalentScale(t, 2, 6)) end,
	target = function(self, t)
		return {type="ball", range=self:getTalentRange(t), radius=self:getTalentRadius(t), friendlyfire=false, talent=t}
	end,
	getDamage = function(self, t) return self:combatTalentSpellDamage(t, 28, 180) end,
	action = function(self, t)
		local tg = self:getTalentTarget(t)
		self:project(tg, self.x, self.y, DamageType.FIREKNOCKBACK_MIND, {dist=3, dam=self:spellCrit(t.getDamage(self, t))})
		game.level.map:particleEmitter(self.x, self.y, tg.radius, "ball_fire", {radius=tg.radius})
		game:playSoundNear(self, "talents/fire")

		payLife(self, 0.1)
		return true
	end,
	info = function(self, t)
		local damage = t.getDamage(self, t)
		local radius = self:getTalentRadius(t)
		return ([[You sacrifice 10%% of your current life to channel the power of the Fearscape that resides in your demons. A wave of fire bursts from you in radius %d, setting foes ablaze for %0.2f fire damage over 3 turns and trying to knock them back 3 tiles.
		The damage will increase with your Spellpower, and the chance to knock back with your Mindpower.]]):tformat(radius, damDesc(self, DamageType.FIRE, damage))
	end,
}

newTalent{
	name = "Improved Summoning",
	short_name = "WK_IMPROVED_SUMMONING",
	type = {"corruption/demon-summons", 4},
	image = "talents/wk_major_summoning.png",
	points = 5,
	require = demons_req4,
	mode = "passive",
	info = function(self, t)
		return([[As you improve your skill at summoning, your demons learn new talents and use them at a higher level.
		Your demons learn their first talent at 1 point in this talent, their second at 3 points and their third at 5 points. Each talent's level rises with your talent level in Improved Summoning (currently %d / %d / %d).
		Imp: Flameshock, Fire Storm, and Burning Hex.
		Dúathedlen: Shadow Combat, Shadow Grasp, and Shadow Veil.
		Uruivellas: Rush, Draining Assault, and Blindside.
		As your Improved Summoning talent increases, so does the chance of your demons being summoned with improved gear (ego chance).]]):tformat(improvedSummoningLevel(self, 0), improvedSummoningLevel(self, 2), improvedSummoningLevel(self, 4))
	end,
}
