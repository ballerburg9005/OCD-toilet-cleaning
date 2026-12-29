# OCD // Toilet Cleaning

A first-person domestic audit simulator that evolves into an absurdist cosmic horror game. **Playable Godot 4 vertical slice.** The original 3D bathroom is required: the source repo does not duplicate its large, separately licensed assets.

## Run

1. Install Godot 4.4.1 or later, standard edition, and a Vulkan-capable graphics driver (Forward+ recommended).
2. Clone this source repository.
3. Stage the old project from the root of the checkout:

       python3 tools/prepare_assets.py /path/to/old

   Windows: use `python` instead of `python3`. The argument may be the old project directory or its `assets` directory. The tool copies the original glTF and its dependencies, separates the existing toilet lid into a hinged object, and rasterizes the original ceramic bowl surface. The original project is untouched.
4. Import `project.godot` in Godot; after the first asset import completes, press F5.

The private editable playtest archive contains the staged original model; extract and import its project.godot. Do not redistribute that archive until the model's original licensing is established.

### Fluid quality

Default is High; Balanced and Ultra are explicit process arguments. The original bowl seeds 2,369 / 7,144 / 24,793 particles at Balanced / High / Ultra with 128² / 192² / 256² reconstructed surfaces.

    godot --path . -- --fluid-balanced
    godot --path . -- --fluid-ultra
    godot --path . -- --dev --new-game

The `--dev` flag exposes shortcuts to all three excursions in the Escape menu. `--new-game` ignores the existing checkpoint for the run; use the in-game reset to erase it.

## Controls

| Input | Action |
|---|---|
| WASD, mouse | Walk, look |
| C | Crouch |
| RMB | Focus / magnify |
| LMB | Scrub targeted trace / cast spell in excursions |
| 1 / 2 / 3 / 4 / 5 | Cloth / brush / Möbius Agent / cosmic polish / detail toothbrush |
| E | Interact with the object under the crosshair / converse in a realm |
| F, Shift+F | Short / long flush |
| L | Open or close the original toilet lid |
| H | Optional inspection markers |
| U | Toggle gnome UV relic |
| Tab | Domestic catalogue |
| R | Submit household audit |
| M | Enter microscope specimen after purchase |
| T | Sit or stand |
| Esc | Pause |

## Playable progression

- First-day tutorial, spatial stains, cloth/brush, working lid and GPU toilet water; allowance, husband satisfaction, marriage stability, neighbour impression, morale. Daily inspection pays money, advances the day, and generates a new mess.
- Catalogue products, optical focus, self-care products, ceramic upgrade and increasingly precise scores.
- The fictional Möbius Surface Agent causes a violet apparition, dropped viewpoint, wandering gnome, and a symbolic thermostat puzzle. Its instructions are entirely imaginary.
- Drain Below: 3D raycast spell combat, pathfinding gnome bailiffs, philosophical branching dialogue, death tableau, Violet Verdict handheld UV relic with a directional beam.
- Gnomes displace the actual imported objects at night. Rust and UV trace contamination appear; mirrors, soap, toothbrushes and neighbours acquire voices.
- The Microscopic Republic: bacteria-themed arena, diplomatic conversations, six-decimal scores. Tapping the correct cistern rhythm while seated takes you to the third realm.
- Cistern Event Horizon: worm aliens, stars, alien craft, celestial cleaning reward.
- Scriptable late-day events including unionised soap, a conscious catalogue and a gnome art council.

## GPU fluid implementation

Real **3D position-based fluid (PBF)** particle state simulated in GLSL compute kernels on Godot's global RenderingDevice. The GPU predicts gravity/jet/brush forces, constructs a spatial linked hash, computes density/lambda constraints, applies position corrections and ceramic collision, performs XSPH velocity smoothing and dye diffusion, drains and respawns water through a timed flush, and reconstructs the surface. Airborne particles render as GPU-driven droplets. The fixed 120 Hz step is separate from draw FPS; a bounded catch-up budget avoids runaway workloads. The only CPU particle readback is an explicit test probe.

The bottom collision heightfield comes from the actual original ceramic primitive, not an invented bowl. It models the interior surface but not the full under-rim pipe geometry. Rendered water uses a height-surface reconstruction plus droplets, rather than a full 3D implicit isosurface. The drain and inlet are analytic fixtures. A production-quality full bathroom CFD / wetting and arbitrary fixtures implementation is still future work. Compatibility and headless rendering deliberately show static water and identify the fallback in the HUD; no fake claim of GPU fluid in that mode.

## Scripting

All narrative rules, catalog items, object locations, portal puzzles, dungeon maps and seated flush recipes are editable JSON files in `content/`. See [SCRIPTING.md](SCRIPTING.md). GDScript is separated into state, story interpreter, player, fluid, HUD, realm, audio and main scene orchestration.

## Tests

    python3 tools/validate_content.py
    godot --headless --path . --script res://tests/progression.gd -- --new-game
    godot --headless --path . --script res://tests/quality.gd
    godot --path . --script res://tests/gpu_probe.gd -- --new-game --fluid-balanced
    godot --path . --script res://tests/fluid_cycle.gd
    godot --path . --script res://tests/realm_preview.gd

The progression test uses a real imported room and exercises cleaning, purchase, portal puzzle, philosophical choice, ray-hit combat, relics, microscope, stellar ritual, death, and reward transitions. Use a disposable Godot user-data directory for tests because checkpoint writes are exercised. GPU tests require Vulkan and a display. The cycle test checks finite particles, actual drain, refill mass and dye exchange. Test GPU readback is not used in gameplay.

## Scope

This is an original prototype, not a reconstruction of another game. The small bathroom is the permanent core; the excursion environments are original procedural blockouts, and characters/voices are placeholders for later authored art. The simulated husband/neighbour metrics and escalating precision are absurdist game systems, not medical descriptions or household advice.
