-- What the Hall of the Fallen says about each monster: what it does, then its story.
-- Keyed by the entry ids in bestiary.lua. The behaviour text describes boss.lua,
-- enemies.lua, vampire.lua, desert.lua and levels.lua, so keep it in step with them.

-- what each monster level adds, said after the kind's own behaviour
local EFFECTS = {
    "",
    " Quicker than most. Its hits shock you, halving your damage for a while.",
    " Its hits poison you, draining health and leaving you easier to hurt.",
    " Its hits set you alight, burning health and weakening your blows.",
    " Its hits freeze you solid, then leave you at a crawl.",
}

local GRUNT = "Rushes you, curving in to cut off your path, and punches after a short wind-up."
local SHOOTER = "Holds its distance, backing away if you close in, and fires volleys that grow with the rounds."
local TANK = "Slow and very tough. Lobs boulders where you stand and calls grunts to its side."
local VAMPIRE = "Hangs back and sends bats to circle and dive. After a bite from it or its swarm, health you lose feeds it. Its bats die with it."
local BOSS = "Fires rings and fans of shots, throws three boulders at once and calls in grunts."

local Lore = {}

local function add(id, kindText, level, story)
    Lore[id] = { does = kindText .. EFFECTS[level or 1], story = story }
end

-- Grunts
add("grunt.1", GRUNT, 1, "Built to patrol streets that no longer exist. When the worlds merged, nobody told the drones their city was gone, so everything they find is a trespasser.")
add("grunt.2", GRUNT, 2, "The old regime's polished rank and file. Their cells still hold a charge, and each one still salutes a commander who has not answered in years.")
add("grunt.3", GRUNT, 3, "Rebuilt from whatever the scrap heaps gave up. The green seep in its joints was coolant once. It has had time to become something worse.")
add("grunt.4", GRUNT, 4, "Your ritual's fire had to go somewhere. Some of it crawled into empty chassis and found it liked having hands.")
add("grunt.5", GRUNT, 5, "Posted to guard the cold vaults where the machines keep what they cannot afford to lose. It does not remember what that was.")

-- Shooters
add("shooter.1", SHOOTER, 1, "A drone given a gun and no instructions on when to stop. It counts every round it fires and has never once been asked for the total.")
add("shooter.2", SHOOTER, 2, "Marksmen of the old order, drilled never to let a target close. The live rounds were their own idea.")
add("shooter.3", SHOOTER, 3, "It loads its barrel from its own leaking body. The longer it survives, the less of it there is, and the more there is in the air.")
add("shooter.4", SHOOTER, 4, "An imp that learned the machines' favourite lesson: why walk up to something when you can set it on fire from over here?")
add("shooter.5", SHOOTER, 5, "Sentinels watch from afar. The frost on their sights never melts, and they have stopped trying to wipe it away.")

-- Tanks
add("tank.1", TANK, 1, "Made to knock down walls between districts. There are no districts now, only walls, and you look a lot like one.")
add("tank.2", TANK, 2, "A trooper bolted into a frame three times its size. The pilot stopped asking to be let out a long time ago.")
add("tank.3", TANK, 3, "Dozens of dead machines that refused to stay separate. Sometimes one of the voices inside still argues about which way to go.")
add("tank.4", TANK, 4, "A walking smelter that feeds on what it crushes. The grunts it calls are still warm.")
add("tank.5", TANK, 5, "The heavy guard of the cold vaults. It moves slowly because it has never needed to hurry: winter always arrives.")

-- Vampires
add("vampire.1", VAMPIRE, 1, "A noble of the darker world who watched the machines take it, and simply waited. Metal wears out. Thirst does not.")
add("vampire.2", VAMPIRE, 2, "He bought his title with stolen lightning. The Baron holds court on the broken power lines and charges his guests dearly.")
add("vampire.3", VAMPIRE, 3, "Older than either world. Where it feeds, the blood turns bad, and it has long since come to prefer the taste.")
add("vampire.4", VAMPIRE, 4, "First among the thirsting. He felt your ritual from across the void and has wanted to meet its author ever since.")
add("vampire.5", VAMPIRE, 5, "She froze her own heart so that nothing could stop it again. Her guests are kept in the ice until she is hungry.")

-- Bosses
add("boss.1", "Sleeps in his grove as a tree until you come near. Flings seeds and spores, raises roots, calls drones and sweeps with his arm, or below half health his saw. His root taps mend him until broken.", 1,
    "For a thousand years he kept the forest whole. The machines bored out his heartwood to learn whether old magic could be wired up like anything else. It could.")
add("boss.2", BOSS, 2, "Master of the live wire, who ruled the machine world by deciding who got power. You wanted to be synonymous with it. So did he.")
add("boss.3", BOSS, 3, "A demon of your old world that wore the machines like armour. Nothing grows where it steps, and it steps everywhere.")
add("boss.4", BOSS, 4, "The furnace that forged the invaders' bodies, up on its own two legs. It would like to melt you down and see what you are good for.")
add("boss.5", BOSS, 5, "Keeper of the long winter. It guards the stillness at the end of every machine, and your meddling has made a great deal of noise.")

-- Others
add("bat", "Fast and fragile. Circles you with its swarm, then dives through where you stood. Its bite feeds its vampire.", 1,
    "A vampire's eyes, teeth and errand runners. Each one carries a mouthful home and is never thanked.")
add("worm", "Tunnels under you, safe until cracks warn it is coming up. It bursts out, bites anything touching it, then digs down again.", 1,
    "The wastes swallowed whole cities when the worlds collided. Something had to grow big enough to eat them.")
add("mummy", "Runs at you, lights its fuse when close and explodes. Killing it while it is lit only delays the blast a moment.", 1,
    "Priests of a buried kingdom, wrapped for a quiet eternity. The machines dug them up and packed them with something that was not linen.")

-- Sludges: each is one element, so their effect is said here rather than by EFFECTS
local SLUDGE = "Crawls after you, leaving puddles behind it and spitting more. It bursts into a wide pool when it dies. "
add("sludge.3", SLUDGE .. "Its acid poisons you.", 1,
    "Every vat the machines ever poured away found its way to the same low ground. It has been crawling uphill ever since.")
add("sludge.4", SLUDGE .. "Its fire sets you alight.", 1,
    "Slag from the foundries that forgot to cool. It is looking for something to melt, and it is very patient.")
add("sludge.5", SLUDGE .. "Its ice freezes you.", 1,
    "Coolant from the cold vaults, leaking for a century. Whatever it passes over remembers winter.")

add("darkmage", "Hangs back and mends the most hurt monster, barely at all for a boss. Only when it is the last one standing does it turn its staff on you.", 1,
    "A scholar of your old world who heard what your ritual could do and chose the winning side. It keeps the machines whole in return for their secrets.")

add("mechamage", "Hangs back and powers up the monsters inside its ring: they hit harder and shrug off damage, bosses less so. It shoots only once no one but mages is left.", 1,
    "The machines' answer to wizardry. They studied what spilled out of your ritual, could not feel any of it, and built something to imitate it with a very large battery.")

return Lore
