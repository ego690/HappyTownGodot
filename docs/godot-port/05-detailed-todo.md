# Godot Port Detailed Todo

This is the execution-level todo list for the Happy Town Godot port. Each item should be small enough to become a GitHub issue, local task, or short implementation branch.

Status legend:

- [ ] Not started
- [~] In progress
- [x] Done
- [!] Blocked or needs decision

## 0. Decisions And Scope Lock

### 0.1 Project Placement

- [x] Decide whether the Godot project lives in this repo under `godot/`.
- [x] Decide whether the web version remains active during the port.
- [x] Decide whether generated Godot content is committed or regenerated during build.
- [x] Decide whether exported Godot builds are committed, ignored, or attached to releases only.
- [x] Document the chosen repo layout in `docs/godot-port/README.md`.

### 0.2 Export Targets

- [x] Confirm first target platform: Windows desktop.
- [x] Confirm whether Web export is required for first playable build.
- [x] Confirm whether mobile layout is in scope for the first Godot milestone.
- [x] Confirm whether Steam or itch.io packaging is a future requirement.
- [x] Record target platforms and constraints in the Godot README.

### 0.3 Engine And Language

- [x] Install and pin Godot 4.6.x.
- [x] Confirm GDScript-first implementation.
- [x] Confirm no C# dependency for the first port.
- [x] Confirm minimum renderer mode: Compatibility or Forward+.
- [x] Record engine version in `godot/project.godot` and docs.

### 0.4 Feature Scope

- [x] Confirm Phase 1 includes only the town board loop.
- [x] Confirm shop is Phase 3, not Phase 1.
- [x] Confirm world map is deferred until Phase 6.
- [x] Confirm tutorial is deferred until after basic UI parity.
- [x] Confirm debug/GM controls are development-only.
- [x] Confirm first playable building subset.

## 1. Repository Setup

### 1.1 Folder Structure

- [x] Create `godot/`.
- [x] Create `godot/scenes/`.
- [x] Create `godot/scripts/`.
- [x] Create `godot/scripts/autoload/`.
- [x] Create `godot/scripts/logic/`.
- [x] Create `godot/scripts/game/`.
- [x] Create `godot/scripts/ui/`.
- [x] Create `godot/data/content/`.
- [x] Create `godot/data/manifests/`.
- [x] Create `godot/assets/`.
- [x] Create `godot/tests/fixtures/`.

### 1.2 Git Ignore And Generated Files

- [x] Inspect current `.gitignore`.
- [x] Add Godot editor cache ignore rules if absent.
- [x] Add export build output ignore rules.
- [x] Decide whether `.import`/`.godot/imported` artifacts are committed.
- [x] Add generated content output policy comments.
- [!] Verify `git status` only shows intended Godot files after opening project.

### 1.3 Godot Project Bootstrap

- [x] Create `godot/project.godot`.
- [x] Set project name to Happy Town.
- [x] Set main scene to `Boot.tscn`.
- [x] Configure display resolution.
- [x] Configure stretch mode.
- [x] Configure default texture filter.
- [x] Configure audio buses: `Master`, `Music`, `SFX`.
- [x] Configure input actions for mouse/touch, cancel, confirm, debug.

### 1.4 Developer Run Instructions

- [x] Add `godot/README.md`.
- [x] Document required Godot version.
- [x] Document how to open the project.
- [x] Document how to sync assets.
- [x] Document how to export content JSON.
- [x] Document how to run smoke tests.
- [x] Document where saves are stored.

## 2. Data Export Pipeline

### 2.1 Export Script Skeleton

- [x] Create `scripts/exportGodotContent.mjs`.
- [x] Add `export:godot-content` script to `package.json`.
- [x] Import `src/config/constants.js`.
- [x] Import `src/config/gameContent.js`.
- [x] Import `src/config/draftGameContent.js`.
- [x] Import `src/config/draftBuildings.js`.
- [x] Import `src/config/levels.js`.
- [x] Create output writer for `godot/data/content/`.
- [x] Create output writer for `godot/data/manifests/`.

### 2.2 Constants Export

