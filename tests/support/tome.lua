-- Loads ToME itself for the integration tests: the installed game's classes, talents, effects, items and
-- birth descriptors, those of Ashes of Urh'Rok, and then the addon through its own hook. Only what needs
-- the game's window is replaced: drawing, sound, dialogs and the field of view, which is written in C.
--
-- Loading it replaces some of Lua's own functions, as ToME does, so it's never used by the unit tests.

local engine = require "support.engine"
local gamecode = require "support.gamecode"

local M = {}

local function noop() end

-- For drawing: any field or call gives the same thing again.
local drawing = {}
setmetatable(drawing, {
	__index = setmetatable({}, {__index = function() return drawing end}), __newindex = noop,
	__call = function() return drawing end, __concat = function() return "" end,
	__add = function() return drawing end, __mul = function() return drawing end, __pow = function() return drawing end,
})

-- Every tile can be seen and reached.
local fov = {
	set_actor_vision_size_base = noop, set_algorithm_base = noop, set_permissiveness_base = noop,
	set_vision_shape_base = noop, newCache = function() return drawing end,
	distance = function(x1, y1, x2, y2) return math.max(math.abs(x1 - x2), math.abs(y1 - y2)) end,
	calc_circle = function(x, y, w, h, radius, _, apply)
		for i = math.max(0, x - radius), math.min(w - 1, x + radius) do
			for j = math.max(0, y - radius), math.min(h - 1, y + radius) do apply(nil, i, j) end
		end
	end,
	line_base = function() return setmetatable({}, {__index = {step = noop, set_corner_block = noop}}) end,
}

local function setGlobals(files)
	__uids, __addons_superload_order = {}, {}
	core = setmetatable({fov = fov}, {__index = function() return drawing end})
	fs = {
		exists = function(path) return files[path:sub(2)] ~= nil end, getRealPath = noop, list = function() return {} end,
	}
	config = {settings = {log_detail_ai = 0, tome = {smooth_move = 0}}}
	profile = {mod = {allow_build = {}}, incrDataProfile = noop}
	world = {gainAchievement = noop, unlockShimmer = noop}
	rng = M.rng

	local stock_loadfile = loadfile
	function loadfile(path)
		local text = files[path:sub(2)]
		-- ToME logs everything it does. LuaUnit needs the real print.
		if text then return loadstring("local function print() end "..text, "@"..path) end
		return stock_loadfile((path:gsub("^/data%-evoker/", "data/")))
	end
	function dofile(path) return assert(loadfile(path))() end

	local replaced = {config = config, lpeg = drawing, slt2 = drawing, Json2 = drawing}
	for _, name in ipairs{"Chat", "KeyBind", "Particles", "Savefile", "Shader", "Tiles"} do
		replaced["engine."..name] = drawing
	end
	table.insert(package.loaders, 2, function(name)
		if replaced[name] or name:match("^engine%.ui%.") or name:match("%.dialogs%.") then
			return function() return replaced[name] or drawing end
		end
		local path = "/"..name:gsub("%.", "/")..".lua"
		if name == "mod.class.Actor" then return function()
			assert(loadfile(path))(name)
			return engine.superloadActor(package.loaded[name], {}, name)
		end end
		return files[path:sub(2)] and assert(loadfile(path))
	end)
end

