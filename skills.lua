-- Skill definitions, tags, and the one place that works out what
-- relics and boons do to a skill. The effects themselves live in main.lua.
--
-- Avoid [ ] { } | characters in names and descriptions, since they become ink source.

local Skills = {}

local MIN_COOLDOWN_MULT = 0.40      -- cooldowns never drop below this share of the original
local MULTI_SHOT_PROJECTILES = 2    -- Multi-shot: added to every projectile skill and the basic attack

-- Fields that only some skills have:
--   weapon:   the weapon ("wand", "gun", "bow", "sword", "fists", "focus", "scepter" or "hammer") that must be equipped to use the skill
--   priest:   also offered to the Priest, whatever its pool (see Skills.inGroup)
--   cooldown: seconds to recharge. A class that uses mana (the Wizard) pays mana for active
--             skills instead, MANA_PER_COOLDOWN for each second, with only a short cooldown
--             ownCooldown makes the Wizard wait out the cooldown as well as paying
--   mana:     what an active costs instead of the usual amount: a number, or "all" of it. 0 is free,
--             with Blood Magic too
--   fixedCooldown: waits exactly `cooldown` seconds, for every class, whatever the bonuses
--   whileFrozen: can be cast while frozen
--   icon:     the icon on its tile and mastery node, if not the one its tags suggest
-- Tags "melee" (strikes up close) and "ranged" (hits from afar) only decide which relics boost a
-- skill.
-- Masteries aren't marked here. Each class lists its own in classes.lua, and they are
-- never offered as ordinary skills.
local MANA_PER_COOLDOWN = 4         -- the Wizard's mana cost per second of an active's cooldown

local Classes = require 'classes'
local C = require 'constants'
local Stats = require 'stats'

