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

Defeat enemies to fill the experience bar and choose upgrades. The game ends when your health reaches 0; press **Enter** to start a new run.
