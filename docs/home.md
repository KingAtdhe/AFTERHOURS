# Atelier 06

The apartment is a local scene built from GDScript. Its furniture belongs to one fixed starter set. It has no server ownership, guest access, trading or upgrade system. Six movable groups include a sofa, table, bed, plant, lamp and record console. Other decor is fixed. The skyline is decorative.

The main scene owns navigation, save storage and player state. Place the player at (0, 0, 4) on entry and after edits. Turn off movement, call `begin_edit()`, and cycle with `next_item()`. The lime outline follows the current group. `move_item(dx, dz)` accepts one cardinal step. Positive X moves right, positive Z moves down. `rotate_item()` uses quarter turns. False means no change. Call `end_edit()` and restore the player camera.

`save_layout()` exports a deep copy of six triples in catalog order. X and Z use half-meter units. The last field counts quarter turns from 0 to 3. `load_layout()` validates all records before applying any. A reserved spawn, kitchen, walls and occupied rectangles restrict placement. The editor does not simulate pathfinding or verify access to every side of a piece. Catalog order is persistent and changes require migration.

Run `godot --headless --path client -s ../tests/home.gd` from the repository root. The test exercises JSON conversion, selection, movement, rotation, overlap rejection, spawn protection and malformed inputs.

The sofa reserves legroom in front of its central cushion. Use `seat_transform()` and `seat_camera()` for the avatar and camera in apartment-local coordinates. Camera selection scores several angles to stay inside the walls and reduce occlusion by the floor lamp and plant. The sitter's movement controller remains paused until they stand.