Skills.list = {
    -- Wizard
    { id = "giant_fireball", weapon = "wand", name = "Giant Fireball", short = "Fireball", pool = "Wizard", type = "active",
      cooldown = 5, tags = { "projectile", "magic", "area", "cooldown", "ranged" },
      text = "Your flames swell beyond reason.",
      desc = "Cast a giant fireball that pierces enemies and bursts into a ring of fireballs." },
    { id = "mana_detonation", weapon = "wand", name = "Mana Detonation", short = "Purge", pool = "Wizard", type = "active",
      cooldown = 10, ownCooldown = true, mana = "all", whileFrozen = true, icon = "burst",
      tags = { "magic", "area", "cooldown" },
      text = "Everything you hold, let go at once.",
      desc = "Burn all your mana. For 4 seconds nothing can hurt you, every ailment is cleansed, and a blast hits enemies around you, stronger the more mana you burned. Works while frozen." },
    { id = "serenity_siphon", weapon = "wand", name = "Serenity Siphon", short = "Siphon", pool = "Wizard", type = "active",
      cooldown = 0.5, mana = 1, icon = "regen", tags = { "magic", "area", "ranged" },
      text = "Their frenzy drains into your calm.",
      desc = "Hold the button to tether the enemy at the cursor and up to 2 beside it. They take damage and have 50% less attack speed, and you heal for 25% of the damage dealt. Drains 5 mana a second at first, more the longer you hold it, and you have 75% less mana regeneration while you hold it." },
    { id = "celestial_cloak", ownCooldown = true, icon = "aegis",
      name = "Celestial Cloak", short = "Cloak", pool = "Wizard", type = "active",
      cooldown = 10, tags = { "magic", "area", "cooldown" },
      text = "Starlight settles over your shoulders.",
      desc = "Wrap yourself in a cloak that gives you 50% damage reduction and burns nearby enemies. It fades shortly after you are hit; cast it again to bring it back." },
    { id = "stillwater_counter", weapon = "wand", name = "Stillwater Counter", short = "Still", pool = "Wizard", type = "active",
      cooldown = 2.5, mana = 0, icon = "shield", tags = { "magic", "area", "cooldown" },
      text = "Be still, and let the calm build.",
      desc = "Hold the button to stand perfectly still, taking 50% less damage and draining 10% of your max mana a second, with 75% less mana regeneration. Let go, or run out of mana, to release a wave that hits enemies around you, stronger the more mana you spent." },
    { id = "arcane_orbit", weapon = "wand", name = "Arcane Orbit", pool = "Wizard", type = "passive",
      tags = { "projectile", "magic", "area" },
      text = "Orbs of power circle you.",
      desc = "Three orbs circle you, damaging enemies they touch." },
    { id = "portal_jump", name = "Portal Jump", short = "Portal", pool = "Wizard", type = "active",
      cooldown = 4, mana = 15, tags = { "magic", "area", "cooldown" },
      text = "Space folds open wherever you point.",
      desc = "Teleport toward the cursor and blast enemies where you land, then take reduced damage for a moment." },
    { id = "mana_siphon", name = "Mana Siphon", pool = "Wizard", type = "passive",
      tags = { "stat" },
      text = "The magic around you begins to flow into you.",
      desc = "+50 max mana and +5 mana regen." },
    { id = "immolate", priest = true, name = "Immolate", short = "Immolate", pool = "Wizard", type = "active",
      cooldown = 0.5, fixedCooldown = true, mana = 0, icon = "burst", tags = { "magic", "area" },
      text = "Your blood runs hot, and the air around you ignites.",
      desc = "Gain 25 max health. Cast to set yourself alight, and again to put it out (0.5 seconds between). While alight you burn nearby enemies every second, but lose 2.5% of your max health a second. Damage and size increase with max health. Costs no mana." },
    { id = "tranquility", name = "Tranquility", pool = "Wizard", type = "passive", icon = "aegis",
      tags = {},
      text = "Your calm becomes a shield.",
      desc = "Half of all damage you take is taken first from your mana." },
    { id = "meteor", name = "Meteor", pool = "Wizard", type = "passive", icon = "burst",
      tags = {},
      text = "You stop throwing fire and start pulling it down.",
      desc = "Giant Fireball becomes a meteor that falls on the cursor, with a huge blast that leaves the ground burning." },
    { id = "cluster_bomb", name = "Cluster Bomb", pool = "Wizard", type = "passive", icon = "rings",
      tags = {},
      text = "One fire, many children.",
      desc = "When a Giant Fireball bursts it also throws out 3 bombs that explode again." },
    { id = "unstable_rift", name = "Unstable Rift", pool = "Wizard", type = "passive", icon = "rings",
      tags = {},
      text = "Each fold in space tears the next one wider.",
      desc = "Portal Jump costs 10 mana and recharges twice as fast. Each cast adds a stack for 5 seconds, and any new stack refreshes them all. Each stack doubles its mana cost and gives it 50% more damage: 3 stacks is 150% more." },
    { id = "tranquil_draw", name = "Tranquil Draw", pool = "Wizard", type = "passive", icon = "regen",
      tags = {},
      text = "You stop taking their life and take their power.",
      desc = "Serenity Siphon drains no mana, restores it and no longer lessens your mana regeneration, but deals 50% less damage and no longer heals you." },
    { id = "mana_barrier", name = "Mana Barrier", pool = "Wizard", type = "passive", icon = "aegis",
      tags = {},
      text = "The calm hardens into a wall.",
      desc = "Tranquility draws 80% of damage from mana first instead of half. 100% more mana regeneration while you have not taken damage in the last 3 seconds." },
    { id = "backlash", name = "Backlash", pool = "Wizard", type = "passive", icon = "burst",
      tags = {},
      text = "Every blow is stored, and none forgotten.",
      desc = "Mana lost to damage is stored. At 100 it bursts out as a shockwave that damages enemies around you and wipes out their shots." },
    { id = "soul_siphon", weapon = "wand", name = "Soul Siphon", pool = "Wizard", type = "passive",
      tags = {},
      text = "The fading breath of your enemies feeds you.",
      desc = "+25% increased damage. On kill, heal 3 hp and gain temporary magic power." },
    { id = "blood_magic", name = "Blood Magic", pool = "Wizard", type = "passive", icon = "heart",
      tags = {},
      text = "Why spend calm, when you could spend yourself?",
      desc = "You have no mana. Instant spells now cost 5% current health, and held spells now drain health. +50% more max health and +1% lifesteal." },
    { id = "archmage", name = "Archmage", pool = "Wizard", type = "passive", icon = "orb",
      tags = {},
      text = "The deeper the well, the stronger the spell.",
      desc = "Spells cost 5% of your max mana for every 10 mana they would cost, instead of the mana itself. Gain magic power equal to 10% of your max mana." },

    -- Cybernetic
    { id = "orbital_strike", weapon = "gun", name = "Orbital Strike", short = "Orbital", pool = "Cybernetic", type = "active",
      cooldown = 8.4, speedStat = "attackSpeed", tags = { "projectile", "physical", "area", "cooldown", "ranged" },
      text = "Somewhere above, a satellite wakes.",
      desc = "Call down three strikes around the cursor. Attack speed means more strikes, more often." },
    { id = "pulse_cannon", weapon = "gun", name = "Pulse Cannon", pool = "Cybernetic", type = "passive",
      tags = { "projectile", "magic", "ranged" },
      text = "Your arm whirs and splits into a cannon.",
      desc = "25% less damage. You fire bullets that split into fireballs on hit." },
    { id = "titanium_bio", name = "Titanium Bioskeleton", pool = "Cybernetic", type = "passive",
      tags = { "stat" },
      text = "Metal laces through your bones.",
      desc = "Gain 30% damage reduction, 50 max HP and 25 physical power." },
    { id = "overclocked_servos", name = "Overclocked Servos", pool = "Cybernetic", type = "passive",
      tags = { "stat" },
      text = "Your joints whine as the limiters come off.",
      desc = "60% increased attack speed and movement speed." },
    { id = "rocket_barrage", weapon = "gun", name = "Rocket Barrage", short = "Rockets", pool = "Cybernetic", type = "active",
      cooldown = 4.5, speedStat = "attackSpeed", tags = { "projectile", "physical", "area", "cooldown", "ranged" },
      text = "Hatches open along your arm.",
      desc = "Fire 3 rockets toward the cursor that explode on impact." },
    { id = "auto_turret", weapon = "gun", name = "Auto Turret", short = "Turret", pool = "Cybernetic", type = "active",
      cooldown = 11, speedStat = "attackSpeed", tags = { "projectile", "physical", "cooldown", "ranged" },
      text = "A little machine unfolds at your feet.",
      desc = "Drop a turret that shoots the nearest enemy until monsters destroy it. Its shots leave gun marks. Casting again replaces it." },
    { id = "emp_blast", brawler = true, name = "EMP Blast", short = "EMP", pool = "Cybernetic", type = "active",
      cooldown = 9.5, speedStat = "attackSpeed", tags = { "physical", "area", "cooldown", "melee" },
      text = "Static crackles across your plating.",
      desc = "Damage and stun enemies around you, and wipe out their shots." },
    { id = "rail_laser", weapon = "gun", name = "Rail Laser", short = "Laser", pool = "Cybernetic", type = "active",
      cooldown = 4.9, speedStat = "attackSpeed", tags = { "physical", "area", "cooldown", "ranged" },
      text = "Your arm hums, then glows white.",
      desc = "Fire a beam toward the cursor that pierces every enemy in line." },
    { id = "piercing_round", weapon = "gun", name = "Piercing Round", short = "Pierce",
      pool = "Cybernetic", type = "active", cooldown = 1.8, speedStat = "attackSpeed",
      tags = { "projectile", "physical", "cooldown", "ranged" },
      text = "Your cannon hums, loaded with something sharper.",
      desc = "Fire three piercing rounds toward your cursor in a tight spread. Each round hits every enemy it passes through once." },
    { id = "gunsmith", weapon = "gun", name = "Gunsmith", pool = "Cybernetic", type = "passive", icon = "hourglass",
      tags = {},
      text = "You strip your weapons down and build them back better.",
      desc = "Your gun and grenade launcher have 25% reduced reload time." },
    { id = "machine_gun", weapon = "gun", name = "Machine Gun", pool = "Cybernetic", type = "passive", icon = "chevrons",
      tags = {},
      text = "The barrels start to spin.",
      desc = "Your gun fires far faster with 50 rounds, each a little weaker, but takes longer to reload." },
    { id = "siege_launcher", weapon = "gun", name = "Siege Launcher", pool = "Cybernetic", type = "passive", icon = "burst",
      tags = {},
      text = "Something much heavier unfolds from your shoulder.",
      desc = "Your grenade launcher holds 6 shells with harder, wider explosions." },
    { id = "turret_upgrade", weapon = "gun", name = "Turret Upgrade", pool = "Cybernetic", type = "passive", icon = "up",
      tags = {},
      text = "You bolt on armor and a faster feed.",
      desc = "Your auto turret has 50% increased health and faster fire rate." },
    { id = "grenade_turret", weapon = "gun", name = "Grenade Turret", pool = "Cybernetic", type = "passive", icon = "burst",
      tags = {},
      text = "A second little machine unfolds beside the first.",
      desc = "A grenade turret joins your Auto Turret and lobs shells at marked monsters, detonating the marks." },
    { id = "marksman", weapon = "gun", name = "Marksman", pool = "Cybernetic", type = "passive", icon = "crosshair",
      tags = {},
      text = "Every shot finds the same wound.",
      desc = "Your marks deal 50% increased damage, and have a 30% chance to not be consumed." },
    { id = "smoke_bomb", name = "Smoke Bomb", pool = "Cybernetic", type = "passive", icon = "aegis",
      tags = {},
      text = "When things go wrong, you vanish.",
      desc = "Once per round, dropping below 50% health drops a smoke bomb, cleansing any status effects and makes you untargetable for 2 seconds." },
    { id = "ricochet", name = "Ricochet", pool = "Cybernetic", type = "passive",
      tags = { "projectile", "physical", "ranged" },
      text = "Your rounds learn to find a second target.",
      desc = "Bullets bounce to nearby enemies. Bounce hits deal 50% less damage." },

    -- Warrior (no "projectile" tags: the Warrior never shoots).
    -- The sword lock is a placeholder.
    { id = "whirlwind", weapon = "sword", name = "Whirlwind", short = "Whirl", pool = "Warrior", type = "active",
      cooldown = 6.5, speedStat = "attackSpeed", tags = { "physical", "area", "cooldown", "melee" },
      text = "Your blade begins to sing.",
      desc = "Spin for 2 seconds, striking everything around you while you move." },
    { id = "ground_slam", weapon = "sword", name = "Ground Slam", short = "Slam", pool = "Warrior", type = "active",
      cooldown = 8, speedStat = "attackSpeed", tags = { "physical", "area", "cooldown", "melee" },
      text = "The ground cracks under your heel.",
      desc = "Strike the ground, damaging and heavily slowing enemies around you." },
    { id = "war_cry", weapon = "sword", name = "War Cry", short = "War Cry", pool = "Warrior", type = "active",
      cooldown = 12, speedStat = "attackSpeed", tags = { "cooldown" },
      text = "A roar builds in your chest.",
      desc = "For 5 seconds, gain 30% damage reduction and 30% increased attack speed." },
    { id = "deflect", weapon = "sword", name = "Deflect", pool = "Warrior", type = "passive",
      tags = { "area" },
      text = "You learn to watch the shot, not the shooter.",
      desc = "Your swings destroy enemy shots." },
    { id = "whirling_backswing", weapon = "sword", name = "Whirling Backswing", pool = "Warrior", type = "passive",
      tags = { "physical", "area", "melee" },
      text = "One swing flows into the next.",
      desc = "The last swing of a held combo strikes in a full circle." },
    { id = "bloodthirst", weapon = "sword", name = "Bloodthirst", pool = "Warrior", type = "passive",
      tags = { "stat" },
      text = "Victory tastes sweet.",
      desc = "Heal 2 HP for every enemy you defeat." },
    { id = "juggernaut", weapon = "sword", name = "Juggernaut", pool = "Warrior", type = "passive",
      tags = { "stat" },
      text = "Your armor becomes a weapon.",
      desc = "Gain physical power equal to 10% of your armor. Gain 40 armor." },

    -- Brawler (fists only; no "projectile" tags: it never shoots)
    { id = "piston_lunge", weapon = "fists", name = "Piston Lunge", short = "Lunge", pool = "Brawler", type = "active",
      cooldown = 5, speedStat = "attackSpeed", tags = { "physical", "area", "cooldown", "melee" },
      text = "Pistons coil in your legs.",
      desc = "Lunge toward the cursor and strike hard where you land." },
    { id = "seismic_fist", weapon = "fists", name = "Seismic Fist", short = "Seismic", pool = "Brawler", type = "active",
      cooldown = 6.5, speedStat = "attackSpeed", tags = { "physical", "area", "cooldown", "melee" },
      text = "Your knuckles hum against the ground.",
      desc = "A shockwave toward the cursor that damages and slows." },
    { id = "overdrive", weapon = "fists", name = "Overdrive", short = "Overdrive", pool = "Brawler", type = "active",
      cooldown = 12, speedStat = "attackSpeed", tags = { "cooldown" },
      text = "Coolant boils. You feel fantastic.",
      desc = "For 5 seconds, gain 60% increased attack speed and heal a little when a punch lands." },
    { id = "shockwave_combo", weapon = "fists", name = "Shockwave Combo", pool = "Brawler", type = "passive",
      tags = { "physical", "area", "melee" },
      text = "The third blow lands like thunder.",
      desc = "The hook that ends your combo also strikes everything around you." },
    { id = "hydraulic_arms", weapon = "fists", name = "Hydraulic Arms", pool = "Brawler", type = "passive",
      tags = { "area", "melee" },
      text = "Your arms extend with a hiss.",
      desc = "Your punches have +35% increased area of effect, and knock enemies back twice as far." },
    { id = "reactive_plating", weapon = "fists", name = "Reactive Plating", pool = "Brawler", type = "passive",
      tags = { "physical", "area", "melee" },
      text = "Your plating learns to hit back.",
      desc = "When you are hit, burst and damage nearby enemies." },
    { id = "armor_breaker", weapon = "fists", name = "Armor Breaker", pool = "Brawler", type = "passive", icon = "shield",
      tags = { "melee" },
      text = "Every jab pries a plate loose.",
      desc = "The first 4 punches of your combo remove 1 armor from each enemy they hit and give you 1 armor for 5 seconds. Each stack lasts on its own." },
    { id = "haymaker", weapon = "fists", name = "Haymaker", pool = "Brawler", type = "passive", icon = "burst",
      tags = { "physical", "melee" },
      text = "You put your whole body into the last blow.",
      desc = "The hook that ends your combo deals 200 + 3x physical power and heals you for 5% of the damage it deals." },

    -- Ranger (bow only)
    { id = "explosive_arrow", weapon = "bow", name = "Explosive Arrow", short = "Explode",
      pool = "Ranger", type = "active", cooldown = 3.5, speedStat = "attackSpeed",
      tags = { "projectile", "physical", "area", "cooldown", "ranged" },
      text = "You tie a charge behind the arrowhead.",
      desc = "Shoot an arrow toward the cursor that explodes on the enemy it hits, damaging everything around it." },
    { id = "ice_arrow", weapon = "bow", name = "Ice Arrow", short = "Ice",
      pool = "Ranger", type = "active", cooldown = 5.6, speedStat = "attackSpeed",
      tags = { "projectile", "physical", "area", "cooldown", "ranged" },
      text = "Frost creeps along the shaft.",
      desc = "Shoot an arrow toward the cursor that hits the first enemy hard, damages everything around it and leaves a patch of ice for 10 seconds. Enemies on the ice are 30% slower." },
    { id = "rain_of_arrows", weapon = "bow", name = "Rain of Arrows", short = "Rain",
      pool = "Ranger", type = "active", cooldown = 6.3, speedStat = "attackSpeed",
      tags = { "projectile", "physical", "area", "cooldown", "ranged" },
      text = "You loose a whole quiver at the sky.",
      desc = "Fire a volley into the air that rains down around the cursor for 3 seconds, hitting everything in the area again and again." },
    { id = "fire_arrow", weapon = "bow", name = "Fire Arrow", short = "Fire",
      pool = "Ranger", type = "active", cooldown = 4.9, speedStat = "attackSpeed",
      tags = { "projectile", "physical", "area", "cooldown", "ranged" },
      text = "You dip the arrowhead in pitch and light it.",
      desc = "Shoot a burning arrow toward the cursor that hits the first enemy hard, damages everything around it and leaves a ring of fire for 6 seconds that sets enemies alight." },
    { id = "snare_trap", weapon = "bow", name = "Snare Trap", short = "Trap",
      pool = "Ranger", type = "active", cooldown = 3, speedStat = "attackSpeed",
      tags = { "projectile", "physical", "area", "cooldown", "ranged" },
      text = "You learned a thing or two from the Stalker.",
      desc = "Throw 3 snares at the cursor. Enemies that step in one can't move and take 100% increased damage for 1.5 seconds. Extra projectiles throw extra snares. Up to 5 traps can be out at once: another replaces the oldest." },
    { id = "powder_trap", weapon = "bow", name = "Powder Trap", short = "Powder",
      pool = "Ranger", type = "active", cooldown = 3, speedStat = "attackSpeed",
      tags = { "projectile", "physical", "area", "cooldown", "ranged" },
      text = "You pack a keg with black powder and light the fuse.",
      desc = "Throw 3 powder kegs at the cursor. Each explodes when an enemy steps on it, damaging enemies around it, and also when a new trap replaces it. Extra projectiles throw extra kegs. Up to 5 traps can be out at once: another replaces the oldest." },

    -- Golemancer (focus only): each summons its golem (see golems.lua). At most 4 golems
    -- are out at once; summoning a fifth kind replaces the oldest.
    { id = "stone_golem", weapon = "focus", name = "Stone Golem", short = "Stone", pool = "Golemancer", type = "active",
      cooldown = 8, icon = "shield", tags = { "physical", "melee", "area", "cooldown" },
      text = "The ground rises to stand beside you.",
      desc = "Summon a Stone Golem that slams nearby enemies in an area for physical damage. While it lives, you and your golems have +50 armor." },
    { id = "fire_golem", weapon = "focus", name = "Fire Golem", short = "Fire", pool = "Golemancer", type = "active",
      cooldown = 8, icon = "burst", tags = { "magic", "melee", "area", "cooldown" },
      text = "Molten rock takes a burning shape.",
      desc = "Summon a Fire Golem that slams nearby enemies in an area for magic damage. While it lives, you and your golems deal 25% increased damage." },
    { id = "water_golem", weapon = "focus", name = "Water Golem", short = "Water", pool = "Golemancer", type = "active",
      cooldown = 8, icon = "regen", tags = { "magic", "ranged", "cooldown" },
      text = "A tide gathers itself into a guardian.",
      desc = "Summon a Water Golem that shoots enemies from afar for magic damage. While it lives, you and your golems regenerate 2% of max HP per second." },
    { id = "wind_golem", weapon = "focus", name = "Wind Golem", short = "Wind", pool = "Golemancer", type = "active",
      cooldown = 8, icon = "boot", tags = { "physical", "ranged", "cooldown" },
      text = "The air hardens into a restless sentinel.",
      desc = "Summon a Wind Golem that shoots enemies from afar for physical damage. While it lives, you and your golems have 20% increased attack speed and 15% increased move speed." },
    { id = "gold_golem", weapon = "focus", name = "Gold Golem", short = "Gold", pool = "Golemancer", type = "active",
      cooldown = 8, icon = "crosshair", tags = { "physical", "melee", "area", "cooldown" },
      text = "Gilded and gleaming, it makes every strike count.",
      desc = "Summon a Gold Golem that slams nearby enemies in an area for physical damage. While it lives, you and your golems have 20% increased area of effect and +10% crit chance." },

    -- Golemancer masteries (listed in classes.lua)
    { id = "elementalist", name = "Elementalist", pool = "Golemancer", type = "passive", icon = "both",
      tags = {},
      text = "Each element strengthens the others.",
      desc = "10% increased effect of Golem buffs for each elemental golem you have." },
    { id = "rock_solid", name = "Rock Solid", pool = "Golemancer", type = "passive", icon = "aegis",
      tags = {},
      text = "Your creations are built to last.",
      desc = "Your golems gain 25% damage reduction." },
    { id = "empowered_cores", name = "Empowered Cores", pool = "Golemancer", type = "passive", icon = "sword",
      tags = {},
      text = "Their hearts burn hotter than before.",
      desc = "Your golems deal 25% increased damage." },
    { id = "volatile_golems", name = "Volatile Golems", pool = "Golemancer", type = "passive", icon = "burst",
      tags = {},
      text = "What your golems break, breaks loudly.",
      desc = "Golems have a 25% chance to explode enemies they kill, dealing magic damage to nearby enemies." },
    { id = "splintering", name = "Splintering", pool = "Golemancer", type = "passive", icon = "rings",
      tags = {},
      text = "Nothing you shape is ever truly broken.",
      desc = "Your elemental golems split into 2 temporary mini golems when they die." },

    -- Ranger masteries (listed in classes.lua)
    { id = "multi_shot", name = "Multi-shot", pool = "Ranger", type = "passive", icon = "arrows",
      tags = {},
      text = "You learn to nock three arrows at once.",
      desc = "+2 projectiles." },
    { id = "chain_arrow", name = "Chain Arrow", pool = "Ranger", type = "passive", icon = "chevrons",
      tags = {},
      text = "Your arrows refuse to stop at one.",
      desc = "Your arrows chain to the nearest enemy once." },
    { id = "lucky_volley", name = "Lucky Volley", pool = "Ranger", type = "passive", icon = "gem",
      tags = {},
      text = "Fortune favors the quick draw.",
      desc = "You have a chance equal to your critical strike chance to fire an additional projectile, and a chance for your chaining arrows to chain an additional time." },
    { id = "precision", name = "Precision", pool = "Ranger", type = "passive", icon = "crosshair",
      tags = {},
      text = "You stop aiming at enemies and start aiming at their weak points.",
      desc = "+50% critical strike chance and +25% critical strike damage." },
    { id = "steel_tipped_arrows", name = "Steel-tipped Arrows", pool = "Ranger", type = "passive", icon = "arrows",
      tags = {},
      text = "Iron bends. Steel bites.",
      desc = "Your arrows remove 2 armor from enemies." },
    { id = "master_trapper", name = "Master Trapper", pool = "Ranger", type = "passive", icon = "hourglass",
      tags = {},
      text = "You could set a snare in your sleep.",
      desc = "Your Snare and Powder Traps recharge twice as fast, and up to 10 traps can be out at once." },

    -- Priest (scepter only). The Priest also learns Immolate.
    { id = "smite", weapon = "scepter", name = "Smite", short = "Smite", pool = "Priest", type = "active", icon = "burst",
      cooldown = 6, tags = { "magic", "area", "cooldown", "ranged" },
      text = "The heavens answer with fire.",
      desc = "Call down a holy blast on the cursor, dealing magic damage to every enemy in the area." },
    { id = "summon_angel", weapon = "scepter", name = "Summon Angel", short = "Angels", pool = "Priest", type = "active",
      cooldown = 30, tags = { "projectile", "magic", "cooldown", "ranged" },
      text = "Wings of light unfold beside you.",
      desc = "Summon 2 angels that stay with you for the rest of the run. Each fires your scepter's beam at the enemy closest to it. Extra projectiles bring more angels. Casting again replaces them." },
    { id = "cleanse", weapon = "scepter", name = "Cleanse", short = "Cleanse", pool = "Priest", type = "active", icon = "regen",
      cooldown = 16, tags = { "magic", "area", "cooldown" },
      text = "A clear light washes over you.",
      desc = "Remove every status effect from you and heal you and allies around you for 50 plus 1x magic power." },
    { id = "holy_blessing", weapon = "scepter", name = "Holy Blessing", short = "Blessing", pool = "Priest", type = "active",
      icon = "aegis", cooldown = 12, tags = { "cooldown" },
      text = "A gentle hand rests on your shoulder.",
      desc = "You and nearby allies gain 30% damage reduction, fading away over 2 seconds." },

    -- Priest masteries (listed in classes.lua). Each aura surrounds the Priest.
    { id = "divinity", name = "Divinity", pool = "Priest", type = "passive", icon = "shield",
      tags = {},
      text = "A golden ring of protection settles around you.",
      desc = "Gain an aura that grants 20% damage reduction to allies." },
    { id = "transcendence", name = "Transcendence", pool = "Priest", type = "passive", icon = "both",
      tags = {},
      text = "Power flows through everyone near you.",
      desc = "Gain an aura that grants 20 physical and magic power to allies." },
    { id = "sanctity", name = "Sanctity", pool = "Priest", type = "passive", icon = "regen",
      tags = {},
      text = "The ground around you becomes holy.",
      desc = "Gain an aura that grants health regen and 20% more movement speed." },
    { id = "repentance", name = "Repentance", pool = "Priest", type = "passive", icon = "burst",
      tags = {},
      text = "Your light judges those who stand in it.",
      desc = "Your auras turn on enemies too. Enemies in Divinity take 20% increased damage, enemies in Transcendence deal 20% reduced damage, and enemies in Sanctity burn for 20 plus 0.5x magic power a second and have 20% reduced movement speed." },
    { id = "pious", name = "Pious", pool = "Priest", type = "passive", icon = "up",
      tags = {},
      text = "Your faith makes every blessing stronger.",
      desc = "Your auras' buffs and debuffs are 25% stronger, and your auras are 25% wider." },
    { id = "demon_form", name = "Demon Form", pool = "Priest", type = "passive", icon = "burst",
      tags = {},
      text = "Your light curdles into something hungrier.",
      desc = "Become a demon. Your auras' effects are 75% stronger, but their buffs no longer reach allies, only you." },

    -- Dwarf (hammer only; no "projectile" tags: it never shoots)
    { id = "fissure", weapon = "hammer", name = "Fissure", short = "Fissure", pool = "Dwarf", type = "active",
      cooldown = 8, tags = { "physical", "area", "cooldown", "melee" },
      text = "The ground splits where your hammer falls.",
      desc = "Bring the hammer down toward the cursor, damaging enemies in a cone. Cracks stay in the ground for 2 seconds, slowing and damaging enemies on them." },
    { id = "earthquake", weapon = "hammer", name = "Earthquake", short = "Quake", pool = "Dwarf", type = "active",
      cooldown = 10, icon = "burst", tags = { "physical", "area", "cooldown", "melee" },
      text = "The mountain remembers your name.",
      desc = "Slam the ground, damaging enemies in a small circle around you. The quake repeats 2 times, each bigger and stronger than the last." },

    -- Guardian (shield only; no "projectile" tags: it never shoots)
    { id = "shield_slam", weapon = "shield", name = "Shield Slam", short = "Slam", pool = "Guardian", type = "active",
      cooldown = 8, icon = "burst", tags = { "physical", "area", "cooldown", "melee" },
      text = "You put your whole weight behind the shield.",
      desc = "Slam your shield toward the cursor, damaging enemies in a wide cone and stunning them for 1.5 seconds." },
    { id = "bulwark", weapon = "shield", name = "Bulwark", short = "Bulwark", pool = "Guardian", type = "active",
      cooldown = 12, icon = "aegis", tags = { "cooldown" },
      text = "You set your feet and become a wall.",
      desc = "For 4 seconds, take 40% less damage." },
    { id = "fortify", dwarf = true, name = "Fortify", short = "Fortify", pool = "Guardian", type = "active",
      cooldown = 10, icon = "shield", tags = { "cooldown" },
      text = "You brace yourself, and nothing gets through.",
      desc = "Gain 25 + 5% of your max health + 10% of your armor as barrier for 4 seconds." },
    { id = "aegis_ward", priest = true, name = "Aegis Ward", short = "Ward", pool = "Guardian", type = "active",
      cooldown = 10, icon = "aegis", tags = { "cooldown" },
      text = "A shell of light closes around you and your allies.",
      desc = "You and allies near you gain 100 barrier for 2 seconds. Barrier takes damage before your health does." },

    -- Guardian masteries (listed in classes.lua)
    { id = "unbreakable", name = "Unbreakable", pool = "Guardian", type = "passive", icon = "shield",
      tags = {},
      text = "Nothing gets past the shield.",
      desc = "Gain block chance equal to 30% of your armor. You have 25% less armor." },
    { id = "bulwark_of_steel", name = "Bulwark of Steel", pool = "Guardian", type = "passive", icon = "aegis",
      tags = {},
      text = "What you stop, stays stopped.",
      desc = "Blocked hits are taken as if you had 200% of your armor, instead of 150%." },
    { id = "stalwart", name = "Stalwart", pool = "Guardian", type = "passive", icon = "aegis",
      tags = {},
      text = "Behind the shield, you don't give an inch.",
      desc = "Gain an aura that grants allies in it, you included, 15% block chance and 20 armor." },
    { id = "shared_burden", name = "Shared Burden", pool = "Guardian", type = "passive", icon = "heart",
      tags = {},
      text = "Their wounds are yours to bear.",
      desc = "20% of the damage allies in your Stalwart aura would take is redirected to you, before any reduction. Your defences reduce your share, and theirs reduce the rest." },
    { id = "second_wind", name = "Second Wind", pool = "Guardian", type = "passive", icon = "heart",
      tags = {},
      text = "Every blow you weather only makes you steadier.",
      desc = "Regenerate 20% of the damage you take over 5 seconds." },
    { id = "shrug_it_off", name = "Shrug It Off", pool = "Guardian", type = "passive", icon = "aegis",
      tags = {},
      text = "The pain can wait.",
      desc = "20% of the damage you take is taken over 2 seconds instead of at once." },
    { id = "iron_will", name = "Iron Will", pool = "Guardian", type = "passive", icon = "shield",
      tags = {},
      text = "Fire, venom and frost find little purchase on you.",
      desc = "50% reduced effect of burn, poison, slow, shock and leech. Freezes on you last half as long." },
    { id = "retribution", name = "Retribution", pool = "Guardian", type = "passive", icon = "burst",
      tags = { "physical", "area" },
      text = "Every blow against you echoes back.",
      desc = "When an enemy hits you, release a blast that deals 100 + 80% of your armor as physical damage to nearby enemies." },

    -- Dwarf masteries (listed in classes.lua)
    { id = "big_heart", name = "Small Body, Big Heart", pool = "Dwarf", type = "passive", icon = "heart",
      tags = {},
      text = "There is more to you than meets the eye.",
      desc = "Gain 50 max HP. 10% of your max HP is added to your physical power." },
    { id = "aftershock", name = "Aftershock", pool = "Dwarf", type = "passive", icon = "burst",
      tags = {},
      text = "Every blow you strike echoes through the stone.",
      desc = "Your skills have +1 repeats." },
    { id = "stoneblood", name = "Stoneblood", pool = "Dwarf", type = "passive", icon = "aegis",
      tags = {},
      text = "Every blow you land hardens you like granite.",
      desc = "Gain 10 barrier for each enemy your basic attacks hit, up to 25% of your max health. It lasts until the round ends." },

    -- Warrior masteries (listed in classes.lua)
    { id = "executioner", weapon = "sword", name = "Executioner", pool = "Warrior", type = "passive",
      tags = { "melee" },
      text = "You learn where armor is thinnest.",
      desc = "Double damage to enemies below 30% health." },
    { id = "last_stand", weapon = "sword", name = "Last Stand", pool = "Warrior", type = "passive",
      tags = {},
      text = "You have no intention of falling.",
      desc = "Below 35% health, deal 20% more damage and take 20% less damage." },
    { id = "cleaving_wave", weapon = "sword", name = "Cleaving Wave", pool = "Warrior", type = "passive",
      tags = { "physical", "area", "melee" },
      text = "Your blade cuts the air itself.",
      desc = "Every fourth swing sends a shockwave far ahead that also destroys enemy shots in its path." },
    { id = "carnage", name = "Carnage", pool = "Warrior", type = "passive", icon = "sword",
      tags = {},
      text = "Every wound you take makes you swing harder.",
      desc = "Gain 1% attack speed and 1 physical power for every 10 health you are missing." },
    { id = "berserk", name = "Berserk", pool = "Warrior", type = "passive", icon = "burst",
      tags = {},
      text = "Pain stops being a warning and starts being fuel.",
      desc = "Each point of Rage grants 1% increased damage and 0.5% damage reduction." },
    { id = "undying_rage", name = "Undying Rage", pool = "Warrior", type = "passive", icon = "burst",
      tags = {},
      text = "Your fury no longer knows where to stop.",
      desc = "Rage lasts 15 seconds instead of 7." },
    { id = "vampirism", name = "Vampirism", pool = "Warrior", type = "passive", icon = "heart",
      tags = { "stat" },
      text = "Every wound you open closes one of your own.",
      desc = "+1% lifesteal." },
    { id = "bloodgorged", name = "Bloodgorged", pool = "Warrior", type = "passive", icon = "heart",
      tags = {},
      text = "You drink deeper than your body can hold.",
      desc = "Lifesteal can heal you past your maximum health, up to 25% extra." },
}

