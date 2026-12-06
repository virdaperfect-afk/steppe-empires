# 3D building asset pipeline

The gameplay branch currently renders buildings in the 2D painter. This pipeline now generates six reproducible GLB assets and validates their import in Godot 4.3. The 2D painter remains the gameplay fallback until the 3D scene is profiled and integrated deliberately.

## Generated assets

Run from the repository root:

```bash
blender --background --python tools/blender/generate_buildings.py
```

The script exports six binary glTF scenes under `Steppe_Empires_V4/assets/3d/buildings/`:

- `nomad_yurt.glb` — felt walls, timber lattice, radial roof ribs and doorway.
- `bukhara_palace.glb` — brick massing, iwans, carved arches, tile frieze, turquoise domes, corner towers and finials.
- `steppe_barracks.glb` — sandstone plinth, mudbrick walls, timber gable roof, gate and arrow slits.
- `steppe_stable.glb` — stalls, cross-braced doors, timber framing and roof structure.
- `silk_road_market.glb` — timber arcade, fabric awnings, counters and trade goods.
- `fortress_watchtower.glb` — masonry shaft, string courses, arrow loops, battlements and glazed roof.

Materials are authored as Principled BSDF materials and exported inside GLB. Geometry is stylized for RTS readability. These are geometry/material assets, not 4K texture sets.

## Preview

Open `res://scenes/BuildingShowcase3D.tscn` in Godot 4.3 to inspect all six models together in an isolated 3D scene. The preview does not replace or alter the live Battle scene.

## Automated validation

GitHub Actions workflow `.github/workflows/build-3d-assets.yml` installs Blender and NumPy, generates all six models, verifies their files, imports them with Godot 4.3, commits the validated GLBs to this branch, and uploads an artifact.

Validation run `47691443480` completed successfully:
- Blender install and dependency setup — passed.
- Six GLB generation and file verification — passed.
- Godot 4.3 import — passed.
- Commit of generated GLBs and artifact upload — passed.

The separate Godot validation run `47691443497` also passed editor import, headless runtime, Battle scene smoke, gameplay regression, Phase 1/2/3 tests, caravan integration, 300-unit benchmark and 3D RTS smoke.

## Integration safeguards and next steps

1. Keep the 2D painter available as a compatibility fallback.
2. Add reusable wrappers with collision/selection footprints, navigation bounds and LODs.
3. Profile the preview and representative gameplay scenes on low-end Android hardware.
4. Replace one building family at a time only after scene, interaction and performance checks.

The successful CI import confirms that Godot can import the generated assets; it does not yet prove that the models are correctly scaled/grounded in every gameplay context or that Android performance is acceptable.