- [x] Export `GRID_ROWS`.
- [x] Export `GRID_COLS`.
- [x] Export `TOTAL_CELLS`.
- [x] Export `TOTAL_TICKS`.
- [x] Export `CAMPAIGN_LEVEL_COUNT`.
- [x] Export `CELL_SIZE`.
- [x] Export `CELL_GAP`.
- [x] Export `CANVAS_WIDTH`.
- [x] Export `CANVAS_HEIGHT`.
- [x] Add validation that `TOTAL_CELLS == GRID_ROWS * GRID_COLS`.
- [x] Add validation that canvas dimensions match formula.

### 2.3 Building Export

- [x] Export every `BUILDINGS` entry.
- [x] Preserve building ids exactly.
- [x] Preserve rarity ids exactly.
- [x] Preserve tag ids exactly.
- [x] Preserve `tags`.
- [x] Preserve `cost`.
- [x] Preserve `income`.
- [x] Preserve `tickRate`.
- [x] Preserve `desc`.
- [x] Preserve `blueprintCost`.
- [x] Preserve `isBuff`.
- [x] Preserve `noDemolish`.
- [x] Preserve `directionMark`.
- [x] Preserve `footprint`.
- [x] Preserve `incomeAura`.
- [x] Preserve `speedAura`.
- [x] Preserve `onBuildEffects`.
- [x] Preserve draft metadata such as pack name where present.
- [x] Convert `dynamicIncome` functions into formula descriptors.
- [x] Convert `declinePerUse` into declarative formula/effect data.
- [x] Fail export when an unsupported function field is found.
- [x] Generate `buildings.json`.

### 2.4 Formula Descriptor Work

- [x] Inventory all current `dynamicIncome` function shapes.
- [x] Define formula id for each shape.
- [x] Write mapping table in `02-data-and-assets.md`.
- [x] Implement JS export conversion for each formula.
- [x] Add exported parameters for each formula.
- [x] Create fixture for each formula type.
- [x] Add validation that every formula has required parameters.

### 2.5 Hero Export

- [x] Export every `HEROES` entry.
- [x] Preserve hero ids.
- [x] Preserve name.
- [x] Preserve description.
- [x] Preserve quote.
- [x] Preserve passive text.
- [x] Preserve active name.
- [x] Preserve active description.
- [x] Preserve max uses.
- [x] Export `ROLE_PASSIVE_RELIC_IDS`.
- [x] Export `HERO_STARTING_BLUEPRINTS`.
- [x] Validate every starting blueprint id exists.
- [x] Validate every role relic id exists.
- [x] Generate `heroes.json`.

### 2.6 Relic Export

- [x] Export every `RELICS` entry.
- [x] Preserve relic ids.
- [x] Preserve name.
- [x] Preserve desc.
- [x] Preserve cost.
- [x] Preserve role relic flag.
- [x] Export new relic id constants from `relicEffects.js` if needed.
- [x] Validate every relic has display data.
- [x] Generate `relics.json`.

### 2.7 Consumable Export

- [x] Export every `CONSUMABLES` entry.
- [x] Preserve ids.
- [x] Preserve names.
- [x] Preserve type.
- [x] Preserve desc.
- [x] Preserve cost.
- [x] Map each consumable type to a Godot item handler.
- [x] Generate `consumables.json`.

### 2.8 Level Export

- [x] Export `LEVELS`.
- [x] Export `ENDLESS_LEVEL_OVERRIDES`.
- [x] Preserve level ids.
- [x] Preserve level names.
- [x] Preserve time modifiers.
- [x] Preserve initial cells.
- [x] Preserve buildable cells.
- [x] Preserve scenario effects.
- [x] Preserve cost modifiers.
- [x] Preserve income modifiers.
- [x] Preserve quota modifiers.
- [x] Validate all referenced building ids.
- [x] Generate `levels.json`.

### 2.9 Tutorial Export

- [x] Export first-run tutorial key.
- [x] Export tutorial step ids.
- [x] Export tutorial copy.
- [x] Export target ids.
- [x] Generate `tutorial.json`.

### 2.10 World Map Export

- [x] Defer until Phase 6 starts.
- [!] Export world tile types.
- [!] Export chapter definitions.
- [!] Export world map choices.
- [!] Export encounter definitions.
- [!] Export reward tables.
- [!] Export balance constants.
- [!] Generate world map JSON files.

