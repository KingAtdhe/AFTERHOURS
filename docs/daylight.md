# Downtown light cycle

The local Downtown scene opens at 17:30. The scene clock completes one day every 20 minutes of active play. Set cycling to false to freeze the clock and call set_hour(value) to choose a decimal time. Values wrap around 24 hours. Apartment lighting is separate. This visual clock has no server authority or reward effects.

Sky, sea, sunlight direction, ambient light, fill light and skyline tints update together at up to 10 Hz. The sky has a stylized solar arc, moon and stars. Bay highlights follow the horizontal direction of the sun or moon. The shadow light follows a shallower arc to keep characters visible. Distant windows use one independent instanced batch.

Run `godot --headless --path client -s world/test_city.gd` to check the clock, light parameters and spawn clearance. Visually inspect 05:24, 12:00, 17:30 and 23:00 in the compatibility renderer. Mobile GPU performance remains unmeasured.
