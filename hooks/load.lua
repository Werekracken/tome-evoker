local class = require "engine.class"
local Birther = require "engine.Birther"
local ActorTalents = require "engine.interface.ActorTalents"

class:bindHook("ToME:load", function(self, data) -- luacheck: ignore 212
	-- The Evoker uses Ashes of Urh'Rok talents and trees (Draining Assault,
	-- Doom Covenant, Fearfire), so it is only added when that DLC is active.
	if not ActorTalents.talents_types_def["corruption/doom-covenant"] then
		print("[Evoker] Ashes of Urh'Rok is not active, so the Evoker class is not added.")
		return
	end
	ActorTalents:loadDefinition("/data-evoker/talents/talents.lua")
	Birther:loadDefinition("/data-evoker/birth/classes/corrupted.lua")
end)