## 3. Asset Sync Pipeline

### 3.1 Sync Script

- [x] Create `scripts/syncGodotAssets.ps1`.
- [x] Copy `public/assets/buildings` to `godot/assets/buildings`.
- [x] Copy `public/assets/tiles` to `godot/assets/tiles`.
- [x] Copy `public/assets/ui` to `godot/assets/ui`.
- [x] Copy `public/assets/effects` to `godot/assets/effects`.
- [x] Copy `public/assets/heroes` to `godot/assets/heroes`.
- [x] Copy `public/assets/relics` to `godot/assets/relics`.
- [x] Copy `public/assets/visitors` to `godot/assets/visitors`.
- [x] Copy `public/assets/world-map` to `godot/assets/world_map`.
- [x] Copy `public/assets/audio` to `godot/assets/audio`.
- [x] Print copied file count by category.
- [x] Print missing source folders.
- [x] Avoid deleting target files by default.
- [x] Add optional prune mode after manual approval.

### 3.2 Filename Normalization

- [x] Identify audio files with Chinese filenames.
- [x] Identify files with uppercase extensions.
- [x] Decide whether to rename runtime copies to ASCII.
- [x] Create source-to-target filename mapping.
- [x] Generate `audio_manifest.json` from mapping.
- [x] Generate `asset_manifest.json` for non-audio categories if useful.
- [x] Validate every target filename is UTF-8 safe.

### 3.3 Building Assets

- [x] Read `public/assets/buildings/manifest.json`.
- [x] Validate every building slug has `tile` image where expected.
- [x] Validate every building slug has `thumb` image where expected.
- [x] Validate every building slug has `preview` image where expected.
- [x] Generate Godot building asset manifest.
- [x] Add placeholder handling for missing non-critical art.

### 3.4 Godot Import Settings

- [x] Open project once to generate import metadata.
- [x] Review building texture import settings.
- [x] Review UI texture import settings.
- [x] Review effect texture import settings.
- [x] Review audio import settings.
- [x] Disable repeat where not needed.
- [x] Confirm alpha transparency on PNGs.
- [x] Confirm scale quality on board tile sprites.

## 4. Godot Autoloads

### 4.1 ContentDB

- [x] Create `ContentDB.gd`.
- [x] Load `constants.json`.
- [x] Load `buildings.json`.
- [x] Load `heroes.json`.
- [x] Load `relics.json`.
- [x] Load `consumables.json`.
- [x] Load `levels.json`.
- [x] Load asset manifests.
- [x] Expose `building(id)`.
- [x] Expose `hero(id)`.
- [x] Expose `relic(id)`.
- [x] Expose `consumable(id)`.
- [x] Expose `level_for_day(day, endless)`.
- [x] Add development error for missing ids.
- [x] Add boot validation method.

### 4.2 SaveService

- [x] Create `SaveService.gd`.
- [x] Define save schema version.
- [x] Define default save dictionary.
- [x] Implement `load_save()`.
- [x] Implement `save_now()`.
- [x] Implement `apply_defaults()`.
- [x] Implement corrupt save backup behavior.
- [x] Implement reset save for debug builds.
- [x] Save meta currency.
- [x] Save unlocked building ids.
- [x] Save unlocked relic ids.
- [x] Save menu settings.
- [x] Save tutorial state.

### 4.3 AudioService

- [x] Create `AudioService.gd`.
- [x] Load audio manifest.
- [x] Create BGM player.
- [x] Create SFX player pool.
- [x] Implement `play_music(id)`.
- [x] Implement `stop_music()`.
- [x] Implement `play_sfx(id)`.
- [x] Implement music volume setter.
- [x] Implement SFX volume setter.
- [x] Route music to `Music` bus.
- [x] Route SFX to `SFX` bus.
- [x] Test repeated SFX playback.
- [x] Test music loop.

### 4.4 SceneRouter

