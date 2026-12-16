local class = require "engine.class"
local Birther = require "engine.Birther"
local ActorTalents = require "engine.interface.ActorTalents"
local ActorTemporaryEffects = require "engine.interface.ActorTemporaryEffects"

-- Evokers have no hate. For them these Darkness and Fears talents cost vim
-- instead; every other actor still pays hate. Actors born as Evokers carry
-- wk_evoker (set in data/birth/classes/corrupted.lua).
local VIM_FOR_HATE = {
	T_CREEPING_DARKNESS = 15,
	T_DARK_TORRENT = 15,
	T_DARK_TENDRILS = 20,
	T_INSTILL_FEAR = 15,
	T_PANIC = 10,
}

-- Both costs always give a number (0 for the one that does not apply), because
-- some game code does arithmetic on a talent's vim or hate. Actor:learnPool is
-- superloaded to skip the resource that costs 0, so learning one of these
-- talents does not give an Evoker a hate pool or anyone else a vim pool.
local function swapHateForVim()
	for tid, vim in pairs(VIM_FOR_HATE) do
		local t = ActorTalents.talents_def[ActorTalents[tid]]
		if not t or t.hate == nil or t.vim ~= nil then
			print("[Evoker] Could not make "..tid.." cost vim for Evokers.")
		else
			local hate = t.hate
			t.hate = function(self, talent)
				if self.wk_evoker then return 0 end
				return util.getval(hate, self, talent)
			end
			t.vim = function(self) return self.wk_evoker and vim or 0 end
			t.wk_vim_for_hate = true
		end
	end
end

class:bindHook("ToME:load", function(self, data) -- luacheck: ignore 212
	-- The Evoker uses Ashes of Urh'Rok talents and trees (Draining Assault,
	-- Doom Covenant, Fearfire), so it is only added when that DLC is active.
	if not ActorTalents.talents_types_def["corruption/doom-covenant"] then
		print("[Evoker] Ashes of Urh'Rok is not active, so the Evoker class is not added.")
		return
	end
	ActorTemporaryEffects:loadDefinition("/data-evoker/timed_effects.lua")
	ActorTalents:loadDefinition("/data-evoker/talents/talents.lua")
	Birther:loadDefinition("/data-evoker/birth/classes/corrupted.lua")
	swapHateForVim()
end)

-- The game offers the Cursed Aura tree (on finding a cursable item) only to
-- characters who know Unnatural Body. Evokers do not, so offer it to them here.
class:bindHook("Actor:move", function(self, data)
	if not data.moved or not self.player or not self.wk_evoker or not self.chooseCursedAuraTree then return end
	if self:knowTalent(self.T_UNNATURAL_BODY) or self:knowTalentType("cursed/cursed-aura") then return end
	local t = self:getTalentFromId(self.T_DEFILING_TOUCH)
	if t and t.chooseCursedAuraTree(self, t) then
		self.chooseCursedAuraTree = nil
	end
end)
