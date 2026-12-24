# Personal flight gear playtest

At the General Store, speak to the shopkeeper and choose **Shop Flight Gear**.
The Hang Glider costs 60 Stars and requires the three-test Skyhill license.
The Jetpack costs 120 Stars and also requires the six-test Academy license.
Both are displayed before they are available. Buying once adds gear to the
backpack, not the active slot. In native play the debit and item share one save;
the browser relay owns the signed-in player's Stars and purchase history.
The schools still track licenses locally per player and browser, so those
licenses do not sync between devices. Their checkout attestation is not a
multiplayer permission or a currency reward.
In Town and on the Island, signed-in players can equip purchased gear even
if this browser has no local training record. The schools still track lessons
and licenses separately.

Open the backpack with I, Xbox Y, or its HUD button. Equip the jetpack and
hold Space, Xbox A, or Boost. Releasing thrust lets you descend; pulse it to
land gently. Boost up to a roof, land, equip the Hang Glider, face a clear
edge and use **Launch hang glider**. The bank roof is still a launch deck,
but no public glider is parked there. The other roofs use the existing art
as collision where the wall shapes stopped below it. Own gear can be used
outdoors in Town, on the Island, in Skyhill and at the Academy. Interior,
vehicle and activity controls are kept separate. The pack follows the torso,
and the legs release from the walking pose at takeoff. Both Island boats are
walkable. Falling into the water past Town's waterfront returns the pilot
to the ferry approach with their gear still equipped.

The schools loan gear to students. From the moment a license is awarded,
only personally owned gear is usable for that school. Speak to its
instructor for a replay; unscored free flight has no training rings or
bullseye. Use I/Y or the gear button to switch between owned equipment
on foot in Skyhill. With a personal jetpack, land on the marked upper
cable-car apron and choose **Enter Jetpack Academy** to skip the ride.
The Academy's Boost control and compatible ledges
allow direct use of owned equipment there.

On the Windows development machine use `Open-Willowbrook-Flight-Gear.ps1`.
It places a separate profile by the store with licenses and 300 test Stars.
Use `-Mode GliderOnly` or `-Mode Unlicensed` to see those gates, and
`-Fresh` for a new separate playtest. The normal game save is not touched.

In Skyhill, look around on foot with the right stick, the touch look stick,
or mouse look (right click or C). Free-flight landings on safe valley floors
do not require the training runway. Scored lessons still use their markers.
