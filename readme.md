# Evoker

- [Evoker](#evoker)
  - [Generic talents](#generic-talents)
    - [Corruption/Diabolical](#corruptiondiabolical)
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
  - [Testing](#testing)
  - [AI disclosure](#ai-disclosure)
  - [License](#license)
  - [Changelog](#changelog)

---

This addon for [Tales of Maj'Eyal](https://te4.org/) adds a new Evoker class to the Defilers. Evokers are corrupted spellcasters who deal blight, fire and darkness damage, spread fear, and evoke a demon to serve them. Their power runs on vim, and when the vim runs out they pay with their own life. Summoning a demon costs half of your current life, and while it serves you it takes its due: you gain only half the vim you normally would.
It is possible for you and your demons to help or hurt each other with some spells and skills. Learning how to work with and around your minions will be key.
__NOTE:__ This addon requires that you have the Ashes DLC active.

[Github](https://github.com/Werekracken/tome-evoker)

[Download](https://te4.org/games/addons/tome/evoker)

[Forum](https://forums.te4.org/viewtopic.php?f=50&t=52022)

## Generic talents

corruption/diabolical
corruption/torment
corruption/black-magic
cunning/survival - locked (because everyone gets it)
cursed/cursed-aura - optional

### Corruption/Diabolical

#### __Demonic Pulse__

You sacrifice 10% of your current life to send out a pulse of demonic energy in radius X.
Your demon gains 25% global speed for X turns if it is in the pulse, and the pulse tries to daze all foes in it for X turns.
You also use your knowledge of the demonic arts to passively obtain unlife, so you only die when your life reaches -X.
The amount of unlife and the chance to daze increase with your Mindpower.

#### __Demon Portal__

You instantly swap places with your demon if it is within range. This heals both of you for X life.
Afterwards, you and your demon are out of phase for 5 turns: new negative status effects last X% less, defense is increased by X and all resistances by X%.
The healing and the out of phase bonuses will increase with your Mindpower.

#### __Speed Demon__

Reserves 10% of your max life in return for speed for your party and power for yourself. Your max life is lowered by that much while this is sustained, and given back when you turn it off.
While sustained you and your allies gain X% movement speed, and you increase your Mindpower by X. Your allies are your party members and anything you have summoned, such as your demon, a Cursed Sentry or an escort.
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
cursed/darkness - costs vim instead of hate
cursed/fears - costs vim instead of hate
corruption/blood - locked
corruption/doom-covenant - locked
corruption/fearfire - locked

### Corruption/Demon Summons

#### __Summon Demon__

Lets you summon a demon by sacrificing 50% of your current life. Your demon's primary stat is improved by X and its two secondary stats by X.
At talent level 1 you may summon a fiery imp, at level 3 a shadowy dúathedlen, and at level 5 a grotesque uruivellas.
Your demon is always your level, and it takes its due: while it is summoned, all vim you gain is halved. Its kills give you vim too, a quarter of what your own kill would. If it gets more than X tiles away from you, it rematerializes near you.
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

## Testing

See [TESTING.md](TESTING.md) for how the addon is tested and how to run the checks.

## AI disclosure

Sometimes AI assistance is used for code and documentation, but not for art or audio.

## License

The code is licensed under the [GNU GPL v3](LICENSE), the same license as ToME's.

## Changelog

v1.3.0
After tweaking hate gain in the last update, I realized that using the hate resource isn't what I want in this class; I just really liked the theme fit of some of the trees. I want this class to be about the power of corruption, black magic, the Fearscape, and summoning demons at the cost of your own vitality. So now Evokers no longer use hate at all. They keep the Darkness and Fears trees, but the talents cost vim instead, and while your demon is summoned it takes its due: all vim you gain is halved, and its kills give you a quarter of the vim your own kills would. Cursed Form is replaced by the Torment and Black Magic generic trees. You can still gain the Cursed Aura tree as the only cursed tie-in because it doesn't use hate. Speed Demon now gives its movement speed to your demon and the rest of your party too.

v1.2.7
Your demon's kills now give you the same hate as your own kills, including the bonus for elites and bosses, instead of half.

v1.2.6
Updated for ToME 1.7.6. Evokers now start in the Searing Halls with more life and max hate, and Demonic Pulse is toned down. Your demon now stays at your level as you grow, and its sprite scales with its size without needing another addon. Fixed Demon Unity, Speed Demon, Demon Portal and Improved Summoning not working as described, and made the talent descriptions clearer. Under the hood, the class is only added when Ashes of Urh'Rok is active, and the code was cleaned up and is now checked automatically.

v1.2.5
An overhaul of the class to make it play better and feel more balanced. Swapped the shadows and Black Magic trees for Darkness, Vim and a locked Doom Covenant, locked Fearfire, and took out Torment. Raised max hate a little and the requirements for the Diabolical and Demon Summons trees. Demons are now fear immune and sturdier, start tiny and grow as you level, and learn their Improved Summoning talents more gradually. The wretch is replaced by the uruivellas, the imp has new Improved Summoning talents, and the dúathedlen image is fixed.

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
