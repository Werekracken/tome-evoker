# Testing

How this addon is tested and why. The approach comes from the [Gnomes addon](https://github.com/Werekracken/tome-gnomes/blob/main/TESTING.md), which also explains how to use it in other Tales of Maj'Eyal (ToME) addons.

## Intent

The most coverage and impact from a small number of tests. Each test should protect something that matters to players, ideally several things at once, and cost little to keep up to date. Cover what the addon is for first, then what could spoil a game, such as errors, bonuses that never wear off, or changes to characters who aren't Evokers. Skip rare cases with little effect, and anything another test already covers.

- **Test behavior:** a demon arrives at its summoner's level, serves, and leaves nothing behind when dismissed.
- **Don't test data:** which stats a demon gets, or how much damage a talent does, would only have to be edited twice.
- **Leave to playtesting:** how demons look and fight, and balance.

## Running the checks

Run them before committing **and after every ToME update**.

| Check | What it catches | Windows | Linux | CI (Linux) |
|---|---|---|---|---|
| Luacheck | Typos in names, unused code | Yes | Yes | Yes |
| Unit tests | Bugs in the addon's own logic | Yes | Yes | Yes |
| Integration tests | The addon and ToME not working together, such as after an update | Yes, needs ToME and Ashes of Urh'Rok | No | No |

### Windows

Install LuaJIT with `winget install DEVCOM.LuaJIT`, and put [`luacheck.exe`](https://github.com/lunarmodules/luacheck/releases) in a folder on your PATH. Then this runs everything:

```powershell
powershell -ExecutionPolicy Bypass -File ./Tools/Check.ps1
```

The integration tests look for ToME in the default Steam folder. If yours is elsewhere, set `TOME_DIR` to the folder that contains `t-engine.exe`. If ToME or Ashes of Urh'Rok isn't found, they fail. Without the game, add `-SkipIntegration` to run everything else.

### Linux

Install LuaJIT and Luacheck, for example from your distribution's packages or LuaRocks. Then, from the repo's root folder:

```bash
luacheck .
luajit tests/run.lua unit
```

The integration tests are Windows only: `tests/support/gamecode.lua` uses Windows paths and Windows' own `tar`.

## Approach

**Load the real addon files.** Both suites load the addon through its own `hooks/load.lua`, the way ToME does. The addon's code isn't rearranged to suit the tests. In the unit tests, using a global with no stub is an error, not a silent `nil`.

**Run the same scenarios twice.** The danger with stubs is that ToME changes, they don't, and the tests keep passing. So the scenarios in `tests/cases/evoker_behavior.lua` are written once and run on two worlds:

- `tests/support/imitation.lua` (unit): a short imitation of ToME's actors, talents, effects, vim and levels.
- `tests/support/tome.lua` (integration): ToME itself. It loads the game's own classes, talents, effects, items and birth descriptors, and Ashes of Urh'Rok, then creates an Evoker as the birth screen does and uses the talents. Only what needs the game's window or its C code is replaced: drawing, sound, dialogs, field of view, and random rolls, which always give their average.

If the imitation goes stale, the two disagree. `tests/cases/game_assumptions.lua` checks what only the real game can show, such as the demons' equipment and the images. `tests/cases/loading.lua` checks what `init.lua` turns on, and that nothing is added without Ashes of Urh'Rok, in the unit suite only.

**Read the game's files, don't start the game.** ToME's archives (`.team`, `.teae`, `.teaac`) are zip files. `tests/support/gamecode.lua` reads them with Windows' own `tar`, straight into memory. No game code is copied into this repo.

**Fail quickly, and say what broke.** LuaUnit's own text checks, such as `assertStrContains`, put the whole text in the message, and can take minutes to report a failure in a large ToME file. So a check on ToME's text uses `gamecode.assertHas`, which only names what's missing.

## Decisions

| Decision | Why |
|---|---|
| LuaJIT, not Lua 5.3 or later | ToME embeds LuaJIT 2.0.2 (Lua 5.1). Lua 5.3 and later accept code that breaks in the game. |
| LuaUnit, not busted | LuaUnit is one Lua file, kept in `tests/vendor`. busted needs LuaRocks and compiled modules, which is awkward on Windows. |
| The integration tests load nearly all of ToME, not single functions | A summoned demon uses much of the game, from items to parties. Loading it all takes about a second, and is simpler than listing the functions needed. |
| The suites run separately | Loading ToME replaces some of Lua's own functions, which the unit tests shouldn't see. |
| Integration tests don't run on CI | They need ToME and its DLC, which can't be put on a public server. |
| Integration tests fail, not skip, when ToME isn't found | A check that quietly didn't run looks the same as one that passed. |
| `tests/`, `Tools/` and this file stay out of the released addon | Players don't need them. ToME loads only `init.lua`, `data`, `hooks`, `overload` and `superload`, so copy just those. |

## Adding a test

1. Add a scenario to `tests/cases/evoker_behavior.lua`, and it runs in both suites. For something only the real game can show, add to `tests/cases/game_assumptions.lua`. Put a new test file in `tests/cases`, say at the top which suites run it, and add it to them in `tests/run.lua`.
2. If the imitation lacks something, keep the addition to a few lines. If it would need many of ToME's rules, put the test in `game_assumptions.lua` instead.
3. If it looks for something in ToME's text, use `gamecode.assertHas`.
4. **Break the addon on purpose and check that the test fails**, quickly and with a short message. For a bug fix, check that it fails without the fix.

If an integration test fails after a ToME update and the unit suite still passes, either ToME no longer works the way the addon expects, or it now uses something that `tests/support/tome.lua` doesn't provide; the error says which. Fix the addon and the imitation together, then playtest that feature.
