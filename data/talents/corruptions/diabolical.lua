newTalent{
	name = "Demonic Pulse", short_name = "WK_DEMONIC_PULSE",
	type = {"corruption/diabolical", 1},
	image = "talents/wk_over_mind.png",
	points = 5,
	require = diabolical_req1,
	vim = 10,
	cooldown = 18,
	tactical = { BUFF=2, DISABLE = {daze=2} },
	range = 0,
	radius = function(self, t) return math.floor(self:combatTalentScale(t, 3, 5)) end,
	target = function(self, t) return {type="ball", range=0, radius=self:getTalentRadius(t), ignore_nullify_all_friendlyfire=true} end,
	requires_target = true,
	getSpeed = function(self, t) return math.floor(self:combatTalentScale(t, 2, 5)) end,
	getDaze = function(self, t) return math.floor(self:combatTalentScale(t, 2, 5)) end,
	getDieAt = function(self, t) return self:combatTalentMindDamage(t, 10, 200) end,
	action = function(self, t)
		local tg = self:getTalentTarget(t)
		self:projectApply(tg, self.x, self.y, Map.ACTOR, function(target)
			if self:reactionToward(target) < 0 then
				if target:canBe("stun") then target:setEffect(target.EFF_DAZED, t:_getDaze(self), {apply_power=self:combatMindpower()}) end
			elseif target.summoner == self and target.demon or target.is_doomed_shadow then
				target:setEffect(target.EFF_HASTE, t:_getSpeed(self), {power=0.25})
			end
		end)

		-- 10% life cost; below 0 life (unlife) this would heal instead
		if self.life > 0 then self.life = self.life * 0.9 end

		game.level.map:particleEmitter(self.x, self.y, tg.radius, "ball_darkness", {radius=tg.radius})
		return true
	end,
	passives = function(self, t, p)
		self:talentTemporaryValue(p, "die_at", -t.getDieAt(self, t))
	end,
	info = function(self, t)
		return ([[You sacrifice 10%% of your current life to send out a pulse of demonic energy in radius %d.
		Your demon gains 25%% global speed for %d turns if it is in the pulse, and the pulse tries to daze all foes in it for %d turns.
		You also use your knowledge of the demonic arts to passively obtain unlife, so you only die when your life reaches -%d.
		The amount of unlife and the chance to daze increase with your Mindpower.]]):
		tformat(self:getTalentRadius(t), t:_getSpeed(self), t:_getDaze(self), t.getDieAt(self, t))
	end,
}

newTalent{
	name = "Demon Portal", short_name = "WK_DEMON_PORTAL",
	type = {"corruption/diabolical", 2},
	image = "talents/wk_demon_portal.png",
	points = 5,
	require = diabolical_req2,
	vim = 15,
	range = function(self, t) return math.min(10, math.floor(self:combatTalentScale(t, 5, 10))) end,
	cooldown = 10,
	tactical = { HEAL = 2, ESCAPE = 3 },
	target = function(self, t) return {type="hit", range=self:getTalentRange(t), nowarning=true, can_autoaccept=true } end,
	getHeal = function(self, t) return self:combatTalentMindDamage(t, 40, 200) end,
	is_heal = true,
	getPhase = function(self, t) return self:combatTalentMindDamage(t, 5, 20) end,
	action = function(self, t)
		-- Find our summoned demon
		local demon
		for _, tid in ipairs{self.T_WK_SUMMON_DEMON_IMP, self.T_WK_SUMMON_DEMON_DUATHEDLEN, self.T_WK_SUMMON_DEMON_URUIVELLAS} do
			local p = self:isTalentActive(tid)
			if p and p.summon and not p.summon.dead and game.level:hasEntity(p.summon) then demon = p.summon break end
		end
		if not demon then
			game.logPlayer(self, _t"You need a summoned demon to swap places with.")
			return
		end
		if core.fov.distance(self.x, self.y, demon.x, demon.y) > self:getTalentRange(t) then
			game.logPlayer(self, _t"Your demon is too far away to swap places with.")
			return
		end

		-- Swap places
		local px, py = self.x, self.y
		local gx, gy = demon.x, demon.y

		self:move(gx, gy, true)
		demon:move(px, py, true)
		self:move(gx, gy, true)
		demon:move(px, py, true)
		game.level.map:particleEmitter(px, py, 1, "teleport")
		game.level.map:particleEmitter(gx, gy, 1, "teleport")

		-- Heal self
		self:attr("allow_on_heal", 1)
		self:heal(self:spellCrit(t.getHeal(self, t)), self)
		self:attr("allow_on_heal", -1)

		-- Heal demon
		demon:attr("allow_on_heal", 1)
		demon:heal(self:spellCrit(t.getHeal(self, t)), self)
		demon:attr("allow_on_heal", -1)

		-- Self out of phase
		self:setEffect(self.EFF_OUT_OF_PHASE, 5, {
			defense=t.getPhase(self, t),
			resists=t.getPhase(self, t),
			effect_reduction=t.getPhase(self, t),
		})

		-- Demon out of phase
		demon:setEffect(demon.EFF_OUT_OF_PHASE, 5, {
			defense=t.getPhase(self, t),
			resists=t.getPhase(self, t),
			effect_reduction=t.getPhase(self, t),
		})

		game:playSoundNear(self, "talents/teleport")
		return true
	end,
	info = function(self, t)
		local heal = t.getHeal(self, t)
		local phase = t.getPhase(self,t)
		return([[You instantly swap places with your demon if it is within range. This heals both of you for %d life.
		Afterwards, you and your demon are out of phase for 5 turns: new negative status effects last %d%% less, defense is increased by %d and all resistances by %d%%.
		The healing and the out of phase bonuses will increase with your Mindpower.]]):tformat(heal, phase, phase, phase)
	end,
}

