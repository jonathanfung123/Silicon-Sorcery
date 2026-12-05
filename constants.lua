-- Every tuning number and fixed table used by main.lua, in one table. Keeping
-- them here stops main.lua running into Lua's limit of 200 local variables.
 
local Boss = require 'boss'
 
local C = {}
 
C.HIT_FLASH_TIME = 0.1          -- seconds to flash red when player, enemy is hit
C.ENEMY_HIT_FLASH_TIME = 0.25   -- seconds a hit enemy flashes: white, then red
C.PLAYER_KNOCKBACK = 45         -- pixels a hero is knocked back when hit
C.HURT_SHAKE = 3.5                -- pixels the screen shakes when a hero is hit
C.DEATH_EFFECT_TIME = 0.4       -- seconds the burst of a dying enemy lasts
C.PLAYER_INVULN_TIME = 0.5      -- seconds of invulnerability after being hit
C.PLAYER_NUMBER_COLOR = { 0.9, 0, 0 }   -- damage taken by the player
-- Health potions: a killed enemy leaves at most one. heal is a share of max HP,
-- chance is per kill in a wave of HEALTH_DROP_WAVE enemies (bigger waves lower it), scale is the size, image the sprite, glow is the halo color. Listed rarest first.
C.HEALTH_DROPS = {
    { heal = 1.00, chance = 0.002, scale = 1.4, image = "potion_gold", glow = { 1, 0.8, 0.1 }, rays = true },
    { heal = 0.50, chance = 0.006, scale = 1.2, image = "potion_blue", glow = { 0, 0.4, 1 } },
    { heal = 0.25, chance = 0.02,  scale = 1.0, image = "potion" },
}
C.HEALTH_DROP_WAVE = 20         -- wave size the chances above are written for
C.HEALTH_DROP_ART_SCALE = 1.25   -- the pixel art is drawn this much larger, on top of each kind's scale
C.HEALTH_DROP_RADIUS = 14       -- pickup size at scale 1
C.HEALTH_DROP_LIFETIME = 15     -- seconds of combat before a potion disappears
C.HEALTH_DROP_WARNING = 4       -- it blinks for this long before going
C.HEAL_NUMBER_COLOR = { 0.2, 1, 0.3 }
C.CRITICAL_HP_PCT = 0.3         -- at or below this share of max HP, hits flash harder
C.SCREEN_FLASH_NORMAL = 0.6     -- strength of the flash above that, as a share of the critical one
C.SCREEN_FLASH_TIME = 0.3       -- seconds the screen flash takes to fade
C.SCREEN_FLASH_TINT = 0.22      -- opacity of the red over the whole screen
C.SCREEN_FLASH_EDGE = 0.7       -- opacity of the red at the screen edges
C.SCREEN_FLASH_EDGE_WIDTH = 60  -- how far the edge glow reaches in (pixels)
C.MAX_DASH_DISTANCE = 150
C.BASE_SHOOT_RATE = 0.5         -- seconds between shots

-- The Gunslinger's weapons (gun.lua). `damage` is against one ordinary bullet,
-- `interval` and `reload` are seconds before attack speed shortens them.
C.GUNS = {
    pistol   = { name = "Gun",              magazine = 10, interval = 0.12,  reload = 1.0, damage = 0.65 },
    machine  = { name = "Machine Gun",      magazine = 50, interval = 0.075, reload = 2.5, damage = 0.55, spread = math.rad(4) },
    launcher = { name = "Grenade Launcher", magazine = 4,  interval = 0.6,   reload = 1.8, damage = 1.1,  blast = 60, perMark = 0.5 },
    siege    = { name = "Siege Launcher",   magazine = 6,  interval = 0.6,   reload = 2.0, damage = 1.4,  blast = 90, perMark = 0.7 },
}
C.GUN_REPEAT_AFTER = 0.2        -- holding this long starts firing again and again
C.GUN_REST_REFILL = 1.2         -- a magazine refills after this long unused
C.GUN_CLOSE_AIM = 40            -- with the cursor this near, shots aim from the body
C.GUNSMITH_RELOAD = 0.75        -- reload time with Gunsmith (25% reduced)
-- Bullets mark what they hit, and a grenade detonates the marks, adding the
-- launcher's perMark for each. The launcher's damage is set so that about two
-- grenades kill an ordinary monster, or one if it is marked.
C.MARK_MAX = 10
C.MARK_TIME = 4                 -- seconds the marks last after the latest hit
C.MARKSMAN_MARK_DAMAGE = 0.5    -- Marksman: increased damage from detonated marks
C.MARKSMAN_KEEP_CHANCE = 0.3    -- ...chance a detonation leaves the marks in place
C.SMOKE_BOMB_BELOW = 0.5        -- Smoke Bomb: share of max health that sets it off
C.SMOKE_BOMB_TIME = 2           -- ...seconds untargetable
C.GRENADE_RANGE = 300
C.GRENADE_FLIGHT = 0.55         -- seconds in the air
C.GRENADE_ARC = 70              -- how high it is lobbed (pixels)
C.GRENADE_SPREAD = 40           -- between grenades lobbed together
C.BASE_SPEED = 200
 
-- The Brawler's ultimate, charged by dealing and taking damage (see brawler.lua)
C.SMASH_FULL_KILLS = 50             -- grunts' worth of damage dealt that fills the meter
C.SMASH_RADIUS = 250                -- how far it reaches
C.SMASH_ARC = math.rad(35)          -- width of the cone, centred on the cursor
C.SMASH_BOSS_PCT = 0.35             -- share of a boss's max health it takes
C.SMASH_INVULN_TIME = 0.5
C.SMASH_CHARGE_TIME = 0.5           -- held this long, wound up: rooted and untouchable
C.SMASH_RETRY_TIME = 1.0            -- after letting go early, so cancelling can't be spammed
C.SMASH_BLAST_DIST = 175            -- where along the cone the punch's explosion goes off
C.SMASH_HITSTOP = 0.14              -- everything holds still as it lands
C.SMASH_SHOW_TIME = 1.4             -- how long the explosion is drawn

C.HEALTH_GLOBE_X = 54             -- the health globe, tucked into the bottom left corner
C.HEALTH_GLOBE_BOTTOM = 54        -- its centre, up from the bottom of the screen
C.HEALTH_GLOBE_RADIUS = 42
C.ACTIVE_COOLDOWN_MULT = 2      -- every active skill's cooldown, now that a run gathers several
C.NON_WIZARD_COOLDOWN_MULT = 0.5  -- every class but the Wizard recharges in this share of the time
C.DOUBLE_UPGRADE_CHANCE = 0.05   -- chance per offered minor upgrade to be doubled
 