-- Skills that aren't offered right now, kept so they are ready for future use.
-- They still work like any other skill if a player ends up with one.
Skills.shelved = {
    { id = "rapid_boots", name = "Rapid-fire Boots", pool = "Cybernetic", type = "passive",
      tags = { "projectile", "physical", "cooldown", "ranged" },
      text = "Your boots hum with restless energy.",
      desc = "Your dash cooldown is reduced by your attack speed, and you fire 2 bullets at the closest enemy when you dash." },
    { id = "reinforced_bullets", name = "Reinforced Bullets", pool = "Cybernetic", type = "passive",
      tags = { "stat" },
      text = "You load in your new ammunition.",
      desc = "Gain physical power equal to a quarter of your armor. Gain 60 armor." },
    { id = "extra_arms", name = "Extra Arms", pool = "Cybernetic", type = "passive",
      tags = { "projectile", "ranged" },
      text = "You wave your new appendages around.",
      desc = "25% less damage. Your basic attack fires 2 extra shots." },
}

-- The basic attack takes part in tag bonuses too; which entry applies depends on the weapon
Skills.basic = {
    wand  = { tags = { "projectile", "magic", "area", "ranged" } },
    gun   = { tags = { "projectile", "physical", "ranged" } },
    bow   = { tags = { "projectile", "physical", "ranged" } },
    sword = { tags = { "physical", "area", "melee" } },
    fists = { tags = { "physical", "area", "melee" } },
    focus = { tags = { "magic", "melee" } },        -- her small golems' punches (see golems.lua)
    -- extra projectiles are extra beams, each to the next closest enemy
    scepter = { tags = { "projectile", "magic", "ranged" } },
    hammer = { tags = { "physical", "area", "melee" } },
    shield = { tags = { "physical", "area", "melee" } },
}

