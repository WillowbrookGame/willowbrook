# Jetpack Academy playtest

From Skyhill's overlook, go to the Academy cable car behind the glider instructor. A hang-glider license is required to board. Take the return cable car down to the overlook, then choose **Back to Town** (**B** on controller, **R** on keyboard). Players train solo in the Academy.

- **Keyboard:** WASD or arrows move, hold **Space** to boost, **E** interacts, **Esc** stops an attempt.
- **Xbox-style controller:** left stick moves, hold **A** to boost, **X** interacts, **B** stops an attempt, D-pad and A navigate instructor choices.
- **Touch:** left movement stick, hold **Boost**, use the on-screen action buttons.
- The camera stays close behind the pilot and tips down on descent. The pilot turns gradually even with a quick 90-degree input. On the ground, look with right-click or **C** and the mouse, the controller’s right stick, or the touch **LOOK** stick. About a second after look input stops, the camera eases back behind the pilot.
- Landing takes a light touch: on a high descent, pulse the same boost button before touchdown. The compass shows the horizontal distance and direction to the next target. A green dot means you are above it. Check the altitude and tap boost when the landing warning appears. A short hop can still coast onto the pad. In the air the pilot's legs swing with the motion. A hard landing ends a lesson. In free flight, the pilot gets up at the landing spot.
- Passes save locally. Jetpack and glider licenses are stored separately. Licensed pilots keep the pack on while walking and can boost from open ground. A soft free-flight landing lets them walk or relaunch where they touched down, including on the hangar roof. Replay lessons through the instructor.
- **Star Circuit** is optional in free flight. Collect the stars above the blue, yellow and far pads in any order, then land softly. Land between stars to refuel. The next launch after completion starts a fresh circuit.
- In a standalone `-SkyhillPark` web build, use `?area=academy&pilot=Aria` for a loaner pack and all six replays. The shortcut uses in-memory licenses. Take the regular cable car from the overlook to test saved progress. Town still requires ownership for personal gear.
- To run automated verification, use a fresh APPDATA / XDG_DATA_HOME containing `jetpack-fixture-` with `godot --headless --fixed-fps 60 --path . --quit-after 3500 -s res://game/jetpack/test_academy.gd`.
- Physical Android tablet and Xbox controller validation is still separate.