-- Scrap, "gold" in the code (see gold.lua), and the shop after each boss round (see shop.lua)
C.GOLD_PER_ROUND = 36              -- a round's regular monsters are worth about this much scrap together
C.GOLD_BOSS = 100                  -- a boss always drops this
C.GOLD_BASE_CHANCE = 0.35          -- a grunt's chance to drop scrap; stronger monsters drop more often
C.GOLD_AVERAGE_WEIGHT = 1.15       -- how much a typical monster is worth compared with a grunt
C.GOLD_LEVEL_STEP = 0.3            -- each monster level above the first is worth this much more
C.SHOP_RELIC_PRICES = { common = 50, rare = 100, epic = 150, legendary = 200 }
C.SHOP_PRICE_VARIANCE = 0.15
C.SHOP_BOON_PRICE = 50
C.SHOP_HEAL_PRICE = 50
C.SHOP_LIFE_CHANCE = 0.15          -- a shop visit's chance to stock an Extra Life, in the third relic's place
C.SHOP_LIFE_PRICE = 300
C.EXTRA_LIFE_HP_PCT = 0.5          -- share of max HP you get back up with
C.EXTRA_LIFE_INVULN_TIME = 2       -- seconds nothing can hit you afterwards
C.SHOP_HEAL_PCT = 0.5              -- share of max HP the shop's healing restores
C.SHOP_SKILL_PRICE = 100
C.SHOP_REALLOCATE_PRICE = 100
C.MASTERY_MAX = 4          -- a mastery can be activated after each of this many boss rounds
C.BOSS_ACTIVE_CHOICES = 3          -- active skills offered by the shop's skill ware
C.ARMOR_SCALE = 100                -- hits deal ARMOR_SCALE / (ARMOR_SCALE + armor) of their damage
C.ARMOR_POWER_PCT = 0.25           -- share of armor that counts as physical power (Reinforced Bullets)
C.JUGGERNAUT_ARMOR_POWER_PCT = 0.10 -- the same for Juggernaut
C.CARNAGE_HEALTH_STEP = 10         -- Carnage: missing health per step
C.CARNAGE_ATTACK_SPEED = 0.01      -- ...attack speed per step
C.CARNAGE_POWER = 1                -- ...physical power per step
-- Mana Detonation
C.DETONATION_SAFE_TIME = 4          -- seconds nothing can hurt you
C.DETONATION_RADIUS = 200
-- Serenity Siphon
C.SIPHON_RANGE = 300                -- how far the first tethers can reach
C.SIPHON_BREAK_RANGE = 380          -- ...and where they snap
C.SIPHON_AIM = 90                   -- how near the cursor the first enemy must be
C.SIPHON_CLUSTER_RADIUS = 100
C.SIPHON_TARGETS = 3
C.SIPHON_DRAIN_START = 5            -- mana a second drained when first held...
C.SIPHON_DRAIN_GROWTH = 2.5         -- ...growing by this much for each second it is held
C.SIPHON_HEAL_PCT = 0.25            -- share of the damage dealt that heals you
C.SIPHON_TICK = 0.5                 -- seconds between damage ticks
C.TRANQUIL_DRAW_DAMAGE = 0.5        -- Tranquil Draw: 50% less damage
C.SIPHON_MANA = 8                   -- Tranquil Draw: mana per second from one enemy
C.SIPHON_MANA_EXTRA = 3             -- ...and from each further one
C.SIPHON_ATTACK_RATE = 0.5          -- tethered enemies attack this fast
-- Stillwater Counter
C.STILLWATER_RADIUS = 160
C.STILLWATER_DRAIN_PCT = 0.10       -- share of max mana drained each second while held
C.STILLWATER_LESS_TAKEN = 0.5       -- less damage taken while held
C.HOLD_LESS_MANA_REGEN = 0.75       -- less mana regeneration while holding Stillwater Counter or Serenity Siphon
C.STILLWATER_PER_MANA = 2.0         -- added to the release's base damage for each point of mana spent

