-- A short imitation of ToME for the unit tests: actors with talents, effects and vim, on a level, with the
-- addon loaded through its own hook. The same scenarios (cases/evoker_behavior.lua) run on ToME itself in
-- the integration tests (see tome.lua), so it can't drift from the game without a test failing.

local engine = require "support.engine"

local M = {}

local function noop() end

string.tformat = string.format -- luacheck: ignore 122 142 143
function string.capitalize(s) return s:sub(1, 1):upper()..s:sub(2) end -- luacheck: ignore 122 142 143

local util = {}
function util.bound(i, min, max) return math.min(math.max(i, min), max) end
function util.getval(value, ...)
	if type(value) == "function" then return value(...) end
	return value
end

--- A table where every T_SOMETHING is its own name. The integration tests fail if a name isn't real.
local function talentIds(t)
	return setmetatable(t, {__index = function(_, k)
		if type(k) == "string" and k:match("^T_") then return k end
	end})
end

--- Load hooks/load.lua, run its ToME:load hook, and return what it adds to the game.
-- opts.no_ashes: without the Ashes of Urh'Rok DLC.
function M.load(opts)
	local game = opts and opts.game or {}
	local loaded = {talents = {}, trees = {}, effects = {}, births = {}, hooks = {}, files = {}, choices = {}}
	local modules = {}
	local Map = {ACTOR = "actor"}
	local particles = {new = noop}
	local DamageType = {FIRE = "FIRE", BLIGHT = "BLIGHT", DARKNESS = "DARKNESS", FIREKNOCKBACK_MIND = "FIREKNOCKBACK_MIND"}
	-- Each resolver becomes a function that sets up the actor when it's resolved.
	local function ignored() return noop end
	local resolvers = {
		rngavg = function(min, max) return (min + max) / 2 end, tactic = function() return {} end,
		auto_equip_filters = ignored, equip = ignored, equipbirth = ignored, inscription = ignored,
		sustains_at_birth = ignored,
		talents = function(list)
			return function(actor) for tid, level in pairs(list) do actor:learnTalent(tid, true, level) end end
		end,
	}

	local Talents = talentIds{
		talents_def = loaded.talents, talents_types_def = loaded.trees,
		main_env = {damDesc = function(_, _, damage) return damage end},
	}
	if not (opts and opts.no_ashes) then loaded.trees["corruption/doom-covenant"] = true end
	for name, hate in pairs{CREEPING_DARKNESS = 5, DARK_TORRENT = 5, DARK_TENDRILS = 5, INSTILL_FEAR = 5, PANIC = 1} do
		loaded.talents["T_"..name] = {
			id = "T_"..name, mode = "activated", hate = hate, action = function() return true end,
		}
	end
	loaded.talents.T_DEFILING_TOUCH = {chooseCursedAuraTree = function(self)
		return game.level.items[self.x..","..self.y]
	end}

	local base = {
		_t = function(s) return s end, require = function(name) return assert(modules[name], "no stub for "..name) end,
		util = util, game = game, resolvers = resolvers, Talents = Talents, ActorTalents = Talents,
		DamageType = DamageType, Map = Map, Particles = particles, engine = {Map = Map},
		core = {fov = {distance = function(x1, y1, x2, y2) return math.max(math.abs(x1 - x2), math.abs(y1 - y2)) end}},
		colors = {BLACK = 1, DARK_RED = 1, DARK_GREY = 1, DARK_GREEN = 1},
		newEffect = function(def) loaded.effects["EFF_"..def.name] = def end,
		newTalentType = function(def) loaded.trees[def.type] = def end,
		newTalent = function(def)
			def.id, def.mode = "T_"..def.short_name, def.mode or "activated"
			local reversed = {} -- ToME also lets talents call t:_getSpeed(self)
			for k, f in pairs(def) do
				if type(f) == "function" then reversed["_"..k] = function(t, self, ...) return f(self, t, ...) end end
			end
			for k, f in pairs(reversed) do def[k] = f end
			loaded.talents[def.id] = def
		end,
		newBirthDescriptor = function(def) loaded.births[def.name] = def end,
		getBirthDescriptor = function(type, name)
			assert(type == "class" and name == "Defiler")
			return {descriptor_choices = {subclass = loaded.choices}}
		end,
	}
	local env = engine.env(base)
	local function loadDefinition(_, path) -- ToME mounts the data folder as /data-<short_name>/
		path = path:gsub("^/data%-"..engine.init().short_name.."/", "data/")
		loaded.files[path] = true
		engine.load(path, env)
	end
	base.load = function(path) loadDefinition(nil, path) end
	Talents.loadDefinition = loadDefinition

	modules["engine.class"] = {bindHook = function(_, name, f) loaded.hooks[name] = f end}
	modules["engine.interface.ActorTalents"] = Talents
	modules["engine.interface.ActorTemporaryEffects"] = {loadDefinition = loadDefinition}
	modules["engine.Birther"] = {
		loadDefinition = loadDefinition,
		getBirthDescriptor = function(_, _, name)
			assert(name == "Demonologist")
			return {copy = {class_start_check = function(self) self.starting_zone = "ashes-urhrok+searing-halls" end}}
		end,
	}
	loaded.modules, loaded.env = modules, env

	engine.load("hooks/load.lua", env)
	loaded.hooks["ToME:load"]()
	return loaded