newTalent{
	name = "Speed Demon", short_name = "WK_SPEED_DEMON",
	type = {"corruption/diabolical", 3},
	image = "talents/wk_speed_demon.png",
	points = 5,
	require = diabolical_req3,
	mode = "sustained",
	sustain_vim = 10,
	cooldown = 10,
	no_energy=true,
	tactical = { SELF = { ESCAPE = 1 }, CLOSEIN = 1},
	getSpeed = function(self, t) return self:combatTalentStatDamage(t, "wil", 0.1, 1.1) end,
	getPower = function(self, t) return self:getTalentLevel(t) end,
	-- Allies who share the speed: party members, and anything you summoned
	-- (your demon, a Cursed Sentry, an escort), while on your level
	isSpeedAlly = function(self, t, e)
		return e ~= self and not e.dead and (e.summoner == self or game.party:hasMember(e))
	end,
	shareSpeed = function(self, t, power)
		if not game.level then return end
		for _, e in pairs(game.level.entities) do
			if e.setEffect and t.isSpeedAlly(self, t, e) then
				local eff = e:hasEffect(e.EFF_WK_SPEED_DEMON)
				if eff and eff.src == self and eff.power == power then
					eff.dur = 2
				else
					e:setEffect(e.EFF_WK_SPEED_DEMON, 2, {src=self, power=power})
				end
			end
		end
	end,
	callbackOnActBase = function(self, t)
		local p = self:isTalentActive(t.id)
		if p and p.share_speed then t.shareSpeed(self, t, p.share_speed) end
	end,
	activate = function(self, t)
		local speed = t.getSpeed(self, t)
		local ret = {
			life = self:addTemporaryValue("max_life", -self.max_life * 0.1), --10% max life cost
			speed = self:addTemporaryValue("movement_speed", speed),
			power = self:addTemporaryValue("combat_mindpower", t.getPower(self, t)),
			share_speed = speed,
		}
		t.shareSpeed(self, t, speed)
		return ret
	end,
	deactivate = function(self, t, p)
		if p.life then
			self:removeTemporaryValue("max_life", p.life)
		else
			-- Sustained before v1.2.6, which took the life with max_life * 0.9
			self.max_life = self.max_life / 0.9
		end
		self:removeTemporaryValue("movement_speed", p.speed)
		self:removeTemporaryValue("combat_mindpower", p.power)
		if game.level then
			for _, e in pairs(game.level.entities) do
				local eff = e.hasEffect and e:hasEffect(e.EFF_WK_SPEED_DEMON)
				if eff and eff.src == self then e:removeEffect(e.EFF_WK_SPEED_DEMON, true, true) end
			end
		end
		return true
	end,
	info = function(self, t)
		return([[Reserves 10%% of your max life in return for speed for your party and power for yourself. Your max life is lowered by that much while this is sustained, and given back when you turn it off.
		While sustained you and your allies gain %d%% movement speed, and you increase your Mindpower by %d. Your allies are your party members and anything you have summoned, such as your demon, a Cursed Sentry or an escort.
		The speed bonus will increase with your Willpower.]]):tformat(t.getSpeed(self, t)*100, t.getPower(self, t))
	end,
}

newTalent{
	name = "Abyssal Shield", short_name = "WK_ABYSSAL_SHIELD",
	type = {"corruption/diabolical", 4},
	image = "talents/abyssal_shield.png",
	require = diabolical_req4,
	points = 5,
	mode = "sustained",
	cooldown = 20,
	sustain_vim = 15,
	no_energy=true,
	no_npc_use = true,
	tactical = { BUFF = 2 },
	statBonus = function(self, t) return self:combatTalentScale(t, 3, 15, 0.75) end,
	defBonus = function(self, t) return self:combatTalentScale(t, 4, 25, 0.8) end,
	getDamage = function(self, t) return self:combatTalentMindDamage(t, 5, 30) end,
	activate = function(self, t)
		local ret = {}
		self:talentTemporaryValue(ret, "combat_armor", t.statBonus(self, t))
		self:talentTemporaryValue(ret, "on_melee_hit", {[DamageType.FIRE]= t.getDamage(self,t), [DamageType.BLIGHT]= t.getDamage(self,t)})
		self:talentTemporaryValue(ret, "demonblood_def", t.defBonus(self, t) / 100)
		ret.particle = self:addParticles(Particles.new("circle", 1, {oversize=1, a=140, shader=true, base_rot=180, appear=12, speed=0, img="abyssal_shield", radius=0}))
		return ret
	end,
	deactivate = function(self, t, p) -- luacheck: ignore 212
		self:removeParticles(p.particle)
		return true
	end,
	info = function(self, t)
		return ([[Surround yourself with a defensive aura, increasing armor by %d, and inflicting %0.2f fire and %0.2f blight damage to all attacking foes.
		Additionally, your vim will enhance your defenses, reducing all damage by %d%% of your current vim (currently %d), but never reducing by more than half of the original damage. This will cost vim equal to 5%% of the damage blocked.
		The damage will scale with your Mindpower.]]):
		tformat(
			t.statBonus(self, t),
			damDesc(self, DamageType.FIRE, t.getDamage(self,t)),
			damDesc(self, DamageType.BLIGHT, t.getDamage(self,t)),
			t.defBonus(self, t),
			(t.defBonus(self, t)/100)*self:getVim()
		)
	end,
}