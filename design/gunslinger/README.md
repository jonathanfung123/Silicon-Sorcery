# Gunslinger sheets (art only)

Directional sheets for the Gunslinger's Enforcer skin, like the Ranger's: 16 directions,
and in each, standing, walking, `aim`,
`fire` (muzzle flash and a casing thrown out) and `kick` (the recoil), standing and
on the move. There is one sheet per weapon: pistol, machine gun, grenade launcher and siege
launcher. The GIFs show them laid out like a compass.

The gun is always in the right hand, so the west side is drawn, not mirrored: 16 rows
(S, SSE … N, then SSW … NNW). Facing west the gun is on the far side, behind the body and
the left arm that steadies it. A mirror would swap it into the left hand.

Made by `tools/gunslinger_sheet.py` (no Pillow needed). They live here, not in `sprites/`,
because the game picks up any `sprites/<skin>_sheet.png` on its own. To put them in the
game:

1. `python3 tools/gunslinger_sheet.py --install` writes them to `sprites/`.
2. `gun.lua` picks the frames: `aim` while the button is held, `fire` for a beat on each
   shot, then `kick`, the way `bow.lua` picks the Ranger's.
3. `main.lua` stops drawing the separate gun over a sheet that already holds one (as it
   does for the bow), and `Gun.muzzle` takes the muzzle from the sheet's aim.
4. `charsheet.lua` uses a sheet's own west rows when it has them: in `CharSheet.facing`,
   a row that would be mirrored (-1) becomes its west name unmirrored (SSE → SSW, SE → SW,
   ESE → WSW, E → W, ENE → WNW, NE → NW, NNE → NNW) if the sheet has that row.