end

-- Actors, with ToME's method names.
local function newActorClass(game, loaded, onTickEnd)
	local Actor = {}
	local talents = loaded.talents
	for id in pairs(loaded.effects) do Actor[id] = id end
	for _, id in ipairs{"EFF_DAZED", "EFF_HASTE", "EFF_OUT_OF_PHASE"} do
		Actor[id] = id
		loaded.effects[id] = {activate = noop}
	end

	local function add(self, field, value, sign)
		if type(value) == "table" then
			self[field] = self[field] or {}
			for k, v in pairs(value) do self[field][k] = (self[field][k] or 0) + v * sign end
		else self[field] = (self[field] or 0) + value * sign end
	end
	function Actor:addTemporaryValue(field, value)
		add(self, field, value, 1)
		return {field, value}
	end
	function Actor:removeTemporaryValue(field, id)
		assert(field == id[1])
		add(self, field, id[2], -1)
	end
	function Actor:talentTemporaryValue(p, field, value) table.insert(p, self:addTemporaryValue(field, value)) end
	Actor.effectTemporaryValue = Actor.talentTemporaryValue
	local function removeAll(self, p) for _, id in ipairs(p) do self:removeTemporaryValue(id[1], id) end end
	function Actor:attr(name, change)
		if change then self[name] = (self[name] or 0) + change end
		return self[name] ~= 0 and self[name] or nil
	end

	function Actor:getName() return self.name end
	function Actor:getWil() return 20 end
	function Actor:getVim() return self.vim end
	function Actor:combatMindpower() return 20 end
	function Actor:spellCrit(value) return value end
	-- Any numbers that grow with the talent will do: the tests aren't about balance.
	function Actor:combatTalentScale(t, low) return low + self:getTalentLevel(t) end
	Actor.combatTalentSpellDamage, Actor.combatTalentMindDamage = Actor.combatTalentScale, Actor.combatTalentScale
	function Actor:combatTalentStatDamage(_, _, low) return low end
	function Actor:canBe(what) return not self[what.."_immune"] end
	function Actor:reactionToward(other) return self.faction == other.faction and 100 or -100 end
	function Actor:check(what) if self[what] then self[what](self) end end
	Actor.setTarget, Actor.addParticles, Actor.removeParticles, Actor.removeAllMOs = noop, noop, noop, noop

	-- Talents

	local function idOf(t) return type(t) == "table" and t.id or t end
	function Actor:getTalentLevelRaw(t) return self.talents[idOf(t)] or 0 end
	Actor.getTalentLevel = Actor.getTalentLevelRaw
	function Actor:knowTalent(t) return self:getTalentLevelRaw(t) > 0 end
	function Actor:knowTalentType() return false end
	function Actor:getTalentFromId(tid) return talents[tid] end
	function Actor:getTalentRange(t) return util.getval(t.range, self, t) end
	function Actor:getTalentRadius(t) return util.getval(t.radius, self, t) end
	function Actor:getTalentTarget(t) return t.target(self, t) end
	function Actor:isTalentActive(tid) return self.sustain_talents[tid] end
	function Actor:startTalentCooldown(tid) self.talents_cd[tid] = true end
	function Actor:learnPool(t)
		for _, resource in ipairs{"vim", "hate"} do
			if util.getval(t[resource], self, t) or t["sustain_"..resource] then
				self.talents["T_"..resource:upper().."_POOL"] = 1
			end
		end
	end
	function Actor:learnTalent(tid, _, nb)
		self.talents[tid] = self:getTalentLevelRaw(tid) + (nb or 1)
		local t = talents[tid]
		if not t or self.talents[tid] == 0 then return end
		self:learnPool(t)
		if t.on_learn then t.on_learn(self, t) end
		if t.passives then
			removeAll(self, self.passives[tid] or {})
			self.passives[tid] = {}
			t.passives(self, t, self.passives[tid])
		end
	end
	function Actor:unlearnTalent(tid, nb)
		self.talents[tid] = self.talents[tid] - (nb or 1)
		if talents[tid].on_unlearn then talents[tid].on_unlearn(self, talents[tid]) end
	end
	function Actor:useTalent(tid)
		local t, active = talents[tid], self.sustain_talents[tid]
		if self.talents_cd[tid] then return false end
		if t.mode == "activated" then
			local vim, hate = util.getval(t.vim, self, t) or 0, util.getval(t.hate, self, t) or 0
			local ret = t.action(self, t)
			if ret then
				if vim ~= 0 then self:incVim(-vim) end
				self.hate = self.hate - hate
			end
			return ret
		elseif active then
			local ret = t.deactivate(self, t, active)
			removeAll(self, active)
			self.sustain_talents[tid] = nil
			self.max_vim = self.max_vim + t.sustain_vim
			self:startTalentCooldown(tid)
			return ret
		end
		local ret = t.activate(self, t)
		if ret then
			self.sustain_talents[tid] = ret
			self.max_vim = self.max_vim - t.sustain_vim
		end
		return ret
	end
	Actor.forceUseTalent = Actor.useTalent
	function Actor:fireTalentCheck(event, ...)
		for tid in pairs(self.talents) do
			local t = talents[tid]
			if t and t[event] and (t.mode ~= "sustained" or self.sustain_talents[tid]) then t[event](self, t, ...) end
		end
	end

	-- Effects

	function Actor:hasEffect(id) return self.effects[id] end
	function Actor:setEffect(id, dur, p)
		self:removeEffect(id)
		p.dur = dur
		self.effects[assert(id, "no such effect")] = p
		loaded.effects[id].activate(self, p)
	end
	function Actor:removeEffect(id)
		removeAll(self, self.effects[id] or {})
		self.effects[id] = nil
	end

	-- Vim, life and levels

	function Actor:incVim(value) self.vim = util.bound(self.vim + value, 0, self.max_vim) end
	function Actor:heal(value) self.life = math.min(self.life + value, self.max_life) end
	function Actor:die(killer)
		if self.dead then return end
		self.dead = true
		game.level:removeEntity(self)
		self:check("on_die")
		if killer:knowTalent("T_VIM_POOL") and killer:reactionToward(self) <= 0 then
			onTickEnd(function() killer:incVim((killer:getWil() * 0.5 + 1) * self.rank) end)
		end
		if killer.summoner then killer.summoner:fireTalentCheck("callbackOnSummonKill", killer, self) end
	end
	function Actor:forceLevelup(level)
		self.level = level
		self:fireTalentCheck("callbackOnLevelup", level)
	end

	-- The level

	function Actor:move(x, y)
		if self.x then game.level.map:set(self.x, self.y, nil) end
		self.x, self.y = x, y
		game.level.map:set(x, y, self)
		loaded.hooks["Actor:move"](self, {moved = true})
		return true
	end
	function Actor:projectApply(tg, x, y, _, f)
		for i = x - tg.radius, x + tg.radius do for j = y - tg.radius, y + tg.radius do
			local target = game.level.map(i, j)
			if target and (tg.friendlyfire ~= false or self:reactionToward(target) < 0) then f(target) end
		end end
	end
	function Actor:project(tg, x, y, _, dam)
		self:projectApply(tg, x, y, nil, function(target) target.life = target.life - dam.dam end)
	end

	function Actor:resolve()
		while self[1] do table.remove(self, 1)(self) end
	end
	return Actor
