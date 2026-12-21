# Atelier 06

The apartment is a local scene built from GDScript. Its furniture belongs to one fixed starter set. It has no server ownership, guest access, trading or upgrade system. Six movable groups include a sofa, table, bed, plant, lamp and record console. Other decor is fixed. The skyline is decorative.

The main scene owns navigation, save storage and player state. Place the player at (0, 0, 4) on entry and after edits. Turn off movement, call `begin_edit()`, and cycle with `next_item()`. The lime outline follows the current group. `move_item(dx, dz)` accepts one cardinal step. Positive X moves right, positive Z moves down. `rotate_item()` uses quarter turns. False means no change. Call `end_edit()` and restore the player camera.

`save_layout()` exports a deep copy of six triples in catalog order. X and Z use half-meter units. The last field counts quarter turns from 0 to 3. `load_layout()` validates all records before applying any. A reserved spawn, kitchen, walls and occupied rectangles restrict placement. The editor does not simulate pathfinding or verify access to every side of a piece. Catalog order is persistent and changes require migration.

Run `godot --headless --path client -s ../tests/home.gd` from the repository root. The test exercises JSON conversion, selection, movement, rotation, overlap rejection, spawn protection and malformed inputs.

The sofa reserves legroom in front of its central cushion. Use `seat_transform()` and `seat_camera()` for the avatar and camera in apartment-local coordinates. Camera selection scores several angles to stay inside the walls and reduce occlusion by the floor lamp and plant. The sitter's movement controller remains paused until they stand.

## Cloud sofa asset

`res://assets/furniture/cloud-sofa-mobile.glb` is the optional optimized visual. Keep the high-poly H3.5 4K master outside the mobile client. The visual fitter reads the imported geometry, assigns its wide axis to X, places the back along -Z using upper-center mesh coverage, preserves aspect ratio, and centers its bottom at the sofa body origin. The fitted visual stays inside the existing 3.0 × 0.81 × 1.0 m collision envelope. The seat height is sampled at the middle cushion, and the seat anchor is shifted to match; the same seat transform and rotation apply after furniture moves.

The home layout format, floor contact, collision volume, selection outline and seat legroom remain unchanged. The procedural starter visual is used if the asset is absent, invalid, has over 25,000 triangles, or has no plausible central seating surface. This avoids shipping a raw high-poly master and preserves interaction when an import fails. The home checks include an intentionally rotated, shifted and scaled synthetic mesh fixture (test only) and verify that the optimized GLB is actually used when it is present.

Batch 02 sofa validation: the imported 4,567-triangle mesh fits to approximately 2.705 × 0.810 × 0.969 m, with a central cushion height of 0.469 m. Rear surface samples confirm correct back orientation. The Godot headless home test passes with the actual asset, and a Blender studio render of its fitted geometry confirms the seating faces forward and its materials survived conversion. Physical-device rendering and frame-time checks remain necessary.

Keep the extracted source JPGs and their `.import` settings under version control. Godot imports the three 2K maps to VRAM-compressed ETC2 for Android and S3TC for desktop, with mipmaps and explicit normal-map compression. The ETC2 outputs total approximately 10.67 MiB including mipmaps. Both a fresh import in an isolated project and the home test verify that the material references the extracted maps and the mobile textures load; `.godot/` itself is a regenerable cache, not a release deliverable.
