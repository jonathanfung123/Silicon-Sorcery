-- Made with help from AI - Claude
 
anim8 = require 'libraries/anim8'
local Skills = require 'skills'
local Stats = require 'stats'
local Buffs = require 'buffs'
local Relics = require 'relics'
local Progression = require 'progression'
local Music = require 'music'
local Menu = require 'menu'
local Records = require 'records'
local Castle = require 'castle'
local Classes = require 'classes'
local Warrior = require 'warrior'
local Brawler = require 'brawler'
local Spells = require 'spells'
local Cyber = require 'cyber'
local C = require 'constants'
local Enemies = require 'enemies'
local Pickups = require 'pickups'
local Boss = require 'boss'
local BossEntrance = require 'bossentrance'
local Levels = require 'levels'
local Arenas = require 'arenas'
local Portal = require 'portal'
local Vampire = require 'vampire'
local Desert = require 'desert'
local Foes = require 'foes'
local World = require 'world'
local Forest = require 'forest'
local Depth = require 'depth'
local Wading = require 'wading'
local Anim = require 'anim'
local CharSheet = require 'charsheet'
local Monsters = require 'monsters'
local Screen = require 'screen'
local Bow = require 'bow'
local Gun = require 'gun'
local Controls = require 'controls'
local Replay = require 'replay'
local Online = require 'online'
local Heroes = require 'heroes'
local Lockstep = require 'lockstep'
local Bot = require 'bot'
local sim = { accumulator = 0, wait = 0 }   -- the fixed steps, and replay's pacing
local Sorcery = require 'sorcery'
local Golems = require 'golems'
local Priest = require 'priest'
local Dwarf = require 'dwarf'
sim.traps = require 'traps'          -- on sim: main.lua's top level is at Lua's 200-local limit
sim.barrier = require 'barrier'      -- on sim too: barrier that takes damage before health
sim.guardian = require 'guardian'    -- on sim: main.lua's top level is at Lua's 200-local limit
local Gold = require 'gold'
local Loot = require 'loot'
local Bag = require 'bag'
sim.slimes = require 'slimes'
sim.rpg = true                  -- no rounds: one world to roam, monsters that keep coming (see LOOT.md)
-- The starting level: who stands where, as shares of the area's width from the way in
sim.rpgLevel = {
    { from = 0.12, to = 0.30, kind = "grunt", n = 1 },      -- one on its own, to meet first
    { from = 0.30, to = 0.50, kind = "grunt", n = 2 },
    { from = 0.50, to = 0.70, kind = "grunt", n = 2 },
    { from = 0.50, to = 0.70, kind = "shooter", n = 1 },
    { from = 0.70, to = 0.88, kind = "grunt", n = 2 },
    { from = 0.70, to = 0.88, kind = "shooter", n = 1 },
    { from = 0.88, to = 1.00, kind = "tank", n = 1 },       -- a king by the way out
}
sim.spellbook = require 'spellbook'
local Shop = require 'shop'
local Melee = require 'melee'
local Sfx = require 'sfx'
local Effects = require 'effects'
local Skins = require 'skins'
local Dev = require 'devtools'
local MapEditor = require 'mapeditor'
local StartLevel = require 'startlevel'
local RelicPanel = require 'relicpanel'
local RewardPick = require 'rewardpick'
local MasteryTree = require 'masterytree'
local Loadout = require 'loadout'
 
local function loadSheet(path, frameTime)
    local image = love.graphics.newImage(path)
    local grid = anim8.newGrid(32, 32, image:getWidth(), image:getHeight())
    local animation = anim8.newAnimation(grid('1-2', 1, '1-2', 2), frameTime)
    Anim.register(image, path)
    return image, animation
end
 
local function loadFireball(path, frameTime)
    local image = love.graphics.newImage(path)
    local iw, ih = image:getDimensions()
 
    local grid, frames, fw, fh
    if iw > ih then
        fw, fh = iw / 2, ih
        grid = anim8.newGrid(fw, fh, iw, ih)
        frames = grid('1-2', 1)
    else                       -- 2 frames stacked
        fw, fh = iw, ih / 2
        grid = anim8.newGrid(fw, fh, iw, ih)
        frames = grid(1, '1-2')
    end
 
    return image, anim8.newAnimation(frames, frameTime), fw, fh
end
 
-- 2x2 sheet where only the first 3 slots hold frames (top row, then bottom left)
local function loadThreeFrameSheet(path, frameTime)
    local image = love.graphics.newImage(path)
    local iw, ih = image:getDimensions()
    local fw, fh = iw / 2, ih / 2
    local grid = anim8.newGrid(fw, fh, iw, ih)
    return image, anim8.newAnimation(grid('1-2', 1, 1, 2), frameTime), fw, fh
end
 
-- Physical power before its multiplier. With Reinforced Bullets or Juggernaut, part of
-- armor counts too, and Carnage adds some for missing health.
local function basePhysicalPower()
    return player.attackPower + player.defense * player.armorPowerPct
        + Warrior.carnageSteps() * C.CARNAGE_POWER
        + Priest.powerBonus()                                   -- Transcendence
        + Dwarf.powerBonus()                                    -- Small Body, Big Heart
end

-- Physical ("attack") or magic power right now
local function getPower(stat)
    if stat == "magic" then
        return player.magicPower
            + #player.soulTimers * C.SOUL_SIPHON_POWER              -- Soul Siphon
            + Priest.powerBonus()                                   -- Transcendence
            + (Skills.find(player, "archmage") and player.maxMana * C.ARCHMAGE_POWER_PCT or 0)
    end
    return basePhysicalPower()
end

-- What one hit of an attack or skill deals before any modifier: its base damage plus its
-- shares of physical and magic power. Increases come next (Skills.mods), then more and less
-- multipliers and crits when it lands (damageEnemy). `spec` is an entry of C.DAMAGE;
-- `base`, if given, replaces its base damage.
local function getDamage(spec, base)
    return (base or spec.base) + (spec.physical or 0) * getPower("attack") + (spec.magic or 0) * getPower("magic")
end

-- What a projectile deals right now
local function getProjectileDamage(b)
    return getDamage(C.PROJECTILES[b.kind].damage) * b.damageMult
end
 
-- Helper function to find the distance between two points
local function getDistance(x1, y1, x2, y2)
    return math.sqrt((x2 - x1)^2 + (y2 - y1)^2)
end
 
local arrowPatches = {}     -- ice and rings of fire left by the Ranger's arrows

-- Lifesteal: each hit heals at once for the damage it actually did times your lifesteal.
-- Bloodgorged lets it heal past max HP, up to a cap.
local function leechCap()
    return player.maxHp * (1 + (Skills.find(player, "bloodgorged") and C.BLOODGORGED_OVERHEAL or 0))
end

local function startLeech(dealt)
    if player.lifesteal <= 0 or dealt <= 0 or player.hp <= 0 then return end
    local cap = leechCap()
    if player.hp < cap then player.hp = math.min(cap, player.hp + dealt * player.lifesteal) end
end

-- `amount` already has the hit's increases (Skills.mods). Here come the more and less
-- multipliers, the enemy's own modifiers to damage taken, and crits.
-- `raw` deals exactly `amount`: no modifiers or crits, and it charges no Final Smash
-- (fromX, fromY) is where the blow came from, the hero if not given: the sparks fly
-- out of the far side. Returns the health the hit took off.
local function damageEnemy(index, amount, stat, raw, fromX, fromY)
    local e = enemies[index]
    if not raw then Spells.onHit(e, amount, fromX or player.x, fromY or player.y) end   -- a frozen one throws icicles
    if not raw then
        amount = amount * Stats.more("damage", player)          -- Rage, Last Stand, burning, shocked...
        amount = amount * Warrior.moreAgainst(e)                -- Executioner
        local trapped = (e.trapTimer or 0) > 0 and C.TRAP_TAKEN or 0          -- caught in a Snare Trap
        amount = amount * Stats.incMult(Priest.increasedDamageTaken(e) + trapped)    -- Repentance
        amount = amount * Foes.damageTakenMult(e)               -- a Mecha Mage's plating (less)
        amount = amount * sim.warden.damageTakenMult(e)         -- the Warden: asleep, or exposed
        amount = amount * sim.stalker.damageTakenMult(e)        -- the Stalker: during its scene
        amount = amount * sim.twins.damageTakenMult(e)          -- the Storm Twins: aloft, or open
        amount = amount * C.ARMOR_SCALE / (C.ARMOR_SCALE + (e.armor or 0) * Spells.armorMult(e))   -- its armor, less for ground
        -- a block readies the next attack: every enemy it strikes this step takes more
        if player.blockReady then
            amount = amount * C.BLOCK_EMPOWER
            player.blockSpent = true
        end
    end
    -- critical strike: a chance for more damage (chance past 100% does nothing)
    local crit = not raw and math.random() < player.critChance + Golems.critBonus()   -- Gold Golem
    if crit then
        amount = amount * (1 + sim.critBonus())
    end
    local removed = math.min(amount, math.max(0, e.enemy_hp))
    startLeech(removed)
    if not raw then Brawler.chargeFromHit(e, removed) end
    Warrior.addRage()                                       -- Berserk
    e.enemy_hp = e.enemy_hp - amount
    e.hitFlash = C.ENEMY_HIT_FLASH_TIME
    Effects.spray(e, fromX or player.x, fromY or player.y, crit)

    table.insert(damageNumbers, {
        x = e.x + math.random(-10, 10),
        y = e.y - e.radius,
        text = tostring(math.floor(amount)) .. (crit and "!" or ""),
        stat = stat,
        crit = crit,
        timer = 0,
    })
 
    if e.enemy_hp <= 0 then
        table.remove(enemies, index)
        if e.fixed then             -- a root tap isn't a kill
            Effects.death(e)
            Sfx.play("death", 0.75)
            return removed
        end
        -- the first of the Storm Twins to run out of health only falls: no kill yet
        if e.twin and sim.twins.onFall(e) then return removed end
        if e.warden then sim.warden.onDeath(e) end
        if e.stalker then sim.stalker.onDeath(e) end
        if e.kind == "boss" then bossSlain = true end
        if e.kind == "boss" then Effects.hitShake(10) elseif e.kind == "tank" then Effects.hitShake(5) end
        -- thrown back from the last blow, to fall and burst (a lit mummy drops where it
        -- is, as the bomb it becomes)
        if e.kind == "mummy" and e.fuse then
            Effects.death(e)
        else
            Effects.corpse(e, fromX or player.x, fromY or player.y, sim.drawBody)
        end
        Desert.onDeath(e)             -- a lit mummy still goes off
        Foes.onDeath(e)               -- a Sludge bursts into a pool
        Sfx.play(e.kind == "boss" and "bossDeath" or "death", e.kind == "tank" and 0.75 or 1)
        score = score + 1
        Records.addKill(player.class.id)
        sim.coopCount("coopKill")
        if not (e.stalker or e.twin) then Records.monster(e.kind, e.level, "killed") end
        Warrior.onKill()                -- counted while raging
        -- Bloodthirst
        if player.killHeal > 0 and player.hp > 0 then
            Stats.heal(player, player.killHeal)
        end
        -- Soul Siphon: heal, and gain magic power for a while
        if Skills.on(player, "soul_siphon") then
            Stats.heal(player, C.SOUL_SIPHON_HEAL)
            table.insert(player.soulTimers, C.SOUL_SIPHON_DURATION)
        end
        -- grunts called in by tanks are extras, so they leave nothing
        if not e.summoned then Pickups.roll(e.x, e.y) end
        Gold.drop(e.x, e.y, Gold.roll(e, waveSize))     -- summoned extras drop none
        Loot.drop(e.x, e.y, Loot.roll(e))               -- slime too: left on the ground to be picked up
    else
        Sfx.play("hit")
    end
    return removed
end
 
local function updateDamageNumbers(dt)
    for i = #damageNumbers, 1, -1 do
        local n = damageNumbers[i]
        n.timer = n.timer + dt
        n.y = n.y - C.DAMAGE_NUMBER_RISE * dt
        if n.timer >= C.DAMAGE_NUMBER_TIME then table.remove(damageNumbers, i) end
    end
end
 
-- Modifiers kept here, beside the effects that drive them (see stats.lua)
Stats.add("damageReduction", "increased", function(p) return p.cloakActive and C.CLOAK_REDUCTION or 0 end)
Stats.add("damageReduction", "increased", function(p) return p.portalBuffTimer > 0 and C.PORTAL_REDUCTION or 0 end)
Stats.add("damageReduction", "increased", function(p) return p.relicBonus.damageReduction end)      -- Bastion Idol
Stats.add("damage", "increased", function(p) return Skills.on(p, "soul_siphon") and C.SOUL_SIPHON_DAMAGE or 0 end)
Stats.add("maxHp", "more", function(p) return Skills.bloodMagic(p) and C.BLOOD_MAGIC_MORE_HP or 0 end)
Stats.add("damage", "more", function(p) return Skills.on(p, "pulse_cannon") and -C.PULSE_CANNON_LESS or 0 end)
Stats.add("damage", "more", function(p) return Skills.find(p, "extra_arms") and -C.PULSE_CANNON_LESS or 0 end)