local function tagSet(tags)
    local set = {}
    for _, t in ipairs(tags) do set[t] = true end
    return set
end

Skills.byId = {}
for _, def in ipairs(Skills.list) do
    def.has = tagSet(def.tags)
    Skills.byId[def.id] = def
end
for _, def in ipairs(Skills.shelved) do
    def.has = tagSet(def.tags)
    Skills.byId[def.id] = def
end
for _, def in pairs(Skills.basic) do def.has = tagSet(def.tags) end

-- Something that isn't a skill but takes tag bonuses like one (the Wizard's drawn spells):
-- pass what this returns to Skills.mods in place of an id
function Skills.tagged(tags)
    return { tags = tags, has = tagSet(tags) }
end

-- Masteries are marked from each class's list. Only that class is offered them, at the mastery rounds.
for _, class in pairs(Classes.byId) do
    for _, id in ipairs(class.masteries or {}) do
        Skills.byId[id].mastery = true
    end
end

-- Whether a skill is offered under this group: its pool, or a skill lent to it from another
function Skills.inGroup(def, group)
    if group == "Brawler" then return def.pool == "Brawler" or def.brawler == true end
    if group == "Priest" then return def.pool == "Priest" or def.priest == true end
    if group == "Dwarf" then return def.pool == "Dwarf" or def.dwarf == true end
    return def.pool == group