- [x] Create `SceneRouter.gd`.
- [x] Implement current scene container lookup.
- [x] Implement `go_to_main_menu()`.
- [x] Implement `go_to_hero_select()`.
- [x] Implement `go_to_game()`.
- [x] Implement `go_to_shop()`.
- [x] Implement `go_to_settlement()`.
- [x] Implement `go_to_victory()`.
- [x] Implement `go_to_game_over()`.
- [x] Implement `go_to_meta_unlocks()`.
- [x] Add optional transition fade.

### 4.5 GameState

- [x] Create `GameState.gd`.
- [x] Define profile state.
- [x] Define run state.
- [x] Define day state.
- [x] Define world map state placeholder.
- [x] Define signals for state changes.
- [x] Implement `start_run(hero_id)`.
- [x] Implement `start_day()`.
- [x] Implement `set_phase(phase)`.
- [x] Implement `select_tool(tool_id)`.
- [x] Implement `place_building(building_id, cell_idx)`.
- [x] Implement `expand_cell(cell_idx)`.
- [x] Implement `demolish_cell(cell_idx)`.
- [x] Implement `use_item(slot_idx, cell_idx)`.
- [x] Implement `finish_day()`.
- [x] Implement `confirm_settlement()`.
- [x] Implement `finish_run(status)`.

### 4.6 RngService

- [x] Create `RngService.gd`.
- [x] Implement seeded RNG creation.
- [x] Implement run seed storage.
- [x] Implement world map seed storage.
- [x] Implement helper for random choice.
- [x] Implement helper for weighted choice.
- [x] Add fixture test for seeded repeatability.

## 5. Core Rules Port

### 5.1 Geometry

- [x] Create `Geometry.gd`.
- [x] Port `getCellRect`.
- [x] Port cell index to row/col.
- [x] Port row/col to cell index.
- [x] Add bounds check helper.
- [x] Add tests for first, middle, and last cell.

### 5.2 Cell State

- [x] Create `CellState.gd`.
- [x] Port built-cell detection.
- [x] Port operational-cell detection.
- [x] Port demolition state helpers.
- [x] Port tool progress constants.
- [x] Add tests for empty, locked, void, built, footprint cells.

### 5.3 Rules Basics

- [x] Create `Rules.gd`.
- [x] Port `getNearbyCellIndices`.
- [x] Port `isCellExpandable`.
- [x] Port `getExpansionCost`.
- [x] Port `getAdjustedBuildingCost`.
- [x] Port `getQuotaForDay`.
- [x] Port `getLevelForDay`.
- [x] Port `getLevelTicks`.
- [x] Port `getLevelInitialCells`.
- [x] Port `isCampaignCompleteAfterDay`.
- [x] Port `calculateProsperitySettlement`.

### 5.4 Income Context

- [x] Port building tag helper.
- [x] Port effect range helper.
- [x] Port global tag counts.
- [x] Port neighbor tag counts.
- [x] Port cross tag counts.
- [x] Port direction counts.
- [x] Port same-building count.
- [x] Port empty-neighbor count.
- [x] Port nearby demolition count.
- [x] Add fixture tests for each context count.

### 5.5 Income Formula

- [x] Port static base income.
- [x] Port dynamic formula dispatcher.
- [x] Port aura flat bonuses.
- [x] Port aura multipliers.
- [x] Port relic flat bonuses.
- [x] Port relic multipliers.
- [x] Port combo multiplier.
- [x] Port day buff doubling.
- [x] Port level income modifiers.
- [x] Port doom line modifier.
- [x] Add parity fixtures against current JS.

### 5.6 Relic Effects

- [x] Create `RelicEffects.gd`.
- [x] Port `hasRelic`.
- [x] Port tag classifiers.
- [x] Port building type classifiers.
- [x] Port count helpers.
- [x] Port cost discount helpers.
- [x] Port blueprint pack cost helpers.
- [x] Port build cost discount helpers.
- [x] Add tests for each role relic.

### 5.7 Build Effects

- [x] Port immediate gain gold effect.
- [x] Port bonus income effect.
- [x] Port footprint state creation.
- [x] Port no-demolish behavior.
- [x] Port temporary disabled or hazard effects where present.
- [x] Add tests for loan office and waste plant style effects.

## 6. Town Board Implementation

### 6.1 Scenes

