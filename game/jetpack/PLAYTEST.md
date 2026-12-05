# Jetpack Academy playtest

From Skyhill's overlook, go to the Academy cable car behind the glider instructor. A hang-glider license is required to board. Take the return cable car down to the overlook, then choose **Back to Town** (**B** on controller, **R** on keyboard). Players fly and train solo in the Academy; the jetpack does not work in Town.

- **Keyboard:** WASD or arrows move, hold **Space** to boost, **E** interacts, **Esc** stops an attempt.
- **Xbox-style controller:** left stick moves, hold **A** to boost, **X** interacts, **B** stops an attempt, D-pad and A navigate instructor choices.
- **Touch:** left movement stick, hold **Boost**, use the on-screen action buttons.
- The walking and flight camera follow at the same close distance, easing around behind the pilot. The pilot turns gradually even with a quick 90-degree input. Look with right-click or **C** and the mouse, the controller’s right stick, or the touch **LOOK** stick. About a second after look input stops, the camera eases back behind the pilot.
- Landing takes a light touch: on a high descent, pulse the same boost button before touchdown. The HUD shows descent speed and warns about an unsafe approach. A short hop can still coast onto the pad. In the air the pilot's legs swing with the motion. Too much downward speed sends the whole pilot into a ragdoll fall before they return to the instructor.
- Passes save locally. Jetpack and glider licenses are stored separately. Licensed pilots keep the pack on while walking and can boost from open ground. A soft free-flight landing lets them walk or relaunch where they touched down, including on the hangar roof. Replay lessons through the instructor.
- To run automated verification, use a fresh APPDATA / XDG_DATA_HOME containing `jetpack-fixture-` with `godot --headless --fixed-fps 60 --path . --quit-after 3500 -s res://game/jetpack/test_academy.gd`.
- Physical Android tablet and Xbox controller validation is still separate.