end

--- A new empty level. See tome.lua for what the two worlds have in common.
function M.world()
	local on_tick_end = {}
	local function onTickEnd(_, f) table.insert(on_tick_end, f) end
	local game = {playSoundNear = noop, logPlayer = noop, onTickEnd = onTickEnd}
	local loaded = M.load{game = game}
	local Actor = newActorClass(game, loaded, function(f) onTickEnd(nil, f) end)
	Actor = engine.superloadActor(Actor, {})
	local meta = {__index = talentIds(Actor)}

	local tiles = {}
	game.level = {
		entities = {}, items = {},
		map = setmetatable({
			particleEmitter = noop, updateMap = noop,
			set = function(_, x, y, actor) tiles[x..","..y] = actor end,
		}, {__call = function(_, x, y) return tiles[x..","..y] end}),
		hasEntity = function(self, e) return self.entities[e] end,
		addEntity = function(self, e) self.entities[e] = e end,
		removeEntity = function(self, e)
			self.entities[e] = nil
			game.level.map:set(e.x, e.y, nil)
		end,
	}
	game.zone = {addEntity = function(_, level, e, _, x, y)
		level:addEntity(e)
		e:move(x, y)
	end}
	local members = {}
	game.party = {
		hasMember = function(_, actor) return members[actor] end,
		addMember = function(_, actor, def) members[actor] = def end,
	}
	loaded.env.util = setmetatable({findFreeGrid = function(x, y, radius)
		for i = x - radius, x + radius do for j = y - radius, y + radius do
			if not game.level.map(i, j) and math.abs(i - x) <= 1 and math.abs(j - y) <= 1 then return i, j end
		end end
	end}, {__index = util})

	local function new(props)
		local actor = setmetatable(props, meta)
		for name, value in pairs{
			level = 1, rank = 2, life = 100, max_life = 100, vim = 200, max_vim = 200, hate = 100, die_at = 0,
			combat_armor = 0, combat_def = 0, combat_mindpower = 0, combat_spellspeed = 1, movement_speed = 1, global_speed = 1,
		} do if actor[name] == nil then actor[name] = value end end
		for _, name in ipairs{"talents", "talents_cd", "sustain_talents", "effects", "passives", "resists", "energy"} do
			actor[name] = actor[name] or {}
		end
		return actor
	end
	loaded.modules["mod.class.NPC"] = {new = new}

	local world = {game = game, talents = loaded.talents}
	function world.endTurn()
		while on_tick_end[1] do table.remove(on_tick_end, 1)() end
	end
	function world.at(x, y) return game.level.map(x, y) end
	function world.dropWeapon(x, y) game.level.items[x..","..y] = true end
	function world.actor(props, x, y)
		local actor = new(props)
		game.zone:addEntity(game.level, actor, "actor", x, y)
		return actor
	end
	function world.player(_, subclass, x, y)
		local player = new{name = "player", player = true, faction = "players"}
		local birth = loaded.births[subclass] or {copy = {}, talents = {}}
		for k, v in pairs(birth.copy) do player[k] = v end
		for tid, level in pairs(birth.talents) do player:learnTalent(tid, true, level) end
		player:resolve()
		game.party:addMember(player, {})
		game.zone:addEntity(game.level, player, "actor", x, y)
		return player
	end
	return world
end

return M