- [x] Create `GameRoot.tscn`.
- [x] Create `TownBoard.tscn`.
- [x] Create `Hud.tscn`.
- [x] Create `CellView.tscn` if using node-per-cell.
- [x] Create `VisitorView.tscn`.
- [x] Create `CoinView.tscn`.
- [x] Create `FloatingText.tscn`.
- [x] Create `RoadRoller.tscn`.

### 6.2 Board Drawing

- [x] Draw board background.
- [x] Draw roads.
- [x] Draw empty plot cells.
- [x] Draw locked cells.
- [x] Draw void cells.
- [x] Draw selected cell highlight.
- [x] Draw valid placement highlight.
- [x] Draw blocked placement highlight.
- [x] Draw expand mode highlight.
- [x] Draw demolish mode highlight.
- [x] Draw buff cell indicator.
- [x] Draw doom line indicator.

### 6.3 Input

- [x] Convert mouse position to board local position.
- [x] Convert board local position to cell index.
- [x] Handle left click/tap on cell.
- [x] Handle right click/cancel to clear selected tool.
- [x] Handle pointer move for hover preview.
- [x] Handle pointer leave.
- [x] Handle touch move.
- [x] Prevent actions during `END`.
- [x] Prevent actions during `DESTROY`.

### 6.4 Placement

- [x] Check selected tool is a building id.
- [x] Check inventory count.
- [x] Check gold cost.
- [x] Check cell is buildable.
- [x] Check footprint cells are in bounds.
- [x] Check footprint cells are empty.
- [x] Deduct gold.
- [x] Deduct blueprint count.
- [x] Write building cell state.
- [x] Write footprint part cell states.
- [x] Apply on-build effects.
- [x] Play build SFX.
- [x] Emit grid/gold/inventory signals.

### 6.5 Expand Tool

- [x] Check selected tool is `EXPAND`.
- [x] Check target is locked.
- [x] Check cell is expandable.
- [x] Check gold cost.
- [x] Apply tool progress.
- [x] Unlock cell after required hits.
- [x] Deduct cost.
- [x] Play shovel SFX.
- [x] Emit grid/gold signals.

### 6.6 Demolish Tool

- [x] Check selected tool is `DEMOLISH`.
- [x] Check target has building.
- [x] Check building is not no-demolish.
- [x] Apply tool progress.
- [x] Remove origin building.
- [x] Remove footprint parts.
- [x] Apply refund rules.
- [x] Apply relic demolition effects.
- [x] Spawn demolition effect.
- [x] Emit grid/gold signals.

## 7. Simulation And Visitors

### 7.1 Customer Engine

- [x] Create `CustomerEngine.gd`.
- [x] Port entrance points.
- [x] Port route point structure.
- [x] Port route duration calculation.
- [x] Port road route to cell.
- [x] Port direct route to cell.
- [x] Port hybrid route to cell.
- [x] Port route from cell to exit.
- [x] Port customer creation.
- [x] Port customer state machine.
- [x] Port chain visit behavior.
- [x] Port customer done cleanup.

### 7.2 Service Timer

- [x] Port `TOTAL_TICKS` timing.
- [x] Port effective level ticks.
- [x] Apply long-day relic.
- [x] Apply flip calendar relic.
- [!] Apply world pressure penalties later.
- [x] Update remaining time UI.
- [x] End phase when timer completes.

### 7.3 Building Spawn

- [x] Spawn customers from operational buildings.
- [x] Apply building tick rate.
- [x] Apply speed aura multiplier.
- [x] Apply temporary disabled checks.
- [x] Exclude buff buildings.
- [x] Track spawn counters in cell state.
- [x] Add tests for spawn interval.

### 7.4 Consumption

- [x] Resolve customer arrival.
- [x] Wait at building.
- [x] Calculate income.
- [x] Increment cell uses.
- [x] Increment day consume count.
- [x] Spawn coin.
- [x] Spawn floating text.
- [x] Trigger chain chance.
- [x] Route to next building or exit.

### 7.5 Coins

