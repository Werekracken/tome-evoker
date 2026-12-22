-- ToME runs addons on LuaJIT (Lua 5.1).
std = "luajit"
codes = true
max_line_length = false

exclude_files = {
  ".luarocks",
  ".install",
  "tests/vendor",
}

-- Talent, effect and hook callbacks get arguments fixed by the game (self, t,
-- eff, err, ...) that are often unused.
unused_args = false

-- Extensions provided by the T-Engine4 environment.
read_globals = {
  table = { fields = { "clone" } },
  "_t", "util", "rng", "core", "game", "engine", "resolvers", "colors",
}

-- init.lua declares the addon by setting these globals; any other global there
-- (for example a typo such as `hook = true`) is reported.
files["init.lua"] = {
  globals = {
    "long_name", "short_name", "for_module", "version", "addon_version",
    "weight", "author", "tags", "homepage", "description",
    "overload", "superload", "hooks", "data",
  },
}

-- Superloaded files get the class they extend from loadPrevious.
files["superload/"] = {
  read_globals = { "loadPrevious" },
}

-- Data files run in the game's definition loader environments.
files["data/timed_effects.lua"] = {
  read_globals = { "newEffect", "DamageType" },
}
files["data/birth/"] = {
  read_globals = { "newBirthDescriptor", "getBirthDescriptor", "ActorTalents" },
}

-- The talent loader environment provides these. talents.lua copies damDesc
-- from the game's own talent environment and defines this addon's talent
-- requirement tables, so the talent files can use them.
local talent_env = {
  "newTalentType", "newTalent", "load", "Talents",
  "DamageType", "Map", "Particles",
}
local talent_shared = {
  "damDesc",
  "demons_req1", "demons_req2", "demons_req3", "demons_req4",
  "diabolical_req1", "diabolical_req2", "diabolical_req3", "diabolical_req4",
}
files["data/talents/talents.lua"] = {
  read_globals = talent_env,
  globals = talent_shared,
}
files["data/talents/corruptions/"] = {
  read_globals = (function()
    local all = {}
    for _, v in ipairs(talent_env) do all[#all + 1] = v end
    for _, v in ipairs(talent_shared) do all[#all + 1] = v end
    return all
  end)(),
}
files["data/talents/cursed/"] = files["data/talents/corruptions/"]

-- Loads ToME for the integration tests, so it sets the globals that ToME's engine and window provide.
files["tests/support/tome.lua"] = {
  globals = {
    "__uids", "__addons_superload_order", "_getFlagI18N", "_t", "config", "core", "dofile", "fs", "game",
    "loadfile", "profile", "rng", "world",
    string = { fields = { "split", "tformat", "toTString" } },
  },
}
