# Third-person controls

Drag from the lower-left pad to walk. Reach its outer rim to run. Drag a second finger outside the pad to orbit the camera while moving. Spread two fingers outside the pad to zoom in or bring them together to zoom out.

On desktop, use WASD, hold Shift to run, drag either mouse button to look around and scroll to zoom. Movement follows camera yaw. A focused text field suppresses keyboard movement.

## Integration

Instantiate `control/player.gd` under the 3D world. The capsule starts at foot level. Keep the character body upright and rotate only the avatar child to match `facing` in radians. Set `active` to take or release the camera and joystick. Disabling also clears gestures and velocity. When opening a modal that keeps the same view, call `camera.make_current()` after disabling. Decorative HUD controls should ignore pointer input. The boom ignores the body and shortens against solid geometry.

From the repository root, run `godot --headless --path client --fixed-fps 60 --script control/test_player.gd`. This checks simulated touch movement, ground collision, concurrent orbit and pinch, stick release and deactivation. Real-device touch, safe areas, interruption handling and camera behavior around furnished rooms still require playtesting.