- [x] Create coin data structure.
- [x] Create coin node pool.
- [x] Spawn coin with value.
- [x] Apply simple gravity.
- [x] Apply board bounds.
- [x] Apply pointer pickup radius.
- [x] Add gold to pending or active total.
- [x] Play pickup SFX.
- [x] Remove collected coin.
- [x] Cap max visible coins.

### 7.6 Particles And Floating Text

- [x] Create floating income text.
- [x] Create spark particles.
- [x] Create demolition dust.
- [x] Create firework effect.
- [x] Create build pop effect.
- [x] Add pooling for frequent effects.

## 8. HUD And Core UI

### 8.1 Theme

- [x] Create Godot theme resource.
- [x] Add cream panel style.
- [x] Add tan border style.
- [x] Add primary button style.
- [x] Add warning button style.
- [x] Add disabled button style.
- [x] Add tooltip style.
- [x] Add default font.
- [x] Confirm Chinese glyph coverage.

### 8.2 Top Bar

- [x] Show current gold.
- [x] Show quota.
- [x] Show remaining ticks/time.
- [x] Show day.
- [x] Show settings button.
- [x] Update on signals.

### 8.3 Side Controls

- [x] Add demolish button.
- [x] Add expand button.
- [x] Add start service button.
- [x] Disable controls by phase.
- [x] Show expansion cost.
- [x] Show selected state.
- [x] Play hover/click SFX.

### 8.4 Blueprint Dock

- [x] Render inventory buildings.
- [x] Show blueprint count.
- [x] Show build cost.
- [x] Show disabled state if unaffordable.
- [x] Show selected building.
- [x] Show tooltip on hover.
- [x] Support horizontal scroll if needed.
- [x] Emit building selection command.

### 8.5 Item And Skill Tray

- [x] Show held consumables.
- [x] Show active item slot.
- [x] Show hero skill.
- [x] Show remaining skill uses.
- [x] Disable by phase.
- [x] Handle instant item use.
- [x] Handle target item use.
- [x] Handle hero skill command.

### 8.6 Settings Menu

- [x] Open from game.
- [x] Resume game.
- [x] Music volume slider.
- [x] SFX volume slider.
- [x] Restart day.
- [x] Surrender run.
- [x] Return to main menu.
- [x] Add debug/GM section only in debug builds.
- [x] Persist settings.

## 9. Menus And Flow

### 9.1 Boot

- [x] Create `Boot.tscn`.
- [x] Load ContentDB.
- [x] Load save.
- [x] Apply audio settings.
- [x] Route to main menu.
- [x] Show error panel if content fails.

### 9.2 Main Menu

- [x] Create main menu scene.
- [x] Start button.
- [x] Meta unlocks button.
- [x] Settings button.
- [x] Exit button.
- [x] Main menu BGM.
- [x] Button hover SFX.

### 9.3 Hero Select

- [x] Render hero cards.
- [x] Show selected hero.
- [x] Show passive.
- [x] Show active skill.
- [x] Show starting inventory summary.
- [x] Start run command.
- [x] Back button.

### 9.4 Settlement

- [x] Show day.
- [x] Show final gold.
- [x] Show target.
- [x] Show surplus.
- [x] Show reward parts.
- [x] Show total reward.
- [x] Confirm button.
- [x] Route to shop or victory.

### 9.5 Victory And Game Over

- [x] Create victory scene.
- [x] Create game over scene.
- [x] Show earned run total.
- [x] Show meta reward.
- [x] Show failure reason.
- [x] Button to unlocks.
- [x] Button to main menu.

## 10. Shop And Between-Day Systems

### 10.1 Shop State

- [x] Create shop state in GameState.
- [x] Generate blueprint packs.
- [x] Generate relic stock.
- [x] Generate consumable stock.
- [x] Track refresh cost.
- [x] Apply investor refresh relic.
- [x] Reset shop feedback timer.

### 10.2 Shop UI

- [x] Create `Shop.tscn`.
- [x] Show current day.
- [x] Show quota.
- [x] Show gold/global currency.
- [x] Show owned relics.
- [x] Show inventory summary.
- [x] Show blueprint packs.
- [x] Show relics.
- [x] Show consumables.
- [x] Show refresh button.
- [x] Show start day button.
- [x] Show tooltip.

### 10.3 Purchases

