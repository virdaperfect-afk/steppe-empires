# 3D building asset pipeline

The gameplay branch currently renders buildings in the 2D painter. This pipeline adds a reproducible source route for detailed 3D replacements without breaking the existing renderer.

## Generate assets

Install Blender 3.5+ with glTF support, then run from the repository root:

```bash
blender --background --python tools/blender/generate_buildings.py
```

The script creates six separate binary glTF scenes under `Steppe_Empires_V4/assets/3d/buildings/`:

- `nomad_yurt.glb` — felt walls, timber lattice, radial roof ribs, carved doorway.
- `bukhara_palace.glb` — brick massing, iwans, carved arches, tile frieze, ribbed turquoise domes, corner towers and finials.
- `steppe_barracks.glb` — sandstone plinth, mudbrick walls, timber gable roof, reinforced gate and arrow slits.
- `steppe_stable.glb` — individual stalls, cross-braced doors, timber framing and roof structure.
- `silk_road_market.glb` — timber arcade, colored fabric awnings, counters and trade goods.
- `fortress_watchtower.glb` — masonry shaft, string courses, arrow loops, battlements and glazed roof.

Materials are authored as Principled BSDF materials and exported inside GLB. The geometry is deliberately stylized for an RTS camera: strong silhouettes, readable ornament, moderate polygon counts, and separate named components for future damage/upgrade variants.

## Godot integration plan

Godot 4 imports GLB/glTF scenes natively. Keep the existing 2D painter as a compatibility fallback until the 3D scenes have been generated, imported and checked in the actual Battle scene. Do not reference a GLB from gameplay code before the file exists in the repository.

Recommended next integration steps:
1. Generate and commit the GLB outputs using Blender.
2. Open the Godot 4.3 project and confirm all six imports.
3. Create reusable PackedScene wrappers with collision/selection footprints and LODs.
4. Add a renderer setting so low-end Android can retain the 2D/low-detail path.
5. Replace one building family at a time and run headless scene smoke plus Android device profiling.

## Validation status

The Blender source generator is committed; GLB binaries are generated only when Blender runs. No Blender executable or Godot runtime is available in this GitHub editing session, so no successful export, import, visual screenshot or Android performance result is claimed yet.
