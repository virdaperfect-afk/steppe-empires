# STEPPE EMPIRES — MULTI-AGENT DEVELOPMENT BRIEF

## Project mission
Build a polished historical Central Asian medieval real-time strategy game in Godot 4.3, targeting desktop first and Android after performance validation. The game must evolve from the existing Phase 3 project; do not replace it with a new demo or discard working systems.

## Shared rules for every AI contributor
1. Read `Steppe_Empires_V4/README_RU.md`, `.github/codex/steppe-agent.md`, `Steppe_Empires_V4/project.godot`, and the relevant scripts/tests before editing.
2. Base work on `phase3/tribes-diplomacy-seasons` or the latest integration branch explicitly named by the maintainer. Never start from an older V4 snapshot.
3. Work in a separate branch named `ai/<role>/<short-task>`. Do not push directly to main or merge another contributor's branch.
4. Keep changes small and scoped to the assigned subsystem. Do not duplicate or overwrite another role's files.
5. Preserve existing city, tribe, diplomacy, season, trade, pathfinding, siege and battle systems.
6. Add or update automated regression tests for every gameplay behavior changed.
7. Run Godot 4.3 headless editor import, scene startup smoke test and relevant regression tests. Report exact commands and logs. If Godot is unavailable, state that clearly; do not claim tests passed.
8. Avoid new paid dependencies, secrets, API keys, unlicensed assets and large binary files. Prefer CC0/CC-BY assets with recorded provenance.
9. For art, provide source files plus GLB/glTF exports, named materials, skeleton/animation names, scale and import settings. Concept images alone are not game-ready assets.
10. Submit a draft PR targeting the agreed integration branch. Include changed files, tests, known limitations and screenshots/video where useful.
11. Do not change project-wide architecture, input map or shared unit dictionary schema without documenting the change and coordinating with the integration lead.

## Visual identity
Historical Central Asia / Silk Road atmosphere, approximately 11th–13th century. Turquoise domes, baked brick, carved timber, felt tents, steppe grasslands, mountain valleys, fortified oasis cities, distinct regional clothing and equipment. Readable RTS silhouettes, warm natural lighting, restrained gold UI ornamentation. Avoid fantasy clichés and generic European medieval assets.

## Work packages

### Role A — Character Art & Animation
Own character models, rigs, animation clips and import documentation. Deliver one representative infantry unit and one horse/rider prototype first. Required human clips: idle, turn, walk, run, attack, block, hit, stagger, fall, death, gather, build. Required horse clips: idle, walk, trot, gallop, stop, turn, charge. Use Blender and export GLB. Ensure shared humanoid skeleton compatibility and mobile-friendly polygon/bone budgets. Coordinate animation state names with the gameplay lead.

### Role B — Cities, Buildings & Economy
Own city progression, construction placement, building upgrades, worker assignments, resource production, storage, population/housing and repair. Deliver a playable loop: place foundation → workers construct → building becomes operational → produces/consumes resources → can be upgraded/damaged/repaired. Keep UI readable on touch screens. Add economy and construction regression tests. Do not modify combat rendering or animation code.

### Role C — Combat, Siege & Tactical AI
Own unit combat behavior, formations, target selection, morale, cavalry charges, ranged combat, siege engines, wall/gate damage, garrison and siege objectives. Deliver a reproducible siege scenario with attackers, defenders, gates, wall sections and a clear victory condition. Ensure pathfinding uses gates and avoids blocked wall cells. Add tests for damage, morale, formation orders and siege state transitions. Do not replace city/economy systems.

### Role D — QA, Performance & Android
Own test automation, crash/parse checks, performance profiling, input coverage, UI scaling and Android export documentation. Create repeatable headless checks and a manual device checklist. Profile large armies and avoid per-unit expensive work where possible. Validate touch selection, camera pan/zoom, command gestures, safe areas, font scaling and thermal/battery behavior. Never claim APK/device validation unless actually executed.

### Integration Lead — Main project maintainer
Own branch coordination, review, merge order, shared schemas, build health and release packaging. Integrate one role at a time; run the full suite after every merge. Resolve conflicts rather than accepting overlapping files blindly.

## Required delivery report
- Role and task completed
- Branch and PR URL
- Exact files changed
- Godot version
- Exact test commands and pass/fail output
- Asset licences and source URLs
- Known gaps and next dependencies
- Confirmation that no unrelated systems were removed

## Definition of done
A task is not complete because an AI produced a plan, screenshot or concept image. It is complete only when source files are committed, imported by Godot, tested, reviewed and integrated without regressions.