- [x] Buy blueprint pack.
- [x] Open pack overlay.
- [x] Choose pack reward.
- [x] Buy relic.
- [x] Buy consumable.
- [x] Refresh shop.
- [x] Recycle blueprint.
- [x] Deny purchase when unaffordable.
- [x] Show feedback message.
- [x] Play purchase SFX.

### 10.4 Blueprint Packs

- [x] Port pack creation logic.
- [x] Port pack rarity logic.
- [x] Port reward choice logic.
- [x] Port duplicate handling.
- [x] Port recycle value.
- [x] Apply relic pack cost modifier.
- [x] Add seeded fixture tests.

## 11. Meta Progression

### 11.1 Unlock Logic

- [x] Port default unlocked building ids.
- [x] Port default unlocked relic ids.
- [x] Port building unlock cost.
- [x] Port relic unlock cost.
- [x] Port unlock building command.
- [x] Port unlock relic command.
- [x] Port unlock all debug command.
- [x] Port reset unlocks debug command.

### 11.2 Meta Unlock UI

- [x] Create `MetaUnlocks.tscn`.
- [x] Show meta currency.
- [x] Show locked buildings.
- [x] Show unlocked buildings.
- [x] Show locked relics.
- [x] Show unlocked relics.
- [x] Select unlock target.
- [x] Confirm unlock.
- [x] Show insufficient currency state.
- [x] Persist unlocks.

### 11.3 Run Rewards

- [x] Port run meta reward calculation.
- [x] Award on victory.
- [x] Award on failure.
- [x] Prevent double claiming.
- [x] Save after reward.
- [x] Add fixture tests.

## 12. Audio

### 12.1 Manifest

- [x] Generate BGM manifest.
- [x] Generate SFX manifest.
- [x] Map web SFX ids to Godot paths.
- [x] Normalize SFX display ids.
- [x] Validate every path exists.

### 12.2 Music Routing

- [x] Main menu music.
- [x] Hero select music decision.
- [x] Shop music.
- [x] Planning music.
- [x] Service music.
- [x] Road roller music.
- [x] Day clear stinger.
- [x] Transition rules between tracks.

### 12.3 SFX Calls

- [x] Menu button.
- [x] UI click.
- [x] UI transition.
- [x] Blueprint select.
- [x] Resource submit.
- [x] Shovel.
- [x] Book flip.
- [x] Build complete.
- [x] Money scatter.
- [x] Checkout coin.
- [x] Gift open.
- [x] Coin throw.
- [x] Coin pickup.

## 13. World Map

### 13.1 Data And Generation

- [!] Port world map constants.
- [!] Port tile types.
- [!] Port chapter definitions.
- [!] Port seeded generation.
- [!] Port main path generation.
- [!] Port branch placement.
- [!] Port validation checks.
- [!] Add deterministic fixture.

### 13.2 World State

- [!] Store player position.
- [!] Store revealed cells.
- [!] Store visited cells.
- [!] Store completed cells.
- [!] Store claimed rewards.
- [!] Store selected move mode.
- [!] Store roller progress.
- [!] Store chapter.

### 13.3 World UI

- [!] Create `WorldMap.tscn`.
- [!] Draw world grid.
- [!] Draw terrain tiles.
- [!] Draw POI icons.
- [!] Draw fog.
- [!] Draw completed state.
- [!] Draw player marker.
- [!] Draw move targets.
- [!] Draw roller/front pressure.
- [!] Show tile tooltip.

### 13.4 World Interactions

- [!] Toggle move mode.
- [!] Validate move target.
- [!] Move player.
- [!] Reveal around player.
- [!] Resolve empty tile.
- [!] Resolve chest.
- [!] Resolve lookout.
- [!] Resolve choice event.
- [!] Launch encounter.
- [!] Complete encounter.
- [!] Advance chapter.
- [!] Finish world run.

## 14. Tutorial

### 14.1 Tutorial State

- [x] Store tutorial completion.
- [x] Store current tutorial step.
- [x] Reset tutorial from settings.
- [x] Skip tutorial in debug mode if requested.

### 14.2 Tutorial UI