C.WIZARD_SPELL_COOLDOWN = 0.5     -- the Wizard's short cooldown on each active, divided by cast speed
C.PORTAL_RANGE = 150              -- Portal Jump: how far it teleports at most
-- Unstable Rift (Portal Jump's mastery)
C.RIFT_MANA = 10                  -- mana cost with no stacks; each stack doubles it
C.RIFT_STACK_TIME = 5             -- seconds the stacks last, refreshed by each new one
C.RIFT_MORE_DAMAGE = 0.5          -- more damage per stack, added together
C.TRANQUILITY_SHARE = 0.5         -- Tranquility: share of damage taken from mana first
-- Tranquility's two upgrades
C.MANA_BARRIER_SHARE = 0.8        -- Mana Barrier: share taken from mana instead
C.MANA_BARRIER_CALM = 3           -- seconds without harm before mana floods back
C.MANA_BARRIER_REGEN = 2          -- x mana regen once it does (100% more)
C.BACKLASH_CHARGE = 100           -- Backlash: mana lost to hits that sets off a shockwave
C.BACKLASH_RADIUS = 170
-- The Wizard's skill masteries (sorcery.lua). Damage "x fireball" is one Giant Fireball hit.
C.METEOR_FALL = 0.7             -- seconds from casting to landing
C.METEOR_RADIUS = 100
C.METEOR_DAMAGE = 5.0           -- x fireball: a plain cast lands about that much, with its ring
C.METEOR_SPREAD = 110           -- between meteors cast together
C.METEOR_BURN_RADIUS = 80
C.METEOR_BURN_TIME = 4
C.METEOR_BURN_TICK = 0.5
C.CLUSTER_COUNT = 3
C.CLUSTER_REACH = 95
C.CLUSTER_FUSE = 0.4
C.CLUSTER_RADIUS = 55
C.CLUSTER_DAMAGE = 2.0          -- x fireball, each bomb
-- Blood Magic (after Soul Siphon) and Archmage (after Mana Siphon): take one or the other
C.BLOOD_MAGIC_COST_PCT = 0.05     -- share of current health each spell costs
C.BLOOD_MAGIC_MORE_HP = 0.5       -- more max HP
C.BLOOD_MAGIC_LIFESTEAL = 0.01
C.ARCHMAGE_COST_PCT = 0.05        -- share of max mana a spell costs for every 10 mana it would
C.ARCHMAGE_POWER_PCT = 0.10       -- share of max mana added to magic power
C.MANA_SIPHON_MAX_MANA = 50        -- extra max mana from Mana Siphon
C.MANA_SIPHON_REGEN = 5            -- extra mana per second from Mana Siphon
-- Keys (and mouse buttons 1 and 2) that cast the active skills, in the order learned
C.CAST_KEYS = { ["1"] = 1, ["2"] = 2, ["3"] = 3, ["4"] = 4, ["5"] = 5, q = 3, r = 4, f = 5 }
C.CAST_LABELS = { "LMB / 1", "RMB / 2", "Q / 3", "R / 4", "F / 5" }
C.GIANT_FIREBALL_SCALE = 2.5
C.GIANT_FIREBALL_RADIUS = 40
C.CLOAK_REDUCTION = 0.5          -- extra damage reduction while the cloak is active
C.CLOAK_RADIUS = 90              -- how far the aura reaches (pixels)
C.CLOAK_EXPIRE_DELAY = 1         -- seconds the cloak lasts after the player is hit
C.CLOAK_TINT = { 0.6, 0.85, 1 }  -- light blue
C.ORBIT_COUNT = 3
C.ORBIT_RADIUS = 120            -- distance from the player (pixels)
C.ORBIT_SPEED = 2              -- radians per second
C.ORBIT_ORB_RADIUS = 24        -- hitbox size of each orb
C.ORBIT_SPRITE_SCALE = 1.5    -- placeholder sprite scale
C.ORBIT_HIT_COOLDOWN = 0.5     -- seconds before the same orb can hit the same enemy again
C.ORBITAL_STRIKE_COUNT = 3     -- strikes per cast
C.ORBITAL_FALL_TIME = 1.0      -- seconds from cast to impact
C.ORBITAL_RADIUS = 75          -- blast radius (pixels)
C.ORBITAL_SPREAD = 0.9           -- how far each strike is from the cursor, as a share of its radius
C.ORBITAL_SPRITE_SCALE = 2     -- sprite scale
C.ORBITAL_BLAST_TIME = 0.2     -- how long the blast flash stays on screen
C.PORTAL_RADIUS = 100         -- blast radius at the landing spot
C.PORTAL_REDUCTION = 0.2      -- extra damage reduction after teleporting
C.PORTAL_BUFF_TIME = 1        -- seconds that reduction lasts
C.PORTAL_BLAST_TIME = 0.25    -- how long the blast flash stays on screen
C.IMMOLATE_RADIUS_BASE = 80        -- pixels at 0 max HP
C.IMMOLATE_RADIUS_PER_HP = 0.3     -- extra pixels per point of max HP
C.IMMOLATE_RADIUS_MAX = 260        -- the radius never grows past this
C.IMMOLATE_HP_PCT = 0.4            -- its burn also adds 40% of max HP
C.IMMOLATE_SELF_PCT = 0.025        -- share of max HP you lose a second while it is on
C.IMMOLATE_COLOR = { 1, 0.2, 0.15 }
C.SOUL_SIPHON_DAMAGE = 0.25        -- increased damage
C.PULSE_CANNON_LESS = 0.25         -- Pulse Cannon (and the shelved Extra Arms): less damage
-- Titanium Bioskeleton
C.TITANIUM_REDUCTION = 0.30        -- damage reduction
C.TITANIUM_HP = 50
C.TITANIUM_POWER = 25              -- physical power
C.SOUL_SIPHON_HEAL = 3             -- HP restored per kill
C.CRIT_BONUS = 0.5                 -- more damage on a critical strike
C.PRECISION_CRIT_CHANCE = 0.5      -- Precision (Ranger mastery)
C.PRECISION_CRIT_BONUS = 0.75      -- ...with Precision instead
C.VAMPIRISM_LIFESTEAL = 0.01       -- share of damage dealt leeched as health
C.BLOODGORGED_OVERHEAL = 0.25      -- Bloodgorged: lifesteal can heal this share past max HP
C.SOUL_SIPHON_POWER = 1.5          -- magic power per kill
C.SOUL_SIPHON_DURATION = 10        -- seconds each bonus lasts
C.PIERCING_COUNT = 3               -- rounds per shot
C.PIERCING_CONE = math.rad(20)     -- total spread of the shotgun blast
C.PIERCING_SPEED = 700
C.PIERCING_RANGE = 150             -- "short distance" in pixels
C.PIERCING_RADIUS = 8              -- hitbox
C.RICOCHET_BOUNCES = 2             -- bounces per bullet
C.RICOCHET_DAMAGE_MULT = 0.5       -- bounce hits deal 50% less damage
 
-- Enemies
-- Rounds
C.WAVE_BASE_SIZE = 10                -- enemies in round 1
C.WAVE_SIZE_STEP = 3                 -- extra enemies each round
-- Monsters chasing a hero leap any thorn thicket in the way
C.LEAP_REACH = 180                   -- the farthest one leap carries, pixels
C.LEAP_TIME = 0.3                    -- seconds in the air, plus a little for distance
C.LEAP_HEIGHT = 34                   -- how high it goes (looks only)
C.LEAP_REST = 0.4                    -- seconds after landing before it can leap again
-- A piece of thorn thicket takes 2 blows; a hero with at least twice this much attack or
-- magic power cuts it in 1
C.THORN_TOUGHNESS_POWER = 5
C.THORN_SHATTER = 99                 -- blows' worth that breaks a piece at once: heavy and charged attacks
-- Walled maps' water lies below the ground: going over the edge is a fall into it
C.PLUNGE_TIME = 0.4                  -- seconds from the edge to getting one's feet: no walking
C.PLUNGE_CARRY = 76                  -- pixels the fall carries on past the edge (wading halves it)
C.HOP_TIME = 0.42                    -- seconds of the jump back out, from the water onto the bank
C.CLIMB_TIME = 0.14                  -- ...and of the knees bending as it lands (looks only)
C.BIG_MAP_WAVE = 1.5                 -- times as many on a walled map, which has the room
C.WAVE_SCALE = 0.85                  -- applied to the size the two above give
C.MAX_ON_BOARD = 20                  -- slots; most enemies take 1 (see `slots` in ENEMY_TYPES)
C.BATCH_SIZE = 5                     -- once full, slots to free before more of the wave comes
C.BATCH_INTERVAL = 0.15              -- seconds between the enemies of such a batch
-- Walled maps only: waves are summoned all over the area instead (see horde.lua)
-- Until a monster is on a hero's screen with a clear view between them, it strolls about
C.WANDER_RANGE = 110                 -- how far from where it rose
C.WANDER_SPEED = 0.35                -- share of its usual speed
C.WANDER_MIN_SPEED = 28              -- ...but never slower than this
-- Walled maps only: thorn thickets and hedges prick a hero who touches them
C.THORN_DAMAGE = 8                   -- before armor
C.THORN_INTERVAL = 0.8               -- seconds between pricks while still touching
C.THORN_REACH = 4                    -- pixels from the thorns that counts as touching
C.THORN_KNOCKBACK = 60               -- pixels a prick throws the hero back
-- A round's first wave comes up anywhere over the area, to be searched for
C.SEARCH_NEAR = 420                  -- none of it closer to a hero than this
C.SEARCH_APART = 140                 -- nor this close to one another, if there is room
C.SEARCH_HUNT_AFTER = 45             -- seconds unnoticed before one of it comes looking
-- Later waves come up about the hero farthest along: on screen or just out of view
C.SPAWN_NEAR = 230                   -- none closer to a hero than this
C.SPAWN_FAR_X, C.SPAWN_FAR_Y = 540, 420    -- none farther across, or up and down
C.SPAWN_BEHIND = 140                 -- ...nor farther back the way they came, if it can be helped
C.SPAWN_APART = 56                   -- room between two of them
C.HUNT_AFTER = 12                    -- seconds unnoticed before one comes looking regardless
C.RISE_TIME = 1.2                    -- seconds to climb out of the ground
C.BASE_SPAWNS_PER_SECOND = 2         -- spawn rate in round 1
C.SPAWN_RATE_PER_ROUND = 0.08        -- extra spawns per second each round
C.MAX_SPAWNS_PER_SECOND = 8          -- cap so it can't flood the screen
C.ENEMY_BASE_HP = 60                 -- 4x what it was, with the attacks' base damage, so early
                                     -- power upgrades count for less; the growth per round is unchanged
C.ENEMY_HP_PER_ROUND = 2
C.ENEMY_BASE_DAMAGE = 10
C.ROUNDS_PER_DAMAGE_POINT = 2        -- enemies gain 1 damage every this many rounds
-- Swarming
C.ENEMY_SPEED_VARIATION = 0.15       -- each enemy is up to this much faster or slower
C.ENEMY_MAX_FLANK = math.rad(75)     -- widest angle an enemy curves in at
C.ENEMY_MAX_LEAD = 0.6               -- seconds ahead of the player an enemy may aim
C.ENEMY_COMMIT_DIST = 60             -- closer than this, they head straight for the player
C.ENEMY_FLANK_DIST = 250             -- farther than this, flank and lead apply in full
C.ENEMY_GAP = 4                      -- space kept between two enemies, beyond their radii
C.ENEMY_PLAYER_OVERLAP = 6           -- how far into the player an enemy may press, so it can hit
C.SEPARATION_PASSES = 2
 
-- Monster punches (see melee.lua): reach is measured beyond the two bodies' radii
C.ENEMY_WINDUP = 0.25                -- seconds from raising the arm to the hit
C.ENEMY_SWING = 0.09                 -- the end of the wind-up, when the raised arm comes down
C.ENEMY_RECOVER = 0.35               -- seconds after a swing before another can start
C.ENEMY_STRIKE_SHOW = 0.14           -- how long the arm stays down after landing
C.ENEMY_PUNCH_START = 4              -- pixels: this close, a monster starts winding up
C.ENEMY_PUNCH_REACH = 10             -- pixels: the swing lands if the player is this close
-- Warnings: seconds before the attack that they show
C.SHOT_WARNING = 0.35
C.VOLLEY_WARNING = 0.5
C.THROW_WARNING = 0.4
C.BAT_WARNING = 0.35

C.HALO_SCALE = 1.15                  -- size of a monster level's glow, as a share of its radius

-- Enemy types. hp and damage multiply the round's grunt values.
-- A type joins waves at firstRound, taking `share` of the wave, growing by shareStep up to maxShare.
-- Desert only (see desert.lua). Worms travel underground, warn, burst up, then dig back down.
C.WORM_UNDER_MIN = 1.5               -- seconds below ground before it can come up
C.WORM_UNDER_MAX = 4                 -- and the longest it waits to get close
C.WORM_WARN_TIME = 0.8
C.WORM_UP_TIME = 2.5                 -- above ground, where it can be hurt
C.WORM_STRIKE_RADIUS = 42            -- of the burst as it comes up
-- Mummies light a fuse when close; one killed while lit still goes off where it fell
C.MUMMY_FUSE_RANGE = 90
C.MUMMY_FUSE = 1.5
C.MUMMY_DEATH_FUSE = 1.2
C.MUMMY_BLAST_RADIUS = 85
C.MUMMY_PULSE_SLOW = 3               -- flashes a second as the fuse starts
C.MUMMY_PULSE_FAST = 14              -- and as it ends

-- Dark Mages heal the most hurt monster, and shoot only when no one else is left
C.DARKMAGE_HEAL_INTERVAL = 2.5
C.DARKMAGE_HEAL_PCT = 0.20           -- share of the target's max health
C.DARKMAGE_BOSS_HEAL_PCT = 0.03      -- ...far less for a boss
C.DARKMAGE_SHOT_INTERVAL = 2
C.DARKMAGE_BEAM_TIME = 0.9         -- how long the healing wave shows
-- Sludges leave puddles behind them, spit more and burst into a pool
C.PUDDLE_TIME = 5                    -- seconds every puddle and pool lasts
C.PUDDLE_FADE = 1.5                  -- it fades over the last of them
C.SLUDGE_TRAIL_STEP = 10             -- pixels crawled between puddles
C.SLUDGE_TRAIL_RADIUS = 16
C.SLUDGE_DEATH_RADIUS = 55
C.SLUDGE_SPIT_INTERVAL = 3.5
C.SLUDGE_SPIT_RANGE = 350
C.SLUDGE_SPIT_FLIGHT = 1.0           -- seconds in the air, with the landing spot marked
C.SLUDGE_SPIT_RADIUS = 35
C.SLUDGE_SPIT_ARC = 90               -- how high the blob rises (pixels)

-- How the first four poison rounds bring in the new monsters: the fewest (min) and most
-- (max) of a type in that round's wave. Later rounds go by their shares alone.
C.WAVE_RULES = {
    [12] = { sludge = { min = 1 }, vampire = { max = 0 } },
    [13] = { sludge = { min = 1 }, vampire = { max = 1 } },
    [14] = { vampire = { min = 2 } },
    [15] = { darkmage = { min = 1 } },
}

-- Mecha Mages strengthen the monsters around them: harder hits, tougher plating
C.MECHA_AURA_RADIUS = 130
C.MECHA_DAMAGE_MULT = 1.3            -- damage the empowered deal
C.MECHA_ARMOR = 0.4                  -- share of damage to them that is shrugged off
C.MECHA_BOSS_ARMOR = 0.2             -- ...half that for a boss

C.ENEMY_TYPES = {
    worm    = { hp = 3,   damage = 1.5, speed = 80,  radius = 22, tint = { 0.75, 0.45, 0.3 },
                share = 0.10 },
    mummy   = { hp = 1.5, damage = 5,   speed = 135, radius = 16, tint = { 0.85, 0.78, 0.55 },
                share = 0.12 },
    grunt   = { hp = 1,   damage = 1, speed = 150, radius = 16, tint = { 1, 1, 1 } },
    shooter = { hp = 0.8, damage = 1, speed = 120, radius = 16, tint = { 0.85, 0.45, 1 },
                firstRound = 3, share = 0.10, shareStep = 0.02, maxShare = 0.25 },
    tank    = { slots = 3, hp = 12,  damage = 2, speed = 60,  radius = 36, tint = { 0.8, 0.35, 0.35 },
                firstRound = 3, share = 0.05, shareStep = 0.01, maxShare = 0.15 },
    boss    = Boss.TYPE,    -- leads the last round of each act
    -- the Hollow Warden's root taps (see warden.lua): they stand still and mend him
    tap     = { hp = 6, damage = 0, speed = 0, radius = 28, tint = { 0.7, 0.45, 0.3 } },
    -- from the poison rounds; see foes.lua
    darkmage = { slots = 2, hp = 3,  damage = 1.2, speed = 80, radius = 18, tint = { 0.45, 0.2, 0.65 },
                 firstRound = 15, share = 0.05, shareStep = 0.005, maxShare = 0.10 },
    mechamage = { slots = 2, hp = 4, damage = 1.2, speed = 75, radius = 18, tint = { 0.95, 0.6, 0.15 },
                  firstRound = 17, share = 0.05, shareStep = 0.005, maxShare = 0.10 },
    sludge   = { slots = 2, hp = 3,  damage = 1,   speed = 45, radius = 20, tint = { 0.4, 0.75, 0.2 },
                 firstRound = 12, share = 0.06, shareStep = 0.005, maxShare = 0.12 },
    vampire = { hp = 4,    damage = 1,   speed = 90,  radius = 22, tint = { 0.6, 0.05, 0.2 }, slots = 3,
                firstRound = 12, share = 0.04, shareStep = 0.005, maxShare = 0.10 },
    bat     = { hp = 0.25, damage = 0.4, speed = 320, radius = 9,  tint = { 0.4, 0.15, 0.45 }, slots = 0 },  -- summoned only; their vampire's slots cover them
}
-- Monsters' armor: hits on them deal ARMOR_SCALE / (ARMOR_SCALE + armor), as on heroes.
-- Each tier has a range. Armor is the same all through a world and steps up with each new
-- one: the forest at the low end, the last of ENEMY_ARMOR_WORLDS (the steel arena) at the high end.
C.ENEMY_ARMOR = {
    weak = { 0, 20 },           -- grunts, shooters, bats, mummies, worms, root taps
    strong = { 25, 50 },        -- the kinds below
    mini = { 60, 100 },         -- a mini boss (the Stalker)
    boss = { 100, 150 },        -- a boss (the Warden, the act bosses)
}
C.ENEMY_ARMOR_TIER = { tank = "strong", vampire = "strong", sludge = "strong",
                       darkmage = "strong", mechamage = "strong" }
C.ENEMY_ARMOR_WORLDS = 6
-- Vampires keep their distance and call in bats, which circle the player and dive as a swarm
C.VAMPIRE_FIRST_SUMMON = 1           -- seconds after walking on screen
C.VAMPIRE_SUMMON_INTERVAL = 7
C.VAMPIRE_SUMMON_COUNT = 4           -- bats per summon
C.VAMPIRE_MAX_BATS = 8               -- alive at once, per vampire
C.VAMPIRE_MAX_SUMMONS = 4            -- per vampire, so a round can't go on forever
C.BAT_CIRCLE_RADIUS = 170            -- distance from the player while circling
C.BAT_CIRCLE_LEAD = 0.5              -- radians ahead on the circle a bat aims
C.BAT_SPREAD = 0.6                  -- how much a bat changes pace to hold its place in the ring
C.BAT_CIRCLE_TIME = 2                -- seconds circling between dives
C.BAT_DIVE_MULT = 1.5                -- times the bat's speed while diving
C.BAT_DIVE_STAGGER = 0.08            -- seconds between one bat starting its dive and the next
C.BAT_OVERSHOOT = 120                -- how far past the player a dive carries
C.BLOOD_LEECH_TIME = 6               -- seconds the leech lasts after the latest bite
C.SHOOTER_RANGE = 250                -- shooters approach until about this close
C.SHOOTER_RETREAT_RANGE = 180        -- and back away when the player is closer than this
C.SHOOTER_STRAFE_MULT = 0.5          -- sideways speed while holding range
C.SHOOTER_FIRE_INTERVAL = 2.5        -- seconds between shots
C.SHOOTER_FIRST_SHOT_MIN = 1.0       -- shortest wait before the first shot
C.SHOOTER_MAX_SHOTS = 5              -- bullets in one volley at most
C.SHOOTER_SHOT_SPREAD = math.rad(12) -- angle between neighbouring bullets
C.ENEMY_SHOT_SPEED = 220
C.ENEMY_SHOT_RADIUS = 7
-- Tanks call in grunts and lob boulders once they are on screen
C.TANK_SUMMON_INTERVAL = 6           -- seconds between summons
C.TANK_SUMMON_COUNT = 2              -- grunts per summon
C.TANK_MAX_SUMMONS = 4               -- summons per tank, so a round can't go on forever
C.TANK_THROW_INTERVAL_MIN = 4        -- seconds between boulders, picked at random in this range
C.TANK_THROW_INTERVAL_MAX = 7
C.BOULDER_FLIGHT_TIME = 1.1          -- seconds from throw to landing
C.BOULDER_BLAST_RADIUS = 60          -- how close to the landing spot you get hit
C.BOULDER_DAMAGE_MULT = 1.5          -- times the tank's touch damage
C.BOULDER_ARC_HEIGHT = 120
C.DAMAGE_NUMBER_TIME = 0.7     -- seconds a damage number stays on screen
C.CRIT_NUMBER_COLOR = { 1, 0.85, 0.2 }  -- critical strike damage numbers
C.DAMAGE_NUMBER_RISE = 40      -- pixels per second it floats upward
C.MAGIC_NUMBER_COLOR = { 0.4, 0.6, 1 }
C.PHYSICAL_NUMBER_COLOR = { 1, 0.3, 0.3 }
 
-- How hard every attack and skill hits: a flat base damage, plus a share of physical power
-- and/or magic power. Players start with 0 of both, so early on the base is all there is.
-- That total is then scaled by the damage multiplier of its type and by every damage
-- modifier (relics, boons, crits and the like). See getDamage in main.lua.
-- "per hit" and "per tick" entries are dealt again and again.
C.DAMAGE = {
    -- Basic attacks
    wand    = { base = 40, magic = 1.0 },       -- the Wizard's fireball
    gun     = { base = 40, physical = 1.0 },    -- a bullet, before the gun's own multiplier (C.GUNS)
    bow     = { base = 40, physical = 1.0 },    -- an arrow, before its charge (C.BOW_MULT)
    focus   = { base = 40, magic = 1.0 },       -- the Golemancer's orb
    scepter = { base = 20, magic = 0.5 },        -- each beam tick, twice a second
    sword   = { base = 50, physical = 1.0 },
    fists   = { base = 40, physical = 0.8 },    -- the combo's first punch (and a tap)...
    fists_2 = { base = 43, physical = 0.8 },
    fists_3 = { base = 46, physical = 0.9 },
    fists_4 = { base = 50, physical = 1.0 },
    fists_hook = { base = 140, physical = 2.25 },  -- ...and the finishing hook
    haymaker = { base = 200, physical = 3.0 },   -- the finishing hook, with Haymaker
    retribution = { base = 100, armor = 0.8 },  -- Retribution's blast: from armor, not power
    shield_bash = { base = 40, physical = 1.0 },       -- the Guardian's basic attack
    shield_slam = { base = 120, physical = 2.5 },       -- Shield Slam
    hammer_sweep = { base = 50, physical = 1.0 },    -- the Dwarf's sweeps, two to a combo...
    hammer_smash = { base = 100, physical = 2.0 },      -- ...then the leaping smash
    brawler_dash = { base = 80, physical = 2.0 },

    -- Wizard
    giant_fireball = { base = 100, magic = 2.0 },        -- the ring it bursts into is basic fireballs
    meteor_burn = { base = 24, magic = 0.6 },            -- each tick
    mana_detonation = { base = 4, magic = 0.08 },       -- for each point of mana burned
    serenity_siphon = { base = 16, magic = 0.4 },        -- each tick on each enemy
    stillwater_counter = { base = 40, magic = 1.5 },    -- plus STILLWATER_PER_MANA for each point of mana spent holding it
    celestial_cloak = { base = 60, magic = 1.5 },       -- each second
    arcane_orbit = { base = 80, magic = 2.0 },
    portal_jump = { base = 100, magic = 2.5 },
    immolate = { base = 20, magic = 0.5 },               -- each second, plus IMMOLATE_HP_PCT of max HP
    backlash = { base = 160, magic = 4.0 },

    -- Gunslinger
    orbital_strike = { base = 120, physical = 3.0 },
    rocket_barrage = { base = 80, physical = 2.0 },     -- each rocket
    auto_turret = { base = 32, physical = 0.8 },         -- each shot
    emp_blast = { base = 60, physical = 1.5 },
    rail_laser = { base = 320, physical = 8.0 },
    piercing_round = { base = 20, physical = 0.5 },      -- each round

    -- Warrior
    whirlwind = { base = 40, physical = 1.0 },          -- per hit
    ground_slam = { base = 160, physical = 4.0 },
    cleaving_wave = { base = 80, physical = 2.0 },

    -- Brawler
    piston_lunge = { base = 160, physical = 4.0 },
    seismic_fist = { base = 120, physical = 3.0 },
    shockwave_combo = { base = 60, physical = 1.5 },
    reactive_plating = { base = 80, physical = 2.0 },

    -- Ranger: an arrow skill's arrow, then what it does where it hits
    explosive_arrow = { base = 40, physical = 1.0 },
    explosive_arrow_burst = { base = 80, physical = 2.0 },
    ice_arrow = { base = 100, physical = 2.5 },
    ice_arrow_burst = { base = 60, physical = 1.5 },
    fire_arrow = { base = 120, physical = 3.0 },
    fire_arrow_burst = { base = 60, physical = 1.5 },
    fire_arrow_burn = { base = 24, physical = 0.6 },     -- each second of burning
    rain_of_arrows = { base = 32, physical = 0.8 },      -- per hit
    trap_blast = { base = 80, physical = 2.0 },         -- a Powder Trap going off

    -- Golemancer: her golems scale with her magic power, whichever damage type they deal
    golem_melee = { base = 40, magic = 1.0 },           -- a Stone, Fire or Gold Golem's slam
    golem_ranged = { base = 32, magic = 0.8 },           -- each bolt of a Water or Wind Golem
    minion = { base = 20, magic = 0.5 },                 -- each punch of one of her small golems (her basic attack)
    volatile_golems = { base = 60, magic = 1.5 },

    -- Priest (heals and regen work the same way)
    smite = { base = 160, magic = 4.0 },
    summon_angel = { base = 12, magic = 0.6 },           -- each angel's beam tick, at the scepter's pace
    cleanse = { base = 50, magic = 1.0 },               -- health restored
    sanctity = { base = 1, magic = 0.05 },              -- health per second
    repentance = { base = 20, magic = 0.5 },             -- damage per second in the Sanctity aura

    -- Dwarf
    fissure = { base = 320, physical = 4.0 },            -- the cone
    fissure_cracks = { base = 40, physical = 0.5 },     -- each tick
    earthquake = { base = 160, physical = 2.0 },         -- the first quake...
    earthquake_growth = { base = 80, physical = 1.0 },  -- ...and how much harder each repeat hits
}

-- Each projectile type: which power stat it scales with (for its damage numbers), and its
-- entry in C.DAMAGE
C.PROJECTILES = {
    fireball = { stat = "magic", damage = C.DAMAGE.wand },
    wizard_orb = { stat = "magic", damage = C.DAMAGE.wand },        -- the Wizard's staff (see staff.lua)
    bullet   = { stat = "attack", damage = C.DAMAGE.gun },

    giant_fireball = { stat = "magic", damage = C.DAMAGE.giant_fireball },
    piercing_round = { stat = "attack", damage = C.DAMAGE.piercing_round },

    arrow = { stat = "attack", damage = C.DAMAGE.bow },                         -- the Ranger's bow
    orb = { stat = "magic", damage = C.DAMAGE.focus },                          -- the Golemancer's focus
    explosive_arrow = { stat = "attack", damage = C.DAMAGE.explosive_arrow },   -- plus its explosion
    ice_arrow = { stat = "attack", damage = C.DAMAGE.ice_arrow },
    fire_arrow = { stat = "attack", damage = C.DAMAGE.fire_arrow },             -- plus the burn
}
-- The Golemancer's golems (see golems.lua)
C.GOLEM_BASE_HP = 135               -- plus GOLEM_HP_PER_POWER for each point of her magic power
C.GOLEM_HP_PER_POWER = 4.5
C.GOLEM_RADIUS = 24
C.GOLEM_SPEED = 220
C.GOLEM_FOLLOW_SPEED_MULT = 1.4    -- faster while running back to her
C.GOLEM_SPAWN_DIST = 55            -- how far from her a golem appears
C.GOLEM_LEASH = 380                -- farther than this from her and it walks back
C.GOLEM_FOLLOW_STOP = 70           -- ...until it is this close
C.GOLEM_TELEPORT_DIST = 700        -- farther than this and it simply appears beside her
C.GOLEM_KEEP_AWAY = 120            -- ranged golems back away from enemies closer than this (edge to edge)
C.GOLEM_AGGRO = 300                -- how far a golem looks for enemies to fight
C.GOLEM_MELEE_REACH = 10           -- edge to edge
C.GOLEM_RANGED_RANGE = 280
C.GOLEM_BOLT_SPEED = 450
C.GOLEM_BOLT_RADIUS = 5
C.GOLEM_SWING_TIME = 0.2
-- Her small golems: her basic attack. They follow the mouse and punch the enemy nearest it.
C.MINION_COUNT = 3
C.MINION_RESPAWN = 3               -- seconds after one dies before it comes back
C.MINION_RADIUS = 10
C.MINION_THORN_SHARE = 1 / 3       -- of the Golemancer's own blow to thorns, per punch
C.MINION_SPEED = 270
C.MINION_BASE_HP = 22.5            -- plus MINION_HP_PER_POWER for each point of her magic power
C.MINION_HP_PER_POWER = 0.75
C.SPLINTER_COUNT = 2               -- Splintering: small golems a skill's golem breaks into when it dies
C.SPLINTER_STATS = 0.5             -- ...with this share of a small golem's health and damage (they don't come back)
C.MINION_ARMOR = 25
C.MINION_TARGET_RANGE = 160        -- they go for the enemy nearest the mouse within this of it
C.MINION_GATHER = 28               -- with none, they stand this far round the mouse
C.TURRET_LURE_RANGE = 260          -- monsters this close to the turret, and closer to it than to you, go for it
C.TURRET_HP_PCT = 0.6              -- the Auto Turret's health, as a share of the player's max
-- The turret masteries
C.TURRET_UPGRADE_HP = 0.5          -- increased turret health
C.TURRET_UPGRADE_INTERVAL = 0.3    -- seconds between its shots, from 0.4
C.GRENADE_TURRET_INTERVAL = 2.5    -- seconds between its grenades
C.GRENADE_TURRET_TOUGH_MARKS = 5   -- it lets this many build on a tank or boss first
C.GOLEM_INVULN_TIME = 0.3          -- after an enemy's hit
C.EMPOWERED_CORES_DAMAGE = 0.25    -- Empowered Cores: increased golem damage
C.GOLEM_MAX = 4                    -- golems out at once, of any kinds
C.GOLEM_MELEE_AREA = 45            -- a melee golem's slam, around its target
C.GOLD_GOLEM_AREA = 0.20           -- more area of effect while a Gold Golem lives
C.GOLD_GOLEM_CRIT = 0.10           -- and crit chance
C.GOLEM_BAR_W = 40                 -- the health bar under each golem
C.GOLEM_BAR_H = 5
C.GOLEM_HUD_BAR_W = 90             -- and its copy on the HUD, under the status bar
C.GOLEM_HUD_BAR_H = 8
C.MELEE_GOLEM_ARMOR = 50           -- Stone, Fire and Gold Golems' own armor
C.RANGED_GOLEM_ARMOR = 25          -- Water and Wind Golems' own armor
C.VOLATILE_CHANCE = 0.25           -- Volatile Golems: chance a golem's kill bursts
C.VOLATILE_RADIUS = 80
C.STONE_GOLEM_ARMOR = 50           -- to every ally while it lives
C.FIRE_GOLEM_DAMAGE = 0.25         -- increased damage, for her and her golems
C.WATER_GOLEM_REGEN_PCT = 0.02     -- of each ally's max HP, per second
C.WIND_GOLEM_ATTACK_SPEED = 0.20   -- increased
C.WIND_GOLEM_MOVE_SPEED = 0.15     -- increased
C.ELEMENTALIST_PER_GOLEM = 0.10    -- stronger golem buffs for each golem out
C.ROCK_SOLID_REDUCTION = 0.25      -- golems take this much reduced damage
C.ARROW_SPEED = 560                -- pixels per second, every kind of arrow
-- The Ranger's bow (see bow.lua). BOW_MULT scales damage, range and speed.
C.BOW_RANGE = 400                  -- how far an automatic shot's arrows fly
C.BOW_MEDIUM_TIME = 0.5            -- seconds held for a medium shot
C.BOW_MAX_TIME = 1                 -- ...and for a full one
C.BOW_MULT = { 1, 1.5, 2 }         -- quick, medium, full
C.BOW_PIERCE_MEDIUM = 3            -- monsters a medium shot can hit; a full one has no limit
C.BOW_COLORS = { { 1, 1, 1 }, { 1, 0.85, 0.2 }, { 1, 0.45, 0.1 } }
C.BOW_MOVE_MULT = 0.7              -- move speed while holding...
C.BOW_SLOW_AFTER = 0.2             -- ...after this long, so a quick click isn't slowed
-- A bow takes the left button, so its skills shift along
C.BOW_CAST_KEYS = { ["1"] = 1, ["2"] = 2, q = 2, ["3"] = 3, r = 3, ["4"] = 4, f = 4, ["5"] = 5 }
C.BOW_CAST_LABELS = { "RMB / 1", "Q / 2", "R / 3", "F / 4", "5" }
-- The Gunslinger: both mouse buttons fire, so the skills are on the keys
C.GUN_CAST_KEYS = { ["1"] = 1, q = 1, ["2"] = 2, r = 2, ["3"] = 3, f = 3, ["4"] = 4, ["5"] = 5 }
C.GUN_CAST_LABELS = { "Q / 1", "R / 2", "F / 3", "4", "5" }
C.EXPLOSIVE_ARROW_RADIUS = 70      -- the explosion around the enemy hit
C.TRAP_COUNT = 3                   -- Snare and Powder Traps: thrown with each cast
C.TRAP_MAX = 5                     -- ...out at once, of both kinds; another replaces the oldest
C.TRAP_MAX_MASTERY = 10            -- ...with Master Trapper
C.TRAP_TIME = 1.5                  -- seconds an enemy caught in one can't move
C.TRAP_TAKEN = 1.0                 -- ...and takes this much increased damage
C.TRAP_RADIUS = 16                 -- the snare's size on the ground
C.TRAP_FLIGHT = 0.35               -- seconds in the air before it lands and can catch
C.TRAP_SPREAD = 48                 -- the gap between traps in a cast's row, across the aim
C.TRAP_ARC = 10                    -- how far back toward the Ranger the row's ends curve, per gap from the middle
C.TRAP_BLAST_RADIUS = 70           -- Powder Trap: the explosion
C.STEEL_TIP_SHRED = 2              -- Steel-tipped Arrows: armor each projectile hit takes off
C.RAIN_RADIUS = 90                 -- Rain of Arrows: the area around the cursor
C.RAIN_DELAY = 0.5                 -- seconds for the arrows to go up and start landing
C.RAIN_TICK = 0.5                  -- seconds between hits
C.RAIN_TICKS = 6                   -- hits, plus one for each extra projectile
C.FIRE_ARROW_RADIUS = 110          -- the burst around the enemy hit, and the ring of fire it leaves
C.FIRE_RING_TIME = 6               -- seconds the ring stays, setting alight whatever is in it
C.FIRE_ARROW_BURN_TIME = 4         -- seconds; another hit starts it again, without stacking
C.ICE_PATCH_RADIUS = 110           -- the burst around the enemy hit, and the ice it leaves
C.ICE_PATCH_TIME = 10              -- seconds the ice stays
C.ICE_PATCH_SLOW_MULT = 0.7        -- 30% slower while on it
 