-- The buffs kept here, on the status bar (see buffs.lua)
Buffs.add(function(p)
    local list = {}
    local function pct(x) return math.floor(x * 100 + 0.5) .. "%" end
    if p.cloakActive then
        table.insert(list, { name = "Celestial Cloak", icon = "aegis", color = C.CLOAK_TINT,
            text = pct(C.CLOAK_REDUCTION) .. " damage reduction, and nearby enemies burn. Fades soon after you are hit." })
    end
    if p.portalBuffTimer > 0 then
        table.insert(list, { name = "Portal Jump", icon = "aegis", color = { 0.7, 0.4, 1 }, time = p.portalBuffTimer,
                             text = pct(C.PORTAL_REDUCTION) .. " damage reduction after teleporting." })
    end
    if #p.soulTimers > 0 then
        local longest = 0
        for _, t in ipairs(p.soulTimers) do longest = math.max(longest, t) end
        table.insert(list, { name = "Soul Siphon", icon = "orb", color = { 0.75, 0.5, 1 }, count = #p.soulTimers,
            time = longest, text = "+" .. #p.soulTimers * C.SOUL_SIPHON_POWER .. " magic power from recent kills." })
    end
    if Skills.riftStacks(p) > 0 then
        local stacks = Skills.riftStacks(p)
        table.insert(list, { name = "Unstable Rift", icon = "rings", color = { 0.7, 0.4, 1 }, count = stacks,
            time = p.riftTimer, text = "Portal Jump deals " .. math.floor(C.RIFT_MORE_DAMAGE * stacks * 100 + 0.5)
                .. "% more damage and costs " .. C.RIFT_MANA * 2 ^ stacks .. " mana." })
    end
    if p.immolateOn and Skills.on(p, "immolate") then
        table.insert(list, { name = "Immolate", icon = "burst", color = C.IMMOLATE_COLOR,
            text = "Burning nearby enemies every second, and losing " .. string.format("%g", C.IMMOLATE_SELF_PCT * 100)
                .. "% of your max health a second (never below 1). Cast it again to put it out." })
    end
    if p.smokeTimer > 0 then
        table.insert(list, { name = "Smoke Bomb", icon = "rings", color = { 0.75, 0.75, 0.8 }, time = p.smokeTimer,
                             text = "Untargetable: monsters hold their attacks and touching you does no harm." })
    end
    if (p.calm or 0) >= C.MANA_BARRIER_CALM and Skills.find(p, "mana_barrier") then
        table.insert(list, { name = "Mana Barrier", icon = "manaregen", color = { 0.4, 0.75, 1 },
                             text = "100% more mana regeneration, until you are hurt." })
    end
    return list
end)

-- Total damage reduction, including any temporary, capped at 95%
local function getDamageReduction()
    return Stats.damageReduction(player)
end

 
-- How much more a critical strike deals: half again (Precision: three quarters), plus gear's
-- critical strike damage
function sim.critBonus()
    return (Skills.find(player, "precision") and C.PRECISION_CRIT_BONUS or C.CRIT_BONUS) + (player.critDamage or 0)
end

-- The player's armor right now
function sim.armor()
    local armor = player.defense + Golems.armorBonus()      -- Stone Golem
        + sim.guardian.armorBonus(player)                       -- Stalwart
        + Brawler.armorBonus()                                  -- Armor Breaker
    return math.max(0, armor * sim.guardian.armorMore(player))  -- Unbreakable
end

-- The share of a hit's damage that gets through armor: 100 armor halves it, 300 quarters it.
-- `scale` multiplies the armor (a block takes the hit with 150% of it).
local function armorMult(scale)
    return C.ARMOR_SCALE / (C.ARMOR_SCALE + sim.armor() * (scale or 1))
end

-- Takes damage off the player: barrier first, then Tranquility draws part of it from mana.
-- Returns the health actually lost.
local function loseHealth(damage)
    player.calm = 0                     -- Mana Barrier waits for this to grow again
    damage = sim.barrier.absorb(player, damage)     -- barrier takes it first (already reduced)
    if Skills.find(player, "tranquility") then
        local share = Skills.find(player, "mana_barrier") and C.MANA_BARRIER_SHARE or C.TRANQUILITY_SHARE
        local fromMana = math.min(math.max(0, player.mana), damage * share)
        if Skills.find(player, "backlash") then player.backlash = (player.backlash or 0) + fromMana end
        player.mana = player.mana - fromMana
        damage = damage - fromMana
    end
    damage = Warrior.capDamage(damage)      -- Rage: never below 1 health
    player.hp = player.hp - damage
    return damage
end

-- Smoke Bomb: true while monsters can't find the player
local function untargetable()
    return player.smokeTimer > 0
end

-- Smoke Bomb: grey puffs drifting around the player, thinning as it wears off
local function drawSmoke()
    if not untargetable() then return end
    local t, fade = love.timer.getTime(), math.min(1, player.smokeTimer / 0.5)
    for i = 1, 7 do
        local a = i * 0.9 + t * 0.6
        local d = 14 + 6 * math.sin(t * 1.7 + i)
        love.graphics.setColor(0.65, 0.65, 0.7, 0.35 * fade)
        love.graphics.circle("fill", player.x + math.cos(a) * d, player.y + math.sin(a) * d, 16 + 3 * math.sin(t * 2 + i * 1.3))
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- Smoke Bomb: once a round, the first drop below half health vanishes the player
local function checkSmokeBomb()
    if player.smokeUsed or player.hp <= 0 or player.hp >= player.maxHp * C.SMOKE_BOMB_BELOW
        or not Skills.on(player, "smoke_bomb") then return end
    player.smokeUsed = true
    player.smokeTimer = C.SMOKE_BOMB_TIME
    player.status = Levels.newStatus()      -- cleanses every effect
    for _, e in ipairs(enemies) do e.melee = nil end    -- punches already winding up miss
    table.insert(blasts, { x = player.x, y = player.y, radius = 70,
                           timer = 0.25, color = { 0.7, 0.7, 0.75 } })
    Sfx.play("explosion", 1.6)
end

-- The number, red flash and grunt that go with any health lost
local function showPlayerDamage(damage)
    if damage < 0.5 then return end     -- all of it taken by barrier
    table.insert(damageNumbers, {
        x = player.x,
        y = player.y - 50,
        text = "-" .. math.floor(damage),
        stat = "player",
        timer = 0,
    })
    player.screenFlashTimer = C.SCREEN_FLASH_TIME
    player.screenFlashStrength = player.hp <= player.maxHp * C.CRITICAL_HP_PCT and 1 or C.SCREEN_FLASH_NORMAL
    Music.hurt()
end
 
-- Backlash: once enough has been stored, it bursts out. Done on its own step, so
-- enemies aren't removed while their hits are still being checked.
local function updateBacklash()
    if (player.backlash or 0) < C.BACKLASH_CHARGE then return end
    player.backlash = player.backlash - C.BACKLASH_CHARGE
    local radius = C.BACKLASH_RADIUS
    local damage = getDamage(C.DAMAGE.backlash) * Skills.damageMult(player, "backlash")
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if (e.x - player.x)^2 + (e.y - player.y)^2 < (radius + e.radius)^2 then damageEnemy(i, damage, "magic") end
    end
    for i = #enemyShots, 1, -1 do
        local shot = enemyShots[i]
        if (shot.x - player.x)^2 + (shot.y - player.y)^2 < radius^2 then table.remove(enemyShots, i) end
    end
    for ring = 1, 3 do
        table.insert(blasts, { x = player.x, y = player.y, radius = radius * ring / 3,
                               timer = C.PORTAL_BLAST_TIME, color = { 0.7, 0.45, 1 } })
    end
    Sfx.play("emp", 0.8)
end

-- Poison and burn: damage over time. Armor doesn't stop it, and it isn't a "hit",
-- so it grants no invulnerability and leaves the cloak alone.
local function updateStatus(dt)
    sim.barrier.update(dt)              -- barrier layers fade
    -- the attack a block readied has landed, on everything it struck since the last step
    if player.blockSpent then player.blockReady, player.blockSpent = false, false end
    for _, share in ipairs(Levels.update(player.status, dt, true)) do
        local damage = math.max(1, player.maxHp * share * (1 - getDamageReduction()) * Stats.more("damageTaken", player))
        Brawler.chargeFromHurt(math.min(damage, player.hp))
        damage = loseHealth(sim.guardian.absorb(damage))    -- Second Wind, Shrug It Off
        showPlayerDamage(damage)
        Warrior.addRage()
        Vampire.onPlayerDamaged(damage)
        checkSmokeBomb()
        if untargetable() then break end    -- the smoke cleansed the rest
    end
    if Levels.frozen(player.status) then player.dashing = false end
    -- Shrug It Off: damage held back from earlier, already reduced, so it goes straight on
    local owed = sim.guardian.owed(dt)
    if owed > 0 then loseHealth(owed) end
end
 
-- What a hit of `amount` on the player comes to: block chance, armor and damage reduction
-- scale it down, then increased damage taken (poisoned or burning) and less damage taken
-- (War Cry, Last Stand)
function sim.mitigate(amount)
    local blockArmor = math.random() < Stats.blockChance(player) and sim.guardian.blocked() or 1   -- block chance
    return amount * armorMult(blockArmor) * (1 - getDamageReduction())
        * Stats.incMult(Stats.increased("damageTaken", player)) * Stats.more("damageTaken", player)
end

-- `level` is the attacker's, which decides any effect the hit leaves behind.
-- `attacker` is the enemy that touched the player, if one did. `source` is the kind and
-- level of whatever sent a shot, rock or blast, for the record of what killed you.
local function hurtPlayer(amount, level, attacker, source)
    if player.down then return end
    if player.invulnTimer > 0 or untargetable() then return end
 
    -- Repentance: the monster behind the hit, if known, deals reduced damage
    local from = attacker or (source and (source.from or (source.enemy_hp and source)))
    amount = amount * Stats.incMult(Priest.increasedEnemyDamage(from))
    -- Shared Burden: part of the hit goes to a Guardian whose Stalwart aura covers you, and is
    -- reduced by their defences instead of yours
    local guardian = sim.guardian.burdenFor(player)
    if guardian then
        local share = amount * C.SHARED_BURDEN
        amount = amount - share
        local was = Heroes.current()
        Heroes.use(guardian)
        if not player.down then
            local taken = loseHealth(sim.guardian.absorb(sim.mitigate(share)))
            showPlayerDamage(taken)
        end
        Heroes.use(was)
    end
    local damage = math.max(1, sim.mitigate(amount))
    Brawler.chargeFromHurt(math.min(damage, player.hp))
    damage = loseHealth(sim.guardian.absorb(damage))        -- Second Wind, Shrug It Off
    source = attacker or source
    -- poison or burn finishing you off later is put down to this one too
    if source and source.kind then player.lastHurtBy = { kind = source.kind, level = source.level } end
    Warrior.addRage()                   -- Berserk
    player.hitFlashTimer = C.HIT_FLASH_TIME
    player.invulnTimer = C.PLAYER_INVULN_TIME
    showPlayerDamage(damage)
    -- knocked back from whatever struck: a shot pushes the way it was flying
    if source and source.x then
        sim.knock.shove(player, source.dx and player.x - source.dx or source.x,
            source.dy and player.y - source.dy or source.y, C.PLAYER_KNOCKBACK)
    end
    Effects.shake(C.HURT_SHAKE)
    Levels.apply(player.status, level)
    -- the bite takes hold first, so it feeds the vampire too
    if attacker then Vampire.onHit(attacker) end
    Vampire.onPlayerDamaged(damage)
    if player.class.id == "brawler" then Brawler.onHurt() end
    if source then sim.guardian.onHurt() end    -- Retribution: an enemy or its shot, not thorns
    checkSmokeBomb()
 
    -- The hit that breaks the cloak is still reduced; the cloak fades 1 second later
    if player.cloakActive and not player.cloakExpiring then
        player.cloakExpiring = true
        player.cloakExpireTimer = C.CLOAK_EXPIRE_DELAY
    end
end
 
local function hasSkill(id)
    return Skills.find(player, id) ~= nil
end

-- Steel-tipped Arrows: each of the hero's projectiles that hits takes armor off the enemy
local function steelTip(e)
    if hasSkill("steel_tipped_arrows") then e.armor = math.max(0, (e.armor or 0) - C.STEEL_TIP_SHRED) end
end
 
-- Angles for `count` shots fanned around a center, `step` apart
local function fanAngles(center, count, step)
    local angles = {}
    for i = 1, count do angles[i] = center + (i - (count + 1) / 2) * step end
    return angles
end
 
local function addProjectile(kind, x, y, angle, speed, radius, damageMult, extra)
    local proj = C.PROJECTILES[kind]
    local b = {
        kind = kind,
        x = x,
        y = y,
        dx = math.cos(angle),
        dy = math.sin(angle),
        angle = angle,
        speed = speed,
        radius = radius,
        stat = proj.stat,
        damageMult = damageMult,
    }
    for k, v in pairs(extra or {}) do b[k] = v end
    b.owner = Heroes.current()      -- whose stats and skills it hits with
    table.insert(bullets, b)
end
 
-- Rapid-fire Boots: bullets at the closest enemy
local function fireBulletVolley()
    local target, shortest = nil, math.huge
    for _, e in ipairs(enemies) do
        local d = getDistance(player.x, player.y, e.x, e.y)
        if d < shortest then
            shortest = d
            target = e
        end
    end
    if not target then return end
 
    local mods = Skills.mods(player, "rapid_boots")
    local angle = math.atan2(target.y - player.y, target.x - player.x)
    local dirX, dirY = math.cos(angle), math.sin(angle)
 
    -- Spawn side by side so they don't overlap
    for _, offset in ipairs(fanAngles(0, 2 + mods.projectiles, 12)) do
        addProjectile("bullet", player.x - dirY * offset, player.y + dirX * offset, angle, 500, 4, mods.damage)
    end
end
 
-- Pulse Cannon: when a bullet hits an enemy, split into fireballs
local function spawnPulseFireballs(b, hitEnemy)
    local mods = Skills.mods(player, "pulse_cannon")
    local count = 2 + mods.projectiles
    -- spread across 120 degrees
    for _, a in ipairs(fanAngles(b.angle, count, math.rad(120) / (count - 1))) do
        addProjectile("fireball", b.x, b.y, a, 400, 5, mods.damage,
            { ignoreEnemy = hitEnemy })  -- so they don't instantly hit the enemy they came from
    end
end
 
-- Giant fireballs toward a point; each bursts when it has gone that far
local function castGiantFireball(aimX, aimY)
    local mods = Skills.mods(player, "giant_fireball")
    local dx, dy = aimX - player.x, aimY - player.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if hasSkill("meteor") then return Sorcery.castMeteor(aimX, aimY) end
    Sfx.play("swoosh", 0.65)    -- deeper than the basic fireball

    for _, a in ipairs(fanAngles(math.atan2(dy, dx), 1 + mods.projectiles, math.rad(18))) do
        addProjectile("giant_fireball", player.x, player.y, a, 300, C.GIANT_FIREBALL_RADIUS * mods.area, mods.damage, {
            scale = C.GIANT_FIREBALL_SCALE * mods.area,
            travelRemaining = dist,  -- distance to where the mouse was
            hitEnemies = {},         -- enemies already damaged, so each is hit only once
        })
    end
end
 
-- On impact, release 8 regular fireballs in a ring
local function spawnFireballRing(b, hitEnemy)
    local mods = Skills.mods(player, "giant_fireball")
    for i = 0, 7 do
        addProjectile("fireball", b.x, b.y, i * (math.pi / 4), 400, 5, mods.damage, { ignoreEnemy = hitEnemy })
    end
end
 
-- Celestial Cloak: aura damage and fading after a hit
local function updateCloak(dt)
    if not player.cloakActive then return end
    local mods = Skills.mods(player, "celestial_cloak")
 
    -- Once per second, hit every enemy in range
    player.cloakAuraTimer = player.cloakAuraTimer + dt
    if player.cloakAuraTimer >= 1 then
        player.cloakAuraTimer = player.cloakAuraTimer - 1
        local damage = getDamage(C.DAMAGE.celestial_cloak) * mods.damage
        for i = #enemies, 1, -1 do
            local e = enemies[i]
            if getDistance(player.x, player.y, e.x, e.y) < C.CLOAK_RADIUS * mods.area then
                damageEnemy(i, damage, "magic")
            end
        end
    end
 
    -- After the player is hit, the cloak fades once the delay runs out
    if player.cloakExpiring then
        player.cloakExpireTimer = player.cloakExpireTimer - dt
        if player.cloakExpireTimer <= 0 then
            player.cloakActive = false
            player.cloakExpiring = false
        end
    end
end
 
local function castCloak()
    player.cloakActive = true
    player.cloakExpiring = false
    player.cloakAuraTimer = 0
end
 
-- Current position of each orb
local function getOrbPositions()
    local count = C.ORBIT_COUNT + Skills.mods(player, "arcane_orbit").projectiles
    local list = {}
    for i = 0, count - 1 do
        local a = player.orbitAngle + i * (2 * math.pi / count)
        list[i + 1] = {
            x = player.x + math.cos(a) * C.ORBIT_RADIUS,
            y = player.y + math.sin(a) * C.ORBIT_RADIUS,
        }
    end
    return list
end
 
-- Arcane Orbit: spin the orbs and damage enemies they touch
local function updateOrbit(dt)
    if not Skills.on(player, "arcane_orbit") then return end
    local mods = Skills.mods(player, "arcane_orbit")
 
    player.orbitAngle = player.orbitAngle + C.ORBIT_SPEED * player.castSpeed * dt
 
    local damage = getDamage(C.DAMAGE.arcane_orbit) * mods.damage
    for i, orb in ipairs(getOrbPositions()) do
        -- weak keys, so dead enemies don't pile up in the table
        local hits = player.orbitHits[i] or setmetatable({}, { __mode = "k" })
        player.orbitHits[i] = hits
 
        -- tick down this orb's per-enemy hit cooldowns
        for enemy, t in pairs(hits) do
            t = t - dt
            hits[enemy] = (t > 0) and t or nil
        end
 
        for e_idx = #enemies, 1, -1 do
            local e = enemies[e_idx]
            if not hits[e] and getDistance(orb.x, orb.y, e.x, e.y) < C.ORBIT_ORB_RADIUS * mods.area + e.radius then
                hits[e] = C.ORBIT_HIT_COOLDOWN
                damageEnemy(e_idx, damage, "magic", false, orb.x, orb.y)
            end
        end
    end
end
 
local function getImmolateRadius()
    return math.min(C.IMMOLATE_RADIUS_MAX,
        (C.IMMOLATE_RADIUS_BASE + C.IMMOLATE_RADIUS_PER_HP * player.maxHp) * Skills.mods(player, "immolate").area)
end
 
-- Immolate, while toggled on: once per second, burn every enemy in range, and burn yourself
-- all the while (never below 1 health)
local function updateImmolate(dt)
    if not (player.immolateOn and Skills.on(player, "immolate")) then return end
    if player.hp > 1 then
        player.hp = math.max(1, player.hp - player.maxHp * C.IMMOLATE_SELF_PCT * dt)
    end
 
    player.immolateTimer = player.immolateTimer + dt
    if player.immolateTimer < 1 then return end
    player.immolateTimer = player.immolateTimer - 1
 
    local damage = (getDamage(C.DAMAGE.immolate) + player.maxHp * C.IMMOLATE_HP_PCT)
        * Skills.mods(player, "immolate").damage
    local radius = getImmolateRadius()
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if getDistance(player.x, player.y, e.x, e.y) < radius then
            damageEnemy(i, damage, "magic")
        end
    end
end
 
-- Orbital Strike: mark random spots; each strike lands after ORBITAL_FALL_TIME.
-- No strike's center may sit inside another strike's radius (the radii can overlap).
-- Casts one extra strike for every full 100% of attack speed above the base.
-- Strikes spaced evenly round the cursor, so the middle of them all is where you aimed
local function castOrbitalStrike(aimX, aimY)
    local mods = Skills.mods(player, "orbital_strike")
    local extra = math.floor(math.max(0, Stats.attackSpeed(player) - 1) + 1e-6)
    local count = C.ORBITAL_STRIKE_COUNT + extra + mods.projectiles
    local radius = C.ORBITAL_RADIUS * mods.area
    -- with many strikes the ring widens, so they don't all pile onto one spot
    local spread = radius * C.ORBITAL_SPREAD * math.max(1, count / 4)

    for i = 1, count do
        local a = -math.pi / 2 + (i - 1) * 2 * math.pi / count      -- the first one above
        table.insert(strikes, { x = aimX + math.cos(a) * spread, y = aimY + math.sin(a) * spread,
                                radius = radius, damageMult = mods.damage,
                                timer = 0, landed = false, blastTimer = 0 })
    end
end

local function updateStrikes(dt)
    for i = #strikes, 1, -1 do
        local s = strikes[i]
        if not s.landed then
            s.timer = s.timer + dt
            if s.timer >= C.ORBITAL_FALL_TIME then
                -- Impact: damage everything in the blast radius
                s.landed = true
                s.blastTimer = C.ORBITAL_BLAST_TIME
                World.cut(s.x, s.y, s.radius)
                local damage = getDamage(C.DAMAGE.orbital_strike) * s.damageMult
                for e_idx = #enemies, 1, -1 do
                    local e = enemies[e_idx]
                    if getDistance(s.x, s.y, e.x, e.y) < s.radius + e.radius then
                        damageEnemy(e_idx, damage, "physical", false, s.x, s.y)
                    end
                end
            end
        else
            s.blastTimer = s.blastTimer - dt
            if s.blastTimer <= 0 then table.remove(strikes, i) end
        end
    end
end
 
-- Portal Jump: blast around the landing spot. Unstable Rift's stacks give it more damage,
-- added together (1 stack 50% more, 3 stacks 150% more).
local function portalBlast()
    local mods = Skills.mods(player, "portal_jump")
    local radius = C.PORTAL_RADIUS * mods.area
    local damage = getDamage(C.DAMAGE.portal_jump) * mods.damage
        * (1 + C.RIFT_MORE_DAMAGE * Skills.riftStacks(player))
    World.cut(player.x, player.y, radius)
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if getDistance(player.x, player.y, e.x, e.y) < radius + e.radius then
            damageEnemy(i, damage, "magic")
        end
    end
    player.portalBuffTimer = C.PORTAL_BUFF_TIME
    table.insert(blasts, { x = player.x, y = player.y, radius = radius,
                           timer = C.PORTAL_BLAST_TIME, color = { 0.7, 0.4, 1 } })
end

-- Portal Jump: teleport toward the aim point (at most PORTAL_RANGE) and blast where you land.
-- With Unstable Rift, each cast then adds a stack and refreshes them all.
function sim.castPortalJump(aimX, aimY)
    local dx, dy = aimX - player.x, aimY - player.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist > 1 then
        local travel = math.min(dist, C.PORTAL_RANGE)
        player.x, player.y = World.clamp(player.x + dx / dist * travel, player.y + dy / dist * travel, player.radius)
    end
    player.dashing = false
    World.cut(player.x, player.y, 40)
    portalBlast()
    if Skills.find(player, "unstable_rift") then
        player.riftStacks = Skills.riftStacks(player) + 1
        player.riftTimer = C.RIFT_STACK_TIME
    end
end
 
-- Piercing Round: fires PIERCING_COUNT rounds at once in a tight cone around the aim point.
-- Each round passes through enemies, hitting each once, and stops after PIERCING_RANGE pixels.
local function firePiercingRound(aimX, aimY)
    local center = math.atan2(aimY - player.y, aimX - player.x)
    local mods = Skills.mods(player, "piercing_round")
    local count = C.PIERCING_COUNT + mods.projectiles
 
    for _, a in ipairs(fanAngles(center, count, C.PIERCING_CONE / (count - 1))) do
        addProjectile("piercing_round", player.x, player.y, a, C.PIERCING_SPEED, C.PIERCING_RADIUS, mods.damage, {
            travelRemaining = C.PIERCING_RANGE,
            hitEnemies = {},
        })
    end
end
 
-- Ricochet: closest enemy this bullet hasn't already hit. Returns nil if none.
local function findRicochetTarget(b)
    local best, bestD = nil, math.huge
    for _, e in ipairs(enemies) do
        if not (b.hitEnemies and b.hitEnemies[e]) then
            local d = getDistance(b.x, b.y, e.x, e.y)
            if d < bestD then best, bestD = e, d end
        end
    end
    return best
end

-- Ranger ---------------------------------------------------------------------

local ARROW_KINDS = { arrow = true, explosive_arrow = true, ice_arrow = true, fire_arrow = true }

-- Lucky Volley: true with a chance equal to crit chance
local function luckyRoll()
    return hasSkill("lucky_volley") and math.random() < math.min(1, player.critChance)
end

-- A fan of arrows toward the aim point, one plus the skill's extra projectiles
local function shootArrows(kind, skillId, aimX, aimY, extra)
    local mods = Skills.mods(player, skillId)
    local center = math.atan2(aimY - player.y, aimX - player.x)
    local count = 1 + mods.projectiles + (luckyRoll() and 1 or 0)
    for _, a in ipairs(fanAngles(center, count, math.rad(10))) do
        local fields = {}
        for k, v in pairs(extra) do fields[k] = v end
        addProjectile(kind, player.x, player.y, a, C.ARROW_SPEED, 6, mods.damage, fields)
    end
    Sfx.play("swoosh", 1.6)
end

local function castExplosiveArrow(aimX, aimY)
    local mods = Skills.mods(player, "explosive_arrow")
    shootArrows("explosive_arrow", "explosive_arrow", aimX, aimY,
        { blastRadius = C.EXPLOSIVE_ARROW_RADIUS * mods.area, blastDamageMult = mods.damage })
end

local function castIceArrow(aimX, aimY)
    local mods = Skills.mods(player, "ice_arrow")
    shootArrows("ice_arrow", "ice_arrow", aimX, aimY,
        { blastRadius = C.ICE_PATCH_RADIUS * mods.area, blastDamageMult = mods.damage })
end

local function castFireArrow(aimX, aimY)
    local mods = Skills.mods(player, "fire_arrow")
    shootArrows("fire_arrow", "fire_arrow", aimX, aimY,
        { blastRadius = C.FIRE_ARROW_RADIUS * mods.area, blastDamageMult = mods.damage })
end

-- Fire Arrow's burn: damage once a second until it runs out
local function updateBurns(dt)
    if Heroes.current() ~= Heroes.first() then return end      -- once a step, not once a hero
    local due = {}      -- collected first, since a death removes from `enemies`
    for _, e in ipairs(enemies) do
        if e.burnTime then
            e.burnTime = e.burnTime - dt
            e.burnTick = e.burnTick + dt
            if e.burnTick >= 1 - 1e-6 then
                e.burnTick = e.burnTick - 1
                table.insert(due, { enemy = e, damage = e.burnDamage })
            end
            if e.burnTime <= 1e-6 then e.burnTime = nil end
        end
    end
    for _, hit in ipairs(due) do
        for i, e in ipairs(enemies) do
            if e == hit.enemy then
                local was = Heroes.current()
                Heroes.use(e.burnOwner or was)
                damageEnemy(i, hit.damage, "attack", false, e.x, e.y + 1)    -- burning: sparks rise
                Heroes.use(was)
                break
            end
        end
    end
end

-- Sets an enemy alight; being lit again restarts the time without stacking
local function ignite(e, damage)
    if not e.burnTime then e.burnTick = 0 end       -- relighting can't delay damage
    e.burnTime, e.burnDamage, e.burnOwner = C.FIRE_ARROW_BURN_TIME, damage, Heroes.current()
end

-- Damages everything within the radius, with a flash to show how far it reached
local function arrowBurst(x, y, radius, damage, color)
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if getDistance(x, y, e.x, e.y) < radius + e.radius then
            damageEnemy(i, damage, "physical", false, x, y)
        end
    end
    table.insert(blasts, { x = x, y = y, radius = radius, timer = C.PORTAL_BLAST_TIME, color = color })
end

-- What an arrow skill does where it hits, on top of the arrow's own damage
local function arrowImpact(b)
    World.cut(b.x, b.y, b.blastRadius or 30)
    local function damage(spec) return getDamage(spec) * b.blastDamageMult end
    if b.kind == "explosive_arrow" then
        arrowBurst(b.x, b.y, b.blastRadius, damage(C.DAMAGE.explosive_arrow_burst), { 1, 0.55, 0.2 })
        Sfx.play("explosion", 1.15)
    elseif b.kind == "fire_arrow" then
        arrowBurst(b.x, b.y, b.blastRadius, damage(C.DAMAGE.fire_arrow_burst), { 1, 0.3, 0.05 })
        local burn = damage(C.DAMAGE.fire_arrow_burn)
        for _, e in ipairs(enemies) do
            if getDistance(b.x, b.y, e.x, e.y) < b.blastRadius + e.radius then ignite(e, burn) end
        end
        table.insert(arrowPatches, { x = b.x, y = b.y, radius = b.blastRadius,
                                     timer = C.FIRE_RING_TIME, burn = burn })
        Sfx.play("explosion", 1.5)
    elseif b.kind == "ice_arrow" then
        arrowBurst(b.x, b.y, b.blastRadius, damage(C.DAMAGE.ice_arrow_burst), { 0.65, 0.9, 1 })
        table.insert(arrowPatches, { x = b.x, y = b.y, radius = b.blastRadius, timer = C.ICE_PATCH_TIME })
        Sfx.play("explosion", 1.9)
    end
end

-- Enemies on ice are slowed while they stay on it (a stronger slow already on them wins),
-- and enemies in a ring of fire catch fire. A patch with `burn` is a ring of fire.
local function updateArrowPatches(dt)
    for i = #arrowPatches, 1, -1 do
        local p = arrowPatches[i]
        p.timer = p.timer - dt
        if p.timer <= 0 then
            table.remove(arrowPatches, i)
        else
            for _, e in ipairs(enemies) do
                if getDistance(p.x, p.y, e.x, e.y) < p.radius + e.radius * 0.5 then
                    if p.burn then
                        ignite(e, p.burn)
                    else
                        if e.slowTimer <= 0.1 then e.slowMult = C.ICE_PATCH_SLOW_MULT end
                        e.slowTimer = math.max(e.slowTimer, 0.1)
                    end
                end
            end
        end
    end
end

local function drawFireRing(p, fade)
    local time = love.timer.getTime()
    love.graphics.setColor(1, 0.35, 0.05, 0.14 * fade)          -- scorched ground inside
    love.graphics.circle("fill", p.x, p.y, p.radius)
    love.graphics.setColor(1, 0.45, 0.1, 0.7 * fade)
    love.graphics.setLineWidth(3)
    love.graphics.circle("line", p.x, p.y, p.radius)
    love.graphics.setLineWidth(1)
    local count = math.floor(p.radius / 7)                      -- flames all round the edge
    for k = 1, count do
        local a = k * 2 * math.pi / count
        local x, y = p.x + math.cos(a) * p.radius, p.y + math.sin(a) * p.radius
        local flick = math.sin(time * 12 + k * 2.3) * 3
        love.graphics.setColor(1, 0.35, 0.05, 0.85 * fade)
        love.graphics.polygon("fill", x - 6, y + 3, x + 6, y + 3, x + flick * 0.6, y - 13 - flick)
        love.graphics.setColor(1, 0.85, 0.2, 0.95 * fade)
        love.graphics.polygon("fill", x - 3, y + 3, x + 3, y + 3, x + flick * 0.4, y - 6 - flick * 0.5)
    end
end

local function drawArrowPatches()
    for _, p in ipairs(arrowPatches) do
        local fade = math.min(1, p.timer)               -- dies away over the last second
        if p.burn then
            drawFireRing(p, fade)
        else
            love.graphics.setColor(0.6, 0.85, 1, 0.28 * fade)
            love.graphics.circle("fill", p.x, p.y, p.radius)
            love.graphics.setColor(0.85, 0.95, 1, 0.7 * fade)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", p.x, p.y, p.radius)
            love.graphics.setLineWidth(1)
            for k = 0, 5 do                             -- a few glints
                local a = k * math.pi / 3 + p.x * 0.01
                love.graphics.setColor(1, 1, 1, 0.45 * fade)
                love.graphics.circle("fill", p.x + math.cos(a) * p.radius * 0.55, p.y + math.sin(a) * p.radius * 0.55, 2)
            end
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end
 
-- Active skills -------------------------------------------------------------
 
-- The basic ranged attack. `power` is the bow's charge: it scales damage, speed and
-- range together. The wand and gun always use 1 and have no range limit.
local function fireVolley(aimAngle, power, fromX, fromY)   -- from the player, unless given
    local bow = player.weapon == "bow"
    local mods = Skills.mods(player, "basic")
    local count = 1 + mods.projectiles
    if bow and luckyRoll() then count = count + 1 end   -- Lucky Volley
    local angles = fanAngles(aimAngle, count, math.rad(10))

    -- Extra Arms: more shots out to either side, 30 degrees and then wider
    local arms = Skills.find(player, "extra_arms")
    if arms then
        for i = 1, 2 do
            local side = (i % 2 == 1) and -1 or 1
            table.insert(angles, aimAngle + side * math.rad(30 + 15 * math.floor((i - 1) / 2)))
        end
    end

    local speed = bow and C.ARROW_SPEED * power or 400
    for _, a in ipairs(angles) do
        local range = bow and C.BOW_RANGE * power or nil
        -- charged arrows go through monsters: a medium one a few, a full one any number
        local pierce = bow and power > 1
            and (power >= C.BOW_MULT[3] and math.huge or C.BOW_PIERCE_MEDIUM) or nil
        addProjectile(Classes.weapons[player.weapon].projectile, fromX or player.x, fromY or player.y, a, speed, 5,
            mods.damage * power, { range = range, travelRemaining = range, power = power,
                                   pierceLeft = pierce, hitEnemies = pierce and {} or nil,
                                   crush = bow and power > 1 or nil })     -- shatters thorns
    end
    if player.weapon == "wand" then Sfx.play("swoosh") end     -- once per volley
    if bow then Sfx.play("swoosh", 1.8 / math.sqrt(power)) end
end

local function looseArrows(power)
    local mouseX, mouseY = Controls.aim()
    Anim.attack(player)
    fireVolley(math.atan2(mouseY - player.y, mouseX - player.x), power)
end

-- One shot of the Gunslinger's gun, `power` times an ordinary bullet
local function gunShot(angle, power, x, y)
    Anim.attack(player)
    fireVolley(angle, power, x, y)
end

-- The Wizard, Ranger, Gunslinger, Warrior and Brawler attack with the left button, so their
-- skills start on the right
local function leftShoots()
    return Bow.equipped() or Gun.equipped() or Warrior.equipped() or Brawler.equipped() or Spells.equipped()
        or Dwarf.equipped() or sim.guardian.equipped()
end

-- Which keys cast which slot: the Gunslinger fires with both buttons, so has the keys only
function sim.castKeys()
    if Gun.equipped() then return C.GUN_CAST_KEYS end
    return leftShoots() and C.BOW_CAST_KEYS or C.CAST_KEYS
end

local function castLabels()
    if Gun.equipped() then return C.GUN_CAST_LABELS end
    return leftShoots() and C.BOW_CAST_LABELS or C.CAST_LABELS
end

-- The active skills in button order. `slot` is a skill's button, which the pause screen
-- can change; a newly learned one takes the first free button.
local function activeSkills()
    local list, taken = {}, {}
    for _, s in ipairs(player.skills) do
        if Skills.byId[s.id].type == "active" then
            table.insert(list, s)
            if s.slot then taken[s.slot] = true end
        end
    end
    for _, s in ipairs(list) do
        if not s.slot then
            local slot = 1
            while taken[slot] do slot = slot + 1 end
            s.slot, taken[slot] = slot, true
        end
    end
    table.sort(list, function(a, b) return a.slot < b.slot end)
    return list
end
 
-- Seconds to recharge. Read every frame, so bonuses picked up mid-recharge apply right away.
local function cooldownTime(id)
    local def = Skills.byId[id]
    -- the Wizard pays mana for actives, so only a short cooldown stops spamming them
    local activeMult = def.type == "active" and C.ACTIVE_COOLDOWN_MULT or 1
    if def.fixedCooldown then return def.cooldown end      -- Immolate's toggle
    -- Unstable Rift: Portal Jump recharges twice as fast
    if id == "portal_jump" and Skills.find(player, "unstable_rift") then activeMult = activeMult / 2 end
    -- Master Trapper: the traps recharge twice as fast
    if (id == "snare_trap" or id == "powder_trap") and Skills.find(player, "master_trapper") then activeMult = activeMult / 2 end
    if Skills.paysMana(player, id) and not def.ownCooldown then return C.WIZARD_SPELL_COOLDOWN * activeMult / player.castSpeed end
    local speed = def.speedStat == "attackSpeed" and Stats.attackSpeed(player) or player.castSpeed
    return def.cooldown * Skills.mods(player, id).cooldown * Skills.classCooldownMult(player) * activeMult / speed
end
 
local function updateCharges(dt)
    for _, s in ipairs(player.skills) do
        if Skills.byId[s.id].cooldown then
            -- Whirlwind, War Cry and Overdrive only recharge once they have ended
            local running = (s.id == "whirlwind" and player.whirlwindTimer > 0)
                or (s.id == "war_cry" and player.warCryTimer > 0)
                or (s.id == "overdrive" and player.overdriveTimer > 0)
                or Sorcery.running(s.id)
            if not running then
                s.charge = math.min(1, s.charge + dt / cooldownTime(s.id))
            end
        end
    end
end
 
-- Each returns false if nothing happened, so the cooldown isn't spent
local casts = {
    giant_fireball = castGiantFireball,
    mana_detonation = Sorcery.castDetonation,
    serenity_siphon = Sorcery.castSiphon,
    stillwater_counter = Sorcery.castStillwater,
    celestial_cloak = castCloak,
    immolate = function()       -- a toggle: on, then off again
        player.immolateOn = not player.immolateOn
        player.immolateTimer = 0
        Sfx.play("swoosh", player.immolateOn and 0.8 or 1.4)
    end,
    portal_jump = sim.castPortalJump,
    piercing_round = firePiercingRound,
    orbital_strike = castOrbitalStrike,
    whirlwind = Warrior.castWhirlwind,
    ground_slam = Warrior.castGroundSlam,
    war_cry = Warrior.castWarCry,
    piston_lunge = Brawler.castPistonLunge,
    seismic_fist = Brawler.castSeismicFist,
    overdrive = Brawler.castOverdrive,
    rocket_barrage = Cyber.castRocketBarrage,
    auto_turret = Cyber.castAutoTurret,
    emp_blast = Cyber.castEmpBlast,
    rail_laser = Cyber.castRailLaser,
    explosive_arrow = castExplosiveArrow,
    ice_arrow = castIceArrow,
    rain_of_arrows = Bow.castRain,
    snare_trap = sim.traps.castSnare,
    powder_trap = sim.traps.castPowder,
    fire_arrow = castFireArrow,
    stone_golem = function() return Golems.summon("stone_golem") end,
    fire_golem = function() return Golems.summon("fire_golem") end,
    water_golem = function() return Golems.summon("water_golem") end,
    wind_golem = function() return Golems.summon("wind_golem") end,
    gold_golem = function() return Golems.summon("gold_golem") end,
    smite = Priest.castSmite,
    summon_angel = Priest.castAngels,
    cleanse = Priest.castCleanse,
    holy_blessing = Priest.castBlessing,
    fissure = Dwarf.castFissure,
    earthquake = Dwarf.castEarthquake,
    shield_slam = sim.guardian.castSlam,
    bulwark = sim.guardian.castBulwark,
    aegis_ward = sim.barrier.castWard,
    fortify = function() return sim.barrier.castFortify(sim.armor()) end,
}
 
-- Whether a key or mouse button that casts this slot is down right now. Only for
-- sampling the controls: the fight reads Controls.down("slot1") and so on.
function sim.slotHeld(slot)
    for key, n in pairs(sim.castKeys()) do
        if n == slot and love.keyboard.isDown(key) then return true end
    end
    if Gun.equipped() then return false end         -- both buttons fire
    if leftShoots() then return slot == 1 and love.mouse.isDown(2) end
    return slot <= 2 and love.mouse.isDown(slot)
end

-- True while the button of this active skill is held, and the player isn't frozen
local function holding(id)
    for _, s in ipairs(activeSkills()) do
        if s.id == id and Controls.down("slot" .. s.slot) and not Levels.frozen(player.status) then return true end
    end
    return false
end

-- Serenity Siphon lasts only while its button is held, and a freeze breaks it. Letting go of
-- Stillwater Counter (or a freeze) releases its wave.
local function checkSiphon()
    if Sorcery.siphoning() and not holding("serenity_siphon") then Sorcery.stopSiphon() end
    if Sorcery.holdingStill() and not holding("stillwater_counter") then Sorcery.releaseStillwater() end
end

-- Which button each active skill is on, as one number: a digit for each, in the
-- order learned
function sim.slotCode()
    activeSkills()                  -- gives new skills their buttons
    local code = 0
    for _, s in ipairs(player.skills) do
        if s.slot then code = code * 10 + s.slot end
    end
    return code
end

-- The pause screen moves skills between buttons at once. The new arrangement is also
-- noted with the controls, so a replay or a watching partner moves them too.
function sim.changeSlots(change)
    local before = sim.slotCode()
    change()
    local after = sim.slotCode()
    if after ~= before then Controls.press("slots", after) end
end

function sim.setSlots(code)
    activeSkills()
    local digits = tostring(code)
    local i = 0
    for _, s in ipairs(player.skills) do
        if s.slot then
            i = i + 1
            s.slot = tonumber(digits:sub(i, i)) or s.slot
        end
    end
end

local function castSlot(slot)
    local s
    for _, entry in ipairs(activeSkills()) do
        if entry.slot == slot then s = entry end
    end
    if not s or s.charge < 1 or player.hp <= 0 or Brawler.charging() then return end
    -- frozen or holding still, only a skill that says so gets through
    if (Levels.frozen(player.status) or Sorcery.rooted()) and not Skills.byId[s.id].whileFrozen then return end
 
    -- wrong weapon, or not enough mana (with Blood Magic, health to spare)
    local cost, healthCost = Skills.manaCost(player, s.id), Skills.healthCost(player, s.id)
    if not Skills.weaponOk(player, s.id) or not Skills.canAfford(player, s.id) then return end
 
    local mouseX, mouseY = Controls.aim()
    if casts[s.id](mouseX, mouseY) ~= false then
        Anim.attack(player)
        s.charge = 0
        player.mana = player.mana - cost
        player.hp = player.hp - healthCost
    end
end
 
local function updateBlasts(dt)
    for i = #blasts, 1, -1 do
        blasts[i].timer = blasts[i].timer - dt
        if blasts[i].timer <= 0 then table.remove(blasts, i) end
    end
end
 
--
-- Upgrades -------------------------------------------------------------------
--
-- Random multiplier between 0.8 and 1.2 to add some variety to the upgrades
local function rollMultiplier()
    return 0.8 + math.random() * 0.4
end
 
local function roundTo(x, decimals)
    local m = 10 ^ decimals
    return math.floor(x * m + 0.5) / m
end
 
 
-- Adds to attack or magic power.
local function addPower(stat, amount)
    if stat == "magic" then
        player.magicPower = roundTo(player.magicPower + amount, 1)
    else
        player.attackPower = roundTo(player.attackPower + amount, 1)
    end
end
 
--Formats a number with at most 1 decimal
local function fmt(n)
    local s = string.format("%.1f", n)
    return (s:gsub("%.0$", ""))  -- remove trailing .0
end
 
-- Add a new entry here and it automatically joins the random pool.
-- Avoid [ ] { } | characters in label/text, since they become ink source.
local upgradePool = {
    { id = "max_hp", base = 30, decimals = 0,
      label = function(v) return "Vitality - +" .. fmt(v) .. " max HP" end,
      text = "Your body hardens against the wastes.",
      apply = function(v)
          Stats.addMaxHp(player, v)
      end },
    { id = "regen", base = 1.5,
      label = function(v) return "Regeneration - +" .. fmt(v) .. " HP per second" end,
      text = "Your wounds begin to close on their own.",
      apply = function(v) player.regen = roundTo(player.regen + v, 1) end },
    { id = "fire_rate", base = 15, decimals = 0,   -- percent
      label = function(v) return "Firing rate - +" .. fmt(v) .. "% increased attack speed" end,
      text = "Your staff hums with eager energy.",
      when = function() return not player.class.fixedAttackSpeed end,     -- not the Dwarf
      apply = function(v) player.attackSpeed = roundTo(player.attackSpeed + v / 100, 2) end },
    { id = "defense", base = 12, decimals = 0,
      label = function(v) return "Warding - +" .. fmt(v) .. " armor" end,
      text = "A faint barrier shimmers around you.",
      apply = function(v) player.defense = roundTo(player.defense + v, 1) end },
    { id = "attack_power", roll = { 4, 6 }, decimals = 0, needs = { "physical" },
      label = function(v) return "Hardened Rounds - +" .. fmt(v) .. " physical power" end,
      text = "Your ammunition hits like a hammer.",
      apply = function(v) addPower("attack", v) end },    
    { id = "magic_power", roll = { 4, 6 }, decimals = 0, needs = { "magic" },
      label = function(v) return "Arcane Might - +" .. fmt(v) .. " magic power" end,
      text = "Raw magic surges through you.",
      apply = function(v) addPower("magic", v) end },    
    { id = "all_power", roll = { 3, 5 }, decimals = 0, needs = { "physical", "magic" },
      label = function(v) return "Balanced Might - +" .. fmt(v) .. " physical and magic power" end,
      text = "Steel and sorcery rise together.",
      apply = function(v)
        addPower("attack", v)
        addPower("magic", v)
    end },
    { id = "speed", base = 15, decimals = 0,       -- percent
      label = function(v) return "Fleet of Foot - +" .. fmt(v) .. "% increased move speed" end,
      text = "The ground slips away beneath your boots.",
      apply = function(v) player.increasedMoveSpeed = roundTo(player.increasedMoveSpeed + v / 100, 2) end },
    { id = "max_mana", base = 20, decimals = 0,
      when = function() return Skills.usesMana(player) and not Skills.bloodMagic(player) end,
      label = function(v) return "Deep Reserves - +" .. fmt(v) .. " max mana" end,
      text = "Your well of power runs deeper.",
      apply = function(v)
          player.maxMana = player.maxMana + v
          player.mana = math.min(player.maxMana, player.mana + v)
      end },
    { id = "mana_regen", base = 1.5,
      when = function() return Skills.usesMana(player) and not Skills.bloodMagic(player) end,
      label = function(v) return "Flowing Thoughts - +" .. fmt(v) .. " mana per second" end,
      text = "Magic seeps back into you faster.",
      apply = function(v) player.manaRegen = roundTo(player.manaRegen + v, 1) end },
    { id = "crit_chance", base = 5, decimals = 0,  -- percent
      when = function() return player.critChance < 1 end,
      label = function(v) return "Keen Eye - +" .. fmt(v) .. "% critical strike chance" end,
      text = "You start to see the gaps in their armor.",
      apply = function(v) player.critChance = roundTo(player.critChance + v / 100, 2) end },
    --rare 3% chance upgrades
      { id = "damage_mult", base = 7, rare = 0.03,
      label = function(v) return "Overwhelming Force - +" .. fmt(v) .. "% increased damage" end,
      text = "Every strike lands harder than it should.",
      apply = function(v) player.increasedDamage.all = roundTo(player.increasedDamage.all + v / 100, 3) end },
    { id = "damage_reduction", base = 7, rare = 0.03,
      label = function(v) return "Aegis - +" .. fmt(v) .. "% damage reduction" end,
      text = "Blows seem to glance off you.",
      apply = function(v) player.damageReduction = math.min(0.95, roundTo(player.damageReduction + v / 100, 3)) end },
    { id = "cast_speed", base = 15, decimals = 0, rare = 0.03,   -- percent
      when = function()
          -- never for the Wizard (mana upgrades instead), and only with something it speeds up
          if Skills.usesMana(player) then return false end
          for _, id in ipairs({ "celestial_cloak", "arcane_orbit", "portal_jump",
                                "stone_golem", "fire_golem", "water_golem", "wind_golem", "gold_golem" }) do
              if Skills.find(player, id) then return true end
          end
          return false
      end,
      label = function(v) return "Arcane Tempo - +" .. fmt(v) .. "% increased cast speed" end,
      text = "Your spells come faster than thought.",
      apply = function(v) player.castSpeed = roundTo(player.castSpeed + v / 100, 2) end },
}
 
-- Effects that run once, when a skill is learned. `order` is how many skills the player now has.
local skillEffects = {
    pulse_cannon = function()
        player.weapon = "gun" -- basic attack becomes bullets (its 25% less damage is in Stats)
    end,
    titanium_bio = function(order)
        player.damageReduction = math.min(0.95, roundTo(player.damageReduction + C.TITANIUM_REDUCTION, 3))
        Stats.addMaxHp(player, C.TITANIUM_HP)
        addPower("attack", C.TITANIUM_POWER)
    end,
    overclocked_servos = function()
        player.attackSpeed = roundTo(player.attackSpeed + 0.6, 2)                   -- 60% increased attack speed
        player.increasedMoveSpeed = roundTo(player.increasedMoveSpeed + 0.6, 2)     -- and move speed
    end,
    mana_siphon = function()
        if Skills.bloodMagic(player) then return end        -- no mana to grow
        player.maxMana = player.maxMana + C.MANA_SIPHON_MAX_MANA
        player.manaRegen = player.manaRegen + C.MANA_SIPHON_REGEN
    end,
    arcane_orbit = function()
        player.hasOrbit = true
        player.orbitAngle = 0
        player.orbitHits = {}
    end,
    reinforced_bullets = function()
        player.armorPowerPct = math.max(player.armorPowerPct, C.ARMOR_POWER_PCT)
        player.defense = player.defense + 60
    end,
    immolate = function()
        player.immolateTimer = 0
        Stats.addMaxHp(player, 25)                -- +25 max HP, healing the same amount
    end,
    -- Blood Magic: no more mana, a bigger body to pay with instead
    blood_magic = function()
        player.maxMana, player.mana, player.manaRegen = 0, 0, 0
        local gain = player.maxHp * C.BLOOD_MAGIC_MORE_HP       -- more max HP (later gains too, see Stats)
        player.maxHp = player.maxHp + gain
        Stats.heal(player, gain)
        player.lifesteal = roundTo(player.lifesteal + C.BLOOD_MAGIC_LIFESTEAL, 3)
    end,
    bloodthirst = function()
        player.killHeal = 2
    end,
    precision = function()
        player.critChance = player.critChance + C.PRECISION_CRIT_CHANCE
    end,
    vampirism = function()
        player.lifesteal = roundTo(player.lifesteal + C.VAMPIRISM_LIFESTEAL, 3)
    end,
    big_heart = function()
        Stats.addMaxHp(player, C.BIG_HEART_HP)
    end,
    juggernaut = function()
        -- part of armor counts as physical power
        player.armorPowerPct = math.max(player.armorPowerPct, C.JUGGERNAUT_ARMOR_POWER_PCT)
        player.defense = player.defense + 40
    end,
}
 
-- `starting` is the skill picked at the very start of the run. It isn't counted in `order`,
-- so the first skill after a round still decides the look.
-- The player's plain values (numbers, flags, strings), to see what learning a skill changed
local function snapshot()
    local values = {}
    for k, v in pairs(player) do
        local kind = type(v)
        if kind == "number" or kind == "boolean" or kind == "string" then values[k] = v end
    end
    return values
end

local function learnSkill(id, starting)
    local def = Skills.byId[id]
    local entry = Skills.newEntry(id)
    table.insert(player.skills, entry)
    local before = def.mastery and snapshot()
    if starting then player.startingSkill = id end
    local order = #player.skills - (player.startingSkill and 1 or 0)
 
    local class = player.class
    -- The class decides the look; the Wizard trades the stick for a staff with a first skill
    if order == 1 and class.skilledSprite then player.spriteKey = class.skilledSprite end
    if skillEffects[id] then skillEffects[id](order) end

    -- a mastery remembers what it changed, so the shop can take it back (see unlearnMastery)
    if before then
        entry.changes = {}
        for k, v in pairs(snapshot()) do
            if before[k] ~= v then
                if type(v) == "number" and type(before[k]) == "number" then
                    entry.changes[k] = { delta = v - before[k] }
                else
                    entry.changes[k] = { from = before[k], to = v }
                end
            end
        end
    end
end

-- Gives up a mastery, undoing what learning it changed
local function unlearnMastery(id)
    for i, entry in ipairs(player.skills) do
        if entry.id == id then
            for k, change in pairs(entry.changes or {}) do
                if change.delta then
                    player[k] = player[k] - change.delta
                elseif player[k] == change.to then
                    player[k] = change.from
                end
            end
            table.remove(player.skills, i)
            break
        end
    end
    if id == "celestial_cloak" then player.cloakActive = false end
    player.hp = math.min(player.hp, player.maxHp)
    player.mana = math.min(player.mana, player.maxMana)
end

-- Masteries the player can give up: taken, with no taken mastery that needs them
local function removableMasteries()
    local list = {}
    local parents = player.class.masteryParents or {}
    for _, id in ipairs(player.class.masteries or {}) do
        if Skills.find(player, id) then
            local needed = false
            for child, p in pairs(parents) do
                if Skills.find(player, child) then
                    if p == id then needed = true end
                    if type(p) == "table" then
                        for _, q in ipairs(p) do if q == id then needed = true end end
                    end
                end
            end
            if not needed then table.insert(list, id) end
        end
    end
    return list
end
 
-- Skills the player's class can still learn, from one group or all of its groups.
-- Masteries are left out (they come at their own rounds),
-- and so are skills the equipped weapon can't use.
local function unlearnedSkills(group)
    local groups = group and { group } or player.class.skillGroups
    local list = {}
    for _, def in ipairs(Skills.list) do
        for _, g in ipairs(groups) do
            if Skills.inGroup(def, g) and not hasSkill(def.id)
                and not def.mastery and Skills.weaponOk(player, def.id)
                and (def.type ~= "active" or #activeSkills() < #C.CAST_LABELS) then
                table.insert(list, def)
                break
            end
        end
    end
    return list
end
 
-- Choice text for a skill: name, kind, tags, then its description, what it needs and what it costs
local function skillLabel(def)
    local kind = def.mastery and "Mastery" or (def.type == "active" and "Active" or "Passive")
    local notes = {}
    if def.weapon then table.insert(notes, def.weapon:sub(1, 1):upper() .. def.weapon:sub(2) .. " only.") end
    if Skills.paysMana(player, def.id) and Skills.bloodMagic(player) then
        table.insert(notes, "Costs " .. math.floor(Skills.healthCost(player, def.id) + 0.5) .. " health, with a short cooldown.")
    elseif Skills.paysMana(player, def.id) then
        table.insert(notes, "Costs " .. Skills.manaCost(player, def.id) .. " mana, with a short cooldown.")
    end
    return def.name .. " - " .. kind
        .. (#def.tags > 0 and (" (" .. table.concat(def.tags, ", ") .. ")") or "")
        .. ": " .. def.desc
        .. (#notes > 0 and (" " .. table.concat(notes, " ")) or "")
end
 
-- One random unlearned skill from each of the class's groups
local function pickNewSkills()
    local choices, offered = {}, {}
 
    local function offer(available)
        if #available == 0 then return end
        local def = available[math.random(#available)]
        offered[def.id] = true
        table.insert(choices, {
            id = def.id,
            label = skillLabel(def),
            text = def.text,
            card = RewardPick.skill(def),
            apply = function() learnSkill(def.id) end,
        })
    end
 
    for _, group in ipairs(player.class.skillGroups) do offer(unlearnedSkills(group)) end
 
    if player.class.fillSkillChoices and #choices < 2 then
        local rest = {}
        for _, def in ipairs(unlearnedSkills()) do
            if not offered[def.id] then table.insert(rest, def) end
        end
        offer(rest)
    end
    return choices
end
 
-- Up to 3 random active skills the class can use with its weapon; a run never starts
-- with a passive. Masteries are left out, since they come later.
local function pickStartingSkills()
    local actives = {}
    for _, def in ipairs(unlearnedSkills()) do
        if def.type == "active" and not def.mastery then table.insert(actives, def) end
    end

    local choices = {}
    while #choices < 3 and #actives > 0 do
        local def = table.remove(actives, math.random(#actives))
        table.insert(choices, {
            id = def.id,
            label = skillLabel(def),
            text = def.text,
            card = RewardPick.skill(def),
            apply = function() learnSkill(def.id, true) end,
        })
    end
    return choices
end

-- The masteries the player can take now: not taken yet, and next to one already taken on
-- the class's mastery tree (or branching straight from its start)
local function pickTreeMasteries()
    local choices = {}
    for _, id in ipairs(player.class.masteries or {}) do
        if not hasSkill(id) and Skills.parentsMet(player, id) then
            local def = Skills.byId[id]
            table.insert(choices, {
                id = id,
                label = skillLabel(def),
                text = def.text,
                card = { mastery = id },        -- a node on the tree, not a tile
                apply = function() learnSkill(id) end,
            })
        end
    end
    return choices
end

-- Up to `n` active skills the player hasn't learned, for the shop's skill ware
-- Whether there is still an active skill to learn
function sim.activeLeft()
    for _, def in ipairs(unlearnedSkills()) do
        if def.type == "active" and not def.mastery then return true end
    end
    return false
end

local function pickBossActives(n)
    local actives = {}
    -- unlearnedSkills leaves out actives once every cast key is taken
    for _, def in ipairs(unlearnedSkills()) do
        if def.type == "active" and not def.mastery then table.insert(actives, def) end
    end

    local choices = {}
    while #choices < n and #actives > 0 do
        local def = table.remove(actives, math.random(#actives))
        table.insert(choices, {
            id = def.id,
            label = skillLabel(def),
            text = def.text,
            card = RewardPick.skill(def),
            apply = function() learnSkill(def.id) end,
        })
    end
    return choices
end

-- Everything a boss round could give, for the dev tools' simulated runs
local function pickMasteries()
    local choices = pickTreeMasteries()
    for _, c in ipairs(pickBossActives(2)) do table.insert(choices, c) end
    return choices
end
 
-- The damage types the player uses: the starting set's, plus the current weapon's
-- (Pulse Cannon gives a wizard bullets). Buffs for other types aren't offered.
-- "projectile" is included for weapons that shoot.
local function damageTypes()
    local types = {
        [Classes.weapons[player.startWeapon].damageType] = true,
        [Classes.weapons[player.weapon].damageType] = true,
    }
    types.projectile = Classes.weapons[player.weapon].projectile ~= nil
        or player.weapon == "scepter"       -- extra projectiles are extra beams
    return types
end
 
local pendingUpgrade = nil  -- set by the ink observer, applied when the dialogue closes
local ignoreDash = false    -- stops a held space (used to close the dialogue) from dashing
 
local function pickUpgrades(n)
    local common, chosen = {}, {}
 
    -- Roll each rare upgrade separately; everything else goes in the normal pool
    local types = damageTypes()
    for _, u in ipairs(upgradePool) do
        local useful = not u.when or u.when()
        for _, needed in ipairs(u.needs or {}) do
            if not types[needed] then useful = false end
        end
 
        if not useful then   -- skip
        elseif u.rare then
            if #chosen < n and math.random() < u.rare then
                table.insert(chosen, u)
            end
        else
            table.insert(common, u)
        end
    end
 
    -- Fill the remaining slots from the normal pool
    while #chosen < n and #common > 0 do
        table.insert(chosen, table.remove(common, math.random(#common)))
    end
 
    -- Shuffle so a rare upgrade isn't always the first option
    for i = #chosen, 2, -1 do
        local j = math.random(i)
        chosen[i], chosen[j] = chosen[j], chosen[i]
    end
 
    local picked = {}
    for _, u in ipairs(chosen) do
        -- most boons vary 20% either side of their base; a few roll whole numbers in a range
        local value = u.roll and math.random(u.roll[1], u.roll[2])
            or roundTo(u.base * rollMultiplier(), u.decimals or 1)
 
        -- 1% chance to double the upgrade
        local doubled = math.random() < C.DOUBLE_UPGRADE_CHANCE
        if doubled then value = roundTo(value * 2, u.decimals or 1) end
 
        -- golden wins over light blue, even for a rare upgrade
        local color = nil
        if doubled then
            color = { 1, 0.82, 0.2 }
        elseif u.rare then
            color = { 0.55, 0.8, 1 }
        end
 
        local label, text = u.label(value), u.text
        local reword = (player.class.upgradeText or {})[u.id]
        if reword then
            label = label:gsub("^.- %- ", reword.name .. " - ")
            text = reword.text
        end
 
        table.insert(picked, {
            id = u.id,
            label = label,
            text = text,
            color = color,
            card = RewardPick.boon(u.id, label, u.rare, doubled),
            apply = function() u.apply(value) end,
        })
    end
    return picked
end
 
-- Builds ink source containing only the chosen upgrades
local function buildUpgradeScript(choices, intro)
    local lines = {
        'VAR upgrade = ""',
        "",
        intro,
        "",
    }
    for _, u in ipairs(choices) do
        table.insert(lines, "* [" .. u.label .. "]")
        table.insert(lines, "    " .. u.text)
        if u.desc then
            table.insert(lines, "    " .. u.desc)
        end
        table.insert(lines, '    ~ upgrade = "' .. u.id .. '"')
        table.insert(lines, "    -> END")
        table.insert(lines, "")
    end
    return table.concat(lines, "\n")
end
 
local quietNextMenu = false   -- set when the next menu isn't a new reward, so it shouldn't chime
 
local rewardPicker = RewardPick  -- the screen the current choices are shown on

-- `picker` is the screen that shows the choices: RewardPick's tiles unless given
-- (MasteryTree for the mastery tree). Either one says which choice was picked.
local function startUpgrade(choices, intro, picker)
    if sim.coop then
        local cards = {}
        for i, u in ipairs(choices) do cards[i] = u.card end
        sim.heroMenu = { kind = "reward", choices = choices, cards = cards, intro = intro, picker = picker or RewardPick }
        quietNextMenu = false
        return
    end
    pendingUpgrade = nil
    if not quietNextMenu then Music.chime() end
    quietNextMenu = false

    local byId, colors, cards = {}, {}, {}
    sim.choiceIds = {}
    for i, u in ipairs(choices) do
        sim.choiceIds[i] = u.id
        cards[i] = u.card
        byId[u.id] = u
        if u.color then colors[u.label] = u.color end
    end

    -- real choices are shown as tiles; the story ending has none and stays in the dialog box
    pickingReward = #cards > 0
    rewardPicker = picker or RewardPick
    if pickingReward then rewardPicker.open(cards, intro) end

    narrator:startScript("upgrade", {
        hideOptions = pickingReward,
        content = buildUpgradeScript(choices, intro),
        colors = colors,
        observe = {
            upgrade = function(value)
                if value and value ~= "" then pendingUpgrade = byId[value] end
            end,
        },
    })
    love.update = love.upgrade
end
 
--
-- Save data ------------------------------------------------------------------
--
 
local function hasSeenIntro()
    return love.filesystem.getInfo(C.INTRO_SEEN_FILE) ~= nil
end
 
local function markIntroSeen()
    -- if the write fails, the story just plays again next time
    love.filesystem.write(C.INTRO_SEEN_FILE, "1")
end
 
-- The intro with the story removed, leaving only the starting set choice.
-- Built from intro.ink so the choice labels and values stay in one place.
local function buildStartChoiceScript()
    local lines = { 'VAR origin = ""', "", "Choose your starting set.", "" }
    for line in love.filesystem.lines("scripts/intro.ink") do
        if line:match("^%s*%*") or line:match("^%s*~") then
            table.insert(lines, line)
        elseif line:match("^%s*%->") then
            table.insert(lines, line)
            table.insert(lines, "")
        end
    end
    return table.concat(lines, "\n")
end
 
--
-- Rounds ---------------------------------------------------------------------
--
 
-- Opens the way into the next area of a walled map; the round starts on arrival (see
-- sim.stepGame)
function sim.walkOn()
    sim.walking = true
    Heroes.each(function() player.status = Levels.newStatus() end)
    Forest.openGate(round)
end

-- Sets up the next wave
local function startRound()
    round = round + 1
    if round == 1 then
        Records.startRun(player.class.id)
        sim.coopCount("coopStart")
    end
    -- the fallen get back up, and more monsters come when there are two to fight them
    for n = 1, Heroes.count() do
        local hero = Heroes.get(n)
        if hero.down and not hero.gone then
            hero.down, hero.revive, hero.hp = false, nil, hero.maxHp * C.COOP_REVIVE_PCT
        end
    end
    local crowd = Heroes.partnered() and C.COOP_WAVE or 1
    local roomy = Arenas.themes[Arenas.forRound(round)].source and C.BIG_MAP_WAVE or 1      -- a walled map
    waveSize = math.floor((C.WAVE_BASE_SIZE + C.WAVE_SIZE_STEP * (round - 1)) * C.WAVE_SCALE * crowd * roomy + 0.5)
    if round == sim.twins.ROUND then
        -- the Storm Twins alone, with no escorts (see twins.lua)
        spawnQueue, levelQueue, waveSize = { "boss" }, { Levels.newest(round) }, 1
    elseif Boss.isBossRound(round) then
        local escorts = math.floor(waveSize * Boss.ESCORT_SHARE)
        spawnQueue = Enemies.buildSpawnQueue(escorts)
        table.insert(spawnQueue, "boss")    -- taken from the end, so it enters first
        waveSize = escorts + 1
        levelQueue = Levels.queue(round, escorts)
        table.insert(levelQueue, Levels.newest(round))     -- the boss's level
    elseif round == sim.stalker.ROUND then
        -- the mini boss alone: it calls its own escorts (see stalker.lua)
        spawnQueue, levelQueue, waveSize = { "boss" }, { Levels.newest(round) }, 1
    else
        spawnQueue = Enemies.buildSpawnQueue(waveSize)
        levelQueue = Levels.queue(round, waveSize)
    end
    Heroes.each(function()
        player.status = Levels.newStatus()      -- effects don't carry into the next round
        player.lastHurtBy = nil
        player.smokeUsed, player.smokeTimer = false, 0     -- Smoke Bomb is ready again
        player.rootTime = 0
        player.wet, player.plunge, player.climb, player.hop, player.lastX = nil, nil, nil, nil, nil    -- a new place to stand
    end)
    if sim.rpg then
        -- nothing comes later: the level's monsters are put in place below
        spawnQueue, levelQueue, waveSize = {}, {}, 0
    end
    bossSlain = false
    toSpawn = waveSize
    BossEntrance.reset()
    sim.warden.reset()
    sim.stalker.reset()
    sim.twins.reset()
    local lastMap = World.map()
    Arenas.reset(round)           -- this round's map and its hazards
    local newMap = round == 1 or World.map() ~= lastMap
    sim.walking = false
    if World.big then sim.gatherHeroes(newMap)
    elseif newMap and lastMap then
        Heroes.each(function()
            player.x, player.y = screenWidth / 2 + (Heroes.current() - 1) * 60, screenHeight / 2
        end)
    end
    World.unsettle()
    local footing = Arenas.export()
    Heroes.each(function() Arenas.import(footing) end)
    Portal.reset()
    Desert.reset()
    Heroes.each(function() Foes.reset() end)
    enemySpawnTimer = math.huge   -- the first enemy appears right away
    Enemies.resetCrowd()
    sim.horde.reset()
    if sim.rpg then
        waveSize = sim.horde.populate(sim.rpgLevel)
    end
    Heroes.each(function()
        shootTimer = 0
        Warrior.reset()
        Dwarf.reset()
        sim.guardian.reset()
        sim.barrier.reset()
        Brawler.reset()
        Bow.reset()
        sim.traps.reset()
        Spells.reset()
        Gun.reset()
        Sorcery.reset()
        Cyber.startRound()
        -- every round starts with all abilities ready
        for _, s in ipairs(player.skills) do s.charge = 1 end
        player.dashCooldown = 0
    end)

    bullets = {}
    blasts = {}
    Heroes.each(function() strikes, arrowPatches = {}, {} end)
    Effects.reset()
    Heroes.each(function()
        Golems.startRound()
        Priest.startRound()
    end)
    Gold.reset()
    sim.slimes.reset()
    Loot.sweep()                -- what was left lying is taken before the map changes
    enemyShots = {}
    boulders = {}
    Heroes.each(function()
        player.dashing = false
        player.screenFlashTimer = 0
    end)
    Dev.afterStartRound()
end
 
-- Opens the next reward earned this round, or starts the next round when none are left
local shopOffer                 -- this shop visit's wares (see makeShopOffer), kept while its portal is open
local shopReturn = false        -- the rewards being chosen were bought in the shop: go back to it
local reallocRemoved            -- the mastery just given up in the shop, not to be picked again
local reopenShop                -- defined with the shop, below

local function nextReward()
    while #pendingRewards > 0 do
        local reward = table.remove(pendingRewards, 1)
 
        if reward == "realloc" then
            -- shop: first the mastery to give up, picked on the tree: any taken one that no
            -- other taken mastery hangs from...
            local choices = {}
            for _, id in ipairs(removableMasteries()) do
                local def = Skills.byId[id]
                table.insert(choices, {
                    id = "drop_" .. id, label = "Give up " .. def.name .. ": " .. def.desc,
                    text = "You let " .. def.name .. " go.", card = { giveUp = id },
                    apply = function()
                        unlearnMastery(id)
                        reallocRemoved = id
                        quietNextMenu = true
                        table.insert(pendingRewards, 1, "realloc_pick")
                    end,
                })
            end
            if #choices > 0 then
                -- changing your mind gives the gold back and leaves the ware unbought
                table.insert(choices, {
                    id = "cancel_realloc", label = "Cancel: keep your masteries",
                    text = "You keep your masteries as they are.",
                    card = { alternative = "Keep my masteries",
                             text = "Keep your masteries as they are and get your scrap back." },
                    apply = function()
                        player.gold = player.gold + C.SHOP_REALLOCATE_PRICE
                        shopOffer.reallocSold = false
                    end,
                })
                if not sim.coop then MasteryTree.prepare(player.class, hasSkill) end
                startUpgrade(choices, "Choose a mastery to give up.", MasteryTree)
                return
            end
        elseif reward == "realloc_pick" then
            -- ...then a new one from the tree (the one given up only if nothing else is open)
            local choices = {}
            for _, choice in ipairs(pickTreeMasteries()) do
                if choice.id ~= reallocRemoved then table.insert(choices, choice) end
            end
            if #choices == 0 then choices = pickTreeMasteries() end
            reallocRemoved = nil
            if #choices > 0 then
                if not sim.coop then MasteryTree.prepare(player.class, hasSkill) end
                startUpgrade(choices, "Choose a new mastery.", MasteryTree)
                return
            end
        elseif reward == "start_skill" then
            local choices = pickStartingSkills()
            if #choices > 0 then
                startUpgrade(choices, "Choose your starting skill.")
                return
            end
        elseif reward == "mastery" then
            -- the mastery tree: a mastery must be taken
            local choices = pickTreeMasteries()
            if #choices > 0 then
                if not sim.coop then MasteryTree.prepare(player.class, hasSkill) end
                startUpgrade(choices, "Your training bears fruit. Choose a mastery.", MasteryTree)
                return
            end
        elseif reward == "boss_active" then
            local choices = pickBossActives(C.BOSS_ACTIVE_CHOICES)
            if #choices > 0 then
                startUpgrade(choices, "Choose a new active skill.")
                return
            end
        elseif reward == "learn" then
            startUpgrade(pickNewSkills(), "Choose a new skill.")
            return
        elseif reward == "minor" then
            startUpgrade(pickUpgrades(3), "Power surges through you. Choose your boon.")
            return
        elseif reward == "relic" then
            -- a random relic, not a choice: it is simply handed over
            local found = Relics.rollRandom(player)
            Relics.grant(player, found)
            startUpgrade({
                -- the effect goes in the label, since a text line starting with "+" would be read as an ink choice
                { id = "continue", label = found.rarity.name .. " relic - " .. found.relic.name .. ": " .. found.relic.effect,
                  text = "You pocket the " .. found.relic.name .. ".", color = found.rarity.color,
                  card = RewardPick.relic(found.rarity, found.relic), apply = function() end },
            }, "You found a relic.")
            return
        end
    end
 
    if shopReturn then                      -- back to the shop the reward was bought in
        shopReturn = false
        reopenShop()
        return
    end

    if sim.coop then return end     -- online, the way on opens once both have chosen

    -- the way on is a portal to walk into; after a boss there is a shop portal too
    local afterBoss = round > 0 and Boss.isBossRound(round)     -- round 0 is the start of a run
    if Portal.leadsToNewMap(round) or afterBoss then
        player.status = Levels.newStatus()
        Portal.open(player)
        if afterBoss then
            shopOffer = nil         -- fresh wares for this visit
            Portal.openShop(player)
        end
    elseif World.big and round > 0 then
        sim.walkOn()
    else
        startRound()
    end
    love.update = love.gameplay
end

--
-- The shop ---------------------------------------------------------------------
--

-- Rolls the shop's wares: three relics, then the training row. Each can be bought once
-- while the shop portal is open.
local function makeShopOffer()
    local offer = { relics = {} }
    offer.life = not player.extraLife and math.random() < C.SHOP_LIFE_CHANCE     -- only one at a time
    for _, found in ipairs(Relics.shopOffer(player, 3)) do
        local base = C.SHOP_RELIC_PRICES[found.rarity.id] or 100
        local price = math.floor(base * (1 + (math.random() * 2 - 1) * C.SHOP_PRICE_VARIANCE) + 0.5)
        table.insert(offer.relics, { rarity = found.rarity, relic = found.relic, price = price })
    end
    return offer
end

-- The six wares as Shop draws them
local function shopWares()
    local wares = {}
    for i = 1, 3 do
        local item = shopOffer.relics[i]
        if item then
            local card = RewardPick.relic(item.rarity, item.relic)
            wares[i] = { title = item.relic.name, detail = item.relic.effect, tag = item.rarity.name .. " relic",
                         icon = "gem", iconColor = item.rarity.color or { 0.9, 0.9, 0.95 },
                         border = item.rarity.color, price = item.price, sold = item.sold, art = card.art }
        else
            wares[i] = { title = "Empty", detail = "No more relics to find.", icon = "gem",
                         unavailable = "Sold out" }
        end
    end
    if shopOffer.life then      -- a rare find, where the third relic would be
        wares[3] = { title = "Extra Life", detail = "Die and you get back up with half your health. Carry one.",
                     tag = "Rare find", icon = "heart", art = "extra_life", border = { 1, 0.45, 0.55 },
                     price = C.SHOP_LIFE_PRICE, sold = shopOffer.lifeSold }
    end
    wares[4] = { title = "Boon", detail = "Choose one of three boons, like the one after each round.",
                 tag = "Minor upgrade", icon = "up", iconColor = { 0.55, 0.9, 0.55 }, price = C.SHOP_BOON_PRICE,
                 sold = shopOffer.boonSold }
    -- no random rolls here: online only the buyer's computer draws up the shelves
    local canLearn = sim.activeLeft()
    wares[5] = { title = "Active skill", detail = "Choose one of three active skills you don't have yet.",
                 tag = "New skill", icon = "book", iconColor = { 0.9, 0.8, 0.55 }, border = { 0.5, 0.85, 1 },
                 price = C.SHOP_SKILL_PRICE, sold = shopOffer.skillSold,
                 unavailable = not canLearn and not shopOffer.skillSold and "None left" or nil }
    local canRealloc = #removableMasteries() > 0
    wares[6] = { title = "Reallocate", detail = "Give up one of your masteries and choose another from your tree.",
                 tag = "Mastery", icon = "rings", iconColor = { 1, 0.82, 0.25 }, border = { 1, 0.82, 0.25 },
                 price = C.SHOP_REALLOCATE_PRICE, sold = shopOffer.reallocSold,
                 unavailable = not canRealloc and not shopOffer.reallocSold and "No mastery to change" or nil }
    local missing = player.maxHp - player.hp
    wares[7] = { title = "Repairs",         -- the bar beside Leave: the only healing between rounds
                 detail = string.format("+%d HP  (%d / %d)", math.floor(math.min(missing, player.maxHp * C.SHOP_HEAL_PCT)),
                     math.ceil(player.hp), math.floor(player.maxHp)),
                 price = C.SHOP_HEAL_PRICE, sold = shopOffer.healSold,
                 unavailable = missing < 1 and not shopOffer.healSold and "Full health" or nil }
    return wares
end

function reopenShop()
    if sim.coop then
        sim.heroMenu = { kind = "shop" }
        return
    end
    Shop.open(shopWares())
    love.update = love.shop
end

local function openShop()
    if not shopOffer then shopOffer = makeShopOffer() end
    Music.chime()
    reopenShop()
end

local function leaveShop()
    player.x, player.y = Portal.shopExit()      -- just outside, so it isn't entered again at once
    player.dashing = false
    ignoreDash = true
    love.update = love.gameplay
end

-- The shopkeeper's remarks and the shelves, on the buyer's own screen
function sim.flash(text)
    if not sim.coop or Heroes.current() == sim.coop.localIndex then Shop.flash(text) end
end

function sim.refresh()
    if not sim.coop or Heroes.current() == sim.coop.localIndex then Shop.refresh(shopWares()) end
end

-- Tries to buy ware `i`
local function buyWare(i)
    local ware = shopWares()[i]
    if ware.sold or ware.unavailable then return end
    if player.gold < ware.price then
        sim.flash("Not enough scrap, friend.")
        return
    end
    player.gold = player.gold - ware.price
    if i == 3 and shopOffer.life then
        player.extraLife = true
        shopOffer.lifeSold = true
        sim.flash("Don't waste it. I only had the one.")
        Sfx.play("level")
    elseif i <= 3 then
        local item = shopOffer.relics[i]
        Relics.grant(player, { rarity = item.rarity, relic = item.relic })
        item.sold = true
        sim.flash("The " .. item.relic.name .. " is yours. Pleasure!")
        Sfx.play("level")
    elseif i == 4 then
        shopOffer.boonSold = true
        shopReturn = true
        table.insert(pendingRewards, 1, "minor")
        nextReward()
        return
    elseif i == 5 then
        shopOffer.skillSold = true
        shopReturn = true
        table.insert(pendingRewards, 1, "boss_active")     -- choose one of three
        nextReward()
        return
    elseif i == 6 then
        shopOffer.reallocSold = true
        shopReturn = true
        table.insert(pendingRewards, 1, "realloc")
        nextReward()
        return
    elseif i == 7 then
        Stats.heal(player, player.maxHp * C.SHOP_HEAL_PCT)
        shopOffer.healSold = true
        sim.flash("Patched you right up.")
        Sfx.play("level")
    end
    sim.refresh()
end

local function shopAction(action)
    if action then Replay.menu("shop", action) end
    if action == "leave" then leaveShop()
    elseif action then buyWare(action) end
end
 
function sim.playShop(dt)
    if not sim.paced(dt) then return end
    local want = Replay.peekMenu("shop")
    if want then
        shopAction(tonumber(want) or want)
    elseif not Replay.waiting() then
        Replay.mismatch("the recording has nothing to buy here")
    end
end

-- Queues the rewards for the wave that was just cleared
local function finishRound()
    if Dev.interceptClear() then return end
    Records.addRound(player.class.id)
    sim.coopCount("coopRound")
    table.insert(pendingRewards, "minor")
    if math.random() < Relics.CHANCE then
        table.insert(pendingRewards, "relic")                         -- sometimes a random relic
    end
    -- after every boss round, up to 4 times
    if Boss.isBossRound(round) and Levels.act(round) <= C.MASTERY_MAX then
        table.insert(pendingRewards, "mastery")
    end
    damageNumbers = {}
    if sim.coop then
        sim.coopRewards()
        return
    end
    sim.partnerRewards(pendingRewards)
    nextReward()
end
 
--
-- Input ----------------------------------------------------------------------
--
 
-- What each start menu button does
local function runMenuAction(action)
    if action == "start" then
        startGame()
    elseif action == "online" then
        Online.open()
        love.update = love.online
    elseif action == "replay" then
        startGame()
        replayIntro = true
    elseif action == "tutorial" then
        love.update = love.tutorial
    elseif action == "resume" then
        ignoreDash = true       -- the Space that chose Resume shouldn't also dash
        love.update = love.gameplay
    elseif action == "dev" then
        Dev.openMenu()
        love.update = love.devmenu
    elseif action == "records" then
        love.update = love.records
    elseif action == "skins" then
        Skins.open()
        love.update = love.skins
    elseif action == "quit" then
        love.event.quit()
    end
end

-- What the skins screen asked for: "equipped", "back" or nothing
local function runSkinAction(action)
    if action == "equipped" then
        playerSprites = Skins.sprites()     -- a paused run changes look too
    elseif action == "back" then
        love.update = love.menu
    end
end

local function openMenu()
    Menu.reset()
    Menu.setStorySeen(hasSeenIntro())
    Menu.setRunPaused(runPaused)
    love.update = love.menu
end
 
-- Restart and game over repeat the dev test if that is what was being played
local function restartRun()
    if Dev.running then
        Dev.start()
        ignoreDash = true
    else
        startGame()
    end
end
 
-- What the dev menu asked for: "start", "back" or nothing
local function runDevAction(action)
    if action == "start" then
        Dev.start()
        ignoreDash = true
    elseif action == "editor" then
        MapEditor.open()
        love.update = love.mapeditor
    elseif action == "back" then
        love.update = love.menu
    end
end

-- What the map editor asked for: "back" or "play" (a normal run on the map just saved)
local function runEditorAction(action)
    if action == "play" then
        StartLevel.reload()                 -- the map just saved
        startGame()
        ignoreDash = true
    elseif action == "back" then
        Dev.openMenu()
        love.update = love.devmenu
    end
end
 
-- What each button of the Escape menu does ("back" leaves its Controls or Options page)
local function runPauseAction(action)
    if action == "controls" or action == "options" or action == "back" then
        sim.gameMenu = { page = action == "back" and "list" or action }
        Loadout.reset()
        Menu.options.reset()
        return
    end
    if sim.coop then            -- online there is no restart: leave, or play on
        if action == "resume" then sim.coopResume()
        elseif action == "mainmenu" then Online.leave()
        end
    elseif action == "resume" then
        love.update = love.gameplay
        Controls.press("resume")
    elseif action == "restart" then
        Records.save()
        restartRun()
    elseif action == "mainmenu" then
        Records.save()
        runPaused = true        -- kept as it is until a new run replaces it
        Replay.save()
        openMenu()
    end
end

-- The intro just closed: pick a starting skill, then round 1 starts
local function finishIntro()
    if not Dev.enabled then markIntroSeen() end
    ignoreDash = true       -- the key that closed the intro shouldn't also dash
    -- from here on the same controls and choices give the same run
    local seed = sim.seed       -- picked with the forest already on screen (see resetGame)
    math.randomseed(seed)
    Controls.clear()
    sim.accumulator = 0
    local partner = sim.partnerClass
    if partner == "any" then
        local classes = { "wizard", "cyber", "brawler", "warrior", "ranger", "golemancer", "priest", "dwarf", "guardian" }
        partner = classes[love.math.random(#classes)]
    end
    Replay.begin(seed, player.class.id, Skins.choices(), partner)
    if partner then
        sim.addHero(partner)
        sim.partnerRewards({ "start_skill" })
    end
    table.insert(pendingRewards, "start_skill")    -- the starting skill comes before round 1
    nextReward()
end
 
-- Into the castle hall, to walk up to a character
local function openClassTiles()
    pickingClass = true
    Castle.open()
end

-- The characters' numbers match the order of the choices in the intro script
local function pickClass(i)
    if not i then return end
    pickingClass = false
    if i == "back" then
        openMenu()
        return
    end
    playerSprites = Skins.sprites()     -- the skin may have been changed in the hall
    narrator:choose(i)
    if not narrator:isOpen() then finishIntro() end
end

-- Tile numbers match the order of the choices in the menu script
local function pickReward(i)
    if not i then return end
    pickingReward = false
    ignoreDash = true
    narrator:choose(i)      -- the choice's closing line then shows as usual
end

-- Replay: a moment on each screen so it can be followed, then the recorded choice
function sim.paced(dt)
    sim.wait = sim.wait + dt
    if sim.wait < 0.4 then return false end
    sim.wait = 0
    return true
end

function sim.playChoice(dt)
    if not sim.paced(dt) then return end
    local want = Replay.peekMenu("reward")
    if not want then
        if not Replay.waiting() then Replay.mismatch("the recording has no choice here") end
        return
    end
    sim.driving = true
    if pickingReward then
        for i, id in ipairs(sim.choiceIds) do
            if id == want then pickReward(i) break end
        end
        if pickingReward then Replay.mismatch("the recorded choice " .. want .. " is not offered") end
    else
        love.keypressed("space")
    end
    sim.driving = false
end

-- The story's last page stays up to be read; the next press opens the tiles
local function storyAwaitsClass()
    return love.update == love.introDialogue and narrator:choiceState() == "ready"
end
 
function love.keypressed(key)
    -- mute and volume work on every screen
    if Music.keypressed(key) then return end
    if Replay.playing and not sim.driving then
        if key == "escape" then
            love.event.quit()
        end
        return
    end
    if love.update == love.online then
        Online.keypressed(key)
        return
    end
    if sim.coop and love.update ~= love.menu then
        sim.asLocal(sim.coopKey, key)
        return
    end

    if love.update == love.transition then
        if key == "return" or key == "kpenter" or key == "space" then Portal.skip() end
        return
    end

    if love.update == love.shop then
        shopAction(Shop.keypressed(key))
        return
    end
 
    --Game over: Enter starts a new run, Escape goes to the main menu
    if love.update == love.gameover then
        if key == "return" or key == "kpenter" then
            restartRun()
        elseif key == "escape" then
            openMenu()
        end
        return
    end
 
    -- Tutorial: close it and return to the main menu
    if love.update == love.tutorial then
        if key == "escape" or key == "return" or key == "kpenter" or key == "t" then
            love.update = love.menu
        end
        return
    end
 
    if love.update == love.records then
        if Records.keypressed(key) == "close" then love.update = love.menu end
        return
    end
 
    if love.update == love.devmenu then
        runDevAction(Dev.keypressed(key))
        return
    end
    if love.update == love.mapeditor then
        runEditorAction(MapEditor.keypressed(key))
        return
    end

    if love.update == love.skins then
        runSkinAction(Skins.keypressed(key))
        return
    end

    -- Main menu: W/S select, Enter or Space confirm, T opens the tutorial
    if love.update == love.menu then
        runMenuAction(Menu.keypressed(key))
        return
    end
 
    -- The castle hall takes every key. Checked before pausing, which takes Escape and E too.
    if love.update == love.introDialogue and pickingClass then
        pickClass(Castle.keypressed(key))
        return
    end

    -- Pausing: Escape opens the menu, E the character screen
    if love.update == love.paused then
        sim.pausedKey(key)
        return
    end
    if key == "escape" or key == "e" then
        if love.update == love.gameplay then
            Controls.press("cancel")
            love.update = love.paused
            sim.openPause(key == "escape" and "menu" or "character")
        end
        return
    end
 
    if love.update == love.gameplay then
        if BossEntrance.active() or sim.warden.speaking() or sim.stalker.speaking() or sim.twins.speaking() then       -- skip it; nothing else works until the fight starts
            if key == "space" or key == "return" or key == "kpenter" then Controls.press("skip") end
            return
        end
        if Dev.hotkey(key) then return end
        local castKeys = sim.castKeys()
        if castKeys[key] then Controls.press("cast", castKeys[key]) end
        if key == "lshift" or key == "rshift" then Controls.press("shift") end
        return
    end

    -- Dialogue controls (intro and upgrade screens)
    local inDialogue = (love.update == love.introDialogue or love.update == love.upgrade)
        and narrator:isOpen()
    if not inDialogue then return end
 
    if love.update == love.upgrade and pickingReward then
        pickReward(rewardPicker.keypressed(key))
        return
    end

    if love.update == love.introDialogue then
        if storyAwaitsClass() then
            if key == "space" or key == "return" then openClassTiles() end
            return
        end
    end
 
    if key == "space" or key == "return" then
        narrator:onAction()
        if not narrator:isOpen() then
            if love.update == love.upgrade then
                Replay.menu("reward", pendingUpgrade and pendingUpgrade.id or "-")
                if pendingUpgrade then
                    pendingUpgrade.apply()
                    pendingUpgrade = nil
                end
                ignoreDash = true
                nextReward()
            else
                finishIntro()
            end
        end
    elseif key == "w" then
        narrator:prevOption()
    elseif key == "s" then
        narrator:nextOption()
    end
end
 
 
function love.mousemoved(x, y, dx, dy)
    if Replay.playing then return end
    if love.update == love.menu then Menu.mousemoved(x, y) end
    if love.update == love.devmenu then Dev.mousemoved(x, y) end
    if love.update == love.mapeditor then MapEditor.mousemoved(x, y, dx or 0, dy or 0) end
    if love.update == love.skins then Skins.mousemoved(x, y) end
    if love.update == love.paused and sim.gameMenu then
        if sim.gameMenu.page == "list" then pauseButtonHover(x, y) end
        if sim.gameMenu.page == "options" then Menu.options.mousemoved(x, y) end
    end
    if love.update == love.introDialogue and pickingClass then Castle.mousemoved(x, y) end
    if love.update == love.online then Online.mousemoved(x, y) end
    if love.update == love.upgrade and pickingReward then rewardPicker.mousemoved(x, y) end
    if love.update == love.shop then Shop.mousemoved(x, y) end
end
 
function love.mousepressed(x, y, button)
    if Replay.playing then return end
    if love.update == love.mapeditor then MapEditor.mousepressed(x, y, button); return end
    if love.update == love.online then
        Online.mousepressed(x, y, button)
        return
    end
    if sim.coop and love.update ~= love.menu then
        sim.asLocal(sim.coopClick, x, y, button)
        return
    end
    if love.update == love.shop then
        shopAction(Shop.mousepressed(x, y, button))
    elseif love.update == love.transition then
        if button == 1 then Portal.skip() end
    elseif love.update == love.menu then
        runMenuAction(Menu.mousepressed(x, y, button))
    elseif love.update == love.devmenu then
        runDevAction(Dev.mousepressed(x, y, button))
    elseif love.update == love.skins then
        runSkinAction(Skins.mousepressed(x, y, button))
    elseif love.update == love.records then
        if button == 1 and Records.mousepressed(x, y) == "close" then love.update = love.menu end
    elseif love.update == love.introDialogue and pickingClass then
        pickClass(Castle.mousepressed(x, y, button))
    elseif love.update == love.upgrade and pickingReward then
        pickReward(rewardPicker.mousepressed(x, y, button))
    elseif storyAwaitsClass() then
        if button == 1 then openClassTiles() end
    elseif love.update == love.paused then
        if button == 1 then sim.pausedClick(x, y) end
    elseif love.update == love.gameplay then
        if not sim.openWheel(button) then Controls.press("click", button) end
    elseif button == 1 and (love.update == love.introDialogue or love.update == love.upgrade)
        and narrator:isOpen() and narrator:onClick(x, y) then
        love.keypressed("space")   -- confirm exactly as the keyboard does
    end
end
 
--
-- Setup ----------------------------------------------------------------------
--
 
-- Sets up the run a recording is about to feed in
function sim.startRun(seed, classId, skins, partner)
    resetGame()
    Forest.setSeed(seed)
    Classes.apply(player, classId)
    playerSprites = Skins.sprites(skins)
    math.randomseed(seed)
    runPaused, pickingClass, ignoreDash, sim.wait = false, false, true, 0
    if partner then
        sim.addHero(partner)
        sim.partnerRewards({ "start_skill" })
    end
    table.insert(pendingRewards, "start_skill")
    nextReward()
end

function sim.startReplay()
    local seed, classId, skins, partner = Replay.load()
    if not seed then
        Replay.playing = false
        print("There is no recorded run. Start with --record and play one first.")
        return
    end
    Records.disabled = true
    sim.startRun(seed, classId, skins, partner)
end

--
-- Online co-op. Both computers run this the same way, step by step (lockstep.lua), with
-- each hero's controls. Between rounds each hero has their own menus, picked at the same
-- time: a pick is just one more thing pressed, so both computers apply it alike.
--

-- Runs `fn` with this computer's hero as the player, as drawing and input need
function sim.asLocal(fn, ...)
    local was = Heroes.current()
    Heroes.use(sim.coop.localIndex)
    fn(...)
    Heroes.use(was)
end

function sim.startCoop(seed, class1, skins1, class2, skins2, localIndex)
    resetGame()
    Classes.apply(player, class1)
    playerSprites = Skins.sprites(skins1)
    Forest.setSeed(seed)        -- the same seed grows the same forest on both computers
    math.randomseed(seed)
    Controls.clear()
    runPaused, pickingClass, ignoreDash = false, false, true
    sim.addHero(class2, skins2)
    Portal.together = true
    sim.coop = { localIndex = localIndex, phase = "menus", after = "round", paused = false, pending = {} }
    Heroes.each(function()
        pendingRewards, sim.heroMenu = { "start_skill" }, nil
        shopOffer, shopReturn, reallocRemoved = nil, false, nil
        nextReward()
    end)
    sim.coopSync()
end

-- The round is cleared: each hero's rewards, rolled in turn
function sim.coopRewards()
    for n = 1, Heroes.count() do
        Heroes.use(n)
        sim.heroMenu = nil
        if not player.gone then
            pendingRewards = { "minor" }
            if math.random() < Relics.CHANCE then table.insert(pendingRewards, "relic") end
            if Boss.isBossRound(round) and Levels.act(round) <= C.MASTERY_MAX then
                table.insert(pendingRewards, "mastery")
            end
            nextReward()
        end
    end
    Heroes.use(1)
    sim.coop.phase, sim.coop.after = "menus", "ways"
end

-- Both have chosen: on to whatever comes next
local function afterMenus()
    local coop = sim.coop
    coop.phase = "fight"
    if coop.after == "round" then
        startRound()
    elseif coop.after == "ways" then
        local afterBoss = round > 0 and Boss.isBossRound(round)
        if Portal.leadsToNewMap(round) or afterBoss then
            Heroes.each(function() player.status = Levels.newStatus() end)
            Portal.open(player)
            if afterBoss then
                Heroes.each(function() shopOffer = nil end)
                Portal.openShop(player)
            end
        elseif World.big and round > 0 then
            sim.walkOn()
        else
            startRound()
        end
    end                 -- "shop": back beside the portals
end

-- Portals need every standing hero
function sim.coopPortals()
    local function everyone(inside)
        local all, any = true, false
        Heroes.standing(function()
            if inside(player) then any = true else all = false end
        end)
        return all and any
    end
    if everyone(Portal.enteredShop) then
        Heroes.each(function()
            sim.heroMenu = nil
            if not player.gone then
                if not shopOffer then shopOffer = makeShopOffer() end
                reopenShop()
            end
        end)
        Music.chime()
        sim.coop.phase, sim.coop.after = "menus", "shop"
    elseif everyone(Portal.entered) then
        Portal.travel(round + 1)
        sim.coop.phase, sim.coop.travelled = "travel", 0
    end
end

-- A pick or purchase by the hero whose turn it is
local function menuEvent(name, number)
    local menu = sim.heroMenu
    if not menu then return end
    if name == "pick" and menu.kind == "reward" and menu.choices[number] then
        sim.heroMenu, ignoreDash = nil, true
        menu.choices[number].apply()
        sim.slotCode()              -- a new skill gets its button now, on both computers
        nextReward()
    elseif name == "shop" and menu.kind == "shop" then
        if number == 0 then
            sim.heroMenu = nil
            player.x, player.y = Portal.shopExit()
            player.dashing, ignoreDash = false, true
        else
            buyWare(number)
        end
    else
        return
    end
    if Heroes.current() == sim.coop.localIndex then sim.coop.sent = false end
end

-- One step, with each hero's controls
function sim.coopStep(frames)
    local coop = sim.coop
    local pause = false
    for _, frame in ipairs(frames) do
        for _, event in ipairs(frame.events) do
            if event[1] == "pause" then pause = true end
        end
    end

    if coop.phase == "fight" then
        sim.stepGame(C.SIM_STEP, frames)
    elseif coop.phase == "menus" then
        local waiting = false
        for n = 1, Heroes.count() do
            Heroes.use(n)
            if not player.gone then
                for _, event in ipairs(frames[n].events) do menuEvent(event[1], event[2]) end
                waiting = waiting or sim.heroMenu ~= nil
            end
        end
        Heroes.use(1)
        if not waiting then afterMenus() end
    elseif coop.phase == "travel" then
        coop.travelled = coop.travelled + C.SIM_STEP
        if coop.travelled >= C.COOP_TRAVEL_TIME then Portal.skip() end
        if Portal.update(C.SIM_STEP) then
            Heroes.each(function() ignoreDash = true end)
            startRound()
            coop.phase = "fight"
        end
    end
    Heroes.use(1)

    -- pausing happens at the same step for both, so what is changed while paused is too
    if pause and coop.phase == "fight" then
        coop.paused, coop.pausedAt = true, Lockstep.step()
        sim.openPause(sim.pauseKind or "menu")      -- the menu, if it was the partner who paused
        sim.pauseKind = nil
        for _, message in ipairs(coop.pending) do sim.coopMessage(message) end
        coop.pending = {}
        if coop.resumed == coop.pausedAt then coop.paused = false end
    end
end

-- The partner's messages other than controls
function sim.coopMessage(text)
    local coop = sim.coop
    if not coop then return end
    local at = tonumber(text:match("^resume (%d+)$"))
    if at then
        coop.resumed = at
        if coop.paused and coop.pausedAt == at then coop.paused = false end
        return
    end
    local hero, code = text:match("^slots (%d) (%d+)$")
    if hero then
        if coop.paused then
            local was = Heroes.current()
            Heroes.use(tonumber(hero))
            sim.setSlots(tonumber(code))
            Heroes.use(was)
        else
            table.insert(coop.pending, text)    -- we haven't reached their pause yet
        end
    end
end

function sim.coopResume()
    local coop = sim.coop
    coop.paused = false
    Online.send("resume " .. (coop.pausedAt or 0))
end

-- Moving a skill to another button, while paused
local function coopSlots(change)
    local before = sim.slotCode()
    change()
    local after = sim.slotCode()
    if after ~= before then Online.send("slots " .. sim.coop.localIndex .. " " .. after) end
end

-- Whoever is left carries on alone
function sim.partnerLeft()
    local coop = sim.coop
    if not coop then return end
    Heroes.use(3 - coop.localIndex)
    player.gone, player.down, player.hp = true, true, 0
    Portal.together = nil
    sim.heroMenu = nil
    -- no one is left to win the round for a hero who was down, so they get up
    Heroes.use(coop.localIndex)
    if player.down and coop.phase ~= "over" then player.down, player.hp = false, player.maxHp * C.COOP_REVIVE_PCT end
    Heroes.use(1)
    coop.paused = false
end

-- Puts up the screen that goes with where the run has got to
function sim.coopSync()
    local coop = sim.coop
    if coop.phase == "over" then
        love.update = love.gameover
    elseif coop.paused then
        love.update = love.paused
    elseif coop.phase == "travel" then
        love.update = love.transition
    elseif coop.phase == "menus" then
        local was = Heroes.current()
        Heroes.use(coop.localIndex)
        local menu = sim.heroMenu
        if menu ~= coop.shown then          -- a new menu of our own to show
            coop.shown, coop.sent = menu, false
            if menu and menu.kind == "reward" then
                pickingReward, rewardPicker = true, menu.picker
                if menu.picker == MasteryTree then MasteryTree.prepare(player.class, hasSkill) end
                rewardPicker.open(menu.cards, menu.intro)
                Music.chime()
            elseif menu then
                Shop.open(shopWares())
            end
        end
        love.update = menu and menu.kind == "shop" and love.shop or love.upgrade
        Heroes.use(was)
    else
        love.update, coop.shown = love.gameplay, nil
    end
end

function sim.coopUpdate(dt)
    Lockstep.update(dt, sim.coopStep, function()
        local frame
        sim.asLocal(function() frame = Controls.sample(sim.slotHeld) end)
        return frame
    end, sim.checksum, function() return sim.coop.paused or sim.coop.phase == "over" end)
    sim.coopSync()
end

-- Choosing tiles, or waiting while the partner does
function sim.drawChoosing()
    local coop = sim.coop
    if coop.shown and coop.shown.kind == "reward" and not coop.sent then
        rewardPicker.draw()
        return
    end
    love.graphics.setColor(0, 0, 0, 0.65)
    love.graphics.rectangle("fill", 220, 270, 360, 60, 8, 8)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setFont(defaultFont)
    love.graphics.printf(coop.sent and "..." or "Waiting for your partner to choose", 220, 292, 360, "center")
end

local function choose(index)
    if index then
        Controls.press("pick", index)
        sim.coop.sent = true
    end
end

local function buy(action)
    if action then
        Controls.press("shop", action == "leave" and 0 or action)
        sim.coop.sent = true
    end
end

-- A key while paused: on the Escape menu, its Controls or Options page, or the character
-- screen E opens. Escape steps back (a page to the menu, the menu to the game).
function sim.pausedKey(key)
    local menu = sim.gameMenu
    if menu and menu.page ~= "list" then
        local castKeys = sim.castKeys()
        if key == "escape" then
            runPauseAction("back")
        elseif menu.page == "options" then
            Menu.options.keypressed(key)
        elseif castKeys[key] then           -- Controls: a skill picked, then the key to put it on
            local change = function() Loadout.key(activeSkills(), castKeys[key]) end
            if sim.coop then coopSlots(change) else sim.changeSlots(change) end
        end
    elseif menu then
        if key == "escape" then runPauseAction("resume") else runPauseAction(pauseButtonKey(key)) end
    elseif key == "escape" or key == "e" then
        runPauseAction("resume")
    elseif key == "tab" or key == "right" or key == "d" then
        switchPauseTab(1)
    elseif key == "left" or key == "a" then
        switchPauseTab(-1)
    end
end

-- A left click while paused, as pausedKey
function sim.pausedClick(x, y)
    local menu = sim.gameMenu
    if menu then
        local bx, by, bw, bh = sim.backRect()
        if menu.page ~= "list" and x >= bx and x <= bx + bw and y >= by and y <= by + bh then
            runPauseAction("back")
        elseif menu.page == "controls" then
            local change = function() Loadout.click(activeSkills(), x, y) end
            if sim.coop then coopSlots(change) else sim.changeSlots(change) end
        elseif menu.page == "options" then
            Menu.options.mousepressed(x, y)
        else
            runPauseAction(pauseButtonAt(x, y))
        end
        return
    end
    clickPauseTab(x, y)
    if pauseTab == "spells" and not sim.coop then
        -- paid for now, and noted with the controls so a replay pays too
        local code = sim.spellbook.click(player, x, y)
        if code then Controls.press("spellbook", code) end
    end
    sim.inventoryMouse(true, x, y)
end

function sim.coopKey(key)
    local coop = sim.coop
    if love.update == love.gameover then
        if key == "return" or key == "kpenter" then
            Online.send("lobby")
            Online.lobby()
        elseif key == "escape" then
            Online.leave()
        end
    elseif love.update == love.paused then
        sim.pausedKey(key)
    elseif love.update == love.upgrade then
        if coop.shown and not coop.sent then choose(rewardPicker.keypressed(key)) end
    elseif love.update == love.shop then
        if not coop.sent then buy(Shop.keypressed(key)) end
    elseif love.update == love.gameplay then
        if BossEntrance.active() or sim.warden.speaking() or sim.stalker.speaking() or sim.twins.speaking() then
            if key == "space" or key == "return" or key == "kpenter" then Controls.press("skip") end
        elseif key == "escape" or key == "e" then
            Controls.press("pause")
            sim.pauseKind = key == "escape" and "menu" or "character"   -- which screen to open
        else
            local castKeys = sim.castKeys()
            if castKeys[key] then Controls.press("cast", castKeys[key]) end
            if key == "lshift" or key == "rshift" then Controls.press("shift") end
        end
    end
end

function sim.coopClick(x, y, button)
    local coop = sim.coop
    if love.update == love.upgrade then
        if coop.shown and not coop.sent then choose(rewardPicker.mousepressed(x, y, button)) end
    elseif love.update == love.shop then
        if not coop.sent then buy(Shop.mousepressed(x, y, button)) end
    elseif love.update == love.paused then
        if button == 1 then sim.pausedClick(x, y) end
    elseif love.update == love.gameplay then
        if not sim.openWheel(button) then Controls.press("click", button) end
    end
end

-- The Wizard's right button opens the element wheel at the mouse (spells.lua). Returns
-- whether it did.
function sim.openWheel(button)
    if button ~= 2 or not Spells.equipped() then return false end
    Spells.openWheel(love.mouse.getPosition())
    return true
end

-- Lets go of the element wheel: the element pointed to is taken in the next step, or with
-- `cancel` (the fight stopped) nothing is
function sim.closeWheel(cancel)
    if not Spells.wheelOpen() then return end
    local mx, my = love.mouse.getPosition()
    local index = Spells.closeWheel(not cancel and mx, my)
    if index and not Replay.playing then Controls.press("element", index) end
end

function love.load(args)
    Screen.setup()     -- first, so everything after sees an 800x600 screen
    narrator = require 'libraries/narrator'
 
    math.randomseed(os.time())
 
    -- Names the save folder, so it doesn't depend on what the game folder is called
    love.filesystem.setIdentity("SiliconSorcery")
    Music.load()
    Records.load()
 
 
    -- Get the screen dimensions so we know where to spawn things
    screenWidth = love.graphics.getWidth()
    screenHeight = love.graphics.getHeight()
 
    -- Set custom cursor
    love.mouse.setCursor(love.mouse.getSystemCursor("hand"))     -- a pointing hand; the fingertip aims
 
    Skins.load()

    -- Keys match the skill pool names ("Wizard", "Cybernetic", "Warrior") and "starter"
    playerSprites = Skins.sprites()     -- whichever skins are picked

    cyborgImage, cyborgAnimation = loadSheet("sprites/cyborg.png", 0.2)
    Monsters.load()
    sim.slimes.load()
 
    fireballImage, fireballAnimation, fireballW, fireballH = loadFireball("sprites/fireball.png", 0.1)
    arrowImage, arrowAnimation, arrowW, arrowH = loadFireball("sprites/arrow.png", 0.1)
    orbImage, orbAnimation, orbW, orbH = loadFireball("sprites/orb.png", 0.15)
    giantFireballImage, giantFireballAnimation, giantFireballW, giantFireballH = loadFireball("sprites/giant_fireball.png", 0.1)
    bigHurtyImage, bigHurtyAnimation, bigHurtyW, bigHurtyH = loadThreeFrameSheet("sprites/big_hurty.png", 0.1)
    background = love.graphics.newImage("sprites/background.png")
    Pickups.load()
 
    defaultFont = love.graphics.getFont()
    menuFont = love.graphics.newFont(24)
    hudFont = love.graphics.newFont(24)
    statusFont = love.graphics.newFont(16)  -- small enough to stay left of the boss's health bar
    damageFont = love.graphics.newFont(14)
    playerDamageFont = love.graphics.newFont(24)
    tutorialFont = love.graphics.newFont(14)
 
    narrator:init()
    sim.knock = require 'knock'
    Warrior.setup({ damageEnemy = damageEnemy, getDamage = getDamage })
    Dwarf.setup({ damageEnemy = damageEnemy, getDamage = getDamage })
    sim.guardian.setup({ damageEnemy = damageEnemy, getDamage = getDamage, armor = sim.armor })
    Brawler.setup({ damageEnemy = damageEnemy, getDamage = getDamage })
    Bow.setup({ damageEnemy = damageEnemy, getDamage = getDamage })
    sim.traps.setup({ damageEnemy = damageEnemy, getDamage = getDamage })
    Spells.setup({ damageEnemy = damageEnemy, getDamage = getDamage,
                   attackAnim = function() Anim.attack(player) end })
    Cyber.setup({ damageEnemy = damageEnemy, getDamage = getDamage, mark = Gun.mark, lob = Gun.lobTurret })
    Sorcery.setup({ damageEnemy = damageEnemy, getDamage = getDamage })
    Gun.setup({ damageEnemy = damageEnemy, getDamage = getDamage, shoot = gunShot })
    Enemies.setup({ hurtPlayer = hurtPlayer, getDistance = getDistance })
    Golems.setup({ damageEnemy = damageEnemy, getDistance = getDistance, getPower = getPower, getDamage = getDamage })
    Priest.setup({ damageEnemy = damageEnemy, getDamage = getDamage })
    World.localHero = function() return sim.coop and sim.coop.localIndex or 1 end
    World.heroWeight = function()
        -- with the round won, thorns give way at a touch
        if sim.walking or Portal.isOpen() or (toSpawn <= 0 and #enemies == 0 and Desert.pending() == 0 and sim.twins.pending() == 0) then
            return C.THORN_SHATTER
        end
        return math.max(1, math.max(getPower("attack"), getPower("magic")) / C.THORN_TOUGHNESS_POWER)
    end
    sim.horde = require 'horde'
    sim.warden = require 'warden'
    sim.warden.setup({ spawnEnemy = Enemies.spawn, room = Enemies.room, hurt = hurtPlayer,
        hush = function() Heroes.standing(function() Bow.cancel() Spells.cancel() end) end })
    sim.twins = require 'twins'
    sim.stalker = require 'stalker'
    sim.stalker.setup({ spawnEnemy = Enemies.spawn, hurt = hurtPlayer,
        hush = function() Heroes.standing(function() Bow.cancel() Spells.cancel() end) end })
    sim.hurtPlayer = hurtPlayer
    sim.twins.setup({ spawnEnemy = Enemies.spawn, hurt = hurtPlayer,
        hush = function() Heroes.standing(function() Bow.cancel() Spells.cancel() end) end })
    Boss.setup({ spawnEnemy = Enemies.spawn, throwBoulder = Enemies.throwBoulder, room = Enemies.room })
    Desert.setup({ hurtPlayer = hurtPlayer })
    Foes.setup({ hurtPlayer = hurtPlayer })
    World.setup({ golems = Golems.list })
    Vampire.setup({ spawnEnemy = Enemies.spawn, showHeal = function(x, y, amount)
        table.insert(damageNumbers, { x = x, y = y, text = "+" .. math.floor(amount), stat = "heal", timer = 0 })
    end })
 
    resetGame()
 
    -- started with --dev: play-testing tools, and nothing is recorded
    if Dev.setup(args, { resetGame = resetGame, startRound = startRound, pickUpgrades = pickUpgrades,
                         pickNewSkills = pickNewSkills,
                         pickStartingSkills = pickStartingSkills, pickMasteries = pickMasteries }) then
        Menu.setDev(true)
        Records.disabled = true
        -- god mode: whatever a frame took away is given back before anything checks for death
        local play = love.gameplay
        love.gameplay = function(dt)
            local before = player.hp
            play(dt)
            if Dev.god then player.hp = math.max(player.hp, before) end
        end
    end
 
    openMenu()

    Online.setup({
        startCoop = sim.startCoop,
        coop = function() return sim.coop end,
        message = sim.coopMessage,
        partnerLeft = sim.partnerLeft,
        openMenu = function()
            if sim.coop then resetGame() end
            openMenu()
        end,
        show = function()
            sim.coop = nil
            love.update = love.online
        end,
    })

    -- --partner [class]: a computer-played second hero joins every run, to try out co-op
    for i, a in ipairs(args or {}) do
        if a == "--partner" then
            sim.partnerClass = args[i + 1] and Classes.get(args[i + 1]) and args[i + 1] or "any"
        end
    end

    -- started with --record or --replay (see replay.lua)
    Replay.setup(args)
    if Replay.playing then sim.startReplay() end
end
 
--Resets everything that changes during a run
-- The parts that keep something about each hero (see heroes.lua)
for _, part in ipairs({ Warrior, Brawler, Bow, sim.traps, Spells, Gun, Cyber, Golems, Sorcery, Priest, Dwarf, sim.guardian, Arenas, Foes }) do
    Heroes.register(part)
end
Heroes.register({
    export = function() return { arrowPatches, shootTimer, ignoreDash, strikes, playerSprites } end,
    import = function(s) arrowPatches, shootTimer, ignoreDash, strikes, playerSprites = s[1], s[2], s[3], s[4], s[5] end,
    fresh = function() return { {}, 0, false, {}, playerSprites } end,
})
Heroes.register(Controls)
Heroes.register({
    export = function() return { pendingRewards, shopOffer, shopReturn, reallocRemoved, sim.heroMenu } end,
    import = function(s)
        pendingRewards, shopOffer, shopReturn, reallocRemoved, sim.heroMenu = s[1], s[2], s[3], s[4], s[5]
    end,
    fresh = function() return { {}, nil, false, nil, nil } end,
})

-- Counts toward the co-op Accomplishments of whoever is at this computer: online only,
-- not on dev runs, and only while the partner is still there
function sim.coopCount(what)
    if sim.coop and sim.recordsWere == false and Heroes.partnered() then
        Records[what](Heroes.get(sim.coop.localIndex).class.id)
    end
end

-- Puts every hero in the round's area. One who walked there stays put; the others are
-- brought to them, or all start at the way in.
function sim.gatherHeroes(newMap)
    local there
    for n = 1, Heroes.count() do
        local hero = Heroes.get(n)
        if not newMap and hero.x > World.left + 60 and hero.x < World.right then there = there or hero end
    end
    local x, y = World.start(round)
    for n = 1, Heroes.count() do
        local hero = Heroes.get(n)
        local inside = not newMap and hero.x > World.left + 60 and hero.x < World.right
        if not inside then
            hero.x = (there and there.x or x) + (n - 1) * (there and 30 or 60)
            hero.y = there and there.y or y
        end
    end
end

-- A second hero, of this class
function sim.addHero(classId, skins)
    local n = Heroes.add(sim.newPlayer())
    Heroes.use(n)
    playerSprites = Skins.sprites(skins)
    Classes.apply(player, classId)
    player.x = player.x + 60
    Heroes.use(1)
    if sim.recordsWere == nil then
        sim.recordsWere, Records.disabled = Records.disabled == true, true    -- solo records are for playing alone
    end
end

-- Until both choose at once (Part D), a partner's rewards are picked for them
function sim.partnerRewards(rewards)
    local function any(choices)
        if #choices > 0 then choices[math.random(#choices)].apply() end
    end
    for n = 2, Heroes.count() do
        Heroes.use(n)
        for _, reward in ipairs(rewards) do
            if reward == "start_skill" then any(pickStartingSkills())
            elseif reward == "minor" then any(pickUpgrades(3))
            elseif reward == "relic" then Relics.grant(player, Relics.rollRandom(player))
            elseif reward == "mastery" then any(pickMasteries())
            end
        end
        Heroes.use(1)
    end
end

-- A hero as they are before choosing a class
function sim.newPlayer()
    return {
        x = screenWidth / 2,
        y = screenHeight / 2,
        rotation = 0,
        speed = 200,
        radius = 16,
        hp = 150,                   -- current HP
        maxHp = 150,
        regen = 0,                  -- HP per second
        mana = 100,                 -- current mana
        maxMana = 100,              -- set by the class
        manaRegen = 5,              -- mana per second; set by the class
        defense = 0,                -- armor: hits deal 100 / (100 + armor) of their damage
        attackPower = 0,             -- physical power from upgrades, added to physical hits' base damage
        magicPower = 0,              -- magic power from upgrades, added to magic hits' base damage
        -- increased damage from boons ("all") and relics (by tag); see Skills.increasedDamage
        increasedDamage = { all = 0, magic = 0, physical = 0, projectile = 0, melee = 0, ranged = 0 },
        increasedMoveSpeed = 0,     -- from boons, relics and Overclocked Servos (see Stats.moveSpeed)
        damageReduction = 0,        -- 0 = 0% damage reduction
        attackSpeed = 1.0,          -- 1 plus increased attack speed from boons and relics (see Stats.attackSpeed)
        castSpeed = 1.0,             -- 1.0 = 100% cast speed; 2.0 casts spells twice as often
        spellDamage = 0,            -- increased damage of "spell" tagged hits (the drawn spells), from gear (0.2 = 20%)
 
        hitFlashTimer = 0,          -- Time left for hit flash effect
        invulnTimer = 0,            -- Time left before player can be hit again (after taking damage)
        screenFlashTimer = 0,       -- time left on the red screen flash from a hit
        screenFlashStrength = 1,    -- stronger at critical health
        --Upgrade variables
        skills = {},                -- learned skills, in order (see skills.lua)
        relics = {},                -- names of relics taken
        ownedRelics = {},           -- relic ids already taken, so none is given twice
        scrapCount = 0,             -- Ancient Scrap, the relic that does nothing
        extraLife = false,          -- bought in the shop, used up when you would die
        relicBonus = Relics.newBonus(),
        -- Celestial Cloak
        cloakActive = false,
        cloakAuraTimer = 0,
        riftStacks = 0,         -- Unstable Rift: Portal Jump's stacks...
        riftTimer = 0,          -- ...and the seconds left on them
        cloakExpiring = false,      -- true once the player has been hit while it was active
        cloakExpireTimer = 0,
        -- Arcane Orbit
        hasOrbit = false,
        orbitAngle = 0,
        orbitHits = {},   -- one table per orb, filled as the orbs appear
        -- Reinforced Bullets and Juggernaut: share of armor added to physical power
        armorPowerPct = 0,
        -- Portal Jump
        portalBuffTimer = 0,
        -- Immolate
        immolateTimer = 0,
        immolateOn = false,     -- toggled by casting it
        -- Soul Siphon: one remaining-time entry per active +magic power stack
        soulTimers = {},
        startingSkill = nil,        -- id of the skill picked at the start of the run
        -- Warrior
        warCryTimer = 0,
        whirlwindTimer = 0,
        whirlwindTick = 0,
        swingCount = 0,         -- the sword combo's last swing, 1 to 3
        swingIdle = 0,          -- seconds since the last swing
        swingHeld = false,      -- left click held on since the last swing, carrying the combo on
        swingQueued = false,    -- clicked, to swing as soon as it can
        cleaveCount = 0,        -- for Cleaving Wave
        -- Brawler
        overdriveTimer = 0,
        punchCount = 0,         -- the punch combo's last blow, 1 to 5
        punchIdle = 0,          -- seconds since it
        punchHeld = false,      -- left click held on since, carrying the combo on
        punchQueued = false,    -- clicked, waiting for the last punch to finish
        platingTimer = 0,
        breakerStacks = {},     -- Armor Breaker: seconds left on each armor stack
        platingPending = false, -- Reactive Plating bursts on the next update
        smashCharge = 0,        -- Final Smash meter, 0 to 1
        killHeal = 0,           -- Bloodthirst
        lifesteal = 0,          -- share of damage dealt leeched back as health
        critChance = 0,         -- chance a hit is a critical strike; past 1 does nothing
        critDamage = 0,         -- added to the crit bonus, from gear (0.05: a crit deals 5% more again)
        recovering = {},        -- Second Wind: { left, rate } heals still coming (see guardian.lua)
        deferred = {},          -- Shrug It Off: { left, rate } damage still to be taken
        barriers = {},          -- layers of barrier, which take damage before health (see barrier.lua)
        blockChance = 0,        -- chance a hit on you is blocked, taken with 150% armor (see Stats.blockChance)
        gold = 0,               -- scrap from slain monsters, spent in the shop
        slime = 0,              -- from the forest's slimes, spent on spells (see spellbook.lua)
        loot = {},              -- materials from slain monsters, by id (see loot.lua)
        rageCharge = 0,         -- Warrior's Rage (see warrior.lua)
        rageTime = 0,
        rageDuration = 0,
        rageKills = 0,          -- monsters killed during this Rage
        smokeTimer = 0,         -- Smoke Bomb: seconds left untargetable
        smokeUsed = false,      -- ...set off already this round
        blessingTimer = 0,      -- Priest's Holy Blessing: seconds left
        rageLockout = 0,
        rageAge = 0,
 
        -- Dash variables
        dashForce = 1200,    -- dash speed in pixels per second
        dashCooldown = 0,    -- timer until the next dash
        dashDelay = 1.0,     -- seconds between dashes
        dashing = false,     -- true while a dash is in progress
        dashDirX = 0,
        dashDirY = 0,
        dashRemaining = 0,   -- distance left to travel
 
        spriteKey = "starter",  -- which entry of playerSprites to draw
        weapon = "wand",      -- wand, gun or sword; set by the class, and a skill may change it
        startWeapon = "wand", -- the class's weapon, shown at the root of the skill tree
 
        status = Levels.newStatus(),  -- poison, burn, shock, freeze and slow
        class = Classes.byId.wizard,  -- replaced by the intro choice
    }
end

function resetGame()
    sim.coop, sim.heroMenu, Portal.together = nil, nil, nil
    Replay.finish()
    narrator:close()        -- a dialog left open on the way out mustn't cover the new run
    Controls.clear()
    sim.accumulator = 0
    sim.walking = false
    -- Set up the player
    player = sim.newPlayer()
    Heroes.setup(player)
    enemies = {}
    -- The run's forest stands ready for the screens before round 1, with the hero already
    -- where it begins. The same seed grows the same forest.
    sim.seed = os.time() % 1000000 * 1000 + math.floor(love.timer.getTime() * 1000) % 1000
    Forest.setSeed(sim.seed)
    Arenas.reset(1)
    player.x, player.y = World.start(1)
    if sim.recordsWere ~= nil then      -- a run with a partner didn't count
        Records.disabled, sim.recordsWere = sim.recordsWere, nil
    end
 
    -- Lists to keep track of all active objects on screen
    enemies = {}
    bullets = {}
    strikes = {}
    damageNumbers = {}
    blasts = {}
    arrowPatches = {}
    enemyShots = {}
    boulders = {}
    Effects.reset()
    Golems.reset()
    Priest.reset()
    Gold.reset()
    sim.slimes.reset()
    Loot.reset()
    Cyber.reset()
    Gun.reset()
    Sorcery.reset()
    Desert.reset()
    Foes.reset()
    spawnQueue = {}
    levelQueue = {}             -- the level of each enemy still to spawn
    healthDrops = {}
 
    -- Timers for enemies
    enemySpawnTimer = 0
 
    -- Round progress; startRound() moves to round 1 when the intro closes
    round = 0
    waveSize = 0
    toSpawn = 0                 -- enemies of this wave that haven't appeared yet
    pendingRewards = {}
    shopOffer, shopReturn = nil, false
 
    shootTimer = 0
 
    score = 0
    Records.save()              -- anything from a run being left part way
    Records.newRun()
    pendingUpgrade = nil
    ignoreDash = false
    replayIntro = false         -- set by the menu's "Replay story"
    pickingClass = false        -- the class tiles are up
    pickingReward = false       -- the reward tiles are up
    pauseTab = "stats"
    pauseSelected = 1           -- highlighted pause screen button
    runPaused = false
    Dev.reset()
    Music.rewind()        -- a new run starts the track from the beginning
end
 
--
-- Update states --------------------------------------------------------------
--
 
function startGame()
    resetGame()
    love.update = love.introDialogue
end
 
function love.menu(dt)
    -- Menu input is handled in love.keypressed
end
 
function love.mapeditor(dt)
    -- Map editor input is handled in love.keypressed and the mouse callbacks
end

function love.mousereleased(x, y, button)
    if love.update == love.mapeditor then MapEditor.mousereleased(x, y, button) end
    if button == 2 and Spells.wheelOpen() then
        if sim.coop then sim.asLocal(sim.closeWheel) else sim.closeWheel() end
    end
    if love.update == love.paused and button == 1 and not Replay.playing then
        if sim.coop then sim.asLocal(sim.inventoryMouse, false, x, y) else sim.inventoryMouse(false, x, y) end
    end
end

-- The mouse pressed (or let go, `pressed` false) on the pause screen: picks up, drags and
-- drops gear on the Inventory tab. Played alone a move is made at once, while paused, and
-- noted with the controls so a replay makes it too; online it is made in the next step,
-- on both computers.
function sim.inventoryMouse(pressed, x, y)
    local Inventory = require('inventory')
    if sim.gameMenu or pauseTab ~= "inventory" then
        Inventory.cancel()
        return
    end
    local boxX, boxY = (screenWidth - 760) / 2, (screenHeight - 580) / 2
    local act = pressed and Inventory.press or Inventory.release
    for _, code in ipairs(act(player, boxX, boxY + 62, x, y, sim.coop ~= nil) or {}) do
        Controls.press("gear", code)
    end
end

function love.wheelmoved(x, y)
    if love.update == love.mapeditor then MapEditor.wheelmoved(x, y) end
end

function love.devmenu(dt)
    -- Dev menu input is handled in love.keypressed
end

function love.skins(dt)
    Skins.update(dt)
end

function love.records(dt)
    -- Accomplishments input is handled in love.keypressed
end
 
-- Closing the game mid-run still keeps that run's kills
function love.quit()
    Online.quit()
    Replay.save()
    Records.save()
end
 
-- The Host / Join screen (see online.lua)
function love.online(dt)
    Online.update(dt)           -- the castle, once connected
end

function love.textinput(typed)
    if love.update == love.online then Online.textinput(typed) end
end

function love.tutorial(dt)
    -- Tutorial input is handled in love.keypressed
end
 
function love.gameover(dt)
    -- Game over input is handled in love.keypressed
end
 
function love.paused(dt)
    if sim.coop then sim.coopUpdate(dt) end
    -- Paused input is handled in love.keypressed
end
 
function love.introDialogue(dt)
    local skipStory = hasSeenIntro() and not replayIntro
    if not narrator:isOpen() then
        narrator:startScript("intro", {
            hideOptions = true,     -- shown as class tiles instead
            -- nil makes the narrator read the full intro.ink
            content = skipStory and buildStartChoiceScript() or nil,
            observe = {
                origin = function(value)
                    Classes.apply(player, value)
                end,
            },
        })
    end
    narrator:update(dt)
 
    -- with no story to read first, go straight to the tiles
    if skipStory and not pickingClass and narrator:choiceState() then openClassTiles() end
    if pickingClass then pickClass(Castle.update(dt)) end    -- the summoning ends by itself
end
 
-- The screen between rounds
function love.transition(dt)
    if sim.coop then return sim.coopUpdate(dt) end
    if Replay.playing then Portal.skip() end     -- the key press that did isn't recorded
    if Portal.update(dt) then
        ignoreDash = true       -- the Space that skipped it shouldn't also dash
        startRound()
        love.update = love.gameplay
    end
end

-- The shop: input is handled in love.keypressed and love.mousepressed
function love.shop(dt)
    if sim.coop then return sim.coopUpdate(dt) end
    if Replay.playing then sim.playShop(dt) end
end

function love.upgrade(dt)
    if sim.coop then return sim.coopUpdate(dt) end
    -- Input is handled in love.keypressed
    narrator:update(dt)
    if Replay.playing then sim.playChoice(dt) end
end
 
-- Once no boss is left, standing or still to come, everything else goes with it.
-- They don't count as kills and leave no potions.
local function dismissEscorts()
    bossSlain = false
    for _, e in ipairs(enemies) do
        if e.kind == "boss" then return end
    end
    for _, kind in ipairs(spawnQueue) do
        if kind == "boss" then return end
    end
    for _, e in ipairs(enemies) do Effects.death(e) end
    enemies, spawnQueue, levelQueue = {}, {}, {}
    toSpawn = 0
    enemyShots, boulders = {}, {}
    Desert.reset()
    Foes.reset()
end

-- The Extra Life bought in the shop: get back up where you fell, once
local function useExtraLife()
    player.extraLife = false
    player.hp = player.maxHp * C.EXTRA_LIFE_HP_PCT
    player.status = Levels.newStatus()      -- poison and burn would only finish you off again
    player.lastHurtBy = nil
    player.invulnTimer = C.EXTRA_LIFE_INVULN_TIME
    enemyShots, boulders = {}, {}
    Desert.reset()
    Foes.reset()
    table.insert(blasts, { x = player.x, y = player.y, radius = 90,
                           timer = C.PORTAL_BLAST_TIME, color = { 1, 0.85, 0.4 } })
    table.insert(damageNumbers, { x = player.x, y = player.y - 50, text = "Revived!", stat = "heal", timer = 0 })
    Sfx.play("level")
end

-- The game's state in a few characters, to tell whether two games have parted
function sim.checksum()
    local parts = {}
    local function add(...)
        for i = 1, select("#", ...) do
            local v = select(i, ...)
            table.insert(parts, type(v) == "number" and string.format("%.17g", v) or tostring(v))
        end
    end
    add(player.x, player.y, player.hp, player.mana, player.gold, round, score, toSpawn,
        #bullets, #enemyShots, #boulders, #healthDrops, shootTimer, Loot.signature(player))
    for _, e in ipairs(enemies) do add(e.kind, e.x, e.y, e.enemy_hp) end
    for _, golem in ipairs(Golems.list()) do add(golem.x, golem.y, golem.hp) end
    for n = 2, Heroes.count() do
        local hero = Heroes.get(n)
        add(hero.x, hero.y, hero.hp, hero.mana, hero.gold, hero.down, Loot.signature(hero))
    end
    return love.data.encode("string", "hex", love.data.hash("md5", table.concat(parts, " ")))
end

function sim.applyEvent(name, number)
    if name == "slots" then
        sim.setSlots(number)
    elseif name == "spellbook" then         -- crafting or levelling a spell (a repeat costs nothing)
        Spells.applyCode(number)
    elseif name == "element" then           -- the Wizard's element, from the wheel
        Spells.setElement(number)
    elseif name == "gear" then              -- equipping or taking off
        -- played alone it was done at the click, while paused; a replay and a game
        -- online do it here
        if sim.coop or Replay.playing then require('gear').applyCode(player, number) end
    elseif name == "cancel" then            -- pausing lets go of a drawn string or held trigger
        Bow.cancel()
        Spells.cancel()
        Gun.cancel()
    elseif name == "resume" then
        ignoreDash = true
    elseif name == "skip" then
        BossEntrance.skip()
        sim.warden.dismiss()
        sim.stalker.dismiss()
        sim.twins.dismiss()
    elseif sim.warden.speaking() or sim.stalker.speaking() or sim.twins.speaking() then
        if name == "click" then
            sim.warden.dismiss()
            sim.stalker.dismiss()
            sim.twins.dismiss()
        end
    elseif BossEntrance.active() then
        if name == "click" then BossEntrance.skip() end
    elseif name == "cast" then
        castSlot(number)
    elseif name == "shift" then         -- each does nothing for other classes
        Warrior.activateRage()
        Brawler.press()
    elseif name == "click" then
        if leftShoots() then            -- left shoots, right casts the first skill
            if number == 1 then
                if Bow.equipped() then Bow.press() elseif Gun.equipped() then Gun.press("gun")
                else Warrior.press() Brawler.queue() Spells.press() Dwarf.press() sim.guardian.press() end    -- each takes its own
            elseif number == 2 then
                if Gun.equipped() then Gun.press("launcher")        -- the Gunslinger's launcher
                elseif Spells.equipped() then   -- the Wizard's right button is the element wheel
                else castSlot(1) end
            end
        elseif number == 1 or number == 2 then
            castSlot(number)
        end
    end
end

-- While a boss is arriving the fight waits: the player can walk, and nothing else
-- moves, attacks or counts down
local function walkDuringEntrance(dt)
    playerSprites[player.spriteKey].animation:update(dt)
    player.invulnTimer = math.max(player.invulnTimer, 0.5)
    player.screenFlashTimer, player.hitFlashTimer = 0, 0
    player.dashing = false
    ignoreDash = true           -- the key that skips it shouldn't also dash

    local moveX, moveY = 0, 0
    if Controls.down("up") then moveY = moveY - 1 end
    if Controls.down("down") then moveY = moveY + 1 end
    if Controls.down("left") then moveX = moveX - 1 end
    if Controls.down("right") then moveX = moveX + 1 end
    local length = math.sqrt(moveX^2 + moveY^2)
    if length > 0 then moveX, moveY = moveX / length, moveY / length end
    local speed = Levels.moveSpeed(player.status, Stats.moveSpeed(player))
    local velocityX, velocityY = Arenas.velocity(player, moveX, moveY, speed, dt)
    player.x, player.y = World.clamp(player.x + velocityX * dt, player.y + velocityY * dt, player.radius)

    local mouseX, mouseY = Controls.aim()
    player.rotation = math.atan2(mouseY - player.y, mouseX - player.x)
    Anim.update(player, dt, mouseX)
end

local function watchEntrance(dt)
    Heroes.standing(function() walkDuringEntrance(dt) end)
    World.settle()
    updateBlasts(dt)
    updateDamageNumbers(dt)

    if BossEntrance.update(dt) then
        if BossEntrance.waking() then   -- the scene is over: its minions follow
            sim.warden.arise()
            sim.stalker.arise()
            sim.twins.arise()
            enemySpawnTimer = 0
            return
        end
        -- it has landed: the real boss takes its place
        local x, y, level = BossEntrance.landing()
        table.remove(spawnQueue)
        table.remove(levelQueue)
        toSpawn = toSpawn - 1
        Enemies.spawn("boss", x, y, level)
        enemySpawnTimer = 0             -- its escorts follow as usual
    end
end

-- Everything skills leave running, in this order. Apart from stepGame because one
-- function may only reach 60 outside names.
function sim.updateSkillEffects(dt)
    updateStatus(dt)
    updateCharges(dt)
    updateBacklash()
    Skills.update(player, dt)
    updateCloak(dt)
    updateImmolate(dt)
    updateOrbit(dt)
    updateStrikes(dt)
    updateBurns(dt)
    checkSiphon()
    Sorcery.update(dt)
    updateArrowPatches(dt)
    Bow.updateRain(dt)
    sim.traps.update(dt)
    Spells.updateShown(dt)
    Warrior.update(dt)
    Dwarf.update(dt)
    sim.guardian.update(dt)
    Brawler.update(dt)
    Cyber.update(dt)
end

-- One hero's timers, and everything their skills leave running
function sim.heroTimers(dt)
    if not Levels.frozen(player.status) then
        playerSprites[player.spriteKey].animation:update(dt)
    end
    -- Update the hit flash timer
    if player.hitFlashTimer > 0 then
        player.hitFlashTimer = player.hitFlashTimer - dt
    end
 
    if player.screenFlashTimer > 0 then
        player.screenFlashTimer = player.screenFlashTimer - dt
    end
 
    -- Update the invulnerability timer
    if player.invulnTimer > 0 then
        player.invulnTimer = player.invulnTimer - dt
    end
    if player.smokeTimer > 0 then player.smokeTimer = math.max(0, player.smokeTimer - dt) end
 
    Arenas.update(dt, player)
    sim.updateSkillEffects(dt)
end

-- One hero's regeneration, aim, walk and dash
function sim.heroMove(dt)
    if player.portalBuffTimer > 0 then player.portalBuffTimer = player.portalBuffTimer - dt end
    if player.riftTimer > 0 then                    -- Unstable Rift: the stacks run out together
        player.riftTimer = player.riftTimer - dt
        if player.riftTimer <= 0 then player.riftStacks = 0 end
    end

    -- Health regeneration, but none while a portal waits, or standing about would heal fully
    if player.regen > 0 and not Portal.isOpen() and not sim.walking then
        Stats.heal(player, player.regen * dt)
    end
    if Golems.regenPct() > 0 and not Portal.isOpen() and not sim.walking and player.hp > 0 then     -- Water Golem
        Stats.heal(player, player.maxHp * Golems.regenPct() * dt)
    end
    if Priest.regen() > 0 and not Portal.isOpen() and not sim.walking and player.hp > 0 then         -- Sanctity
        Stats.heal(player, Priest.regen() * dt)
    end
 
    -- Keep track of player rotation based on mouse position
    local mouseX, mouseY = Controls.aim()
    player.rotation = math.atan2(mouseY - player.y, mouseX - player.x)
 
    -- Player movement
    local moveX, moveY = 0, 0
    if Controls.down("up") then moveY = moveY - 1 end
    if Controls.down("down") then moveY = moveY + 1 end
    if Controls.down("left") then moveX = moveX - 1 end
    if Controls.down("right") then moveX = moveX + 1 end
 
    local moveLength = math.sqrt(moveX^2 + moveY^2)
    if moveLength > 0 then
        moveX = moveX / moveLength
        moveY = moveY / moveLength
    end
    if (player.plunge or 0) > 0 or player.hop then moveX, moveY = 0, 0 end       -- into water, or out
 
    -- 0 while frozen, a crawl while slowed afterwards
    -- the map can slow the walk (quicksand) or make it slide (ice)
    local moveSpeed = Levels.moveSpeed(player.status, Stats.moveSpeed(player))
    local velocityX, velocityY = Arenas.velocity(player, moveX, moveY, moveSpeed * sim.twins.sinkSpeed(player), dt)
    -- rooted while Final Smash builds, or holding Stillwater Counter; the Dwarf's leap
    -- carries him itself
    local snared = (player.rootTime or 0) > 0           -- one of the Stalker's snares
    if Brawler.charging() or Sorcery.rooted() or Dwarf.leaping() or snared then velocityX, velocityY = 0, 0 end
    player.x = player.x + velocityX * dt
    player.y = player.y + velocityY * dt
    if sim.knock.slide(player, dt) then
        player.x, player.y = World.clamp(player.x, player.y, player.radius)
    end
 
    -- Dash toward the mouse, stopping at the cursor if it's closer than the max distance
    if player.dashCooldown > 0 then
        player.dashCooldown = player.dashCooldown - dt
    end
    if not Controls.down("dash") then
        ignoreDash = false
    elseif Spells.charging() then
        ignoreDash = true       -- no dashing mid-charge, nor straight after with the key still down
    end
 
    if Controls.down("dash") and not ignoreDash and (player.plunge or 0) <= 0 and not player.hop
        and not Levels.frozen(player.status) and not Brawler.charging() and not Sorcery.rooted()
        and not Dwarf.leaping() and not snared
        and not player.dashing and player.dashCooldown <= 0 then
        local dx, dy = mouseX - player.x, mouseY - player.y
        local dist = math.sqrt(dx * dx + dy * dy)
 
        if dist > 1 then  -- ignore the dash if the cursor is right on top of the player
            local travel = math.min(dist, C.MAX_DASH_DISTANCE)
            player.dashing = true
            Brawler.dashStart()
            player.dashDirX = dx / dist
            player.dashDirY = dy / dist
            Effects.dashStart(player, player.dashDirX, player.dashDirY)
            player.dashRemaining = travel
            player.dashCooldown = Skills.dashCooldown(player)
        end
    end
 
    if player.dashing then
        local step = math.min(player.dashForce * dt, player.dashRemaining)
        player.x = player.x + player.dashDirX * step
        player.y = player.y + player.dashDirY * step
        player.dashRemaining = player.dashRemaining - step
        if player.weapon == "fists" then Brawler.dashStrike() end
        Effects.dashTrail(player)
 
        if player.dashRemaining <= 0 then
            player.dashing = false
            --with Rapid-fire Boots, fire bullets at the closest enemy after dashing
            if hasSkill("rapid_boots") then
                fireBulletVolley()
            end
        end
    end
 
    -- Keep player on the map
    player.x, player.y = World.clamp(player.x, player.y, player.radius)

    -- how they are walking, for grunts that cut them off
    player.walkX, player.walkY = moveX * moveSpeed, moveY * moveSpeed
end

-- Thorns prick a hero who is up against them and throw them back, but not once the way
-- onward is open
function sim.thorns(dt)
    player.thornTimer = math.max(0, (player.thornTimer or 0) - dt)
    if player.thornTimer > 0 or player.invulnTimer > 0 or Portal.isOpen() then return end
    local awayX, awayY = World.pricked(player, C.THORN_REACH)
    if not awayX then return end
    player.thornTimer = C.THORN_INTERVAL
    sim.knock.shove(player, player.x - awayX, player.y - awayY, C.THORN_KNOCKBACK)
    player.dashing = false          -- a dash into them ends there
    player.lastHurtBy = nil         -- no monster's doing
    sim.hurtPlayer(C.THORN_DAMAGE, 1)
end

-- One hero's golems, beams and attacks
function sim.heroAttacks(dt)
    local mouseX, mouseY = Controls.aim()
    Golems.update(dt, mouseX, mouseY)      -- the Golemancer's small golems are her attack
    Priest.update(dt, mouseX, mouseY)      -- the scepter does its own attacking, on what the cursor is on
 
    -- Automatic shots toward the mouse
    shootTimer = shootTimer + dt
    local interval = C.BASE_SHOOT_RATE / Stats.attackSpeed(player)
    Bow.update(dt, looseArrows)            -- the bow looses its own arrows, on clicks
    Spells.update(dt, Sorcery.rooted())    -- ...and the Wizard's drawn spells
    Gun.update(dt, mouseX, mouseY)         -- ...and so do the Gunslinger's weapons
    if Warrior.equipped()                  -- ...and the sword swings on left click
        and Warrior.attack(Controls.down("fire"), math.atan2(mouseY - player.y, mouseX - player.x), Sorcery.rooted()) then
        Anim.attack(player)
    end
    if Brawler.equipped()                  -- ...as do the Brawler's fists
        and Brawler.attack(Controls.down("fire"), math.atan2(mouseY - player.y, mouseX - player.x), Sorcery.rooted()) then
        Anim.attack(player)
    end
    if Dwarf.equipped()                    -- ...and the hammer
        and Dwarf.attack(Controls.down("fire"), math.atan2(mouseY - player.y, mouseX - player.x),
            math.sqrt((mouseX - player.x)^2 + (mouseY - player.y)^2), Sorcery.rooted()) then
        Anim.attack(player)
    end
    if sim.guardian.equipped()                 -- ...and the shield bashes
        and sim.guardian.attack(Controls.down("fire"), math.atan2(mouseY - player.y, mouseX - player.x), Sorcery.rooted()) then
        Anim.attack(player)
    end
    if not leftShoots() and shootTimer >= interval and not Levels.frozen(player.status)
        and not Brawler.charging() and not Sorcery.rooted() and player.weapon ~= "scepter"
        and player.weapon ~= "focus" then      -- the Golemancer attacks only through her golems
        shootTimer = 0
 
        local aimAngle = math.atan2(mouseY - player.y, mouseX - player.x)
        Anim.attack(player)
        fireVolley(aimAngle, 1)
    end
end

-- A fallen hero gets up once their partner has stood by them long enough. Stepping
-- away drains what was built up.
function sim.updateRevives(dt)
    for n = 1, Heroes.count() do
        local fallen = Heroes.get(n)
        if fallen.down and not fallen.gone then
            local helped = false
            for m = 1, Heroes.count() do
                local helper = Heroes.get(m)
                if not helper.down and getDistance(helper.x, helper.y, fallen.x, fallen.y) <= C.COOP_REVIVE_RADIUS then
                    helped = true
                end
            end
            local change = (helped and dt or -dt) / C.COOP_REVIVE_TIME
            fallen.revive = math.max(0, math.min(1, (fallen.revive or 0) + change))
            if fallen.revive >= 1 - 1e-9 then
                fallen.down, fallen.revive = false, nil
                fallen.hp = fallen.maxHp * C.COOP_REVIVE_PCT
                fallen.invulnTimer = C.COOP_REVIVE_INVULN
                table.insert(blasts, { x = fallen.x, y = fallen.y, radius = C.COOP_REVIVE_RADIUS,
                                       timer = C.PORTAL_BLAST_TIME, color = { 0.5, 1, 0.6 } })
                Sfx.play("level")
            end
        end
    end
end

-- One step of a fight
function sim.stepGame(dt, frames)
    for n = 1, Heroes.count() do        -- each hero's controls, and what they pressed
        Heroes.use(n)
        Controls.use(frames[n] or Controls.idle())
        if not player.down then
            for _, event in ipairs(Controls.events()) do sim.applyEvent(event[1], event[2]) end
        end
    end
    Heroes.use(1)

    -- anyone out of health: an Extra Life, or with a partner, down until the round ends
    for n = 1, Heroes.count() do
        Heroes.use(n)
        if not player.down and player.hp <= 0 then
            if player.extraLife then useExtraLife()
            elseif Heroes.count() > 1 then
                player.down, player.hp, player.dashing = true, 0, false
                player.revive, player.knock = 0, nil
                player.status = Levels.newStatus()
            end
        end
    end
    Heroes.use(1)
    if Heroes.count() > 1 and not Heroes.anyStanding() or Heroes.count() == 1 and player.hp <= 0 then
        local by = player.lastHurtBy
        if by then Records.monster(by.kind, by.level, "deaths") end
        Records.save()
        Replay.save()
        if sim.coop then sim.coop.phase = "over" end
        love.update = love.gameover
        return
    end
    local held = false                          -- Final Smash: everything stops as it lands
    Heroes.standing(function() held = Brawler.holdFrame(dt) or held end)
    if held then return end
    -- a boss next in line makes an entrance first
    -- the Warden doesn't fall from the sky: he is already there, asleep
    if toSpawn > 0 and spawnQueue[#spawnQueue] == "boss" and sim.warden.claims() then
        table.remove(spawnQueue)
        toSpawn = toSpawn - 1
        local x, y = sim.warden.lair()
        Enemies.spawn("boss", x, y, table.remove(levelQueue))
    end
    if toSpawn > 0 and spawnQueue[#spawnQueue] == "boss" and sim.stalker.claims() then     -- nor the Stalker
        table.remove(spawnQueue)
        toSpawn = toSpawn - 1
        local x, y = sim.stalker.lair()
        Enemies.spawn("boss", x, y, table.remove(levelQueue))
    end
    if toSpawn > 0 and spawnQueue[#spawnQueue] == "boss" and sim.twins.claims() then       -- nor the twins
        table.remove(spawnQueue)
        toSpawn = toSpawn - 1
        sim.twins.arrive(table.remove(levelQueue))
    end
    if toSpawn > 0 and spawnQueue[#spawnQueue] == "boss" and not BossEntrance.active() then
        BossEntrance.start(levelQueue[#levelQueue])
        Heroes.standing(function() Bow.cancel() Spells.cancel() end)
    end
    if BossEntrance.active() then
        watchEntrance(dt)
        return
    end
    BossEntrance.update(dt)                      -- the crater it left fades away
 
    fireballAnimation:update(dt)
    arrowAnimation:update(dt)
    orbAnimation:update(dt)
    giantFireballAnimation:update(dt)
    bigHurtyAnimation:update(dt)
 
    Arenas.tick(dt)
    Heroes.standing(function() sim.heroTimers(dt) end)
    updateBlasts(dt)
    Effects.update(dt)
    updateDamageNumbers(dt)
    Heroes.standing(function() sim.heroMove(dt) end)
    World.settle()
    World.step()
    if Heroes.count() > 1 then sim.updateRevives(dt) end

    Pickups.update(dt)
 
    -- Spawn the rest of this wave: all over a walled map, or in from the sides of a screen
    enemySpawnTimer = enemySpawnTimer + dt
    if World.big then
        -- quiet until the scene of the Warden or the Stalker is over
        if not (sim.warden.holding() or sim.stalker.holding() or sim.twins.holding()) then sim.horde.update(dt) end
    elseif toSpawn > 0 and Enemies.waveReady(spawnQueue[#spawnQueue] or "grunt", enemySpawnTimer) then
        enemySpawnTimer = 0
        toSpawn = toSpawn - 1
 
        -- Randomize which side the enemies come from
        local side = math.random(1, 4)
        local spawnX, spawnY
 
        local kind = table.remove(spawnQueue) or "grunt"
        local enemyType = C.ENEMY_TYPES[kind]
        local margin = 14 + enemyType.radius   -- far enough out that big enemies don't pop into view
 
        if side == 1 then   -- Top (a boss never comes this way: see bossentrance.lua)
            spawnX = math.random(0, screenWidth)
            spawnY = -margin
        elseif side == 2 then   -- Bottom
            spawnX = math.random(0, screenWidth)
            spawnY = screenHeight + margin
        elseif side == 3 then   -- Left
            spawnX = -margin
            spawnY = math.random(0, screenHeight)
        else                    -- Right
            spawnX = screenWidth + margin
            spawnY = math.random(0, screenHeight)
        end
 
        Enemies.spawn(kind, spawnX, spawnY, table.remove(levelQueue))
    end
 
    -- the Wizard's elements on monsters wear off, and freezeburns burn (backwards: a burn can kill)
    for i = #enemies, 1, -1 do Spells.updateAfflictions(i, dt) end
    Spells.updateIcicles(dt)

    -- Enemy movement
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        local anchor = e.kind == "bat" and e.owner or e
        Heroes.target(anchor.x, anchor.y)
        local playerVX, playerVY = player.walkX or 0, player.walkY or 0
        e.animation:update(dt)
 
        -- Update the hit flash timer
        if e.hitFlash > 0 then
            e.hitFlash = math.max(0, e.hitFlash - dt)
        end
 
        local speedMult = 1
        if e.slowTimer > 0 then
            e.slowTimer = e.slowTimer - dt
            speedMult = e.slowMult
        end

        if sim.slimes.is(e) then speedMult = speedMult * sim.slimes.hopSpeed(e, dt) end    -- they hop, so move in bursts
        e.lure = Cyber.lure(e)         -- the Gunslinger's turret draws monsters near it
        if e.lure then e.asleep = false end
        if e.twin then e.knock = nil end       -- nothing shoves the Storm Twins about
        local knocked = sim.knock.slide(e, dt)
        local stunned = (e.stunTimer or 0) > 0
        local trapped = (e.trapTimer or 0) > 0     -- in a Snare Trap: can't move, but can still fight
        if trapped then e.trapTimer = e.trapTimer - dt end
        if sim.horde.fly(e, dt) then
            -- in the air over some thorns (see horde.lua)
        elseif stunned then
            e.stunTimer = e.stunTimer - dt      -- EMP Blast: neither moves nor attacks
        elseif knocked then
            -- sliding back from a blow
        elseif trapped then
            if e.kind == "shooter" or e.kind == "vampire" or e.kind == "darkmage" or e.kind == "mechamage" then
                Enemies.updateShooter(e, dt, 0)     -- it still shoots, from where it is
            end
        elseif (e.plunge or 0) > 0 or e.hop then
            -- falling into the water, or jumping out of it
        elseif e.asleep then
            sim.horde.wander(e, dt)     -- no one in view yet (see horde.lua)
        elseif e.kind == "worm" or e.fixed or e.stalker or e.twin then
            -- rooted where it is, or moving in its own way (stalker.lua, twins.lua)
        elseif sim.warden.planted(e) then
            -- asleep, or in the middle of an attack
        elseif Melee.holds(e) then
            -- planted while it winds up a punch
        elseif sim.horde.leap(e, dt, e.lure or player) then
            -- taking off over a thicket
        elseif World.chase(e, e.lure or player, e.speed * speedMult, dt) then
            -- going round a wall
        elseif e.kind == "shooter" or e.kind == "vampire" or e.kind == "darkmage" or e.kind == "mechamage" then
            Enemies.updateShooter(e, dt, e.speed * speedMult)
        elseif e.kind == "bat" then
            Vampire.moveBat(e, dt, e.speed * speedMult)
        elseif e.lure then
            -- straight at the turret, stopping against it
            local dx, dy = e.lure.x - e.x, e.lure.y - e.y
            local d = math.sqrt(dx * dx + dy * dy)
            if d > e.radius + e.lure.radius then
                e.x = e.x + dx / d * e.speed * speedMult * dt
                e.y = e.y + dy / d * e.speed * speedMult * dt
            end
        else
            -- 0 when close (charge straight in), 1 when far (flank and cut the player off)
            local spread = (getDistance(player.x, player.y, e.x, e.y) - C.ENEMY_COMMIT_DIST)
                / (C.ENEMY_FLANK_DIST - C.ENEMY_COMMIT_DIST)
            spread = math.max(0, math.min(1, spread))
 
            local targetX, targetY = World.clamp(player.x + playerVX * e.lead * spread,
                                                 player.y + playerVY * e.lead * spread)
            local angle = math.atan2(targetY - e.y, targetX - e.x) + e.flank * spread
            e.x = e.x + math.cos(angle) * e.speed * speedMult * dt
            e.y = e.y + math.sin(angle) * e.speed * speedMult * dt
        end
    end
 
    Heroes.use(1)
    Enemies.separate()
    World.settle()
    Heroes.standing(function() sim.thorns(dt) end)
    if World.big then           -- over the water's edge
        Heroes.standing(function() Wading.step(player, World.heroRadius(player), dt, player.dashing or Dwarf.leaping()) end)
        for _, e in ipairs(enemies) do
            -- the Warden strides through the shallows, and a tap never moves
            if e.kind ~= "bat" and not e.warden and not e.fixed and not e.flies then Wading.step(e, World.footprint(e), dt, e.leap ~= nil) end
        end
    end
 
    -- Punches, and bats touching
    Melee.update(dt, hurtPlayer)
    for _, e in ipairs(enemies) do
        Heroes.target(e.x, e.y)
        -- one that is only strolling looks where it is going
        Anim.update(e, dt, e.asleep and (e.goalX or e.x) or e.lure and e.lure.x or player.x)
    end
    Heroes.use(1)
    Heroes.standing(function() Anim.update(player, dt, (Controls.aim())) end)

    Enemies.updateShots(dt)
    Enemies.updateTanks(dt)
    Boss.update(dt)
    sim.warden.update(dt)
    sim.stalker.update(dt)
    sim.twins.update(dt)
    Vampire.update(dt)
    Desert.update(dt)
    Foes.update(dt)
    Enemies.updateBoulders(dt)
    Gold.update(dt)
    sim.slimes.update(dt)
    Loot.update(dt)
    do
        local map = World.map()
        if sim.rpg and map and map.chests then Loot.openChests(map.chests(round)) end
    end
    Heroes.standing(function() sim.heroAttacks(dt) end)

    -- Movement of bullets + enemy collision
    local mine = Heroes.current()
    for b_idx = #bullets, 1, -1 do
        local b = bullets[b_idx]
        Heroes.use(b.owner)
        local walled = World.shotStopped(b)             -- a wall, a trunk, a vine or a cliff
 
        if b.kind == "giant_fireball" then
            -- Move, but never past the point the mouse was at
            local step = math.min(b.speed * dt, b.travelRemaining)
            b.x = b.x + b.dx * step
            b.y = b.y + b.dy * step
            b.travelRemaining = b.travelRemaining - step
 
            -- Damage every enemy it passes through, once each
            for e_idx = #enemies, 1, -1 do
                local e = enemies[e_idx]
                if not b.hitEnemies[e]
                    and getDistance(b.x, b.y, e.x, e.y) < b.radius + e.radius then
                    b.hitEnemies[e] = true
                    damageEnemy(e_idx, getProjectileDamage(b), b.stat, false, e.x - (b.dx or 0), e.y - (b.dy or 0))
                    steelTip(e)
                end
            end
 
            -- Burst when it reaches the target point or the edge of the screen
            local atEdge = b.x <= 0 or b.x >= World.width or b.y <= 0 or b.y >= World.height
            if walled then b.x, b.y = b.x - b.dx * 16, b.y - b.dy * 16 end    -- burst this side of it
            if b.travelRemaining <= 0 or atEdge or walled then
                b.x, b.y = World.clamp(b.x, b.y)                -- keep the ring on the map
                spawnFireballRing(b, nil)
                if Skills.find(player, "cluster_bomb") then Sorcery.cluster(b.x, b.y) end
                table.remove(bullets, b_idx)
            end
 
        elseif b.kind == "piercing_round" then
            local step = math.min(b.speed * dt, b.travelRemaining)
            b.x = b.x + b.dx * step
            b.y = b.y + b.dy * step
            b.travelRemaining = b.travelRemaining - step
 
            -- Damage every enemy it passes through, once each
            for e_idx = #enemies, 1, -1 do
                local e = enemies[e_idx]
                if not b.hitEnemies[e]
                    and getDistance(b.x, b.y, e.x, e.y) < b.radius + e.radius then
                    b.hitEnemies[e] = true
                    damageEnemy(e_idx, getProjectileDamage(b), b.stat, false, e.x - (b.dx or 0), e.y - (b.dy or 0))
                    steelTip(e)
                end
            end
 
            local offScreen = b.x < 0 or b.x > World.width or b.y < 0 or b.y > World.height
            if b.travelRemaining <= 0 or offScreen or walled then
                table.remove(bullets, b_idx)
            end
        else
            b.x = b.x + b.dx * b.speed * dt
            b.y = b.y + b.dy * b.speed * dt
            if b.travelRemaining then b.travelRemaining = b.travelRemaining - b.speed * dt end
 
            -- Remove bullet if it goes off screen, or has flown its range
            if b.x < 0 or b.x > World.width or b.y < 0 or b.y > World.height or walled
                or (b.travelRemaining and b.travelRemaining <= 0) then
                -- a Fire or Ice Arrow that missed everything still goes off, at the edge it
                -- reached (a chained one has already gone off where it hit)
                if (b.kind == "fire_arrow" or b.kind == "ice_arrow") and b.chainsLeft == nil then
                    if walled then b.x, b.y = b.x - b.dx * 16, b.y - b.dy * 16 end
                    b.x, b.y = World.clamp(b.x, b.y)
                    arrowImpact(b)
                end
                table.remove(bullets, b_idx)
            else
                local hit = false
                for e_idx = #enemies, 1, -1 do
                    local e = enemies[e_idx]
                    --if bullet hits enemy, reduce enemy hp and remove bullet
                    -- skip the enemy a fireball came from and any enemy this bullet already hit
                    if e ~= b.ignoreEnemy
                        and not (b.hitEnemies and b.hitEnemies[e])
                        and getDistance(b.x, b.y, e.x, e.y) < b.radius + e.radius then
                        -- Pulse Cannon: bullets split into 2 fireballs on impact
                        if ARROW_KINDS[b.kind] then Bow.hit(b) end             -- ...for arrows too
                        if b.kind == "bullet" then Gun.mark(e) end     -- for a grenade to detonate
                        if b.kind == "bullet" and Skills.on(player, "pulse_cannon") then
                            spawnPulseFireballs(b, e)
                        end
 
                        damageEnemy(e_idx, getProjectileDamage(b), b.stat, false, e.x - (b.dx or 0), e.y - (b.dy or 0))
                        steelTip(e)
                        hit = true

                        -- a charged arrow carries on until its last monster
                        local through = b.pierceLeft and b.pierceLeft > 1
                        if through then
                            b.pierceLeft = b.pierceLeft - 1
                            b.hitEnemies[e] = true
                            hit = false
                        elseif ARROW_KINDS[b.kind] then
                            arrowImpact(b)
                            -- Chain Arrow: one bounce to the nearest other enemy (Lucky Volley: maybe two)
                            if hasSkill("chain_arrow") and b.chainsLeft == nil then
                                b.chainsLeft = 1 + (luckyRoll() and 1 or 0)
                            end
                            if hasSkill("chain_arrow") and b.chainsLeft > 0 then
                                b.hitEnemies = b.hitEnemies or {}
                                b.hitEnemies[e] = true
                                local target = findRicochetTarget(b)
                                if target then
                                    local a = math.atan2(target.y - b.y, target.x - b.x)
                                    b.dx, b.dy, b.angle = math.cos(a), math.sin(a), a
                                    b.chainsLeft = b.chainsLeft - 1
                                    b.travelRemaining = b.range       -- enough to get there
                                    hit = false   -- keep the arrow alive
                                end
                            end
                        end
 
                        -- Ricochet: redirect to the next closest unhit enemy instead of vanishing
                        if b.kind == "bullet" and hasSkill("ricochet") then
                            b.hitEnemies = b.hitEnemies or {}
                            b.hitEnemies[e] = true
                            b.bounces = b.bounces or 0
                            local mods = Skills.mods(player, "ricochet")
                            local basicDamage = Skills.mods(player, "basic").damage
                            b.firstDamageMult = b.firstDamageMult or b.damageMult
 
                            if b.bounces < C.RICOCHET_BOUNCES + mods.projectiles then
                                local target = findRicochetTarget(b)
                                if target then
                                    local a = math.atan2(target.y - b.y, target.x - b.x)
                                    b.dx, b.dy, b.angle = math.cos(a), math.sin(a), a
                                    b.bounces = b.bounces + 1
                                    b.damageMult = b.firstDamageMult * C.RICOCHET_DAMAGE_MULT * mods.damage / basicDamage
                                    hit = false   -- keep the bullet alive
                                end
                            end
                        end
                        if not through then break end
                    end
                end
                if hit then
                    table.remove(bullets, b_idx)
                end
            end
        end
    end
 
    Heroes.use(mine)
    World.settle()      -- nobody is left inside a wall by a knockback or a blast

    -- Killing the boss ends the fight, whatever is left of its escorts
    if bossSlain and Heroes.anyStanding() then dismissEscorts() end

    -- Walking to the next area: the round starts once someone is well inside it
    if sim.walking then
        enemyShots, boulders = {}, {}
        local left = Forest.area(round + 1)
        local arrived = false
        Heroes.standing(function() arrived = arrived or player.x > left + 90 end)
        if arrived then startRound() end

    -- With no rounds there is nothing to clear: the level's monsters are all there from the start
    elseif sim.rpg then
        -- (nothing)

    -- Wave cleared (a player who died on this frame gets the game over screen instead)
    elseif Heroes.anyStanding() and toSpawn == 0 and #enemies == 0 and Desert.pending() == 0
        and sim.twins.pending() == 0 then
        local smashing, travel = false, false
        Heroes.standing(function() smashing = smashing or Brawler.smashing() end)
        local function cleanse() Heroes.standing(function() player.status = Levels.newStatus() end) end
        if Portal.isOpen() then
            -- walking to the portal after a boss: nothing can hurt on the way
            enemyShots = {}
            boulders = {}
            cleanse()
            if sim.coop then
                sim.coopPortals()
            -- the shop is for the hero at this computer; either can lead the way onward
            elseif Portal.enteredShop(player) and not player.down then
                openShop()
            else
                Heroes.standing(function() travel = travel or Portal.entered(player) end)
                if travel then
                    Portal.travel(round + 1)
                    love.update = love.transition
                end
            end
        elseif Effects.busy() or smashing then
            -- let the last death play out; nothing left over can hurt the winner meanwhile
            enemyShots = {}
            boulders = {}
            cleanse()
        elseif sim.warden.speaking() or sim.stalker.speaking() or sim.twins.speaking() then     -- last words come before any rewards
            enemyShots = {}
            boulders = {}
            cleanse()
        else
            finishRound()
        end
    end
end

-- What was pressed since the last step. Kept apart from love.keypressed so that a
-- replay can do the same.

-- The fight: whole steps of the same length, whatever the frame rate
function love.gameplay(dt)
    if sim.coop then return sim.coopUpdate(dt) end
    if math.abs(dt - C.SIM_STEP) < 0.002 then dt = C.SIM_STEP end     -- smooth out jitter at 60 Hz
    sim.accumulator = math.min(sim.accumulator + dt, C.SIM_STEP * C.SIM_MAX_STEPS)
    while sim.accumulator >= C.SIM_STEP - 1e-9 do
        sim.accumulator = sim.accumulator - C.SIM_STEP
        local frame
        if Replay.playing then
            frame = Replay.nextFrame()
            if not frame then       -- none yet, or the two games have parted
                if not Replay.waiting() then Replay.mismatch("the recording is not in a fight here") end
                sim.accumulator = 0
                return
            end
        else
            frame = { Controls.sample(sim.slotHeld) }
            for n = 2, Heroes.count() do frame[n] = Bot.frame(n) end
        end
        sim.stepGame(C.SIM_STEP, frame)
        Replay.step(frame, sim.checksum)
        if love.update ~= love.gameplay then    -- the round ended, or you did
            sim.accumulator = 0
            break
        end
    end
end

--
-- Drawing --------------------------------------------------------------------
--
 
local function printShadowed(text, y)
    love.graphics.setColor(0, 0, 0, 0.8)
    love.graphics.printf(text, 2, y + 2, screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(text, 0, y, screenWidth, "center")
end
 
local function drawMenu()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(background, 0, 0, 0,
        screenWidth / background:getWidth(),
        screenHeight / background:getHeight())
    Menu.draw(menuFont)
    love.graphics.setFont(defaultFont)
    printShadowed("W / S to choose, Enter or click to confirm", screenHeight - 30)
end
 
local function drawTutorial()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(background, 0, 0, 0,
        screenWidth / background:getWidth(),
        screenHeight / background:getHeight())
    love.graphics.setColor(0, 0, 0, 0.82)
    love.graphics.rectangle("fill", 30, 20, screenWidth - 60, screenHeight - 40, 8, 8)
 
    local x, w = 55, screenWidth - 110
    local y = 25
 
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setFont(menuFont)
    love.graphics.printf("TUTORIAL", 0, y, screenWidth, "center")
    y = y + 42
    love.graphics.setFont(tutorialFont)
 
    local function heading(text)
        love.graphics.setColor(0.6, 0.85, 1, 1)
        love.graphics.print(text, x, y)
        y = y + tutorialFont:getHeight() + 4
    end
 
    local function entry(name, desc)
        local _, lines = tutorialFont:getWrap(name .. ": " .. desc, w)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf({ { 1, 0.85, 0.4 }, name .. ": ", { 1, 1, 1 }, desc }, x, y, w, "left")
        y = y + tutorialFont:getHeight() * #lines + 4
    end
 
    heading("CONTROLS")
    entry("Move", "WASD.")
    entry("Aim and attack", "Aim with the mouse. Most attack toward your cursor automatically. Wizard: hold the left button and draw a spell on the ground, then let go to cast it (a straight line is a slash); hold the right button for the element wheel, point at lightning, ground, air, water, fire or ice and let go. Ranger: click to shoot, hold to charge a shot. Brawler, Warrior and Dwarf: click for one blow, hold for a combo. Guardian: click or hold to bash. Gunslinger: left click or hold fires the gun, right click or hold the grenade launcher, and grenades detonate bullet marks; skills are on Q, R, F. Skills for the others: right click, Q, R, F.")
    entry("Dash", "Space dashes to your cursor. Brawler: hold Shift for Final Smash. Warrior: Shift for Rage.")
    entry("Cast skills", "Left or right click, Q, R, F or 1-5 cast skills at the cursor. Wizard: draws spells instead.")
    entry("Pause", "Escape opens the menu: resume, controls, options, restart and the main menu. E opens your character: stats, skill tree, inventory and bag; Tab switches between them.")
    entry("Choices", "Walk up to a character to pick it. Click a reward tile, or use A and D then Enter.")
    entry("Music", "M mutes. The - and = keys change the volume.")
 
    y = y + 8
    heading("UPGRADES")
    entry("The world", sim.rpg and "There are no rounds. The slimes are already out there; they drop materials, which you pick up by walking over them (see the Bag tab). Potions sometimes drop and soon vanish." or "Defeat every enemy to clear the round and choose 1 of 3 upgrades. Potions sometimes drop and soon vanish. Each map ends in a boss: kill it to win, then choose a mastery.")
    entry("Skills", "Choose a first skill as you start. Bosses reward a mastery or an active. Actives are cast by you; passives are always on.")
    entry("Relics", "Clearing a round sometimes offers a relic, which boosts every skill with a matching tag.")
    entry("Monster levels", "Each new map is tougher: yellow (shock), green (poison), red (burn) and ice (freeze). Vampires leech: damage heals them. Mages heal or buff; Sludges spill pools.")
    entry("Maps", "The forest changes every run: rivers, bridges, hills and vines. Later maps have hazards.")
 
    y = y + 8
    heading("STATS")
    entry("Health", "You lose when it reaches 0. The shop sells healing.")
    entry("Armor", "Flat damage removed from every hit, after damage reduction. Hits always deal at least 1.")
    entry("Damage reduction", "Percent of incoming damage ignored, up to 95%.")
    entry("Physical and magic power", "Every attack has its own base damage, plus a share of physical or magic power. You start with none.")
    entry("Attack and cast speed", "How often you shoot or swing, and how fast your spells recharge.")
 
    love.graphics.setColor(1, 1, 1, 0.8)
    love.graphics.printf("Press Escape to return", 0, screenHeight - 40, screenWidth, "center")
 
    love.graphics.setFont(defaultFont)
    love.graphics.setColor(1, 1, 1, 1)
end
 
-- The pause screens this hero has: the Spells tab is the Wizard's, and not online yet
function sim.pauseTabs()
    local tabs, x = {}, C.PAUSE_TAB_X
    for _, tab in ipairs(C.PAUSE_TABS) do
        if tab.id ~= "spells" or (Spells.equipped() and not sim.coop) then
            table.insert(tabs, { id = tab.id, name = tab.name, x = x, w = tab.w })
            x = x + tab.w + C.PAUSE_TAB_GAP
        end
    end
    return tabs
end

-- Pausing: "menu" opens the Escape menu, "character" the character screen (stats, skill
-- tree, inventory and the rest)
function sim.openPause(kind)
    sim.closeWheel(true)
    if kind == "menu" then
        sim.gameMenu = { page = "list" }
        pauseSelected = 1
    else
        sim.gameMenu = nil
        sim.reopenPauseTab()
    end
    Loadout.reset()
    require('inventory').cancel()
end

-- Opens the pause screen on the page it was last left on, or Stats if this hero hasn't got
-- that page; nothing is still held from the Inventory
function sim.reopenPauseTab()
    local found = false
    for _, tab in ipairs(sim.pauseTabs()) do found = found or tab.id == pauseTab end
    if not found then pauseTab = "stats" end
    require('inventory').cancel()
end

-- The next pause screen along, or the one before with -1
function switchPauseTab(step)
    local tabs = sim.pauseTabs()
    for i, tab in ipairs(tabs) do
        if tab.id == pauseTab then
            pauseTab = tabs[(i - 1 + step) % #tabs + 1].id
            return
        end
    end
end
 
function clickPauseTab(x, y)
    for _, tab in ipairs(sim.pauseTabs()) do
        if x >= tab.x and x <= tab.x + tab.w and y >= C.PAUSE_TAB_Y and y <= C.PAUSE_TAB_Y + C.PAUSE_TAB_H then
            pauseTab = tab.id
        end
    end
end
 
-- Online there is no restarting a run on your own
function sim.pauseHidden(i)
    return sim.coop ~= nil and C.PAUSE_BUTTONS[i].id == "restart"
end

-- The Escape menu's buttons, down the middle of the screen: { i, id, name, x, y, w, h }
function sim.menuButtons()
    local list = {}
    for i, b in ipairs(C.PAUSE_BUTTONS) do
        if not sim.pauseHidden(i) then list[#list + 1] = { i = i, id = b.id, name = b.name } end
    end
    local w, h, gap = 240, 40, 12
    local top = (screenHeight - (#list * h + (#list - 1) * gap)) / 2 + 20
    for n, b in ipairs(list) do
        b.x, b.y, b.w, b.h = (screenWidth - w) / 2, top + (n - 1) * (h + gap), w, h
    end
    return list
end

-- The Back button on the menu's Controls and Options pages
function sim.backRect()
    return (screenWidth - 760) / 2 + 16, (screenHeight - 580) / 2 + 14, 80, 28
end

local function pauseButtonIndex(x, y)
    for _, b in ipairs(sim.menuButtons()) do
        if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then return b.i end
    end
end
 
function pauseButtonAt(x, y)
    local i = pauseButtonIndex(x, y)
    return i and C.PAUSE_BUTTONS[i].id
end
 
function pauseButtonHover(x, y)
    pauseSelected = pauseButtonIndex(x, y) or pauseSelected
end
 
-- W / S (or the arrows) move the highlight; returns the button's id when it is confirmed
function pauseButtonKey(key)
    if key == "w" or key == "s" or key == "up" or key == "down" then
        local up = key == "w" or key == "up"
        repeat
            pauseSelected = (pauseSelected - 1 + (up and -1 or 1)) % #C.PAUSE_BUTTONS + 1
        until not sim.pauseHidden(pauseSelected)
    elseif key == "return" or key == "kpenter" or key == "space" then
        return C.PAUSE_BUTTONS[pauseSelected].id
    end
end
 
local function drawPauseButtons()
    love.graphics.setFont(menuFont)
    for _, b in ipairs(sim.menuButtons()) do
        local chosen = b.i == pauseSelected
        love.graphics.setColor(0.32, 0.25, 0.08, chosen and 1 or 0.35)
        love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 6, 6)
        if chosen then
            love.graphics.setColor(1, 0.82, 0.25, 1)
        else
            love.graphics.setColor(1, 1, 1, 0.6)
        end
        love.graphics.rectangle("line", b.x, b.y, b.w, b.h, 6, 6)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf(b.name, b.x, b.y + (b.h - menuFont:getHeight()) / 2, b.w, "center")
    end
    love.graphics.setFont(defaultFont)
end

-- The menu Escape opens: its buttons, or its Controls or Options page
function sim.drawGameMenu()
    local page = sim.gameMenu.page
    if page == "list" then
        local buttons = sim.menuButtons()
        local w = 320
        local top = buttons[1].y - 70
        local bottom = buttons[#buttons].y + buttons[#buttons].h + 24
        local x = (screenWidth - w) / 2
        love.graphics.setColor(0.1, 0.1, 0.15, 0.95)
        love.graphics.rectangle("fill", x, top, w, bottom - top, 8, 8)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.rectangle("line", x, top, w, bottom - top, 8, 8)
        love.graphics.setFont(menuFont)
        love.graphics.printf("PAUSED", x, top + 18, w, "center")
        drawPauseButtons()
        love.graphics.setColor(1, 1, 1, 0.6)
        love.graphics.printf("W / S and Enter choose  -  Escape resumes  -  E opens your character",
            0, bottom + 10, screenWidth, "center")
        love.graphics.setColor(1, 1, 1, 1)
        return
    end
    local boxW, boxH = 760, 580
    local boxX, boxY = (screenWidth - boxW) / 2, (screenHeight - boxH) / 2
    love.graphics.setColor(0.1, 0.1, 0.15, 0.95)
    love.graphics.rectangle("fill", boxX, boxY, boxW, boxH, 8, 8)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("line", boxX, boxY, boxW, boxH, 8, 8)
    love.graphics.setFont(menuFont)
    love.graphics.printf(page == "controls" and "CONTROLS" or "OPTIONS", boxX, boxY + 14, boxW, "center")
    love.graphics.setFont(defaultFont)
    local bx, by, bw, bh = sim.backRect()
    local mx, my = love.mouse.getPosition()
    local over = mx >= bx and mx <= bx + bw and my >= by and my <= by + bh
    love.graphics.setColor(0.25, 0.55, 0.9, over and 0.9 or 0.3)
    love.graphics.rectangle("fill", bx, by, bw, bh, 5, 5)
    love.graphics.setColor(1, 1, 1, over and 1 or 0.7)
    love.graphics.rectangle("line", bx, by, bw, bh, 5, 5)
    love.graphics.printf("< Back", bx, by + (bh - defaultFont:getHeight()) / 2, bw, "center")
    love.graphics.setColor(1, 1, 1, 1)
    if page == "controls" then
        Loadout.draw(activeSkills(), castLabels(), boxX, boxY + 60, boxW)
        love.graphics.setFont(defaultFont)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf("Escape goes back", boxX, boxY + boxH - 22, boxW, "center")
    else
        local w = 480
        Menu.options.draw(boxX + (boxW - w) / 2, boxY + 90, w, defaultFont)
        love.graphics.setFont(defaultFont)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf("W / S choose  -  A / D change  -  Escape goes back", boxX, boxY + boxH - 22, boxW, "center")
    end
end
 
-- One box per active skill: its key, name, and how far it has recharged
function drawSkillBar()
    local actives = activeSkills()
    local w, h, gap = 66, 36, 6
    local x = (screenWidth - (#actives * (w + gap) - gap)) / 2
    local y = screenHeight - 28 - h - 6
 
    love.graphics.setFont(defaultFont)
    for i, s in ipairs(actives) do
        local ready = s.charge >= 1
        love.graphics.setColor(0.1, 0.1, 0.15, 0.85)
        love.graphics.rectangle("fill", x, y, w, h, 4, 4)
        love.graphics.setColor(0.25, 0.55, 0.9, ready and 0.9 or 0.45)
        love.graphics.rectangle("fill", x, y + h * (1 - s.charge), w, h * s.charge)
        love.graphics.setColor(1, 1, 1, ready and 1 or 0.4)
        love.graphics.rectangle("line", x, y, w, h, 4, 4)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf(Skills.byId[s.id].short, x, y + 3, w, "center")
        love.graphics.printf(castLabels()[s.slot], x, y + 19, w, "center")
 
        if not Skills.weaponOk(player, s.id) then
            -- wrong weapon: darkened and crossed out
            love.graphics.setColor(0, 0, 0, 0.6)
            love.graphics.rectangle("fill", x, y, w, h, 4, 4)
            love.graphics.setColor(0.9, 0.2, 0.2, 0.9)
            love.graphics.line(x + 4, y + 4, x + w - 4, y + h - 4)
            love.graphics.line(x + w - 4, y + 4, x + 4, y + h - 4)
        elseif not Skills.canAfford(player, s.id) then
            -- not enough mana (or health, with Blood Magic): red outline
            love.graphics.setColor(0.9, 0.2, 0.2, 0.9)
            love.graphics.setLineWidth(2)
            love.graphics.rectangle("line", x, y, w, h, 4, 4)
            love.graphics.setLineWidth(1)
        end
        x = x + w + gap
    end
    love.graphics.setColor(1, 1, 1, 1)
end
 
-- The liquid's colors: deep, core and surface. A monster effect on the player tints it,
-- the most pressing one winning, as it does the player's sprite.
local GLOBE_LIQUIDS = {
    normal = { { 0.55, 0.03, 0.05 }, { 0.85, 0.1, 0.1 }, { 1, 0.35, 0.3 } },
    poison = { { 0.08, 0.42, 0.08 }, { 0.3, 0.85, 0.2 }, { 0.65, 1, 0.45 } },
    freeze = { { 0.3, 0.55, 0.82 }, { 0.68, 0.88, 1 }, { 0.95, 1, 1 } },
    burn   = { { 0.7, 0.2, 0.02 }, { 1, 0.5, 0.08 }, { 1, 0.85, 0.3 } },
    shock  = { { 0.65, 0.55, 0.04 }, { 1, 0.88, 0.15 }, { 1, 1, 0.6 } },
}

local function globeStatus()
    local status = player.status
    if status.freeze > 0 then return "freeze" end
    if status.burn > 0 then return "burn" end
    if status.shock > 0 then return "shock" end
    if status.poison > 0 then return "poison" end
    return "normal"
end

-- Something moving in the liquid for each effect: bubbles, flames, ice, sparks.
-- `level` is the surface; nothing is drawn above it.
local function globeEffect(kind, cx, cy, r, level, t)
    local bottom = cy + r * 0.62           -- kept clear of the curved sides
    if level >= bottom - 2 then return end
    if kind == "poison" then                -- bubbles rising
        for i = 1, 6 do
            local p = (t * 0.45 + i * 0.37) % 1
            local y = bottom - 6 - p * (bottom - level - 6)
            local x = cx + math.sin(i * 2.1 + t * 1.5) * r * 0.45
            love.graphics.setColor(0.75, 1, 0.55, 0.55 * (1 - p))
            love.graphics.circle("line", x, y, 2 + (i % 3))
        end
    elseif kind == "burn" then              -- flames licking up from the bottom
        for i = 1, 7 do
            local x = cx + (i - 4) * r * 0.2
            local flick = 0.6 + 0.4 * math.sin(t * 9 + i * 1.7)
            local top = math.max(level + 2, bottom - r * 0.8 * flick)
            love.graphics.setColor(1, 0.85, 0.2, 0.55)
            love.graphics.polygon("fill", x - 5, bottom, x + 5, bottom, x + math.sin(t * 7 + i) * 3, top)
        end
        for i = 1, 4 do                     -- embers
            local p = (t * 0.8 + i * 0.29) % 1
            local y = bottom - p * (bottom - level)
            love.graphics.setColor(1, 0.95, 0.6, 0.8 * (1 - p))
            love.graphics.circle("fill", cx + math.sin(i * 3 + t * 2) * r * 0.5, y, 1.5)
        end
    elseif kind == "freeze" then            -- shards of ice
        love.graphics.setColor(1, 1, 1, 0.65)
        love.graphics.setLineWidth(1.5)
        for i = 1, 5 do
            local a = i * 1.25
            local x = cx + math.cos(a) * r * 0.45
            local y = math.max(level + 6, cy + math.sin(a) * r * 0.45 + r * 0.2)
            local s = 4 + (i % 2) * 2
            love.graphics.line(x - s, y, x + s, y)
            love.graphics.line(x - s * 0.5, y - s * 0.87, x + s * 0.5, y + s * 0.87)
            love.graphics.line(x - s * 0.5, y + s * 0.87, x + s * 0.5, y - s * 0.87)
        end
        love.graphics.setLineWidth(1)
    elseif kind == "shock" then             -- crackling arcs, a new one every moment
        local seed = math.floor(t * 12)
        love.graphics.setLineWidth(1.5)
        for arc = 1, 2 do
            local rng = love.math.newRandomGenerator(seed * 7 + arc)
            local x, y = cx - r * 0.7, level + 4 + rng:random() * math.max(1, bottom - level - 10)
            local points = { x, y }
            for _ = 1, 6 do
                x = x + r * 0.24
                y = math.max(level + 2, math.min(bottom - 3, y + (rng:random() - 0.5) * 14))
                points[#points + 1], points[#points + 2] = x, y
            end
            love.graphics.setColor(1, 1, 0.8, 0.85)
            love.graphics.line(points)
        end
        love.graphics.setLineWidth(1)
    end
end

-- The player's health: a glass globe filled to the share of health left (red, or the
-- color of a monster effect on them), with a moving surface, a glint, and a pulse when
-- health is critical
function drawHealthGlobe(cx, cy, r)
    local hp = math.max(0, player.hp)
    local share = math.min(1, hp / player.maxHp)
    local t = love.timer.getTime()
    local critical = share <= C.CRITICAL_HP_PCT and share > 0
    local kind = globeStatus()
    local deep, core, surface = unpack(GLOBE_LIQUIDS[kind])

    -- dark glass behind the liquid
    love.graphics.setColor(0, 0, 0, 0.45)
    love.graphics.circle("fill", cx + 2, cy + 3, r + 4)
    love.graphics.setColor(0.08, 0.04, 0.06, 0.92)
    love.graphics.circle("fill", cx, cy, r)

    -- the liquid: the part of the circle below the level, a circular segment
    if share > 0 then
        local wobble = math.sin(t * 2.2) * 1.5
        local level = cy + r - 2 * r * share + wobble
        local glow = critical and (0.75 + 0.25 * math.sin(t * 8)) or 1
        local points
        if level <= cy - r then
            points = nil        -- full: the whole circle
        else
            local dy = level - cy
            local hw = math.sqrt(math.max(0, r * r - dy * dy))
            local a1 = math.atan2(dy, hw)
            local a2 = math.pi - a1
            points = {}
            local steps = 28
            for i = 0, steps do
                local a = a1 + (a2 - a1) * i / steps
                points[#points + 1] = cx + math.cos(a) * r
                points[#points + 1] = cy + math.sin(a) * r
            end
        end
        love.graphics.setColor(deep[1] * glow, deep[2] * glow, deep[3] * glow, 1)
        if points then
            if #points >= 6 then love.graphics.polygon("fill", points) end
        else
            love.graphics.circle("fill", cx, cy, r)
        end
        -- a brighter core, then the lit surface
        love.graphics.setColor(core[1] * glow, core[2] * glow, core[3] * glow, 0.55)
        love.graphics.circle("fill", cx - r * 0.15, cy + r * 0.25, r * 0.55 * math.min(1, share * 1.6))
        globeEffect(kind, cx, cy, r, math.max(level, cy - r), t)
        if points then
            local dy = level - cy
            local hw = math.sqrt(math.max(0, r * r - dy * dy))
            love.graphics.setColor(surface[1], surface[2], surface[3], 0.7)
            love.graphics.ellipse("fill", cx, level, hw * 0.95, math.max(1.5, r * 0.07))
        end
    end

    -- glass: a soft shine across the top and a sharp glint
    love.graphics.setColor(1, 1, 1, 0.12)
    love.graphics.ellipse("fill", cx - r * 0.1, cy - r * 0.45, r * 0.7, r * 0.35)
    love.graphics.setColor(1, 1, 1, 0.55)
    love.graphics.ellipse("fill", cx - r * 0.42, cy - r * 0.42, r * 0.14, r * 0.22)
    love.graphics.setColor(1, 1, 1, 0.25)
    love.graphics.setLineWidth(2)
    love.graphics.arc("line", "open", cx, cy, r * 0.82, math.pi * 0.15, math.pi * 0.55)

    -- a metal rim
    love.graphics.setLineWidth(4)
    love.graphics.setColor(0.45, 0.38, 0.28, 1)
    love.graphics.circle("line", cx, cy, r + 1)
    love.graphics.setLineWidth(1.5)
    love.graphics.setColor(0.85, 0.75, 0.5, 0.9)
    love.graphics.circle("line", cx, cy, r + 3)
    love.graphics.setLineWidth(1)

    -- the numbers, across the middle
    love.graphics.setFont(defaultFont)
    local text = math.floor(hp) .. " / " .. fmt(player.maxHp)
    local ty = cy - defaultFont:getHeight() / 2
    love.graphics.setColor(0, 0, 0, 0.9)
    love.graphics.printf(text, cx - r - 20 + 1, ty + 1, 2 * r + 40, "center")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(text, cx - r - 20, ty, 2 * r + 40, "center")
end

function drawPauseMenu()
    -- Dim the frozen game underneath
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, 0, screenWidth, screenHeight)
    if sim.gameMenu then
        sim.drawGameMenu()
        return
    end
 
    local boxW, boxH = 760, 580
    local boxX = (screenWidth - boxW) / 2
    local boxY = (screenHeight - boxH) / 2
    love.graphics.setColor(0.1, 0.1, 0.15, 0.95)
    love.graphics.rectangle("fill", boxX, boxY, boxW, boxH, 8, 8)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("line", boxX, boxY, boxW, boxH, 8, 8)
 
    love.graphics.setFont(menuFont)
    love.graphics.printf("CHARACTER", boxX, boxY + 10, boxW - 24, "right")     -- clear of the tabs
    love.graphics.setFont(defaultFont)
 
    for _, tab in ipairs(sim.pauseTabs()) do
        local selected = tab.id == pauseTab
        love.graphics.setColor(0.25, 0.55, 0.9, selected and 0.9 or 0.15)
        love.graphics.rectangle("fill", tab.x, C.PAUSE_TAB_Y, tab.w, C.PAUSE_TAB_H, 5, 5)
        love.graphics.setColor(1, 1, 1, selected and 1 or 0.6)
        love.graphics.rectangle("line", tab.x, C.PAUSE_TAB_Y, tab.w, C.PAUSE_TAB_H, 5, 5)
        love.graphics.printf(tab.name, tab.x, C.PAUSE_TAB_Y + 5, tab.w, "center")
    end
    love.graphics.setColor(1, 1, 1, 1)
 
    local footer = "Tab or A / D switches screens  -  E or Escape resumes"
    if pauseTab == "tree" then
        Progression.draw(player, boxX, boxY + 52, boxW, boxH - 52 - 30)
        love.graphics.printf(footer, boxX, boxY + boxH - 22, boxW, "center")
        return
    end
 
    if pauseTab == "inventory" then
        -- required here: main.lua's chunk is already at Lua's limit of 200 locals
        require('inventory').draw(player, boxX, boxY + 62, boxW, boxH - 62 - 30, defaultFont)
        love.graphics.printf(footer, boxX, boxY + boxH - 22, boxW, "center")
        return
    end

    if pauseTab == "bag" then
        Bag.draw(player, boxX, boxY + 62, boxW, boxH - 62 - 30, defaultFont)
        love.graphics.printf(footer, boxX, boxY + boxH - 22, boxW, "center")
        return
    end

    if pauseTab == "spells" then
        sim.spellbook.draw(player, boxX, boxY + 62, boxW, defaultFont)
        love.graphics.printf(footer, boxX, boxY + boxH - 22, boxW, "center")
        return
    end

    local function pct(x) return fmt(x * 100) .. "%" end
    -- "+15%" for an increase, "-10%" for a reduction
    local function signedPct(x) return (x >= 0 and "+" or "") .. pct(x) end
 
    -- Three bands across the page: the character's stats in four columns, then increased
    -- damage and the buffs that are up, then the relics with what is left of the room
    local usesMana = Skills.usesMana(player) and not Skills.bloodMagic(player)
    local health = {
        "Health: " .. math.floor(math.max(0, player.hp)) .. " / " .. fmt(player.maxHp),
        string.format("Regen: %.1f HP/s", player.regen),
        usesMana and ("Mana: " .. math.floor(player.mana) .. " / " .. fmt(player.maxMana)) or nil,
        usesMana and string.format("Mana regen: %.1f/s", player.manaRegen) or nil,
        "Speed: " .. pct(Stats.moveSpeed(player) / C.BASE_SPEED),
    }
    local defense = {
        "Armor: " .. fmt(sim.armor()) .. " (hits deal " .. pct(armorMult()) .. ")",
        "Damage reduction: " .. pct(getDamageReduction()),
        "Block chance: " .. pct(Stats.blockChance(player)),
        "Lifesteal: " .. pct(player.lifesteal),
        player.class.id == "warrior" and ("Rage: " .. math.floor(player.rageCharge) .. " / " .. Warrior.RAGE_MAX) or nil,
    }
    local damage = {
        "Physical power: " .. fmt(basePhysicalPower()),
        "Magic power: " .. fmt(getPower("magic")),
        player.class.fixedAttackSpeed and "Attack speed: never changes"
            or "Attack speed: " .. pct(Stats.attackSpeed(player)),
        "Cast speed: " .. pct(player.castSpeed),
        (player.spellDamage or 0) > 0 and ("Spell damage: +" .. pct(player.spellDamage)) or nil,
        "Crit chance: " .. pct(math.min(1, player.critChance + Golems.critBonus())),
        "Crit damage: +" .. pct(sim.critBonus()) .. " more",
    }
    local run = { "Kills: " .. score, "Scrap: " .. player.gold, not sim.rpg and ("Round: " .. round) or nil }

    local lineH = 16
    local left, right = boxX + 24, boxX + boxW - 24
    local HEADING = { 0.6, 0.85, 1 }
    -- a titled column of lines from (x, y); nil lines are skipped. Returns the bottom.
    local function column(title, lines, x, y, w)
        love.graphics.setColor(HEADING[1], HEADING[2], HEADING[3], 1)
        love.graphics.print(title, x, y)
        y = y + lineH + 2
        love.graphics.setColor(1, 1, 1, 1)
        for i = 1, 8 do
            if lines[i] then
                love.graphics.printf(lines[i], x, y, w, "left")
                local _, wrapped = love.graphics.getFont():getWrap(lines[i], w)
                y = y + lineH * math.max(1, #wrapped)
            end
        end
        return y
    end
    local function divider(y)
        love.graphics.setColor(1, 1, 1, 0.18)
        love.graphics.line(left, y, right, y)
        love.graphics.setColor(1, 1, 1, 1)
    end

    -- the stats, four columns
    local top = boxY + 58
    local widths = { 150, 200, 200, 110 }
    local gap = ((right - left) - (widths[1] + widths[2] + widths[3] + widths[4])) / 3
    local x, bottom = left, top
    for i, col in ipairs({ { "Health", health }, { "Defense", defense }, { "Damage", damage }, { "Run", run } }) do
        bottom = math.max(bottom, column(col[1], col[2], x, top, widths[i]))
        x = x + widths[i] + gap
    end
    divider(bottom + 6)

    -- increased damage, two short columns, and the buffs that are up beside them
    top = bottom + 14
    local inc = player.increasedDamage
    local first = { "All: " .. signedPct(Skills.increasedDamage(player, nil)),
                    "Magic: " .. signedPct(inc.magic), "Physical: " .. signedPct(inc.physical) }
    local second = { "Projectile: " .. signedPct(inc.projectile),
                     "Melee: " .. signedPct(inc.melee), "Ranged: " .. signedPct(inc.ranged) }
    bottom = column("Increased damage", first, left, top, 130)
    bottom = math.max(bottom, column("", second, left + 140, top, 130))
    local buffs = {}
    for _, line in ipairs(Golems.describeBuffs()) do table.insert(buffs, "Golem: " .. line) end
    for _, line in ipairs(Priest.describeAuras()) do table.insert(buffs, line) end
    if #buffs == 0 then buffs[1] = "(none right now)" end
    bottom = math.max(bottom, column("Buffs", buffs, left + 300, top, right - left - 300))
    divider(bottom + 6)

    -- the relics you hold, across the bottom
    local footerY = boxY + boxH - 22
    local relicY = bottom + 14
    local mx, my = love.mouse.getPosition()
    local drawRelicTip = RelicPanel.draw(player.relics, left, relicY, right - left, footerY - relicY - 4, mx, my)
    love.graphics.setColor(1, 1, 1, 1)
 
    love.graphics.printf(footer, boxX, footerY, boxW, "center")
    drawRelicTip()
end
 
-- Circles on the ground belonging to the hero whose turn it is
function sim.drawUnderHero()
    -- Orbital Strike warning circles
    for _, s in ipairs(strikes) do
        if not s.landed then
            local p = s.timer / C.ORBITAL_FALL_TIME
            love.graphics.setColor(0, 0, 0, 0.25 + 0.3 * p)   -- gets darker as the strike nears
            love.graphics.circle("fill", s.x, s.y, s.radius)
            love.graphics.setColor(0, 0, 0, 0.8)
            love.graphics.circle("line", s.x, s.y, s.radius)
        end
    end
 
    -- Celestial Cloak damage radius
    if player.cloakActive then
        local radius = C.CLOAK_RADIUS * Skills.mods(player, "celestial_cloak").area
        love.graphics.setColor(C.CLOAK_TINT[1], C.CLOAK_TINT[2], C.CLOAK_TINT[3], 0.15)
        love.graphics.circle("fill", player.x, player.y, radius)
        love.graphics.setColor(C.CLOAK_TINT[1], C.CLOAK_TINT[2], C.CLOAK_TINT[3], 0.6)
        love.graphics.circle("line", player.x, player.y, radius)
    end
    -- Immolate radius, while it is on
    if player.immolateOn and Skills.on(player, "immolate") then
        local r = getImmolateRadius()
        love.graphics.setColor(C.IMMOLATE_COLOR[1], C.IMMOLATE_COLOR[2], C.IMMOLATE_COLOR[3], 0.12)
        love.graphics.circle("fill", player.x, player.y, r)
        love.graphics.setColor(C.IMMOLATE_COLOR[1], C.IMMOLATE_COLOR[2], C.IMMOLATE_COLOR[3], 0.6)
        love.graphics.circle("line", player.x, player.y, r)
    end
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setColor(1, 1, 1, 1)
end

-- Where to stand to get a fallen hero up, and how far along it is
function sim.drawRevive()
    local r = C.COOP_REVIVE_RADIUS
    love.graphics.setColor(0.5, 1, 0.6, 0.12)
    love.graphics.circle("fill", player.x, player.y, r)
    love.graphics.setColor(0.5, 1, 0.6, 0.45)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", player.x, player.y, r)
    if (player.revive or 0) > 0 then
        love.graphics.setColor(0.65, 1, 0.7, 1)
        love.graphics.setLineWidth(5)
        love.graphics.arc("line", "open", player.x, player.y, r,
            -math.pi / 2, -math.pi / 2 + 2 * math.pi * player.revive, 48)
    end
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

function sim.drawNameTag()
    local me = sim.coop and sim.coop.localIndex or 1
    if Heroes.count() > 1 and not player.gone then      -- who is who
        local name = player.down and (Heroes.current() == me and "DOWN" or "DOWN - stand here")
            or Heroes.current() == me and "You" or "Partner"
        if player.down then sim.drawRevive() end
        love.graphics.setFont(defaultFont)
        love.graphics.setColor(0, 0, 0, 0.8)
        love.graphics.printf(name, player.x - 79, player.y - 41, 160, "center")
        if player.down then love.graphics.setColor(1, 0.45, 0.4, 1)
        elseif Heroes.current() == me then love.graphics.setColor(1, 0.9, 0.5, 1)
        else love.graphics.setColor(0.6, 0.85, 1, 1) end
        love.graphics.printf(name, player.x - 80, player.y - 42, 160, "center")
        love.graphics.setColor(1, 1, 1, 1)
    end
end

-- The hero whose turn it is, with their golems, weapon and effects
function sim.drawHero()
    if player.gone then return end
    Golems.draw()
    Warrior.drawAura()      -- Rage, under the sprite
    Priest.drawAuras()      -- the Priest's auras and Holy Blessing, under the sprite too
    Dwarf.drawGround()      -- Fissure's cracks

    -- Draw player (light blue while the cloak is active, red flash on top when hit)
    local flash = player.hitFlashTimer / C.HIT_FLASH_TIME
    local tr, tg, tb = 1, 1, 1
    if player.cloakActive then tr, tg, tb = C.CLOAK_TINT[1], C.CLOAK_TINT[2], C.CLOAK_TINT[3] end
    -- monster effects show on the player, the most pressing one winning
    local status = player.status
    if status.freeze > 0 then
        tr, tg, tb = 0.45, 0.75, 1
        love.graphics.setColor(0.6, 0.9, 1, 0.45)
        love.graphics.circle("fill", player.x, player.y, 28, 6)
    elseif status.burn > 0 then tr, tg, tb = 1, 0.55, 0.3
    elseif status.shock > 0 then tr, tg, tb = 1, 0.95, 0.35
    elseif status.poison > 0 then tr, tg, tb = 0.5, 1, 0.45
    elseif status.slow > 0 then tr, tg, tb = 0.7, 0.85, 1 end
    if not player.down then Effects.drawDash(player, untargetable() and 0.35 or 1) end
    -- Smoke Bomb: faded out while hidden
    love.graphics.setColor(tr, tg * (1 - 0.8 * flash), tb * (1 - 0.8 * flash), untargetable() and 0.35 or 1)
    if player.down then love.graphics.setColor(0.35, 0.35, 0.4, 0.6) end     -- fallen
    local sprite = playerSprites[player.spriteKey]
    if Priest.demon(player) then sprite = Skins.demonPriest() end     -- Demon Form, over any skin
    -- the Gunslinger's sheet shows whichever weapon is in hand
    local look = Gun.equipped() and Gun.look()
    if look then sprite = playerSprites[player.spriteKey .. "_" .. look] or sprite end
    local function figure()
        -- a skin with a sheet is drawn from it, in every direction; otherwise a swing or
        -- punch moves the sprite's own arm
        if not CharSheet.drawHero(sprite) then
            Anim.draw(player, sprite.image, 1.5, Warrior.armPose())
        end
        love.graphics.setColor(1, 1, 1, 1)
        Warrior.drawEyes()                  -- red while raging
        drawSmoke()
        -- a Ranger drawn from a sheet has the bow in the art
        if not player.down and not (Bow.equipped() and CharSheet.drewHero()) then
            Anim.drawWeapon(Bow.equipped() and Bow.pull() or 0, Gun.equipped() and { Gun.muzzle() } or nil)
        end
    end
    -- as the water has them, unless leaping across
    Wading.body(player, World.heroRadius(player), 12, 17, 0, player.dashing or Dwarf.leaping(), figure)
    Bow.draw()
    Bow.drawRain()
    Spells.draw(defaultFont)
    Warrior.draw()
    Dwarf.draw()            -- the hammer and what it struck
    sim.guardian.draw()         -- the shield
    sim.barrier.draw()          -- a bubble while there is barrier
    Brawler.draw()
    Cyber.draw()
    Gun.draw()
    Priest.draw()           -- beams, angels and Smite
 
    -- Arcane Orbit orbs (giant fireball sprite as a placeholder)
    if Skills.on(player, "arcane_orbit") then
        love.graphics.setColor(1, 1, 1, 1)
        local orbScale = C.ORBIT_SPRITE_SCALE * Skills.mods(player, "arcane_orbit").area
        for _, orb in ipairs(getOrbPositions()) do
            giantFireballAnimation:draw(giantFireballImage, orb.x, orb.y, 0,
                orbScale, orbScale, giantFireballW / 2, giantFireballH / 2)
        end
    end

    drawArrowPatches()       -- on the ground, under the enemies
    sim.traps.draw()
end

-- One monster's picture, wading if it stands in water (bats fly over it)
function sim.drawEnemy(e)
    if e.leap then          -- up in the air, over its own shadow
        local high = math.sin(math.min(1, e.leap.t / e.leap.time) * math.pi) * C.LEAP_HEIGHT
        love.graphics.setColor(0, 0, 0, 0.3)
        love.graphics.ellipse("fill", e.x, e.y + e.radius * 0.8, e.radius * 0.9, e.radius * 0.35)
        love.graphics.push()
        love.graphics.translate(0, -high)
        love.graphics.setColor(1, 1, 1, 1)
        sim.drawBody(e)
        love.graphics.pop()
        return
    end
    Wading.body(e, World.footprint(e), e.radius * 0.7, e.radius * 1.05, e.x * 0.05 + (e.maxHp or 0),
        e.kind == "bat" or e.warden ~= nil or e.fixed or e.flies,       -- never shown wading
        function() sim.drawBody(e) end)
end

-- On a walled map everyone and everything upright is drawn in order of their feet
function sim.drawStanding()
    local left, top = World.camera()
    local list = {}
    World.map().standing(list, left, top, screenWidth, screenHeight)
    for n = 1, Heroes.count() do
        local hero = Heroes.get(n)
        -- one swimming under or beyond a bridge goes down before it is drawn over them
        local under = hero.wet and not hero.hop and Forest.behindBridge(hero.x, hero.y)
        list[#list + 1] = { y = under and -2 or hero.y + 18, what = n, draw = function(which)
            local was = Heroes.current()
            Heroes.use(which)
            sim.drawHero()
            Heroes.use(was)
        end }
    end
    for _, e in ipairs(enemies) do
        -- one leaping is drawn over what it clears
        local under = e.wet and not e.hop and Forest.behindBridge(e.x, e.y)
        list[#list + 1] = { y = under and -2 or e.y + (e.feet or e.radius) + (e.leap and 150 or 0), what = e, draw = sim.drawEnemy }
    end
    sim.horde.standing(list, sim.drawBody)
    Depth.draw(list)
end

-- Small arrows at the edge of the screen toward monsters out of view, and the way on
function sim.drawBeyond()
    if not World.big or love.update ~= love.gameplay then return end
    local left, top = World.camera()
    local cx, cy = screenWidth / 2, screenHeight / 2
    local ex, ey = Forest.exit(round)
    if sim.walking and ex then
        local x, y = ex - left, ey - top
        local bob = math.sin(love.timer.getTime() * 5) * 5
        local a = math.atan2(y - cy, x - cx)
        if x > 30 and x < screenWidth - 30 and y > 30 and y < screenHeight - 30 then
            x, y, a = x - 40 + bob, y, 0                -- pointing through the open gate
        else
            local reach = math.min((cx - 30) / math.max(1e-6, math.abs(math.cos(a))),
                                   (cy - 30) / math.max(1e-6, math.abs(math.sin(a))))
            x, y = cx + math.cos(a) * (reach + bob - 5), cy + math.sin(a) * (reach + bob - 5)
        end
        love.graphics.setColor(1, 0.9, 0.35, 1)
        love.graphics.polygon("fill", x + math.cos(a) * 20, y + math.sin(a) * 20,
            x + math.cos(a + 2.4) * 18, y + math.sin(a + 2.4) * 18,
            x + math.cos(a - 2.4) * 18, y + math.sin(a - 2.4) * 18)
        love.graphics.setColor(0, 0, 0, 0.8)
        love.graphics.printf("The way on is open", 2, 112, screenWidth, "center")
        love.graphics.setColor(1, 0.92, 0.6, 1)
        love.graphics.printf("The way on is open", 0, 110, screenWidth, "center")
    end
    for _, e in ipairs(enemies) do
        local x, y = e.x - left, e.y - top
        if x < -e.radius or x > screenWidth + e.radius or y < -e.radius or y > screenHeight + e.radius then
            local a = math.atan2(y - cy, x - cx)
            local reach = math.min((cx - 14) / math.max(1e-6, math.abs(math.cos(a))),
                                   (cy - 14) / math.max(1e-6, math.abs(math.sin(a))))
            local ax, ay = cx + math.cos(a) * reach, cy + math.sin(a) * reach
            local size = e.kind == "boss" and 15 or 8
            love.graphics.setColor(e.kind == "boss" and 1 or 0.95, e.kind == "boss" and 0.75 or 0.25, 0.15, 0.9)
            love.graphics.polygon("fill", ax + math.cos(a) * size, ay + math.sin(a) * size,
                ax + math.cos(a + 2.4) * size, ay + math.sin(a + 2.4) * size,
                ax + math.cos(a - 2.4) * size, ay + math.sin(a - 2.4) * size)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

function sim.drawStrikes()
    -- Orbital Strike: falling sprite, then the blast flash
    for _, s in ipairs(strikes) do
        if s.landed then
            local a = s.blastTimer / C.ORBITAL_BLAST_TIME
            love.graphics.setColor(1, 0.7, 0.2, 0.6 * a)
            love.graphics.circle("fill", s.x, s.y, s.radius)
        else
            local p = s.timer / C.ORBITAL_FALL_TIME
            local startY = -bigHurtyW * C.ORBITAL_SPRITE_SCALE   -- once rotated, its width is the vertical length
            local y = startY + (s.y - startY) * p * p
            love.graphics.setColor(1, 1, 1, 1)
            bigHurtyAnimation:draw(bigHurtyImage, s.x, y, math.pi / 2, C.ORBITAL_SPRITE_SCALE, C.ORBITAL_SPRITE_SCALE, bigHurtyW / 2, bigHurtyH / 2)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

function sim.drawPartnerBar()
    local partner = Heroes.get(sim.coop and 3 - sim.coop.localIndex or 2)
    if partner.gone then return end
    local x, y, w = 12, screenHeight - 150, 175
    love.graphics.setFont(defaultFont)
    love.graphics.setColor(0, 0, 0, 0.65)
    love.graphics.rectangle("fill", x - 4, y - 18, w + 8, 34, 4, 4)
    love.graphics.setColor(0.6, 0.85, 1, 1)
    love.graphics.print("Partner: " .. partner.class.name .. (partner.down and " (down)" or ""), x, y - 16)
    love.graphics.setColor(0.25, 0.1, 0.1, 1)
    love.graphics.rectangle("fill", x, y + 2, w, 9, 3, 3)
    love.graphics.setColor(0.9, 0.25, 0.28, 1)
    if partner.hp > 0 then
        love.graphics.rectangle("fill", x, y + 2, w * math.min(1, partner.hp / partner.maxHp), 9, 3, 3)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- A thin red bar over each monster, showing the health it has left. A vampire has its
-- own, wider bar (see Vampire.drawOverlay).
function sim.drawHealthBars()
    for _, e in ipairs(enemies) do
        if e.kind ~= "vampire" and not e.warden and not e.stalker and not e.twin then   -- theirs is the bar at the top
            local w, h = e.radius * 2, 3
            local x, y = e.x - w / 2, math.max(2, e.y - e.radius * 1.5 - 5)
            love.graphics.setColor(0, 0, 0, 0.65)
            love.graphics.rectangle("fill", x - 1, y - 1, w + 2, h + 2)
            love.graphics.setColor(0.88, 0.12, 0.14, 1)
            love.graphics.rectangle("fill", x, y, w * math.max(0, math.min(1, e.enemy_hp / e.maxHp)), h)
            Spells.drawAfflictions(e, e.x, y - 1)       -- the elements on it, just above
        else
            Spells.drawAfflictions(e, e.x, e.y - e.radius * 1.2)
        end
    end
    Spells.drawIcicles()
    Spells.drawReactions(defaultFont)               -- a boil's steam and name
    love.graphics.setColor(1, 1, 1, 1)
end

-- One monster, standing or (from its death animation) tumbling. `flash` runs 1 to 0
-- after a hit.
function sim.drawBody(e, flash)
    flash = flash or e.hitFlash / C.ENEMY_HIT_FLASH_TIME
    local r, g, b = 1, 1, 1
    if e.slowTimer > 0 then r, g, b = 0.35, 0.6, 1 end                    -- slowed: blue
    if e.burnTime then r, g, b = 1, 0.55, 0.25 end                        -- on fire: orange
    if (e.stunTimer or 0) > 0 then r, g, b = 0.45, 0.9, 1 end             -- stunned: electric blue
    if (e.trapTimer or 0) > 0 then r, g, b = 0.7, 0.85, 0.45 end          -- in a Snare Trap: green
    if e.warden then
        love.graphics.setColor(r, g, b, 1)
        sim.warden.draw(e)
        Effects.drawHitPulse(flash, function() sim.warden.draw(e) end)
    elseif e.twin then
        love.graphics.setColor(r, g, b, 1)
        sim.twins.draw(e)
        Effects.drawHitPulse(flash, function() sim.twins.draw(e) end)
    elseif e.stalker then
        love.graphics.setColor(r, g, b, 1)
        sim.stalker.draw(e)
        Effects.drawHitPulse(flash, function() sim.stalker.draw(e) end)
    elseif e.fixed then
        -- a root tap is drawn by the map; only the hit shows
        if flash > 0 then
            love.graphics.setColor(1, 1, 1, 0.6 * flash)
            love.graphics.circle("fill", e.x, e.y - 8, e.radius)
        end
    elseif e.kind == "vampire" or e.kind == "bat" then
        Vampire.drawEnemy(e, r, g, b, flash)
    elseif e.kind == "worm" or e.kind == "mummy" then
        Desert.drawEnemy(e, r, g, b, flash)
    elseif e.kind == "darkmage" or e.kind == "mechamage" or e.kind == "sludge" then
        Foes.drawEnemy(e, r, g, b, flash)
    elseif sim.slimes.is(e) then            -- the forest's grunts, shooters and tanks
        sim.slimes.draw(e, r, g, b, flash)
    else
        local enemyType = C.ENEMY_TYPES[e.kind]
        -- the boss's designs have their own colors; shooters and tanks tint the grunt's
        local tint = e.kind == "boss" and { 1, 1, 1 } or enemyType.tint
        local scale = 1.5 * enemyType.radius / C.ENEMY_TYPES.grunt.radius
        local image = Monsters.image(e)     -- a design for each monster level
        local sheen = Levels.list[e.level].color
        local pulse = 0.5 + 0.5 * math.sin(love.timer.getTime() * 5)
        if sheen then       -- glow around it, in the level's color
            love.graphics.setColor(sheen[1], sheen[2], sheen[3], 0.3 + 0.15 * pulse)
            love.graphics.circle("fill", e.x, e.y, e.radius * C.HALO_SCALE)
            love.graphics.setColor(sheen[1], sheen[2], sheen[3], 0.9)
            love.graphics.circle("line", e.x, e.y, e.radius * C.HALO_SCALE)
        end
        love.graphics.setColor(r * tint[1], g * tint[2], b * tint[3], 1)
        Anim.draw(e, image, scale)
        Effects.drawHitPulse(flash, function() Anim.draw(e, image, scale) end)
    end
end

local function drawScreen()
    love.graphics.setFont(defaultFont)
 
    --draw game over screen if player is dead
    if love.update == love.gameover then
        love.graphics.clear(0, 0, 0)
        love.graphics.setColor(1, 0, 0)
        love.graphics.printf("GAME OVER", 0, screenHeight / 2 - 30, screenWidth, "center")
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("Reached round " .. round .. "  -  Kills: " .. score, 0, screenHeight / 2, screenWidth, "center")
        love.graphics.printf(sim.coop and "Press Enter for the lobby, or Escape to leave"
            or "Press Enter for a new run, or Escape for the main menu", 0, screenHeight / 2 + 30, screenWidth, "center")
        return
    end
    if love.update == love.online then
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(background, 0, 0, 0,
            screenWidth / background:getWidth(), screenHeight / background:getHeight())
        Online.draw()
        return
    end
    --draw main menu if in main menu state
    if love.update == love.menu then
        drawMenu()
        return
    end
    if love.update == love.mapeditor then
        MapEditor.draw(tutorialFont)
        return
    end
    if love.update == love.devmenu then
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(background, 0, 0, 0,
            screenWidth / background:getWidth(),
            screenHeight / background:getHeight())
        Dev.drawMenu(menuFont, tutorialFont)
        return
    end
    if love.update == love.skins then
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(background, 0, 0, 0,
            screenWidth / background:getWidth(),
            screenHeight / background:getHeight())
        Skins.draw()
        return
    end
    if love.update == love.records then
        Records.draw()
        return
    end
    -- draw tutorial if in tutorial state
    if love.update == love.tutorial then
        drawTutorial()
        return
    end
 
    love.graphics.setColor(1, 1, 1, 1)
 
    if love.update == love.introDialogue and pickingClass then
        Castle.draw(function() Arenas.draw(1) end)     -- round 1's map, for the summoning
        return
    end
    if love.update == love.transition then
        Portal.drawTravel(menuFont)
        return
    end
    if Brawler.smashing() or BossEntrance.active() or Effects.shaking() then    -- no blank edges while shaking
        love.graphics.push()
        World.attach()
        Arenas.draw(round, true)
        love.graphics.pop()
    end
    love.graphics.push()
    love.graphics.translate(Brawler.shake())     -- Final Smash jolts the world, not the HUD
    love.graphics.translate(BossEntrance.shake())
    love.graphics.translate(Effects.offset())
    World.attach()
    Arenas.draw(round, true)
    Arenas.drawHoles()
    Portal.draw(menuFont)
    BossEntrance.drawGround()
    Heroes.each(function()
        Brawler.drawGround()
        Sorcery.drawGround()
        Spells.drawGround()
    end)
 
    -- Boulder landing spots, filling in as the rock comes down
    for _, rock in ipairs(boulders) do
        local p = rock.timer / C.BOULDER_FLIGHT_TIME
        love.graphics.setColor(0.8, 0.1, 0.1, 0.15)
        love.graphics.circle("fill", rock.x, rock.y, C.BOULDER_BLAST_RADIUS)
        love.graphics.setColor(0.8, 0.1, 0.1, 0.35)
        love.graphics.circle("fill", rock.x, rock.y, C.BOULDER_BLAST_RADIUS * p)
        love.graphics.setColor(0.8, 0.1, 0.1, 0.9)
        love.graphics.circle("line", rock.x, rock.y, C.BOULDER_BLAST_RADIUS)
    end
 
    Heroes.each(sim.drawUnderHero)
    Pickups.draw()
 
    if World.big then
        Desert.drawGround()
        Desert.drawBombs()
        Foes.drawGround()
        sim.horde.drawGround()  -- summoning circles
        sim.warden.drawGround()
        sim.stalker.drawGround()
        sim.twins.drawGround()
        sim.drawStanding()      -- heroes, monsters, walls and trees, farther ones first
    else
        Heroes.each(sim.drawHero)
        Desert.drawGround()
        Desert.drawBombs()
        Foes.drawGround()
        for _, e in ipairs(enemies) do sim.drawEnemy(e) end
    end

    -- little flames on anything burning
    for _, e in ipairs(enemies) do
        if e.burnTime then
            for i = -1, 1 do
                local flick = math.sin(love.timer.getTime() * 14 + i * 2 + e.x) * 3
                local x, y = e.x + i * e.radius * 0.6, e.y + e.radius * 0.3
                love.graphics.setColor(1, 0.35, 0.05, 0.85)
                love.graphics.polygon("fill", x - 5, y, x + 5, y, x + flick * 0.5, y - 14 - flick)
                love.graphics.setColor(1, 0.85, 0.2, 0.95)
                love.graphics.polygon("fill", x - 2.5, y, x + 2.5, y, x + flick * 0.3, y - 7 - flick * 0.5)
            end
        end
    end
    sim.drawHealthBars()
    -- warnings go over every body, so none are hidden in a crowd
    for _, e in ipairs(enemies) do
        Anim.drawWarnings(e, Monsters.image(e))
    end
    Vampire.drawOverlay(defaultFont)
    Heroes.each(function() Gun.drawMarks() end)
    Foes.draw()
    Heroes.each(function() Sorcery.draw() end)
    Effects.draw()
    Gold.draw()
    sim.slimes.drawGlobs()
    Loot.draw(defaultFont)
    sim.stalker.drawAir()
    sim.twins.drawAir()
    Heroes.each(sim.drawNameTag)
    love.graphics.setColor(1, 1, 1, 1)
 
    -- Enemy shots: red orbs with a pale core
    for _, shot in ipairs(enemyShots) do
        if shot.seed then
            sim.warden.drawShot(shot)
        else
            local color = Levels.list[shot.level or 1].color or { 0.9, 0.1, 0.2 }
            love.graphics.setColor(color[1], color[2], color[3], 1)
            love.graphics.circle("fill", shot.x, shot.y, C.ENEMY_SHOT_RADIUS)
            love.graphics.setColor(0, 0, 0, 0.8)
            love.graphics.circle("line", shot.x, shot.y, C.ENEMY_SHOT_RADIUS)
            love.graphics.setColor(1, 0.85, 0.85, 1)
            love.graphics.circle("fill", shot.x, shot.y, C.ENEMY_SHOT_RADIUS * 0.4)
        end
    end
 
    -- Boulders in the air, arcing from the tank to the landing spot
    for _, rock in ipairs(boulders) do
        local p = rock.timer / C.BOULDER_FLIGHT_TIME
        local x = rock.fromX + (rock.x - rock.fromX) * p
        local y = rock.fromY + (rock.y - rock.fromY) * p - math.sin(p * math.pi) * C.BOULDER_ARC_HEIGHT
        love.graphics.setColor(0.35, 0.27, 0.22, 1)
        love.graphics.circle("fill", x, y, 18, 7)
        love.graphics.setColor(0.55, 0.45, 0.36, 1)
        love.graphics.circle("fill", x - 4, y - 5, 8, 5)
        love.graphics.setColor(0, 0, 0, 1)
        love.graphics.circle("line", x, y, 18, 7)
    end
    Heroes.each(function() Brawler.drawSmash() end)
    BossEntrance.drawBoss()
    love.graphics.pop()
    Brawler.drawShout(menuFont)
    love.graphics.push()
    World.attach()          -- shots, blasts and numbers are on the map too
 
    -- Draw bullets (yellow)
    love.graphics.setColor(1, 1, 1, 1)
    for _, b in ipairs(bullets) do
        if b.kind == "bullet" then
            Gun.drawBullet(b.x, b.y, b.angle)
        elseif b.kind == "piercing_round" then
            Gun.drawBullet(b.x, b.y, b.angle, 1.4, true)
        elseif b.kind == "giant_fireball" then
            giantFireballAnimation:draw(giantFireballImage, b.x, b.y, b.angle, b.scale, b.scale, giantFireballW / 2, giantFireballH / 2)
        elseif ARROW_KINDS[b.kind] then
            -- skill arrows are tinted and a little larger
            if b.kind == "explosive_arrow" then love.graphics.setColor(1, 0.6, 0.3, 1)
            elseif b.kind == "ice_arrow" then love.graphics.setColor(0.6, 0.9, 1, 1)
            elseif b.kind == "fire_arrow" then
                love.graphics.setColor(1, 0.45, 0.05, 0.45)         -- a flame trailing behind
                for i = 1, 3 do love.graphics.circle("fill", b.x - b.dx * i * 8, b.y - b.dy * i * 8, 9 - i * 2) end
                love.graphics.setColor(1, 0.3, 0.1, 1)
            end
            local s = b.kind == "arrow" and (b.power or 1) ^ 0.6 or 1.3
            if b.kind == "arrow" and (b.power or 1) > 1 then
                love.graphics.setColor(C.BOW_COLORS[b.power >= C.BOW_MULT[3] and 3 or 2])
            end
            arrowAnimation:draw(arrowImage, b.x, b.y, b.angle, s, s, arrowW / 2, arrowH / 2)
            love.graphics.setColor(1, 1, 1, 1)
        elseif b.kind == "orb" then
            orbAnimation:draw(orbImage, b.x, b.y, 0, 1, 1, orbW / 2, orbH / 2)
        else
            fireballAnimation:draw(fireballImage, b.x, b.y, b.angle, 1, 1, fireballW / 2, fireballH / 2)
        end
    end
 
    Heroes.each(sim.drawStrikes)

    for _, bl in ipairs(blasts) do
        local a = bl.timer / C.PORTAL_BLAST_TIME
        love.graphics.setColor(bl.color[1], bl.color[2], bl.color[3], 0.35 * a)
        love.graphics.circle("fill", bl.x, bl.y, bl.radius)
        love.graphics.setColor(bl.color[1], bl.color[2], bl.color[3], 0.9 * a)
        love.graphics.circle("line", bl.x, bl.y, bl.radius)
    end
    love.graphics.setColor(1, 1, 1, 1)
 
    -- Floating damage numbers (blue for magic, red for physical)
    love.graphics.setFont(damageFont)
    for _, n in ipairs(damageNumbers) do
        if n.stat ~= "player" and n.stat ~= "heal" then
            local alpha = 1 - (n.timer / C.DAMAGE_NUMBER_TIME)
            local c = (n.stat == "magic") and C.MAGIC_NUMBER_COLOR or C.PHYSICAL_NUMBER_COLOR
            if n.crit then c = C.CRIT_NUMBER_COLOR end
            love.graphics.setColor(0, 0, 0, alpha * 0.8)              -- shadow, so the number reads on any background
            love.graphics.print(n.text, n.x + 1, n.y + 1)
            love.graphics.setColor(c[1], c[2], c[3], alpha)
            love.graphics.print(n.text, n.x, n.y)
        end
    end
    love.graphics.setFont(defaultFont)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.pop()
    Portal.drawText(menuFont)
    sim.drawBeyond()        -- arrows toward monsters off the screen
 
    -- Red flash when hit, stronger at critical health (under the HUD, so HP stays readable)
    if player.screenFlashTimer > 0 and love.update == love.gameplay then
        local strength = player.screenFlashTimer / C.SCREEN_FLASH_TIME * player.screenFlashStrength
        love.graphics.setColor(1, 0, 0, C.SCREEN_FLASH_TINT * strength)
        love.graphics.rectangle("fill", 0, 0, screenWidth, screenHeight)
 
        -- Edge glow: nested outlines that get fainter toward the middle
        local step = 4
        love.graphics.setLineWidth(step)
        for inset = 0, C.SCREEN_FLASH_EDGE_WIDTH - step, step do
            local fade = 1 - inset / C.SCREEN_FLASH_EDGE_WIDTH
            love.graphics.setColor(0.8, 0, 0, C.SCREEN_FLASH_EDGE * fade * strength)
            love.graphics.rectangle("line", inset + step / 2, inset + step / 2,
                screenWidth - 2 * inset - step, screenHeight - 2 * inset - step)
        end
        love.graphics.setLineWidth(1)
    end
 
    -- Damage taken and healing: large, outlined, and drawn over the flash
    love.graphics.setFont(playerDamageFont)
    love.graphics.push()
    World.attach()
    for _, n in ipairs(damageNumbers) do
        if n.stat == "player" or n.stat == "heal" then
            local color = n.stat == "heal" and C.HEAL_NUMBER_COLOR or C.PLAYER_NUMBER_COLOR
            -- stays solid for the first half, then fades
            local alpha = math.min(1, 2 * (1 - n.timer / C.DAMAGE_NUMBER_TIME))
            local x, y = n.x - 50, n.y
            love.graphics.setColor(0, 0, 0, alpha)
            for ox = -2, 2, 2 do
                for oy = -2, 2, 2 do
                    love.graphics.printf(n.text, x + ox, y + oy, 100, "center")
                end
            end
            love.graphics.setColor(color[1], color[2], color[3], alpha)
            love.graphics.printf(n.text, x, y, 100, "center")
        end
    end
    love.graphics.pop()
 
    -- Draw UI/text: black, or white with a shadow on the dark maps
    love.graphics.setFont(hudFont)
    local darkMap = Arenas.isDark(round)
    local function hudText(text, y, align)
        if darkMap then
            love.graphics.setColor(0, 0, 0, 0.9)
            love.graphics.printf(text, 12, y + 2, screenWidth - 20, align)
            love.graphics.setColor(1, 1, 1, 1)
        else
            love.graphics.setColor(0, 0, 0)
        end
        love.graphics.printf(text, 10, y, screenWidth - 20, align)
    end
    drawHealthGlobe(C.HEALTH_GLOBE_X, screenHeight - C.HEALTH_GLOBE_BOTTOM, C.HEALTH_GLOBE_RADIUS)
    sim.barrier.drawHud(C.HEALTH_GLOBE_X, screenHeight - C.HEALTH_GLOBE_BOTTOM, C.HEALTH_GLOBE_RADIUS)
    if player.extraLife then        -- sitting on top of the globe while you carry one
        local art = RewardPick.picture("extra_life")
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(art, C.HEALTH_GLOBE_X,
            screenHeight - C.HEALTH_GLOBE_BOTTOM - C.HEALTH_GLOBE_RADIUS - 18, 0, 1.5, 1.5,
            art:getWidth() / 2, art:getHeight() / 2)
    end
    if Heroes.count() > 1 then sim.drawPartnerBar() end
    -- the status bar: buffs, then debuffs; each golem's health under it
    local barHeight = Buffs.draw(player, 10, 10, defaultFont)
    Golems.drawHud(defaultFont, 14, 10 + barHeight + (barHeight > 0 and 2 or 4))
    love.graphics.setFont(hudFont)
    if round > 0 and not sim.rpg then
        hudText("Round " .. round, 10, "right")
        hudText("Enemies left: " .. (toSpawn + #enemies + Desert.pending()), 42, "right")
    end
    do      -- scrap, under the round counters
        local text = tostring(player.gold)
        local tw = hudFont:getWidth(text)
        local tx = screenWidth - 10 - tw
        Gold.drawScrap(tx - 16, 74 + hudFont:getHeight() / 2, 9)
        love.graphics.setColor(0, 0, 0, 1)
        love.graphics.print(text, tx + 1, 75)
        love.graphics.setColor(0.85, 0.9, 1, 1)
        love.graphics.print(text, tx, 74)
        love.graphics.setColor(1, 1, 1, 1)
        if (player.slime or 0) > 0 or player.weapon == "wand" then      -- slime, under the scrap
            local slime = tostring(player.slime or 0)
            local sx = screenWidth - 10 - hudFont:getWidth(slime)
            sim.slimes.drawGlob(sx - 16, 100 + hudFont:getHeight() / 2, 20)
            love.graphics.setColor(0, 0, 0, 1)
            love.graphics.print(slime, sx + 1, 101)
            love.graphics.setColor(0.7, 1, 0.55, 1)
            love.graphics.print(slime, sx, 100)
            love.graphics.setColor(1, 1, 1, 1)
        end
        Spells.drawElementHud(hudFont, screenWidth - 10, 126)    -- the Wizard's element, under the slime
        Loot.drawToasts(hudFont, screenWidth - 10, Spells.equipped() and 154 or 128)   -- what was just picked up
    end
    Boss.draw(hudFont)
    sim.warden.drawTitle()
    sim.stalker.drawTitle()
    sim.twins.drawTitle()
    BossEntrance.drawTitle()
    if love.update == love.gameplay then Dev.drawHud(defaultFont) end
    love.graphics.setFont(defaultFont)
 
    -- Round progress bar along the bottom of the screen (fills as the wave is defeated)
    if not sim.rpg then
        local barX, barH = C.HEALTH_GLOBE_X + C.HEALTH_GLOBE_RADIUS + 14, 18     -- right of the health globe
        local barW = screenWidth - 10 - barX
        local barY = screenHeight - barH - 10
 
        local frac = (waveSize > 0) and (waveSize - toSpawn - #enemies - Desert.pending()) / waveSize or 0
 
        love.graphics.setColor(0, 0, 0, 0.6)                  -- background
        love.graphics.rectangle("fill", barX, barY, barW, barH, 4, 4)
        love.graphics.setColor(0.3, 0.85, 0.35, 1)            -- green fill
        love.graphics.rectangle("fill", barX, barY, barW * frac, barH, 4, 4)
        love.graphics.setColor(1, 1, 1, 0.8)                  -- outline
        love.graphics.rectangle("line", barX, barY, barW, barH, 4, 4)
    end
    love.graphics.setColor(1, 1, 1, 1)
 
    -- Mana bar above the skill bar (none with Blood Magic)
    if Skills.usesMana(player) and not Skills.bloodMagic(player) then
        local barW, barH = 240, 14
        local barX, barY = (screenWidth - barW) / 2, screenHeight - 94
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle("fill", barX, barY, barW, barH, 4, 4)
        love.graphics.setColor(0.25, 0.5, 1, 1)
        love.graphics.rectangle("fill", barX, barY, barW * math.max(0, player.mana) / player.maxMana, barH, 4, 4)
        love.graphics.setColor(1, 1, 1, 0.8)
        love.graphics.rectangle("line", barX, barY, barW, barH, 4, 4)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf("Mana " .. math.floor(player.mana) .. " / " .. fmt(player.maxMana), barX, barY, barW, "center")
        if hasSkill("backlash") then        -- what Backlash has stored, just above
            local full = math.min(1, (player.backlash or 0) / C.BACKLASH_CHARGE)
            love.graphics.setColor(0, 0, 0, 0.6)
            love.graphics.rectangle("fill", barX, barY - 9, barW, 6, 3, 3)
            love.graphics.setColor(0.7, 0.45, 1, 1)
            love.graphics.rectangle("fill", barX, barY - 9, barW * full, 6, 3, 3)
            love.graphics.setColor(1, 1, 1, 1)
        end
    end
 
    Warrior.drawMeter(screenHeight - 94)       -- Warriors have no mana either
    Brawler.drawMeter(screenHeight - 94)       -- Brawlers have no mana, so the place is free
    Gun.drawHud(screenHeight - 94, screenWidth)     -- and so do Gunslingers

    if love.update == love.gameplay then Warrior.drawRageText() end

    if love.update == love.gameplay or love.update == love.paused then
        drawSkillBar()
    end
    -- what the status bar icon under the mouse does
    if love.update == love.gameplay then Buffs.drawTooltip(defaultFont, screenWidth, screenHeight) end
 
    if love.update == love.shop then Shop.draw(player.gold) end

    -- Dialogue UI is drawn last so it sits on top of everything
    love.graphics.setColor(1, 1, 1, 1)
    if sim.coop then
        if love.update == love.upgrade then sim.drawChoosing() end
    elseif love.update == love.upgrade and pickingReward then
        rewardPicker.draw()
    else
        narrator:draw()
    end

    -- The element wheel, while the right button is held in a fight; let go unseen (the
    -- window lost the mouse) it takes what it points to, and the fight ending shuts it
    if Spells.wheelOpen() then
        if love.update ~= love.gameplay then sim.closeWheel(true)
        elseif not love.mouse.isDown(2) then sim.closeWheel() end
        Spells.drawWheel(hudFont)
    end

    --Draw pause menu if game is paused
    if love.update == love.paused then
        drawPauseMenu()
    end
end
 
-- love.update is swapped to change screens, so draw is the one place that runs every frame
function love.draw()
    Music.area(Levels.act(round or 0) == 1)      -- the forest has its own, peaceful music
    if love.update == love.gameplay then
        Music.set("play")
    elseif love.update == love.menu or love.update == love.records or love.update == love.tutorial
        or love.update == love.skins or love.update == love.online
        or love.update == love.devmenu or love.update == love.mapeditor or love.update == love.introDialogue then
        Music.set("menu", runPaused)    -- the story and class choice before a run count too
    elseif love.update == love.gameover then
        Music.set("stop")
    else
        Music.set("hold")     -- pause and upgrade screens: silent, keeping the position
    end
 
    if sim.coop then
        sim.asLocal(drawScreen)
    else
        drawScreen()
    end
    love.graphics.setFont(defaultFont)
    Music.drawNotice()
    local line, wrong
    if Replay.playing then
        line, wrong = Replay.status()
    elseif love.update ~= love.online then
        line, wrong = Online.status()
    end
    if line then
        local w = love.graphics.getFont():getWidth(line) + 24
        love.graphics.setColor(0, 0, 0, 0.75)
        love.graphics.rectangle("fill", (800 - w) / 2, 4, w, 20, 4, 4)
        love.graphics.setColor(wrong and 1 or 0.5, wrong and 0.4 or 1, 0.5, 1)
        love.graphics.printf(line, 0, 6, 800, "center")
        love.graphics.setColor(1, 1, 1, 1)
    end
end
 