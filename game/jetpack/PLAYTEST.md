# Jetpack Academy playtest

From Skyhill's overlook, go to the Academy cable car behind the glider instructor. A hang-glider license is required to board. The return cable car goes back to the same overlook. The Academy pilot and courses are local-only in this prototype.

- **Keyboard:** WASD or arrows move, hold **Space** to boost, **E** interacts, **Esc** stops an attempt.
- **Xbox-style controller:** left stick moves, hold **A** to boost, **X** interacts, **B** stops an attempt, D-pad and A navigate instructor choices.
- **Touch:** left movement stick, hold **Boost**, use the on-screen action buttons.
- Landing takes a light touch: on a high descent, pulse the same boost button before touchdown. The HUD shows descent speed and warns about an unsafe approach. A short hop can still coast onto the pad.
- Passes save locally. Jetpack and glider licenses are stored separately. Licensed pilots can fly from the bullseye or replay a lesson through the instructor.
- To run automated verification, use a fresh APPDATA / XDG_DATA_HOME containing `jetpack-fixture-` with `godot --headless --path . --quit-after 2500 -s res://game/jetpack/test_academy.gd`.
- Physical Android tablet and Xbox controller validation is still separate.
