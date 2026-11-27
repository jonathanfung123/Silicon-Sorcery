# Silicon Sorcery

A top-down survival game built with [LÖVE](https://love2d.org/) (Love2D). Fight off waves of enemies, collect upgrades, and ascend along the Wizard or Cybernetic path.

## Requirements

[LÖVE 11.5](https://love2d.org/). There are no other dependencies; the Lua libraries are included in `libraries/`.

## Install LÖVE

- **Windows:** download the installer or zip from [love2d.org](https://love2d.org/).
- **macOS:** download the macOS zip from [love2d.org](https://love2d.org/), unzip it, and move `love.app` to `/Applications`. If macOS blocks it from opening, go to **System Settings → Privacy & Security** and choose **Open Anyway**.
- **Linux:** install the `love` package from your package manager (check that it is version 11.x), or use the AppImage from [love2d.org](https://love2d.org/).

## Get the game

```sh
git clone https://github.com/brandonfung3/Silicon-Sorcery.git
cd Silicon-Sorcery
```

You can also use **Code → Download ZIP** on GitHub and unzip it.

## Run the game

Run one of these from inside the project folder (the one containing `main.lua`).

**macOS**

```sh
/Applications/love.app/Contents/MacOS/love .
```

**Windows** (adjust the path if you installed LÖVE elsewhere)

```bat
"C:\Program Files\LOVE\love.exe" .
```

You can also drag the project folder onto `love.exe`.

**Linux**

```sh
love .
```

## How to play

On the main menu, press **Enter** to start or **T** for the tutorial.

| Action | Control |
| --- | --- |
| Move | WASD or arrow keys |
| Aim | Mouse (attacks fire automatically toward the cursor) |
| Dash | Space (toward the cursor) |
| Pause and view stats | Escape or E |
| Continue dialogue / confirm a choice | Space or Enter |
| Change dialogue selection | Up / Down arrows |

The game is played in rounds. Defeat every enemy in a wave to clear it, choose an upgrade, and the next round starts right away. There is no automatic healing between rounds: defeated enemies sometimes drop potions that restore 25% of your max health, with rarer blue-glow ones restoring 50% and gold ones 100%. Walk over a potion to drink it. Every 5th round also offers a Wizard or Cybernetic ascension (up to four per run). Rounds are endless and get harder. The game ends when your health reaches 0; press **Enter** to start a new run.

**Enemies**

- **Shooters** (purple, from round 3) keep their distance and fire slow shots you can dodge.
- **Tanks** (large and red, from round 6) are slow, very tough and hit twice as hard.

The opening story plays only the first time. After that, a new run just asks you to choose your starting set. To see the story again, delete the `intro_seen` file in the game's LÖVE save folder (on macOS, `~/Library/Application Support/LOVE/SiliconSorcery/`).
