-- Movement speed shared by an Evoker's Speed Demon with their allies. Speed
-- Demon refreshes it every turn while sustained, so it only lasts a moment
-- after the sustain ends or the ally leaves the level.
newEffect{
	name = "WK_SPEED_DEMON", image = "talents/wk_speed_demon.png",
	desc = _t"Speed Demon",
	long_desc = function(self, eff) return ("%s shares demonic speed with this ally: movement speed increased by %d%%."):tformat(eff.src and eff.src:getName():capitalize() or _t"An evoker", eff.power * 100) end,
	type = "other",
	subtype = { speed=true },
	status = "beneficial",
	parameters = { power=0.1 },
	activate = function(self, eff)
		self:effectTemporaryValue(eff, "movement_speed", eff.power)
	end,
}
