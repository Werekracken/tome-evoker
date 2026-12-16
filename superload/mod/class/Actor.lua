local _M = loadPrevious(...)

-- Darkness and Fears talents cost vim for Evokers and hate for everyone else
-- (see hooks/load.lua). Each of their two costs gives 0 when it does not apply,
-- but learnPool learns a resource pool for any cost that is set, even 0. Hide
-- the cost that does not apply while the pools are learned.
local base_learnPool = _M.learnPool
function _M:learnPool(t)
	if not t.wk_vim_for_hate then return base_learnPool(self, t) end
	local field = self.wk_evoker and "hate" or "vim"
	local cost = t[field]
	t[field] = nil
	local ok, ret = pcall(base_learnPool, self, t)
	t[field] = cost
	if not ok then error(ret, 0) end
	return ret
end

-- While an Evoker has a demon summoned, the demon takes its due: all vim the
-- Evoker gains (kills, Drain, Leech, Bleak Outcome, Blood Pact and the rest) is
-- multiplied by this. Spending vim is not affected.
local DEMON_DUE_VIM_FACTOR = 0.5

function _M:wkHasDemonSummoned()
	if not self.wk_evoker then return false end
	for _, tid in ipairs{self.T_WK_SUMMON_DEMON_IMP, self.T_WK_SUMMON_DEMON_DUATHEDLEN, self.T_WK_SUMMON_DEMON_URUIVELLAS} do
		if tid and self:isTalentActive(tid) then return true end
	end
	return false
end

local base_incVim = _M.incVim
function _M:incVim(v)
	if v and v > 0 and self:wkHasDemonSummoned() then v = v * DEMON_DUE_VIM_FACTOR end
	return base_incVim(self, v)
end

return _M
