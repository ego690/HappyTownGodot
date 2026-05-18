# Godot Export And Visual Check Notes

Use this as the manual release checklist for the current Godot port.

## Import Settings

- Building, tile, effect, hero, relic, visitor, and UI PNGs are synced under `godot/assets/**`.
- Runtime art lookup uses manifests; non-critical missing building variants fall back to a synced tile asset.
- Texture repeat should stay disabled for board/UI assets.
- Alpha PNGs should remain transparent after import.
- Board tile/building scale should be checked in editor at 1280x720 and one narrow desktop size.
- `npm run audit:godot-imports` writes `godot/data/manifests/import_audit.json` with texture/audio import status, alpha settings, repeat checks, and tile coverage notes.
- `npm run audit:godot-size` writes `godot/data/manifests/package_size_audit.json` with asset size by category, largest textures, largest audio files, and conversion/downscale decisions.
- `npm run audit:godot-ui` writes `godot/data/manifests/ui_scene_audit.json` with static scene checks for button sizes, long text, board scene presence, and visual consistency notes.
- `npm run audit:godot-export` writes `godot/data/manifests/export_audit.json` and confirms whether an actual Windows export artifact exists.

## Audio

- Audio ids are semantic and manifest-backed.
- Runtime filenames are preserved for now; `audio_filename_audit.json` records non-ASCII names, uppercase extensions, UTF-8 safety, and source-to-target mapping.
- Long WAV-to-Ogg conversion is a package-size decision, not required for the current playable milestone.

## Visual Smoke

Capture at least:

- Desktop 16:9 at 1280x720.
- Narrow desktop around 960x720.

Automated runtime captures are generated with:

```powershell
& 'D:\steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --path 'D:\HappyTown\godot' --script 'D:\HappyTown\godot\scripts\dev\VisualSmokeRunner.gd'
```

The manifest is `godot/data/manifests/visual_smoke.json`; screenshots are written under `godot/data/manifests/visual_smoke/`.
The current pass captures `desktop_16_9_main_menu.png`, `desktop_16_9_game.png`, and `desktop_narrow_game.png`.

Check:

- Top bar text does not clip.
- Blueprint dock scrolls and button text stays readable.
- Settings/debug controls are visible only in debug builds.
- Tutorial panel does not cover the primary target permanently.
- Board framing keeps all 5x7 cells visible.
- Tooltips stay inside the viewport.
- Palette remains warm cream, soft green, and sky-blue rather than drifting into a single-hue theme.
- Chinese display strings are present in exported content; final glyph coverage still needs visual screenshot confirmation on the target export runtime.

## Desktop Export

- Install Godot export templates for the pinned Godot version.
- Windows export preset lives at `godot/export_presets.cfg`.
- Icon and version fields are configured in the Windows preset.
- Export and run the Windows build.
- Verify `user://save.json` creation, load, and reset behavior.
- Verify music/SFX playback in exported build.

Current automation note: headless export can return success without producing an artifact when export templates are unavailable. Treat `export_audit.json.windows_exe_found` as the source of truth before marking the exported build as complete.

The current Windows export is present under `godot/exports/windows/`. `godot/data/manifests/export_smoke.json` records runtime checks for content loading, save load/write, audio manifest validation, music playback calls, and SFX playback calls. `npm run audit:godot-export` folds those results into `godot/data/manifests/export_audit.json` and reports the stable exported build size.

## Web Export

The Web export preset is now present and the latest static artifact audit finds `index.html`, `index.js`, `index.wasm`, and `index.pck` under `godot/exports/web/`.

Still treat browser runtime checks as manual release gates:

- Serve the folder over HTTP, not by opening `index.html` directly.
- Verify the first load completes on desktop Chrome/Edge.
- Click once in the canvas before checking audio, because browser audio unlock behavior is interaction-gated.
- Verify `user://` persistence maps to browser storage by saving, refreshing, and loading again.
- Check canvas scaling at one wide desktop size and one narrow desktop size.
