# Lighting test (branch lighting-test only)

Both kitchens drawn with light calculated in Blender, plus 18 light images kept in
memory, to measure the cost on a real laptop. L swaps the new and old light; the
meter counts frame rates by place. Not for merging.

1. `--capture-clean ... --lighttest-export=<base>` writes the kitchen (`LightTest.export_room`).
2. `bake.py 1024 200 f.npz 170` (pip bpy) bakes it; `post.py f.npz kitchen 1024` (pip oidn) cleans and packs.
3. `game/debug/light_test_pack.gd -- <base>` makes `art/lighttest/kitchen.res`.
Paths inside the two scripts are the machine they were made on.
