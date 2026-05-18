# Data And Asset Migration

## Goals

The port should reuse the current project's content and art without requiring designers to re-enter data by hand.

Primary inputs:

- `src/config/gameContent.js`
- `src/config/draftGameContent.js`
- `src/config/draftBuildings.js`
- `src/config/levels.js`
- `src/config/worldMap.js`
- `src/config/worldMapChoices.js`
- `src/config/visitorAssets.js`
- `public/assets/**`
- existing manifests such as `public/assets/buildings/manifest.json`

Primary outputs:

- `godot/data/content/*.json`
- `godot/data/manifests/*.json`
- `godot/assets/**`
- optional Godot `.tres` resources after the JSON contract stabilizes

## Data Format Strategy

Use JSON for the first port because it is easy to generate from the current JS config and easy to diff in Git.

Later, high-touch content can move to Godot resources:

- `BuildingDefinition.tres`
- `RelicDefinition.tres`
- `LevelDefinition.tres`
- `HeroDefinition.tres`

Do not start with custom resources unless the team is ready to maintain editor tooling. JSON keeps migration lower-risk.

## Content Conversion Rules

### Plain Objects

Directly convert plain data fields:

```js
{
  id: 'BBQ',
  rarity: 'COMMON',
  tag: 'ECONOMY',
  tags: ['FOOD'],
  cost: 28,
  income: 8,
  tickRate: 2
}
```

Becomes:

```json
{
  "id": "BBQ",
  "rarity": "COMMON",
  "tag": "ECONOMY",
  "tags": ["FOOD"],
  "cost": 28,
  "income": 8,
  "tick_rate": 2
}
```

Use snake_case in Godot JSON only if the conversion is automated consistently. Otherwise preserve current camelCase for simpler diffing. Pick one style and keep it stable.

### Function Fields

Some building definitions include JS functions such as `dynamicIncome`.

Do not attempt to serialize functions. Replace them with explicit effect ids and parameter dictionaries.

Example:

```json
{
  "id": "CHAIN",
  "income_formula": {
    "type": "base_plus_cross_identical",
    "base": 6,
    "per_cross_identical": 5
  }
}
```

`Rules.gd` then resolves the formula.

Recommended formula ids:

- `static_income`
- `base_plus_cross_identical`
- `base_plus_tag_neighbors`
- `base_minus_tag_neighbors`
- `decline_per_use`
- `global_tag_count_bonus`
- `directional_count_bonus`
- `empty_plot_bonus`
- `wonder_count_bonus`

Current export mapping implemented in `scripts/exportGodotContent.mjs`:

| Exported formula id | Godot resolver | Main source shapes |
| --- | --- | --- |
| `decline_per_use_min` | `TownRules.calculate_base_income` | `POPUP` style cooldown income. |
| `decline_per_use` | `TownRules.calculate_base_income` | `declinePerUse` and draft decay effects. |
| `base_plus_uses` | `TownRules.calculate_base_income` | `CLASSIC` and self growth per use. |
| `base_plus_cross_identical` | `TownRules.calculate_base_income` | `CHAIN` style same-building cross bonus. |
| `base_plus_neighbor_tag` | `TownRules.calculate_base_income` | Single tag neighbor bonus. |
| `base_minus_neighbor_tag_min` | `TownRules.calculate_base_income` | Neighbor penalty with floor. |
| `base_plus_global_tag_count` | `TownRules.calculate_base_income` | Global tag count bonus. |
| `base_plus_cross_tag_count` | `TownRules.calculate_base_income` | Cross-neighbor tag count bonus. |
| `base_plus_direction_buildings` | `TownRules.calculate_base_income` | Directional row/column count bonus. |
| `neighbor_tag_expression` | `TownRules.calculate_base_income` | Mixed positive/negative neighbor tag formulas. |
| `draft_effects` | `TownRules.calculate_draft_effect_income` | Declarative draft building effects. |

### Effect Arrays

Keep these as declarative data:

- `incomeAura`
- `speedAura`
- `onBuildEffects`
- `scenarioEffects`
- world map reward effects

Example:

```json
{
  "income_aura": [
    {
      "mode": "CROSS",
      "target_tags": ["FOOD", "RETAIL"],
      "flat": 5
    }
  ]
}
```

### IDs

Preserve existing ids exactly:

- building ids such as `DRAFT_STALL`
- relic ids such as `ROLE_MAYOR_GRANT`
- hero ids such as `MAYOR`
- level ids
- world tile type ids

This makes parity checks and debugging much easier.

## Conversion Script

Create a script in:

```text
scripts/exportGodotContent.mjs
```

Responsibilities:

1. Import current JS config modules.
2. Normalize content into JSON-safe shapes.
3. Replace function fields with formula descriptors.
4. Write `godot/data/content/*.json`.
5. Write `godot/data/manifests/*.json`.
6. Validate every referenced asset path exists.
7. Fail if unsupported function fields remain.

Suggested command:

```bash
npm run export:godot-content
```

Suggested `package.json` script:

