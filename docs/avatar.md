# Avatar prototype

The actor faces local −Z with its origin on the floor. The movement controller owns position and facing. Call `dress(look)` after loading a profile or changing equipment. Repeated identical appearances reuse the existing meshes. Call `animate(speed, action, delta)` each frame with speed in metres per second. An empty action drives idle and locomotion. Wave blends onto locomotion. Dance and sit fade out on movement.

| Saved key | 0 | 1 | 2 | 3 |
|---|---|---|---|---|
| skin | Honey | Porcelain | Bronze | Espresso |
| face | Oval | Heart | Round | Square |
| eyes | Cocoa | Jade | Glacier | Amber |
| hair | Midnight | Copper | Platinum | Violet |
| style | High bun | Bob | Ponytail | Curls |
| top | Bomber | Tank | Hoodie | Varsity |
| bottom | Cargo | Leggings | Skirt | Flared denim |

The actor builds original indexed geometry with a shared vertex colour material. A Skeleton3D drives eleven bones and an optional skirt bone. A single ArrayMesh surface combines the clothing, hair, body and accessories. The generator transforms each modeled region into bind space, inverts the bind transforms through Godot Skin and assigns normalized weights. Each sleeve and trouser leg is continuous through its hinge. Adjacent bones blend across an 85 mm radius around each elbow and knee. Shoulder, hip, torso and pleated skirt regions also share weights. Fingers, shoes and facial geometry follow their respective parent bones. Each frame applies the procedural poses in local bone space. UVs are local to each surface and overlap. The clothes belong to the prototype starter wardrobe. Keep entitlement checks outside the presentation layer.

Run `godot --headless --path client --script ../tests/avatar.gd` from the repository root. This checks 16 combinations covering all tops with all bottoms, verifies unchanged looks retain their meshes, checks normals, UVs, bone indices, normalized weights and hinge blending and exercises animation transitions. Use the wardrobe turn control for visual checks.

Remaining work includes continuous shoulder and hip topology, authored motion clips, collision-aware garments, contact-aligned feet, facial expressions, body controls and distance-based detail. Joint seams, clothing intersections and foot sliding can occur. Mobile frame times require device measurement.
