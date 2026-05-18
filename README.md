# Happy Town Godot

This is the standalone native Godot 4.6.x project for Happy Town.

The web game now lives separately in `D:\HappyTown`; this repository contains the Godot runtime project, synced runtime assets, generated JSON content, Godot scenes, GDScript rules, tests, and Godot-specific porting notes.

## Run

Open this project root in Godot 4.6.x:

```powershell
& 'D:\steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --path 'D:\HappyTownGodot'
```

The boot scene loads `data/content/*.json`, initializes save data under `user://save.json`, applies the project theme, and routes to the main menu.

## Repository Policy

- Commit `assets/**`, `data/content/**`, stable manifests, `.import` files, scenes, scripts, and tests.
- Ignore `.godot/`, exported builds, generated smoke reports, and local captures.
- Attach exported Windows/Web builds to releases instead of committing them.
- Treat `D:\HappyTown` as the source web game only; do not mix new Godot runtime changes back into the web repository.

## Current Playable Surface

- Main menu, hero select, prep, service, settlement, shop, settings, and meta unlock screens.
- A 5x7 board with placement, footprint buildings, demolition, expansion, visitors, coin pops, quota resolution, and shop continuation.
- Content loaded from generated JSON under `data/content`.
- Runtime assets under `assets/**`, copied from the web version at the time the split was made.
- World map assets are present for later work, but the current Godot flow is structured around stage-based runs.

## Audits

The included npm scripts use only Node built-ins:

```powershell
npm run audit:imports
npm run audit:size
npm run audit:ui
npm run audit:export
npm run audit:milestone
```

Generated audit outputs are ignored by Git and written under `data/manifests/`.

## Export Smoke

After exporting the Windows preset, run:

```powershell
& 'D:\HappyTownGodot\exports\windows\HappyTown.exe' --script 'res://scripts/dev/ExportSmokeRunner.gd' -- --smoke-output=D:\HappyTownGodot\data\manifests\export_smoke.json
npm run audit:export
```

## Visual Smoke

```powershell
& 'D:\steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --path 'D:\HappyTownGodot' --script 'D:\HappyTownGodot\scripts\dev\VisualSmokeRunner.gd'
```

Screenshots and the visual smoke manifest are written under `data/manifests/visual_smoke/`.

## MCP Bridge

The project includes the copied Godot MCP bridge plugin:

- `addons/mcp_bridge`
- `mcp_bridge_game.gd`
- `mcp_ports.cfg`

The old local MCP source checkout under `D:\HappyTown\tools\godot-mcp` is intentionally not part of this repository.
