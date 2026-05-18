# Happy Town Godot Porting Docs

This folder is the technical handoff package for porting Happy Town from the current Vite/React implementation to Godot.

The goal is not to wrap the existing web app. The recommended route is a native Godot rebuild that reuses:

- Gameplay rules and balance semantics from `src/logic/`.
- Content definitions from `src/config/`.
- Raster art, UI art, effect art, visitors, relics, and audio from `public/assets/`.
- Existing validation scripts and manifests where useful.

## Document Map

- [01 Architecture](./01-architecture.md): target Godot structure, scene/service split, state ownership, and module mapping.
- [02 Data And Assets](./02-data-and-assets.md): content conversion, asset import rules, naming, manifests, and save data.
- [03 Migration Roadmap](./03-migration-roadmap.md): phase plan from playable prototype to full feature parity.
- [04 Implementation Checklists](./04-implementation-checklists.md): task checklists, acceptance criteria, risk register, and testing strategy.
- [05 Detailed Todo](./05-detailed-todo.md): high-granularity task list for opening issues and executing the port.
- [Export And Visual Checks](./export-and-visual-checks.md): import settings, visual smoke checks, audio notes, and desktop export checklist.

## Current Project Snapshot

The current project is a web game:

- Runtime: Vite + React 18.
- Entry points: `src/main.jsx`, `src/App.jsx`.
- Game rules: `src/logic/rules.js`, `src/logic/relicEffects.js`, `src/logic/blueprintPacks.js`, `src/logic/customerEngine.js`.
- Content data: `src/config/gameContent.js`, `src/config/draftGameContent.js`, `src/config/draftBuildings.js`, `src/config/levels.js`.
- Rendering: React UI plus `src/presentation/canvas/renderTownCanvas.js`.
- Art and audio: `public/assets/**`.
- World map: `src/logic/worldMap*.js`, `src/config/worldMap*.js`; currently feature-gated in `src/App.jsx` by `WORLD_MAP_FLOW_ENABLED = false`.

## Recommended Target

- Engine: Godot 4.6.x stable.
- Language: GDScript first.
- Project style: native Godot scenes and resources.
- Data format: generated JSON or Godot `.tres` resources derived from the existing JS config.
- Primary gameplay view: `Node2D` board plus `Control` UI overlay.
- First playable export target: Windows desktop.
- Web export: optional later milestone; keep GDScript-first to preserve the option.
- Mobile layout and Steam/itch.io packaging: future scope.
- Repository policy: commit generated Godot content/manifests, commit `.import` metadata when useful, ignore `.godot/imported` cache and exported builds.

Godot reference notes:

- Godot 4.6.1 is a maintenance release for 4.6, published on 2026-02-16: https://godotengine.org/article/maintenance-release-godot-4-6-1/
- Godot 4.6 release page: https://godotengine.org/releases/4.6/
- Godot 4 C# projects currently cannot export to Web, so GDScript is the safer default if Web remains a target: https://docs.godotengine.org/en/4.6/tutorials/scripting/c_sharp/index.html

## Non-Goals For The First Port

- Do not preserve React component structure.
- Do not embed the existing app in a WebView.
- Do not migrate all world-map content before the core town loop is playable.
- Do not rewrite every visual effect before game rules are validated.
- Do not introduce multiplayer, backend sync, or live ops during the port.

## First Success Definition

The first Godot milestone is successful when a developer can:

1. Launch the Godot project.
2. Start a run from the main menu.
3. Select a hero.
4. Enter the 5x7 town board.
5. Place buildings from blueprints.
6. Run a timed service phase.
7. Spawn visitors, resolve income, collect coins, and reach or fail the quota.
8. See a settlement result.
9. Save and reload basic meta progress.
