# STEPPE EMPIRES — AI COLLABORATION START HERE

This file is the handoff packet for Grok, Gemini, Claude, ChatGPT/Codex, and other coding agents.

## 1. Project entry point

- Repository: https://github.com/virdaperfect-afk/steppe-empires
- Integration baseline: `phase3/tribes-diplomacy-seasons`
- Current integration work branch: `automation/phase3/improvements/combat-animation-foundation`
- Engine: Godot 4.3 (GDScript)
- Main project folder: `Steppe_Empires_V4/`
- Read first:
  1. `Steppe_Empires_V4/README_RU.md`
  2. `.github/codex/steppe-agent.md`
  3. `AI_TEAM_BRIEF.md`
  4. `Steppe_Empires_V4/project.godot`
  5. relevant scripts, scenes, data and tests.

**Important:** The Russian README describes the historical Phase 1 foundation and also lists Phase 3 systems. Do not assume every feature described is fully implemented. Inspect the actual code and tests before making claims.

## 2. Game vision

Create a polished historical Central Asian / Silk Road real-time strategy game, approximately 11th–13th century. The game features steppe empires, oasis cities, Bukhara-style fortified settlements, tribes, diplomacy, seasons, trade caravans, city construction, economy, armies, cavalry and sieges. Visual identity: turquoise domes, baked-brick fortifications, carved wood, felt tents, steppe grasslands, mountain valleys, historically grounded regional clothing and equipment. Prioritize readable RTS silhouettes, strong game feel and mobile performance. Do not turn the project into a generic European-medieval fantasy game.

## 3. Parallel work assignments

Pick ONE role only. Do not edit another role's owned subsystem without coordination.

- **A — Character models, rigs and animation pack:** https://github.com/virdaperfect-afk/steppe-empires/issues/17
  Own Blender source, humanoid and horse rigs, GLB exports, animation clips and import documentation.
- **B — City construction, buildings and economy loop:** https://github.com/virdaperfect-afk/steppe-empires/issues/18
  Own placement, foundations, workers, construction, production, storage, upgrades, damage and repair.
- **C — Combat, formations, cavalry and city siege:** https://github.com/virdaperfect-afk/steppe-empires/issues/19
  Own targeting, formations, cavalry, ranged combat, siege engines, walls/gates, garrisons, morale and victory conditions.
- **D — QA automation, Android input and performance:** https://github.com/virdaperfect-afk/steppe-empires/issues/20
  Own automated checks, stress tests, touch controls, Android export guidance and profiling.
- **Integration lead:** maintainer coordinates shared schemas, reviews and merges. Do not self-merge.

## 4. Rules that prevent destructive conflicts

1. Start from the latest agreed Phase 3 integration baseline, never from `main` or an old Phase 1/older V4 snapshot unless explicitly told.
2. Create your own branch: `ai/<role>/<short-task>`.
3. Never push directly to `main` or the integration branch.
4. Keep each PR small and limited to your assigned ownership area.
5. Do not delete, replace or simplify existing working systems to make your task easier.
6. Before editing shared files (especially `battle.gd`, project settings, input map, common unit data/schema), inspect current implementation and coordinate with the integration lead.
7. Do not commit credentials, API keys, paid-service tokens, private data, generated caches or unlicensed assets.
8. For assets, record source URL, licence, author and modifications. Prefer original or clearly licensed assets.
9. Concept art is not a game asset. Deliver editable source files and runtime-ready formats (e.g. GLB) with scale, skeleton, animation names and import settings.
10. Every behavior change must include or update regression tests.
11. Never say a test passed unless you ran it and can provide the exact command and output.
12. Open a draft PR targeting the agreed integration branch. Do not merge it.

## 5. Copy/paste master prompt for any AI

You are joining an existing multi-agent game development team as a specialist contributor to **Steppe Empires**.

Repository: https://github.com/virdaperfect-afk/steppe-empires

Read these files before doing anything:
- `Steppe_Empires_V4/README_RU.md`
- `.github/codex/steppe-agent.md`
- `AI_TEAM_BRIEF.md`
- this file, `AI_COLLABORATION_START_HERE.md`
- the actual project settings, scenes, scripts, data and tests relevant to your assigned issue.

