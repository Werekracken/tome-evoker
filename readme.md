# Evoker

- [Evoker](#evoker)
  - [Generic talents](#generic-talents)
    - [Cursed/Diabolical](#curseddiabolical)
      - [__Demonic Pulse__](#demonic-pulse)
      - [__Demon Portal__](#demon-portal)
      - [__Speed Demon__](#speed-demon)
      - [__Abyssal Shield__](#abyssal-shield)
  - [Class talents](#class-talents)
    - [Corruption/Demon Summons](#corruptiondemon-summons)
      - [__Summon Demon__](#summon-demon)
      - [__Demon Unity__](#demon-unity)
      - [__Flame Fury__](#flame-fury)
      - [__Improved Summoning__](#improved-summoning)
  - [Changelog](#changelog)

---

This addon for [Tales of Maj'Eyal](https://te4.org/) adds a new Evoker class which is both corrupted and cursed (it is available under Defilers). They are a magic class that does blight, fire and darkness damage and evokes a demon to serve them. Summoning a demon costs a sacrifice of half of your current life.
It is possible for you and your demons to help or hurt each other with some spells and skills. Learning how to work with and around your minions will be key.
__NOTE:__ This addon requires that you have the Ashes DLC active.

[Github](https://github.com/Werekracken/tome-evoker)

[Download](https://te4.org/games/addons/tome/evoker)

[Forum](https://forums.te4.org/viewtopic.php?f=50&t=52022)

## Generic talents

cursed/cursed-form
cursed/diabolical
cunning/survival - locked (because everyone gets it)
cursed/cursed-aura - optional

### Cursed/Diabolical

#### __Demonic Pulse__

You sacrifice 10% of your current life to send out a pulse of demonic energy in radius X.
Your demon gains 25% global speed for X turns if it is in the pulse, and the pulse tries to daze all foes in it for X turns.
You also use your knowledge of the demonic arts to passively obtain unlife, so you only die when your life reaches -X.
The amount of unlife and the chance to daze increase with your Mindpower.

#### __Demon Portal__

You instantly swap places with your demon if it is within range. This heals both of you for X life, and you gain 5 hate.
Afterwards, you and your demon are out of phase for 5 turns: new negative status effects last X% less, defense is increased by X and all resistances by X%.
The healing and the out of phase bonuses will increase with your Mindpower.

#### __Speed Demon__

Reserves 10% of your max life in return for speed and power. Your max life is lowered by that much while this is sustained, and given back when you turn it off.
While sustained you gain X% movement speed and increase your Mindpower by X.
The speed bonus will increase with your Willpower.

#### __Abyssal Shield__

Surround yourself with a defensive aura, increasing armor by X, and inflicting X fire and X blight damage to all attacking foes.
Additionally, your vim will enhance your defenses, reducing all damage by X% of your current vim (currently X), but never reducing by more than half of the original damage. This will cost vim equal to 5% of the damage blocked.
The damage will scale with your Mindpower.

## Class talents

corruption/demon-summons
corruption/sanguisuge
corruption/shadowflame
corruption/vim
cursed/darkness
cursed/fears
corruption/blood - locked
corruption/doom-covenant - locked
corruption/fearfire - locked

### Corruption/Demon Summons

#### __Summon Demon__

Lets you summon a demon by sacrificing 50% of your current life. Your demon's primary stat is improved by X and its two secondary stats by X.
At talent level 1 you may summon a fiery imp, at level 3 a shadowy dúathedlen, and at level 5 a grotesque uruivellas.
Your demon is always your level. If it gets more than X tiles away from you, it rematerializes near you.
Only one demon may be summoned at a time. The stat bonuses will improve with your Spellpower.

#### __Demon Unity__

While your imp is summoned you gain X% spell speed, while your dúathedlen is summoned X% to all resistances, and while your uruivellas is summoned X Mindpower.
(Takes effect when you summon the demon.)
These bonuses scale with your Spellpower.

#### __Flame Fury__

You sacrifice 10% of your current life to channel the power of the Fearscape that resides in your demons. A wave of fire bursts from you in radius X, setting foes ablaze for X fire damage over 3 turns and trying to knock them back 3 tiles.
The damage will increase with your Spellpower, and the chance to knock back with your Mindpower.

#### __Improved Summoning__

As you improve your skill at summoning, your demons learn new talents and use them at a higher level.
Your demons learn their first talent at 1 point in this talent, their second at 3 points and their third at 5 points. Each talent's level rises with your talent level in Improved Summoning.
Imp: Flameshock, Fire Storm, and Burning Hex.
Dúathedlen: Shadow Combat, Shadow Grasp, and Shadow Veil.
Uruivellas: Rush, Draining Assault, and Blindside.
As your Improved Summoning talent increases, so does the chance of your demons being summoned with improved gear (ego chance).

## Changelog

v1.2.6
Updated for ToME 1.7.6.

- Fixed Demon Unity so its bonuses grow with your points in it (they were stuck at their level 1 values).
- Fixed Speed Demon taking 1% of your max life for good each time you turned it off. Its description now shows the real Mindpower bonus.
- Demon Portal only swaps with your demon when it is within range, no longer overfills hate, and its description now says 5 turns of out of phase.
- Evokers now start in the Searing Halls like the other Ashes Defilers. Their starting life is raised from 90 to 110 and life per level from -1 to +0, since playtesting showed them dying too easily (new characters only).
- Improved Summoning now teaches demon talents at 1, 3 and 5 points as described (the third came at 4 points), and Summon Demon unlocks demons at 1, 3 and 5 points whatever your tree mastery.
- Demons are at least tiny below level 10, and life sacrifices no longer heal you while you are below 0 life.
- Fixed the dúathedlen and uruivellas descriptions, and made all talent descriptions clearer and consistent: they say life instead of health, Demon Unity names your demons correctly, and Flame Fury mentions that its knockback uses your Mindpower.
- The class is no longer added when Ashes of Urh'Rok is not active.
- Raised max hate from 30 to 50 (new characters only). This also softens the healing penalty from Unnatural Body, which scales with hate.
- Toned down Demonic Pulse: its radius is now 3 to 5 (was 10) and its daze lasts 2 to 5 turns (was 4 to 11).
- Your summoned demon is now always your level: it is no longer raised to the zone's level when summoned, and it levels up with you, growing in size and gaining its level-based talents, defense and armor, so you no longer need to resummon it. A demon that was already summoned before you updated needs one resummon.
- Demon sprites now shrink and grow with their size without needing Nekarcos's Visible Size Categories (the imp starts small and reaches full size at huge, never growing past its tile). If that addon is loaded, it does the scaling instead and now keeps up as your demon grows.
- Fixed the dúathedlen sprite being squashed and drawn one tile above the demon.

v1.2.5
This is an overhaul of the class because it didn't feel as good to play and balanced as I wanted it to.

- Increased max hate a little. It's still a small pool, but doesn't feel as punishing.
- Increased the level and stat requirements across the board for the Diabolical and Demon Summons trees. Now new demons and levels in Improved Summoming feel special.
- Took out both shadows trees and Black Magic. Added Darkness, Vim, and Doom Covenant (locked) trees. Locked Fearfire. Took out Torment so that you have to wait to use higher vim cost skill until you have more vim in your pool, or use your life with Bloodcasting.
- Made demon summons immune to fear and tweaked their life, armor, and defense to give them a bit more survivability.
- Changed demon summons to start off tiny and grow as you level which is fun with Nekarcos's Visible Size Categories. Without Nekarcos's addon the dúathedlen and uruivellas will be graphically very large even if their size=tiny.
- Changed the Imp's Improved Summoning skills.
- Toned down Improved Summoning so that demons only get one skill with the 1st point, improve that skill with the 2nd, get a second skill and improve the first skill with the 3rd point, improve them both with the 4th point, and get a third skill and improve the previous two skills with the 5th point.
- Changed the wretch to an uruivellas (minotaur-like demon) and gave it a 2Her to help differentiate it from the dúathedlen (shadow demon).
- Fixed the dúathedlen image.

v1.2.4
Reduced pre-req for Blighted Summoning to apply to demons. Fixed imp sometimes missing equipment. Fixed ego chances for demon equipment. Increased imp defense. Gave dúathedlen a regen talent. Added out-of-phase to Demon Portal. Set demon speed equal to yours. Took out some preset talent points to let you spend them as you want. Made Evoker life rating equal to the highest mage (alchemist). Balanced imp phase door. Some hate balancing.

v1.2.3
Gave Imp and Wretch movement talents.
Fixed demon equipment so they don't spawn with antimagic items.
Toned down demon chance to get egos on equipment, made level in Improved Summoning increase the chance.

v1.2.2
Fixed some talent descriptions.

v1.2.1
Fixed typos.
Reduced sustain hate cost on demons and added a hate gain to Demon Portal to address resource starvation on tough single target fights.
Changed the range on Demon Portal to scale with talent points.
Tweaked the talent icon for Speed Demon.

v1.2.0
New cursed/diabolical generic tree that replaces cursed/dark-sustenance.
Moved Demonic Pulse to Diabolical tree and replaced it with Flame Fury.
Made demon kills grant the player 1/4 of the hate for the kill.
Changed Duathedlen skills to take out stealth.
Added more sacrifice health costs to skills.

v1.1.0
Took out Demonic Possession and added Demonic Pulse. Moved Improved Summoning to the 4th talent to be the capstone.
Cut total hate pool down to 25. Added a hate cost to Demonic Pulse and to the Summon Demon sustains.
Reduced max_life from 110 to 90.
Improved class description.

v1.0.0
Initial release