end

-- The player's copy of a skill, or nil if not learned
function Skills.find(player, id)
    for _, s in ipairs(player.skills) do
        if s.id == id then return s end
    end
end

-- True if the skill has no weapon requirement, or the player has the right weapon equipped
function Skills.weaponOk(player, id)
    local weapon = Skills.byId[id].weapon
    return weapon == nil or weapon == player.weapon
end

-- True if the player has learned the skill and can use it with their current weapon.
-- Weapon-locked skills do nothing otherwise.
function Skills.on(player, id)
    return Skills.find(player, id) ~= nil and Skills.weaponOk(player, id)
end

-- Whether a mastery's prerequisite is met: no parent, the parent, or any one of a list
-- The mastery that shut this one out by being taken first, if any
function Skills.closedBy(player, id)
    local rival = (player.class.masteryExclusive or {})[id]
    return rival and Skills.find(player, rival) and rival or nil
end

function Skills.parentsMet(player, id)
    if Skills.closedBy(player, id) then return false end
    -- some also need a skill learned first (see masteryRequires in classes.lua)
    local needed = (player.class.masteryRequires or {})[id]
    if needed and not Skills.find(player, needed) then return false end
    local parents = (player.class.masteryParents or {})[id]
    if not parents then return true end
    if type(parents) == "string" then return Skills.find(player, parents) ~= nil end
    for _, p in ipairs(parents) do
        if Skills.find(player, p) then return true end
    end
    return false
