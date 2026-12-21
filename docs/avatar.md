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

## Optional imported avatar presentation

`client/actor/imported_model.gd` supports two optional local presentation IDs (`female`, `male`) mapped only to packaged resources `res://assets/avatars/female-avatar-mobile.glb` and `res://assets/avatars/male-avatar-mobile.glb`. The original seven-key wardrobe and network look remain unchanged. Set `avatar.set_imported_model(id)` after `dress`; an empty ID restores the original customizable look. `imported_model_available(id)` validates the optional asset and `get_imported_model()` reports the active local selection. Unknown IDs, missing assets and assets without a skin or the required skeletal animations (`idle`, `walk`, `run`) cannot activate.

The imported avatars are fixed-outfit presentations, not a new fully modular character creator. Imported assets are normalized to the existing 1.78 m controller height, centered on the floor, and rotated to the player's −Z facing using standard foot/toe bones when available (otherwise conventional glTF +Z is assumed). The two actual imports have been verified to face −Z after this normalization and to reach approximately 1.78 m standing height. The imported meshes and their skeleton must have consistent scales and use in-place authored animations. The `AnimationPlayer` must contain skeletal clips named `idle`, `walk`, `run` and optionally `wave`, `dance`, `sit`; semantic aliases such as `walking` and animations in a named library are accepted. Locomotion changes blend over 0.18 seconds, with playback speed adjusted to walk/run controller speeds. Sit and wave play once, while locomotion and dance loop. The procedural rig remains available as an explicit fallback for any unsupported action (e.g. moving wave without an upper-body clip), so the presentation can change temporarily during that action. For these two imports, horizontal walking/running drift is removed from runtime copies while preserving vertical motion and hip sway. Idle and dance have horizontal root offsets pinned. The original wave preset was seated: a runtime-only duplicate uses its authored upper-body excerpt (2.35–4.65 s) against standing idle lower-body tracks. The sitting clips use small calibrated hip-height offsets (female −0.07 m; male −0.04 m); geometry sampling still shows slight foot/floor and cushion-contact error on the female character. Further contact and deformation polish and a physical-device visual test remain necessary. The controller owns movement, not the clip.

Run `godot --headless --path client -s ../tests/avatar_import.gd`. Test-only synthetic fixture scenes check validation and state changes without creating replacement game assets. Any actually installed imported models are also checked for the required skeleton/clip data and fallback behavior. The development fixture permits missing optional models, but the full release regression sets `AFTERHOURS_REQUIRE_STUDIO=1` and requires both real assets, all six action roles, valid standing wave and seating samples. Both real assets passed.