Use the current Phase 3 code as the source of truth. The intended baseline is `phase3/tribes-diplomacy-seasons` or the latest integration branch explicitly named by the maintainer. Do not rebuild the game from scratch.

Your task is the single role/issue assigned to you. First inspect the implementation and report a concise gap analysis. Then implement the smallest complete, production-quality slice. Preserve all unrelated systems. Add regression tests. Run Godot 4.3 headless import/parse, startup smoke test and relevant tests. If the engine is unavailable, state that clearly and provide the checks you could run—never fabricate results.

Work on a separate branch named `ai/<role>/<short-task>`. Commit your work and open a **draft pull request** to the agreed integration branch. In the PR include:
- summary of behavior delivered;
- exact files changed;
- exact test commands and results;
- screenshots/video for visible changes where possible;
- asset provenance/licences;
- known limitations and follow-up dependencies;
- confirmation that unrelated systems were preserved.

Do not merge your PR. Do not overwrite another contributor's work. If the assigned task conflicts with current architecture, stop and document the conflict with a proposed minimal interface rather than silently changing shared schemas.

Definition of done: working source code/assets committed, Godot importable, tests executed and results reported, draft PR available for review. A plan, mockup or concept image alone is not completion.

## 6. Role-specific instructions

### Role A — Art and animation
Build one infantry prototype and one horse+rider prototype first. Provide Blender source and GLB exports. Use compatible humanoid/horse skeletons and stable animation names. Human clips: idle, turn, walk, run, attack, block, hit, stagger, fall, death, gather, build. Horse clips: idle, walk, trot, gallop, stop, turn, charge. Keep mobile budgets in mind. Coordinate animation state names with gameplay code; do not rewrite combat logic.

### Role B — Cities and economy
Deliver a complete tested loop: place foundation → assign workers → construct → operational production/consumption → upgrade → damage → repair. Keep existing tribe, diplomacy, seasons, trade and siege systems intact. Avoid editing combat rendering/animation ownership.

### Role C — Combat and siege
Deliver reproducible combat and siege scenarios. Test target acquisition, formations, cavalry charge, ranged attacks, wall/gate damage, garrison behavior, morale and victory conditions. Respect existing city/economy data and navigation. Do not replace the city system.

### Role D — QA, Android and performance
Build repeatable headless checks and report exact Godot version. Stress-test 100/250/500 units if feasible. Check selection, camera, command gestures, UI scaling, safe areas and touch input. Provide Android export steps and distinguish CI export validation from real-device testing. Never claim real-device validation without a device run.

## 7. Recommended model usage

- **Gemini / Google AI Studio / Antigravity:** use the master prompt and one issue. If the agent supports repository access, grant access only to the project repository and work branch.
- **Grok:** use the master prompt and ask it to take one role. If direct repository editing is unavailable, request code review, test design, performance review or asset specifications, then submit its output through a PR.
- **Claude Code:** use the repository-connected coding environment, master prompt and one issue; work in a separate branch.
- **ChatGPT Codex or another coding agent:** use the same brief and branch/PR rules.
- **Any model without GitHub access:** paste the relevant files and issue description; ask for patch/diff output, not a full project rewrite.

No model is automatically connected or assigned by this document. The human/project maintainer must open the relevant model, provide repository access if supported, and paste the relevant role/task prompt.

## 8. Required final report template

```text
Role / issue:
Starting branch and commit:
Working branch:
PR URL:
Godot version:
Files changed:
Behavior delivered:
Tests run (exact commands):
Test results (actual output):
Assets and licences:
Known limitations:
Shared files/schemas changed (and coordination):
Confirmation unrelated systems were preserved:
```

## 9. Integration sequence

Recommended merge order after review:
1. D — establish reliable test/performance baseline.
2. B — integrate city/economy loop with tests.
3. C — integrate combat/siege improvements against stable city interfaces.
4. A — integrate models/rigs/animations after agreed runtime interfaces are stable.
5. D — rerun full QA, performance and Android validation after all merges.

The integration lead may change this order if dependencies require it. Merge one PR at a time and rerun the full suite after each merge.