- [x] Create overlay scene.
- [x] Highlight target control.
- [x] Show tutorial panel.
- [x] Position panel around target.
- [x] Add next button.
- [x] Add finish button.
- [x] Block unrelated input where needed.
- [x] Support responsive layout.

### 14.3 Tutorial Steps

- [x] Hero selection step.
- [x] Shop or starting inventory step.
- [x] Blueprint selection step.
- [x] Building placement step.
- [x] Start service step.
- [x] Coin collection step.
- [x] Settlement step.
- [x] Meta progression prompt step.

## 15. Testing And Validation

### 15.1 JS Fixture Generator

- [x] Create JS script to generate parity fixtures from current logic.
- [x] Generate basic income fixture.
- [x] Generate aura income fixture.
- [x] Generate relic income fixture.
- [x] Generate quota curve fixture.
- [x] Generate settlement fixture.
- [x] Generate blueprint pack fixture.
- [!] Generate world map fixture later.

### 15.2 Godot Tests

- [x] Choose Godot test runner or simple custom test scene.
- [x] Load fixture JSON.
- [x] Run Rules tests.
- [x] Run RelicEffects tests.
- [x] Run BlueprintPacks tests.
- [x] Run SaveService tests.
- [!] Run WorldMap tests later.
- [x] Print clear pass/fail output.

### 15.3 Manual Smoke Tests

- [x] Launch project.
- [x] Start run.
- [x] Select hero.
- [x] Place building.
- [x] Expand cell.
- [x] Demolish building.
- [x] Start service.
- [x] Collect coins.
- [x] Finish day.
- [x] Buy shop item.
- [x] Save and restart.
- [x] Confirm save persisted.

### 15.4 Visual Checks

- [x] Desktop 16:9 screenshot.
- [x] Desktop narrow screenshot.
- [!] Web export screenshot if applicable.
- [x] Check text clipping.
- [x] Check button hit areas.
- [x] Check board framing.
- [x] Check tooltip placement.
- [x] Check color consistency with art foundation.

## 16. Export Pipeline

### 16.1 Desktop Export

- [x] Install export templates.
- [x] Add Windows export preset.
- [x] Configure icon.
- [x] Configure version.
- [x] Export Windows build.
- [x] Run exported build.
- [x] Verify save path works.
- [x] Verify audio works.

### 16.2 Web Export

- [x] Add Web export preset only if in scope.
- [x] Export Web build.
- [!] Serve build locally.
- [!] Verify loading.
- [!] Verify audio unlock behavior.
- [!] Verify save behavior.
- [!] Verify browser scaling.

### 16.3 Package Size

- [x] Measure asset size by category.
- [x] Measure exported build size.
- [x] Identify largest textures.
- [x] Identify largest audio files.
- [x] Decide whether to convert long WAV to Ogg.
- [x] Decide whether to downscale preview textures.

## 17. Documentation Updates

- [x] Keep `README.md` document map updated.
- [x] Update architecture when scene structure changes.
- [x] Update data docs when JSON schema changes.
- [x] Update roadmap after each phase.
- [x] Update checklists as tasks complete.
- [x] Add Godot runbook.
- [x] Add content export runbook.
- [x] Add asset sync runbook.
- [x] Add troubleshooting section.

## 18. First Milestone Issue Set

These are the recommended first issues to open.

- [x] Issue: Create Godot project skeleton.
- [x] Issue: Add Godot folder structure and README.
- [x] Issue: Add content export script for constants/heroes/buildings/levels.
- [x] Issue: Add asset sync script for core gameplay assets.
- [x] Issue: Implement ContentDB autoload.
- [x] Issue: Implement SaveService autoload.
- [x] Issue: Implement SceneRouter autoload.
- [x] Issue: Implement MainMenu and HeroSelect placeholder scenes.
- [x] Issue: Implement TownBoard drawing for 5x7 grid.
- [x] Issue: Port geometry and cell state helpers.
- [x] Issue: Port basic income and quota rules.
- [x] Issue: Implement building placement.
- [x] Issue: Implement service timer.
- [x] Issue: Implement basic visitor route and income.
- [x] Issue: Implement coin collection.
- [x] Issue: Implement settlement panel.
- [x] Issue: Add first parity fixtures.
