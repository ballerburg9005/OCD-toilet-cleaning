# Verification (Godot 4.4.1)

Server test environment: ARM64 Linux, private Xvfb display, Mesa llvmpipe Vulkan software rendering. No claim is made about hardware GPU FPS.

## Results

- Original room imported: eight original mesh objects plus separated original cover.
- GDScript parser: passed for gameplay and test scripts.
- Content validation: 32 event rules, 12 catalog items, 3 reachable maps, 7 object interactions, 1 rune puzzle, 1 flush ritual.
- Realm preview: all three realms rendered under Vulkan Mobile with original procedural environment shaders and microscope lens.
- Progression integration test: 28/28 checks (includes actual ray-hit defeat, all three realm transitions and a philosophical choice).
- Compute GLSL compiled to SPIR-V and passed `spirv-val`.
- GPU runtime smoke: Vulkan Mobile renderer, full imported bathroom, successful PBF dispatch and fluid-derived surface images before/after flush.
- GPU drain/refill integration: 2,369 simulated particles at Balanced quality. Minimum live count 169 (92.9% drained). Final live count 2,369 (100% restored). Passive dye concentration fell from 0.4325 to 0.00238 (99.45% reduction). Zero non-finite particles in sampled states over 5.33 simulated seconds. This test ran the fluid and droplet pipeline without the expensive original-room rendering workload.
- Deterministic seeding: Balanced 2,369 particles / 128² surface, High 7,144 / 192², Ultra 24,793 / 256².

The physics model is a 3D GPU PBF approximation plus heightfield ceramic collision, adaptive spatial hashing and an analytic inlet/drain. Water is rendered using a reconstructed height surface and separate GPU droplets. It is not a full CFD validation, a mesh-accurate pipe network or a hardware performance benchmark. The Ultra particle count was verified in the headless seed test, not benchmarked at playable frame rate.