-- Online with two heroes
C.COOP_WAVE = 1.5                  -- times as many monsters
C.COOP_BOSS_HP = 1.6               -- times the boss's health
C.COOP_REVIVE_PCT = 0.4            -- health a fallen hero returns with
C.COOP_REVIVE_TIME = 3             -- seconds of standing by a fallen partner to get them up
C.COOP_REVIVE_RADIUS = 50          -- how close that is, in pixels
C.COOP_REVIVE_INVULN = 1.5         -- seconds nothing can hurt them once they're up
C.COOP_TRAVEL_TIME = 2.5           -- seconds the screen between maps shows, online

-- A fight advances in steps of this length, whatever the frame rate, so that the same
-- controls always give the same game (see replay.lua)
C.SIM_STEP = 1 / 60
C.SIM_MAX_STEPS = 5                -- per frame, so a stall doesn't turn into a long catch-up

-- The Priest (see priest.lua)
C.SCEPTER_RANGE = 320               -- the beam reaches enemies this close (center to edge)
C.BEAM_INTERVAL = 0.5               -- seconds between beam ticks (scepter and angels), divided by attack speed
C.SMITE_DELAY = 0.35                -- seconds from the cast to the blast
C.SMITE_RADIUS = 70
C.ANGEL_COUNT = 2
C.ANGEL_RANGE = 280
C.ANGEL_ORBIT = 115                 -- how far from the Priest they hover, on average
C.ANGEL_DRIFT = 35                  -- ...drifting this much nearer and farther
C.CLEANSE_RADIUS = 220              -- every hero this close is cleansed and healed
C.BLESSING_RADIUS = 150             -- Holy Blessing: every hero this close is blessed
C.BLESSING_REDUCTION = 0.30         -- ...damage reduction at the start
C.BLESSING_TIME = 2                 -- ...fading to nothing over this many seconds
C.AURA_RADIUS = 150                 -- every aura mastery, around the Priest
C.DIVINITY_REDUCTION = 0.20         -- Divinity: damage reduction for allies
C.TRANSCENDENCE_POWER = 20          -- Transcendence: physical and magic power for allies
C.SANCTITY_SPEED = 0.20             -- ...and more move speed (a "more" multiplier)
C.REPENTANCE_TAKEN = 0.20           -- Repentance: increased damage taken by enemies in Divinity
C.REPENTANCE_DEALT = 0.20           -- ...reduced damage dealt by enemies in Transcendence
C.REPENTANCE_SLOW = 0.20            -- ...and reduced move speed in Sanctity (where they burn too)
C.PIOUS_STRENGTH = 0.25             -- Pious: auras are this much stronger, buffs and debuffs alike
C.PIOUS_RADIUS = 0.25               -- ...and this much wider
C.DEMON_FORM_STRENGTH = 0.75        -- Demon Form: auras this much stronger, added to Pious, but only for the Priest

