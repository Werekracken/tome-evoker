-- The few pieces of ToME that the addon's files need in order to load outside the game.

local M = {}

-- A copy, since loading ToME (see tome.lua) adds to Lua's own globals.
local standard = {}
for name, value in pairs(_G) do standard[name] = value end

--- An environment for addon files. Using a global that is neither standard Lua nor in stubs is an
-- error, so a missing stub fails loudly instead of acting as nil.
function M.env(stubs)
	stubs._t = stubs._t or function(s) return s end
	stubs.print = function() end -- the addon prints to the game's log
	return setmetatable(stubs, {__index = function(_, name)
		local value = standard[name]
		if value == nil then error("the tests have no stub for the global '"..tostring(name).."'", 2) end
		return value
	end})
end

--- Run one of the addon's files in env.
function M.load(path, env, ...)
	return setfenv(assert(loadfile(path)), env)(...)
end

--- What init.lua sets.
function M.init()
	local init = {}
	setfenv(assert(loadfile("init.lua")), init)()
	return init
end

--- Superload the addon's Actor.lua over the class base, as ToME does.
function M.superloadActor(base, stubs, ...)
	stubs.loadPrevious = function() return base end
	return M.load("superload/mod/class/Actor.lua", M.env(stubs), ...)
end

return M