-- Rolls the average, or for a chance, succeeds if it's at least even.
M.rng = {
	avg = function(min, max) return math.floor((min + max) / 2) end,
	chance = function(n) return n <= 2 end,
	float = function(min, max) return (min + max) / 2 end,
	mbonus = function(max, level, max_level) return math.floor(max * level / max_level) end,
	normal = function(mean) return mean end,
	percent = function(chance) return chance >= 50 end,
	range = function(min, max) if not max then min, max = 1, min end return math.floor((min + max) / 2) end,
	table = function(t) return t[1], 1 end,
	tableIndex = function(t, exclude)
		for k in pairs(t) do if not exclude or not exclude[k] then return k end end
	end,
	tableRemove = function(t) return table.remove(t, 1) end,
	tableSample = function(t, n)
		local sample = {}
		for i = 1, math.min(n or #t, #t) do sample[i] = t[i] end
		return sample
	end,
	tableSampleIterator = function(t, n)
		local i = 0
		return function()
			i = i + 1
			if i <= (n or #t) then return t[i] end
		end
	end,
}

-- Load the game once, in the order that ToME's own load.lua does.
local function loadGame()
	gamecode.need("ashes")
	local files = {}
	for _, archive in ipairs{"engine", "tome", "ashes"} do
		for path, text in pairs(gamecode.luaFiles(archive)) do
			path = path:gsub("^tome%-ashes%-urhrok/overload/", ""):gsub("^tome%-ashes%-urhrok/data/", "data-ashes-urhrok/")
			files[path] = text
		end
	end
	setGlobals(files)
	game = {}

	dofile("/engine/utils.lua")
	dofile("/engine/colors.lua")
	dofile("/engine/resolvers.lua")
	-- The real ones translate, colour and split text, with a library written in C.
	string.tformat, string.toTString, _t = string.format, tostring, function(s) return s end
	function _getFlagI18N() end
	function string.split(s, separator) -- luacheck: ignore 122
		local parts = {}
		for part in (s..separator):gmatch("(.-)"..separator) do parts[#parts+1] = part end
		return parts
	end
	local class = require "engine.class"
	dofile("/mod/resolvers.lua")
	-- load.lua itself also sets up the screen, so only run the lines that define data.
	local defines = {
		ActorInventory = require "engine.interface.ActorInventory", ActorStats = require "engine.interface.ActorStats",
	}
	for line in files["mod/load.lua"]:gmatch("\n(Actor%w+:define%w+%(\"[^\n]+)") do
		setfenv(assert(loadstring(line)), setmetatable(defines, {__index = _G}))()
	end
	require("engine.DamageType"):loadDefinition("/data/damage_types.lua")
	require("engine.interface.ActorTalents"):loadDefinition("/data/talents.lua")
	require("engine.interface.ActorTemporaryEffects"):loadDefinition("/data/timed_effects.lua")
	dofile("/data/resources.lua")
	local ActorLevel = require "engine.interface.ActorLevel"
	ActorLevel:defineMaxLevel(nil)
	ActorLevel.exp_chart = function(level) return level * 10 end
	dofile("/data/factions.lua")
	dofile("/data/autolevel_schemes.lua")
	require("engine.Birther"):loadDefinition("/data/birth/descriptors.lua")

	class:bindHook("ToME:load", function()
		require("mod.class.interface.WorldAchievements").loadDefinition = noop
		require("mod.class.interface.PartyLore").loadDefinition = noop
		require("mod.class.DemonologistsDLC").hookLoad()
	end)
	dofile("hooks/load.lua")
	class:triggerHook{"ToME:load"}
end

local loaded

--- A new empty level, on ToME's own code.
function M.world()
	if not loaded then
		loadGame()
		loaded = true
	end
	local Map, NPC = require "engine.Map", require "mod.class.NPC"
	local Talents = require "engine.interface.ActorTalents"
	local Birther = require "engine.Birther"

	Map:setViewPort(0, 0, 960, 960, 32, 32)
	Map.updateMapDisplay, Map.moveViewSurround, Map.particleEmitter = noop, noop, noop
	local world, on_tick_end = {talents = Talents.talents_def}, {}
	game = {
		energy_to_act = 1000, energy_per_tick = 100, turn = 0, uniques = {}, entities = {}, uiset = drawing,
		flyers = {add = noop}, logs = {},
		addEntity = noop, removeEntity = noop, hasEntity = function() return true end,
		delayedLogDamage = noop, delayedLogMessage = noop, log = noop, logNewest = noop, logRollback = noop,
		logSeen = noop, logVisible = noop, playSound = noop, playSoundNear = noop,
		getPlayer = function(self) return self.player end, updateCurrentChar = noop,
		logPlayer = function(_, message, ...) table.insert(game.logs, message:format(...)) end,
		onTickEnd = function(_, f) table.insert(on_tick_end, f) end,
	}
	game.state = setmetatable({birth = {}, world_artifacts_pool = {}}, {__index = require "mod.class.GameState"})
	game.zone = setmetatable({
		base_level = 1, level_range = {1, 1}, name = "test", specific_base_level = {}, ood_factor = 3,
		object_list = require("mod.class.Object"):loadList("/data/general/objects/objects.lua"),
	}, {__index = require "mod.class.Zone"})
	game.party = require("mod.class.Party").new{}
	game.level = require("engine.Level").new(1, Map.new(30, 30))
	world.game = game

	--- Run what ToME puts off to the end of the turn.
	function world.endTurn()
		while on_tick_end[1] do table.remove(on_tick_end, 1)() end
	end

	--- Which actor stands on a tile.
	function world.at(x, y) return game.level.map(x, y, Map.ACTOR) end

	--- Put an item on the floor.
	function world.dropWeapon(x, y)
		local weapon = game.zone:makeEntity(game.level, "object", {type = "weapon"}, nil, true)
		game.zone:addEntity(game.level, assert(weapon), "object", x, y)
	end

	--- Put an actor on the level.
	function world.actor(props, x, y)
		props.name = props.name or "someone"
		props.stats = props.stats or {str = 10, dex = 10, mag = 10, wil = 10, cun = 10, con = 10}
		props.level_range = {props.level or 1, props.level or 1}
		local actor = NPC.new(props)
		actor:resolve() actor:resolve(nil, true)
		game.zone:addEntity(game.level, actor, "actor", x, y)
		return actor
	end

	--- The player: a new character of a class, born through ToME's birth screen code.
	function world.player(class, subclass, x, y)
		local player = require("mod.class.Player").new{name = "player", level_range = {1, 1}}
		game.party:addMember(player, {control = "full", type = "player", main = true})
		game.party:setPlayer(player, true)
		local descriptors = {}
		for i, choice in ipairs{
			{"base", "base"}, {"world", "Maj'Eyal"}, {"difficulty", "Normal"}, {"permadeath", "Adventure"}, {"race", "Human"}, {"subrace", "Cornac"}, {"sex", "Female"},
			{"class", class}, {"subclass", subclass},
		} do descriptors[i] = Birther:getBirthDescriptor(unpack(choice)) or error("ToME has no "..choice[2]) end
		Birther.apply{actor = player, descriptors = descriptors}
		player:resolve() player:resolve(nil, true)
		game.zone:addEntity(game.level, player, "actor", x, y)
		return player
	end

	return world
end

return M