-- Dwarf (see dwarf.lua). Attack speed never changes. Holding left click: two sweeps, then
-- a leaping smash.
-- Block chance (player.blockChance plus any "blockChance" bonus, see stats.lua): the chance a
-- hit is blocked, so it is taken as if you had this much of your armor
C.BLOCK_ARMOR = 1.5
C.BULWARK_OF_STEEL_ARMOR = 2.0      -- ...or this much, with Bulwark of Steel
C.BLOCK_EMPOWER = 1.5               -- and your next attack after a block deals this much damage
C.BLOCK_CAP = 0.75                  -- block chance never goes past this
-- Guardian (see guardian.lua). Click or hold to bash; starts with 25% block chance.
C.BASH_REACH = 60                   -- from the Guardian to an enemy's edge
C.BASH_ARC = math.rad(100)
C.BASH_KNOCKBACK = 110              -- pixels; tanks and bosses don't budge
C.SLAM_REACH = 90                   -- Shield Slam
C.SLAM_ARC = math.rad(140)
C.SLAM_STUN = 1.5
C.BULWARK_TIME = 4                  -- Bulwark
C.BULWARK_REDUCTION = 0.4           -- less damage taken
C.UNBREAKABLE_BLOCK = 0.003         -- Unbreakable: block chance per point of armor (30% of it, in percent)...
C.UNBREAKABLE_ARMOR = 0.75          -- ...and armor is multiplied by this (25% less)
C.SECOND_WIND_SHARE = 0.2           -- Second Wind: this share of damage taken comes back...
C.SECOND_WIND_TIME = 5              -- ...over this many seconds
C.SHRUG_SHARE = 0.2                 -- Shrug It Off: this share of damage taken is put off...
C.SHRUG_TIME = 2                    -- ...and taken over this many seconds instead
C.RETRIBUTION_RADIUS = 100          -- Retribution: the blast when an enemy hits the Guardian
C.IRON_WILL = 0.5                   -- Iron Will: reduced effect of burn, poison, slow, shock and leech, and shorter freezes
C.STALWART_RADIUS = 150             -- Stalwart: an aura round the Guardian, for every hero in it
C.STALWART_BLOCK = 0.15
C.STALWART_ARMOR = 20
C.AEGIS_WARD_BARRIER = 100          -- Aegis Ward (Priest and Guardian): barrier for you and every ally near...
C.AEGIS_WARD_TIME = 2               -- ...for this many seconds...
C.AEGIS_WARD_RADIUS = 150           -- ...within this of the caster
C.FORTIFY_BASE = 25                 -- Fortify (Guardian): barrier for yourself, this...
C.FORTIFY_MAX_HP = 0.05             -- ...plus this share of max HP...
C.FORTIFY_ARMOR = 0.1               -- ...plus this times armor...
C.STONEBLOOD_BARRIER = 10           -- Stoneblood (Dwarf): barrier for each hit dealt...
C.STONEBLOOD_CAP = 0.25             -- ...up to this share of max HP
C.FORTIFY_TIME = 4                  -- ...for this many seconds
C.SHARED_BURDEN = 0.2               -- Shared Burden: this share of an ally's hit, before any reduction, goes to the Guardian
C.SWEEP_REACH = 65                  -- from the Dwarf to an enemy's edge
C.SWEEP_ARC = math.rad(150)
C.SMASH_RADIUS = 45                 -- round where the hammer lands
C.SMASH_AT = 32                     -- ...this far in front of the Dwarf
C.SMASH_LEAP = 90                   -- the farthest he leaps, to bring it down on the cursor
C.FISSURE_REACH = 200
C.FISSURE_ARC = math.rad(70)
C.FISSURE_TIME = 2                  -- how long the cracks stay
C.FISSURE_TICK = 0.5                -- seconds between the cracks' hits
C.FISSURE_SLOW_MULT = 0.6           -- 40% slower on the cracks
C.QUAKE_RADIUS = 70                 -- Earthquake: the first quake around the Dwarf
C.QUAKE_GROWTH = 40                 -- ...each repeat reaches this much further
C.QUAKE_OVERLAP = 15                -- each repeat is a ring starting this far inside the last one's edge
C.QUAKE_REPEATS = 2                 -- quakes after the first
C.QUAKE_INTERVAL = 0.45             -- seconds between quakes
C.AFTERSHOCK_DELAY = 0.5            -- Aftershock: seconds before a skill goes off again
C.AFTERSHOCK_RANGE = 1.5            -- ...a repeated Fissure looks this many reaches away for a new target
C.BIG_HEART_POWER_PCT = 0.10        -- Small Body, Big Heart: share of max HP as physical power
C.BIG_HEART_HP = 50

-- Written to LÖVE's save folder once the opening story has been finished
C.INTRO_SEEN_FILE = "intro_seen"
 
-- The pause screens and where their tab buttons sit
C.PAUSE_TABS = {
    { id = "stats", name = "Stats", x = 36, w = 80 },
    { id = "tree", name = "Skill tree", x = 122, w = 100 },
    { id = "controls", name = "Controls", x = 228, w = 90 },
    { id = "options", name = "Options", x = 324, w = 84 },
}
C.PAUSE_TAB_Y, C.PAUSE_TAB_H = 20, 24
 
-- The buttons at the top right of every pause screen
C.PAUSE_BUTTONS = {
    { id = "resume",   name = "Resume",    x = 492, w = 80 },
    { id = "restart",  name = "Restart",   x = 578, w = 80 },
    { id = "mainmenu", name = "Main menu", x = 664, w = 100 },
}
 
return C
 