```json
{
  "scripts": {
    "export:godot-content": "node scripts/exportGodotContent.mjs"
  }
}
```

## Asset Import Rules

### Source To Target Mapping

| Current path | Godot path |
| --- | --- |
| `public/assets/buildings/*.png` | `godot/assets/buildings/*.png` |
| `public/assets/tiles/*.png` | `godot/assets/tiles/*.png` |
| `public/assets/ui/*.png` | `godot/assets/ui/*.png` |
| `public/assets/effects/*.png` | `godot/assets/effects/*.png` |
| `public/assets/heroes/*.png` | `godot/assets/heroes/*.png` |
| `public/assets/relics/*.png` | `godot/assets/relics/*.png` |
| `public/assets/visitors/*.png` | `godot/assets/visitors/*.png` |
| `public/assets/world-map/**` | `godot/assets/world_map/**` |
| `public/assets/audio/**` | `godot/assets/audio/**` |

Use a copy script rather than manually dragging files into the Godot project.

Recommended script:

```text
scripts/syncGodotAssets.ps1
```

The script should:

- copy only source assets, not generated review sheets
- preserve stable filenames
- remove no files by default
- print missing expected files
- optionally support a `-Prune` mode after manual approval

### Texture Import Settings

For the cozy board-game look, start with:

- Filter: enabled for UI and large character art.
- Mipmaps: disabled for pixel-tight UI if blurring appears.
- Repeat: disabled.
- Compression: lossless or high-quality VRAM compression depending on target.
- Detect 3D: disabled.

For board tiles and buildings:

- Keep transparent PNGs.
- Avoid re-scaling source files during import.
- Resize in nodes or via theme constants.

### Audio Import Settings

Current assets include WAV, MP3, and uppercase `.WAV`.

Target:

- Keep music loops as WAV or Ogg Vorbis.
- Convert long BGM to Ogg if package size becomes an issue.
- Normalize filenames to safe UTF-8 names or provide an audio manifest that maps stable ids to original files.

Recommended audio manifest:

```json
{
  "sfx_menu_button": {
    "path": "res://assets/audio/sfx/main_menu_button.mp3",
    "volume": 0.76
  },
  "bgm_main_menu_loop": {
    "path": "res://assets/audio/bgm/bgm_main_menu_loop.wav",
    "volume": 1.0,
    "loop": true
  }
}
```

## Filename Encoding

Some terminal output currently shows mojibake for Chinese labels and filenames. Before porting:

1. Confirm source files are UTF-8.
2. Prefer ASCII filenames for Godot runtime assets.
3. Keep Chinese display text in JSON or translation files.
4. Use id-to-path manifests instead of relying on localized filenames.

Example:

```json
{
  "sfx_shovel": {
    "source": "public/assets/audio/sfx/铲子.mp3",
    "target": "res://assets/audio/sfx/shovel.mp3"
  }
}
```

## ContentDB Loading Contract

`ContentDB.gd` should load all content once at boot.

Suggested internal structure:

```gdscript
var buildings_by_id: Dictionary = {}
var relics_by_id: Dictionary = {}
var heroes_by_id: Dictionary = {}
var levels: Array[Dictionary] = []
var audio_by_id: Dictionary = {}
```

Lookup methods should fail loudly in development:

```gdscript
func building(id: String) -> Dictionary:
    if not buildings_by_id.has(id):
        push_error("Missing building id: %s" % id)
        return {}
    return buildings_by_id[id]
```

## Save Data

Replace browser `localStorage` with:

```text
user://save.json
```

Schema v1:

```json
{
  "schema_version": 1,
  "meta_currency": 0,
  "unlocked_building_ids": [],
  "unlocked_relic_ids": [],
  "menu_settings": {
    "music_volume": 1.0,
    "sfx_volume": 1.0,
    "motion_enabled": true
  },
  "tutorial": {
    "first_run_completed": false
  }
}
```

Migration rule:

- Always include a schema version.
- Missing fields should be filled with defaults.
- Unknown fields should be preserved if possible.

## Validation Requirements

The content export step should validate:

- every building has `id`, `name`, `cost`, `income`, `rarity`, `tag`, `blueprintCost` or migrated equivalent
- every building asset slug resolves to tile/thumb/preview where expected
- every relic id is unique
- every hero references valid passive relics and starting inventory ids
- every level references valid building ids and scenario effect types
- every audio id resolves to a file
- no unsupported JS functions remain in exported JSON

The Godot boot step should validate:

- all content JSON files load
- required starting ids exist
- first level can be created
- default hero can start a run
- board constants match grid size

## Current Godot Runtime Notes

- `ContentDB.building_asset_path()` falls back to the first synced tile asset when a non-critical building art variant is missing.
- Audio runtime filenames are currently preserved, with stable semantic ids and source-to-target mappings emitted to `audio_manifest.json` and `audio_filename_audit.json`.
- Tutorial content is exported to `godot/data/content/tutorial.json` with `first_run_completed` as the first-run completion key.
