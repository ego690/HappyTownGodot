# Migration Roadmap

## Strategy

Port in playable vertical slices. Each phase should leave the Godot project runnable.

The migration should prioritize gameplay parity before presentation polish:

1. Make the core board loop work.
2. Make the economy and rules match.
3. Add shop, packs, relics, and meta progression.
4. Add world map.
5. Polish UI, effects, animation, audio, and tutorial.

Current status: phases 0-5 and the first tutorial pass are implemented in the Godot project, with world map still intentionally deferred. The runnable loop covers hero select, town prep, service visitors, coins, settlement, shop, meta unlocks, settings, tutorial state, and rule tests.

## Phase 0: Project Bootstrap

Objective: create a Godot project that can load content and show a placeholder menu.

Tasks:

- Create `godot/project.godot`.
- Configure autoloads: `SceneRouter`, `GameState`, `ContentDB`, `SaveService`, `AudioService`.
- Add `Boot.tscn` and `MainMenu.tscn`.
- Add generated `godot/data/content/*.json`.
- Add first asset sync script.
- Load building, hero, relic, level, and audio manifests.

Acceptance:

- Godot project opens without import errors.
- Boot scene loads content and save data.
- Main menu appears.
- ContentDB can look up `MAYOR`, `DRAFT_STALL`, `BBQ`, and first level.

## Phase 1: Minimal Town Loop

Objective: reach a playable town board without shop or meta complexity.

Scope:

- one hero
- one level
- limited building set
- board placement
- service timer
- visitor spawn
- income calculation
- quota check
- settlement panel

Port these first:

- `src/config/constants.js`
- `src/logic/geometry.js`
- `src/logic/cellState.js`
- core parts of `src/logic/rules.js`
- core parts of `src/logic/customerEngine.js`
- simple data from `src/config/gameContent.js`

Acceptance:

- Start a run.
- Board shows 5x7 grid with locked and buildable cells.
- Place a building from inventory.
- Start service phase.
- Visitors move to buildings.
- Income is produced and collected.
- Day ends in success or failure.
- Settlement values match the web version for the same fixture state.

## Phase 2: Full Building Rules

Objective: port building income, auras, dynamic formulas, footprints, and level modifiers.

Port:

- all current building definitions
- `calculateBuildingIncome`
- `getBuildingSpawnRateMultiplier`
- `getAdjustedBuildingCost`
- expansion cost
- footprint placement
- on-build effects
- temporary disabled cell logic
- doom line effects

Acceptance:

- Every building id in `public/assets/buildings/manifest.json` loads in Godot.
- All exported buildings can appear in inventory.
- Placement validation handles footprints and blocked cells.
- Rule fixture tests pass against known web outputs.

## Phase 3: Shop, Blueprints, Items, And Relics

Objective: restore the between-day roguelite economy.

Port:

- `src/logic/blueprintPacks.js`
- `src/logic/relicEffects.js`
- `src/logic/runSetup.js`
- consumable item effects
- shop refresh logic
- relic purchase logic
- blueprint recycling
- pack opening UI

Acceptance:

- Shop appears after successful settlement.
- Blueprint packs open and grant choices.
- Relics modify costs/income/timing correctly.
- Consumables can be bought, held, used, and consumed.
- Inventory persists across the run.

## Phase 4: Meta Progression And Settings

Objective: support long-term progression and player settings.

Port:

- `src/logic/metaProgress.js`
- unlock costs
- hero starting inventory
- role passive relics
- menu settings
- tutorial completion flag

Acceptance:

- Save file is created at `user://save.json`.
- Meta currency changes after victory/failure.
- Unlocks persist after restarting the game.
- Music and SFX volume persist.
- Reset unlocks/debug options are available in development builds if needed.

## Phase 5: Presentation Parity

Objective: make the Godot version feel like the current game rather than a rules prototype.

Port or rebuild:

- top bar
- side controls
- blueprint dock
- item and skill tray
- settings menu
- tooltips
- settlement screens
- game over and victory screens
- visitor sprites
- coin sprites and pickup feel
- road roller failure sequence
- BGM and SFX hooks

Acceptance:

- Every major current screen has a Godot equivalent.
- Audio transitions work.
- The board is readable at desktop and target mobile aspect ratios.
- No essential text overlaps or clips.
- The game can be played without debug controls.

## Phase 6: World Map

Objective: port the world map after the core run loop is stable.

Port:

- `src/config/worldMap.js`
- `src/config/worldMapChoices.js`
- `src/logic/worldMapGeneration.js`
- `src/logic/worldMapRules.js`
- `src/logic/worldMapRewards.js`
- `src/logic/worldMapBalance.js`
- `src/logic/worldMapContent.js`
- `src/logic/worldMapEncounters.js`

Acceptance:

- A chapter map generates deterministically from seed.
- Fog reveal works.
- Player movement works.
- Instant rewards and choices resolve.
- Encounter tiles launch town runs with modified levels.
- Boss completion advances chapter.
- Final world summary works.

## Phase 7: Tutorial And UX Polish

Objective: recover onboarding and player guidance.

Port:

- `src/config/tutorialContent.js`
- first-run tutorial flow
- tutorial target layout
- tooltip behavior
- empty/error states
- button hover/click SFX

Acceptance:

- First run guides the player through selection, placement, service, and settlement.
- Tutorial completion saves.
- Tutorial can be reset from settings.

## Phase 8: Export And Release Prep

Objective: produce distributable builds.

Targets to decide:

- Windows desktop
- macOS desktop
- Web
- Android/iOS if mobile becomes a target

Important constraint:

- Godot 4 C# projects currently cannot export to Web. If Web remains a target, keep the project GDScript-first.

Acceptance:

- Desktop export runs cleanly.
- Web export runs cleanly if targeted.
- Save/load works on each target.
- Audio works after export.
- Asset package size is reviewed.
- No editor-only files are included in release builds.

## Parallel Workstreams

### Engineering

- Godot project bootstrap.
- Content export scripts.
- Core rules port.
- Scene implementation.
- Tests and parity fixtures.

### Art And UI

- Confirm import settings.
- Normalize runtime filenames.
- Create Godot theme.
- Build UI scenes.
- Verify board readability.

### Design And Balance

- Define parity fixtures.
- Validate income and quota curves.
- Validate shop and pack rates.
- Review world map after port.

## Suggested First Two-Week Sprint

Week 1:

- Create Godot project.
- Add autoloads and boot flow.
- Export content JSON for constants, heroes, first level, and first 8-10 buildings.
- Sync core assets.
- Build placeholder board scene.

Week 2:

- Implement placement.
- Implement service timer.
- Port basic income calculation.
- Spawn visitors.
- Spawn and collect coins.
- Add daily settlement.
- Add three parity fixtures against the web rules.

Sprint demo:

- Start as Mayor.
- Place three buildings.
- Run one day.
- Hit quota and show settlement.
