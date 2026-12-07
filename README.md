# CLAB Characters Mod (test)

Playable-character mod for [Cirno! Lifts a Boulder](https://store.steampowered.com/app/4173110/). Uses Godot 4.6's native `override.cfg` + `autoload_prepend`.

## Installation

1. Download `CharModTest-X.Y.Z.zip` from the [latest release](https://github.com/MaukWM/CLAB-Characters-Mod-Test/releases/latest)
2. Extract the zip contents into your game directory (right-click game in Steam → Manage → Browse Local Files)
3. You should see `override.cfg` and `charmodtest/` next to `Cirno! Lifts a Boulder.exe`
4. Launch the game

### Uninstall

Delete `override.cfg` and the `charmodtest/` folder from the game directory.

## Adding a character

A character is a folder under `charmodtest/characters/` with a `character.json` in it - no code
needed. The folder name is the id:

```json
{
	"display_name": "Marisa",
	"stats": {
		"jump_impulse_immediate": 21.0
	}
}
```

`stats` takes any exported property on the player. A character can also carry abilities and switch
off ones the game gives Cirno.

- [docs/CHARACTERS.md](docs/CHARACTERS.md) - every property that can be set, and the ones that must be set in pairs
- [docs/ABILITIES.md](docs/ABILITIES.md) - writing an ability, adding vs replacing the game's own
- [docs/GAME-NOTES.md](docs/GAME-NOTES.md) - what the mod relies on inside the game, for when a patch breaks it

### Giving a character a model

Put a `model.glb` in the character's folder, with an optional `texture.png` next to it:

```
charmodtest/characters/marisa/
  character.json
  model.glb      mesh + armature, exported from Blender
  texture.png    if this is provided, it will texture the model, if not code will default to what's in the .glb
  portrait.png   the picker portrait
```

The model is worn on Cirno's own skeleton, so it plays Cirno's animations. For that to look right:

- Build it on Cirno's rig and keep her bone names and rest pose. If extra bones are added, those will
  move rigidly with their nearest parent bone that Cirno has.
- Skin every mesh to the armature. Meshes that aren't skinned are skipped.
- Use one opaque texture. The model gets Cirno's material (unshaded, sharp pixels), so transparency
  and colour tints set in Blender are not kept. If you want this not to be overridden, please ask the dev nicely to make the necessary changes.

On load, the Output panel prints `CharModTest Model: loaded ...`, a line for each bone that follows a
parent, and a warning if the rig differs from Cirno's, so please always look at the logs when testing new models.

Not supported yet: the model's own animations and facial expressions (the face stays as painted).

## Development setup

From the repo root:

```powershell
powershell -ExecutionPolicy Bypass -File tools\dev-link.ps1
```

`charmodtest/` now shows up inside the decomp project and the Steam install as a junction - the folder
Godot edits *is* this repo. Open the decomp in Godot and it looks like this:

![charmodtest/ in the Godot FileSystem dock](docs/dev-setup-filesystem.png)

Launch the game (F5). On success the Output panel prints:

```
CharModTest: Mod initializing...
CharModTest: All systems ready.
```

It finds the decompiled project and the Steam install on its own - folder names don't matter. Pass
`-Decomp` / `-SteamDir` if it can't, or `-SkipSteam` / `-SkipDecomp` for one environment only.

Undo with `tools\dev-unlink.ps1`.

## Credits

- **Everlasting Maya** - Marisa's model and texture

## License

MIT
