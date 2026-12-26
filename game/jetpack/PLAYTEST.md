# Jetpack Academy playtest

From Skyhill's overlook, go to the Academy cable car behind the glider instructor. A hang-glider license is required to board. Take the return cable car down to the overlook, then choose **Back to Town** (**B** on controller, **R** on keyboard). Players train solo in the Academy.

- **Mouse and keyboard** — Move with WASD or the arrows, hold **Space** to boost and press **E** to interact. Right-click or press **C** to toggle mouse look. **Esc** releases the mouse first. With the cursor free, **Esc** stops an attempt. If the browser blocks capture, drag with the left mouse button to look around.
- **Controller** — Use the left stick to move and the right stick to look. Hold **A** to boost, press **X** to interact and **B** to stop. Use the D-pad or left stick to browse the instructor's choices and **A** to select one.
- **Touch** — Steer with the left stick, aim with **Look** and hold **Boost** to rise.
- Try holding forward and turning the view as you take off. The pilot should steer with the camera throughout the turn. Release the look control and the view should stay put. Until you adjust the vertical angle, the camera tips down to help you land.
- Landing takes a light touch: on a high descent, pulse the same boost button before touchdown. The compass shows the horizontal distance and direction to the next target. A green dot means you are above it. Check the altitude and tap boost when the landing warning appears. A short hop can still coast onto the pad. In the air the pilot's legs swing with the motion. A hard landing ends a lesson. In free flight, the pilot gets up at the landing spot.
- Passes follow a signed-in web account; standalone play saves locally. Jetpack and glider licenses are tracked separately. Licensed pilots keep the pack on while walking and can boost from open ground. A soft free-flight landing lets them walk or relaunch where they touched down, including on the hangar roof. Replay lessons through the instructor.
- **Star Circuit** is optional in free flight. Collect the stars above the blue, yellow and far pads in any order, then land softly. Land between stars to refuel. The next launch after completion starts a fresh circuit.
- In a standalone `-SkyhillPark` web build, use `?area=academy&pilot=Aria` for a loaner pack and all six replays. The shortcut uses in-memory licenses. Take the regular cable car from the overlook to test saved progress. Town still requires ownership for personal gear.
- To run automated verification, use a fresh APPDATA / XDG_DATA_HOME containing `jetpack-fixture-` with `godot --headless --fixed-fps 60 --path . --quit-after 3500 -s res://game/jetpack/test_academy.gd`.
- Physical Android tablet and Xbox controller validation is still separate.
