# Original room assets

The project intentionally does not distribute the 3D model or textures. Run `python3 tools/prepare_assets.py /path/to/old` against the user's original project. The tool stages `bathroom.gltf`, its binary and referenced images in `assets/room/`, splits the existing toilet-cover primitive into a hinged node, and bakes the ceramic surface into a 192 × 192 collision map. It never writes to the original project.

The legacy `license` file names a vertex-painting addon author, not necessarily the bathroom model creator. Establish the model's original attribution/license before redistributing models. The private server copy is already staged.
