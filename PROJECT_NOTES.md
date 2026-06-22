# Last Circle — project notes (keep this file for new agents)

This file records custom work done on the game so a new chat/agent can pick up quickly.

## If characters are missing

Character GLB files are **not always present** in the download folder. Run from the project root:

```powershell
.\fetch_assets.ps1
```

This downloads KayKit `Knight.glb`, `Rogue.glb`, textures, and creates `gunshot.wav` if missing.

## Custom features added

| Feature | Main files |
|---------|------------|
| Straight third-person camera | `scripts/player.gd` |
| Aim down sights (RMB) | `scripts/player.gd`, `scripts/net.gd`, `scripts/hud.gd` |
| Local body hidden in 1st person / aim; visible in 3rd person | `scripts/player.gd` (render layer 5) |
| Procedural buildings (not flat boxes) | `scripts/arena_building.gd`, `scripts/game.gd` |
| Bot ragdoll on death | `scripts/character_ragdoll.gd`, `scripts/bot.gd`, `scripts/base_character.gd` |
| Crosshair raycast shooting | `scripts/player.gd` |
| Asset restore script | `fetch_assets.ps1` |

## Controls

- **WASD** — move
- **Mouse** — aim
- **RMB** — aim down sights
- **LMB** — shoot
- **R** — reload
- **V** — toggle first/third person
- **Shift** — sprint
- **Space** — jump
- **Esc** — release mouse

## Re-export exe

After code changes, re-export in Godot: **Project → Export → Windows Desktop** → `export/LastCircle.exe`. The old exe does not update automatically.
