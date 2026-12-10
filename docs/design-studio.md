# Virda Design Studio — Visual Development Blueprint

Design Studio is the pre-production foundation for films, cartoons, anime, and 3D/2D animation. It must come before storyboards and video generation.

## Authoring workflow

1. **World brief** — premise, genre, era, geography, climate, technology, tone, target format and visual references.
2. **Visual bible** — art direction, palette, lighting rules, scale, materials and camera language.
3. **Character bible** — canonical identity, silhouette, body proportions, face, hair, costume layers, accessories, materials, expression sheet, pose sheet, front/side/back/3-quarter turnarounds, height chart and animation constraints.
4. **Creature/prop/vehicle library** — anatomy or construction, scale, surface response, moving parts, variants and ownership.
5. **Architecture and interiors** — floor plan, elevations, sections, facade modules, construction logic, furniture, props, material callouts and lighting.
6. **Environment bible** — world map, location map, top-down layout, terrain, geology, vegetation, water, sky, weather, seasons, foreground/midground/background and scale anchors.
7. **Asset registry** — stable IDs, version, status (draft/approved/retired), source prompts, reference images, generated files, license/provider metadata and dependencies.
8. **Storyboard and shot design** — every shot references approved character/location/prop IDs; prompt composition from the asset bible.
9. **Generation and assembly** — image keyframes, motion/video, voice, sound, edit, captions, render and QA.
10. **Continuity review** — compare each shot against canonical references; flag costume/face/scale/geography/light drift.

## Detail tiers

- **Concept:** silhouette, mood, palette, broad composition and key views.
- **Production:** exact proportions, material/texture callouts, front/side/back/3-quarter views, close-ups, scale references, lighting variants and continuity notes.
- **Ultra:** production tier plus modular breakdown, PBR maps, topology/LOD targets, UV/export requirements, rig/deformation requirements, seasonal/weather variants and QA checklist.

## Supported asset families

Characters, creatures/animals, architecture, interiors, landscapes/terrain, nature/vegetation, locations/world maps, props, vehicles/machines, lighting and atmosphere.

## Visual style presets

3D animation, anime, 2D cartoon, cinematic realism, stylized game art and stop-motion. A project may later support mixed styles only with explicit per-asset rules.

## Non-negotiable continuity rules

- Every approved asset has a stable ID and immutable approved version.
- Every scene references asset IDs and versions; do not rely on free-form names alone.
- Keep character face, body proportions, costume, palette and signature details fixed across shots.
- Keep location geometry, object placement, geography, scale and time-of-day coherent.
- Variations are explicit versions, never silent model drift.
- Store reference sheets alongside generated images and final 3D files.
- Keep provider, model, prompt, seed (when available), output URL/file and license metadata.

## Implementation stages

1. Provider-neutral blueprint generator and MCP tool.
2. Persistent project/asset/version database and authenticated dashboard screens.
3. Reference image generation and image-to-image consistency adapters.
4. 3D asset pipeline (Blender/GLB/FBX), material/texture maps, rigging and preview.
5. Storyboard and shot planner that resolves asset IDs to canonical references.
6. Multi-scene video generation, editing, audio, subtitles and continuity QA.

## Current implementation boundary

The first code increment produces a structured blueprint and reusable prompts. It does not create actual meshes, renders, rigs, images or video. Those require provider adapters and asset storage. Paid providers must remain disabled unless the owner explicitly enables them.