end

-- Only some classes use mana; for the rest, skills are free and limited by cooldown alone
function Skills.usesMana(player)
    return player.class.usesMana == true
end

-- True if this player pays mana for the skill instead of waiting out its cooldown (the
-- Wizard's actives, which only have a short cooldown; see C.WIZARD_SPELL_COOLDOWN).
-- The same skills keep their cooldowns for every other class.
function Skills.paysMana(player, id)
    local def = Skills.byId[id]
    return Skills.usesMana(player) and def.type == "active" and def.cooldown ~= nil
end

function Skills.bloodMagic(player)
    return Skills.find(player, "blood_magic") ~= nil
end

-- Archmage: a mana cost, as a share of max mana (5% for every 10). Without it, unchanged.
function Skills.convertManaCost(player, amount)
    if not Skills.find(player, "archmage") then return amount end
    return amount / 10 * C.ARCHMAGE_COST_PCT * player.maxMana
end

-- What casting a skill costs this player: in proportion to its cooldown, which shorter
-- cooldown relics also cut. Free for classes without mana, and with Blood Magic (see
-- Skills.healthCost). Archmage turns it into a share of max mana.
function Skills.manaCost(player, id)
    if not Skills.paysMana(player, id) or Skills.bloodMagic(player) then return 0 end
    if Skills.byId[id].mana == "all" then return math.max(1, player.mana) end      -- needs at least 1
    return math.ceil(Skills.convertManaCost(player, Skills.baseManaCost(player, id)))
end

-- Blood Magic: the health a cast costs instead, 5% of current health (doubling with each of
-- Unstable Rift's stacks). Held spells cost nothing to start; they drain health instead.
function Skills.healthCost(player, id)
    if not (Skills.paysMana(player, id) and Skills.bloodMagic(player)) then return 0 end
    if id == "serenity_siphon" or Skills.byId[id].mana == 0 then return 0 end
    local cost = math.max(0, player.hp) * C.BLOOD_MAGIC_COST_PCT
    if id == "portal_jump" and Skills.find(player, "unstable_rift") then cost = cost * 2 ^ Skills.riftStacks(player) end
    return cost
end

-- True if the player has the mana (or, with Blood Magic, the health to spare) for a cast
function Skills.canAfford(player, id)
    return player.mana >= Skills.manaCost(player, id) and player.hp > Skills.healthCost(player, id)
end

-- The mana a cast would cost before Blood Magic or Archmage change it
function Skills.baseManaCost(player, id)
    local def = Skills.byId[id]
    if id == "serenity_siphon" and Skills.find(player, "tranquil_draw") then return 0 end
    -- Unstable Rift: a cheaper Portal Jump, doubling with every stack
    if id == "portal_jump" and Skills.find(player, "unstable_rift") then
        return C.RIFT_MANA * 2 ^ Skills.riftStacks(player)
    end
    local mult = Skills.mods(player, id).cooldown
    if def.mana then return math.ceil(def.mana * mult) end
    return math.ceil(def.cooldown * mult * MANA_PER_COOLDOWN)
end

-- Mana Barrier: left alone for a while, mana floods back (more mana regeneration; see stats.lua)
Stats.add("manaRegen", "more", function(p)
    return (p.calm or 0) >= C.MANA_BARRIER_CALM and Skills.find(p, "mana_barrier") and C.MANA_BARRIER_REGEN - 1 or 0
end)

-- Mana regeneration, and the timers on Soul Siphon's magic power bonuses
function Skills.update(player, dt)
    player.calm = (player.calm or 0) + dt
    -- more and less: Mana Barrier, and holding Serenity Siphon or Stillwater Counter
    local regen = player.manaRegen * Stats.more("manaRegen", player)
    player.mana = math.min(player.maxMana, player.mana + regen * dt)
    for i = #player.soulTimers, 1, -1 do
        player.soulTimers[i] = player.soulTimers[i] - dt
        if player.soulTimers[i] <= 0 then table.remove(player.soulTimers, i) end
    end
end

function Skills.newEntry(id)
    return {
        id = id,
        charge = 1,     -- actives: 1 means ready to cast
    }
end

local NO_EXTRA = {}

-- Reduced cooldown adds up, and never takes a cooldown below MIN_COOLDOWN_MULT
local function cooldownMult(relicReduced)
    return math.max(MIN_COOLDOWN_MULT, 1 - relicReduced)
end

local function defFor(player, id)
    if type(id) == "table" then return id end       -- from Skills.tagged
    return id == "basic" and Skills.basic[player.weapon] or Skills.byId[id]
end

-- Every increase and reduction to a skill's damage, added together: increased damage to all
-- (boons, and whatever stats.lua has registered, like the Fire Golem), increased damage of
-- each tag the skill has (relics), and `extra` (a bonus only this hit
-- gets, like Empowered Cores on a golem). With `id` nil, only the increases to all damage.
function Skills.increasedDamage(player, id, extra)
    local inc = player.increasedDamage.all + Stats.increased("damage", player) + (extra or 0)
    if id then
        local def = defFor(player, id)
        for _, tag in ipairs(def.tags) do
            inc = inc + (player.increasedDamage[tag] or 0)
        end
        if def.has.spell then inc = inc + (player.spellDamage or 0) end    -- gear's increased Spell Damage
    end
    return inc
end

-- What the increases and reductions do to a hit: 1 plus their sum. More and less damage
-- are applied separately, when the hit lands (see damageEnemy in main.lua).
function Skills.damageMult(player, id, extra)
    return Stats.incMult(Skills.increasedDamage(player, id, extra))
end

-- What relics and boons currently do to a skill ("basic" for the basic attack):
-- damage and area are multipliers (1 plus their increases), projectiles is a count to add,
-- cooldown multiplies the time. `extra` holds increases only this use gets: { damage, area }.
function Skills.mods(player, id, extra)
    extra = extra or NO_EXTRA
    local def = defFor(player, id)
    local bonus = player.relicBonus
    local has = def.has

    return {
        damage = Skills.damageMult(player, id, extra.damage),
        area = has.area and Stats.incMult(bonus.area
            + (player.golemArea or 0) + (extra.area or 0)) or 1,
        projectiles = has.projectile and bonus.projectiles
            + (Skills.find(player, "multi_shot") and MULTI_SHOT_PROJECTILES or 0) or 0,
        cooldown = has.cooldown and cooldownMult(bonus.cooldown) or 1,
    }
end

-- Rapid-fire Boots shortens the dash, with cooldown relics
function Skills.dashCooldownMult(player)
    local s = Skills.find(player, "rapid_boots")
    return s and cooldownMult(player.relicBonus.cooldown) or 1
end

-- Unstable Rift: Portal Jump's stacks right now
function Skills.riftStacks(player)
    return (player.riftTimer or 0) > 0 and (player.riftStacks or 0) or 0
end

-- What this class's cooldowns are multiplied by: halved for everyone but the Wizard
function Skills.classCooldownMult(player)
    return player.class.id == "wizard" and 1 or C.NON_WIZARD_COOLDOWN_MULT
end

-- Seconds until the next dash. Rapid-fire Boots speeds it up with attack speed.
function Skills.dashCooldown(player)
    local cooldown = player.dashDelay * Skills.dashCooldownMult(player)
    if Skills.find(player, "rapid_boots") then cooldown = cooldown / Stats.attackSpeed(player) end
    return cooldown * Skills.classCooldownMult(player)
end

return Skills