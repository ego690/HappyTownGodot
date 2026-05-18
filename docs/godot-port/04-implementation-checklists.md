# Godot Port Implementation Checklists

## Pre-Flight Checklist

- [ ] Confirm target Godot version.
- [ ] Confirm first export target: desktop, Web, or both.
- [ ] Decide whether the Godot project lives in `godot/` inside this repo or in a separate repo.
- [ ] Confirm GDScript-first approach.
- [ ] Confirm save schema v1.
- [ ] Confirm asset filename normalization policy.
- [ ] Confirm first milestone building subset.
- [ ] Confirm whether world map is deferred until after town-loop parity.

## Repository Setup

- [ ] Add `godot/` folder.
- [ ] Add `.godot/` to ignored editor cache if needed.
- [ ] Add Godot import artifacts policy to `.gitignore`.
- [ ] Add generated content output path.
- [ ] Add asset sync script.
- [ ] Add content export script.
- [ ] Add a Godot README with run instructions.

## Content Export Checklist

- [ ] Export constants.
- [ ] Export heroes.
- [ ] Export buildings.
- [ ] Export relics.
- [ ] Export consumables.
- [ ] Export levels.
- [ ] Export tutorial content.
- [ ] Export world map content after Phase 6 starts.
- [ ] Replace JS function fields with formula ids.
- [ ] Validate unique ids.
- [ ] Validate all referenced building ids.
- [ ] Validate all referenced relic ids.
- [ ] Validate every expected asset exists.
- [ ] Fail build on unsupported fields.

## Core Rules Checklist

- [ ] `get_pos`
- [ ] `get_nearby_cell_indices`
- [ ] `is_cell_expandable`
- [ ] `get_expansion_cost`
- [ ] `get_adjusted_building_cost`
- [ ] `get_level_for_day`
- [ ] `get_level_ticks`
- [ ] `get_quota_for_day`
- [ ] `calculate_prosperity_settlement`
- [ ] `calculate_building_income`
- [ ] `get_building_spawn_rate_multiplier`
- [ ] relic helpers
- [ ] scenario effects
- [ ] build effects
- [ ] item effects

## Board Gameplay Checklist

- [ ] Draw board background.
- [ ] Draw buildable cells.
- [ ] Draw locked cells.
- [ ] Draw void cells.
- [ ] Draw roads.
- [ ] Show placement preview.
- [ ] Validate placement.
- [ ] Place single-cell buildings.
- [ ] Place footprint buildings.
- [ ] Expand locked cells.
- [ ] Demolish buildings.
- [ ] Show tool progress.
- [ ] Start service phase.
- [ ] Advance service timer.
- [ ] Spawn visitors.
- [ ] Route visitors.
- [ ] Resolve customer consumption.
- [ ] Spawn coins.
- [ ] Collect coins.
- [ ] Spawn floating text.
- [ ] End day.
- [ ] Trigger failure destruction.

## UI Checklist

- [ ] Main menu.
- [ ] Settings.
- [ ] Hero select.
- [ ] Game top bar.
- [ ] Game side controls.
- [ ] Blueprint dock.
- [ ] Item and skill tray.
- [ ] Building tooltip.
- [ ] Shop screen.
- [ ] Blueprint pack opening overlay.
- [ ] Settlement panel.
- [ ] Victory screen.
- [ ] Game over screen.
- [ ] Meta unlock screen.
- [ ] World map screen.
- [ ] Tutorial overlay.

## Audio Checklist

- [ ] Audio manifest generated.
- [ ] BGM players.
- [ ] SFX player pool.
- [ ] Menu button SFX.
- [ ] UI click SFX.
- [ ] UI transition SFX.
- [ ] Blueprint select SFX.
- [ ] Shovel SFX.
- [ ] Book flip SFX.
- [ ] Build complete SFX.
- [ ] Coin pickup SFX.
- [ ] Shop and service BGM.
- [ ] Road roller BGM.
- [ ] Volume settings persist.

## Save Checklist

- [ ] Save file created.
- [ ] Save file loaded.
- [ ] Defaults applied when no save exists.
- [ ] Schema version stored.
- [ ] Meta currency stored.
- [ ] Building unlocks stored.
- [ ] Relic unlocks stored.
- [ ] Menu settings stored.
- [ ] Tutorial state stored.
- [ ] Corrupt save handling.
- [ ] Debug reset save command.

## Parity Fixtures

Create fixture JSON files in:

```text
godot/tests/fixtures/
```

Recommended fixtures:

- `income_basic_stall.json`
- `income_park_aura.json`
- `income_chain_identical.json`
- `income_relic_global_inc.json`
- `quota_day_curve.json`
- `settlement_basic_success.json`
- `blueprint_pack_seeded.json`
- `world_map_seeded_chapter_1.json`

Each fixture should include:

- input state
- expected output
- source web commit or date
- notes about random seed if applicable

## Test Strategy

### Unit Tests

Use GDScript tests or a lightweight test runner.

Priority tests:

- income calculations
- placement validation
- quota calculations
- settlement rewards
- pack opening
- save defaults
- world map generation

### Golden Parity Tests

For selected states, run the existing JS logic and Godot logic against the same fixture.

The result does not need to compare every animation or random effect. It should compare:

- final income
- costs
- inventory deltas
- relic deltas
- quota
- settlement reward
- world map topology where seeded

### Manual Smoke Tests

Run before each milestone demo:

- launch game
- start run
- place building
- start service
- collect coins
- finish day
- visit shop
- save and restart

## Risk Register

| Risk | Impact | Mitigation |
| --- | --- | --- |
| `App.jsx` state is too large to port directly | High | Split into command methods and scenes; do not translate one-to-one. |
| JS function fields cannot serialize | High | Convert to explicit formula ids and effect descriptors. |
| Chinese filenames or text encoding break imports | Medium | Use ASCII runtime filenames and UTF-8 JSON display text. |
| Rule parity drifts during rewrite | High | Build fixtures from current JS behavior before changing balance. |
| Visual polish consumes time before gameplay works | Medium | Use placeholder UI until the town loop is playable. |
| Web export becomes required late | Medium | Keep GDScript-first; avoid C# dependency. |
| Asset package becomes too large | Medium | Review texture/audio import settings after parity. |
| World map complexity blocks core port | Medium | Defer world map until town loop, shop, and save are stable. |

## Definition Of Done By Milestone

### Prototype Done

- [ ] Playable one-day loop.
- [ ] At least 5 buildings.
- [ ] Basic settlement.
- [ ] No editor errors.

### Alpha Done

- [ ] Full town loop.
- [ ] Shop and packs.
- [ ] Relics and consumables.
- [ ] Save/load.
- [ ] Core UI complete.
- [ ] Rule fixtures passing.

### Beta Done

- [ ] World map.
- [ ] Tutorial.
- [ ] Audio complete.
- [ ] Main visual effects complete.
- [ ] Desktop export.
- [ ] Known bugs triaged.

### Release Candidate Done

- [ ] Target exports built.
- [ ] Save migration tested.
- [ ] Performance pass complete.
- [ ] Asset size reviewed.
- [ ] No blocker bugs.
- [ ] README and release notes updated.

## Open Questions

- Should Godot live inside this repo under `godot/`, or become a new repository?
- Is Web export a hard requirement for the Godot version?
- Should world map be enabled in the Godot first public build?
- Should the port keep the exact current 5x7 board, or correct older docs that mention 5x5?
- Should Chinese display strings move into Godot translation files now or after parity?
- Do we preserve all debug/GM controls in development builds?

