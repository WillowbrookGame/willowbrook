# Starlight Stage

The stage platform collision matches the imported deck at its real height. A gentle collision ramp is hidden inside the front stair model so walking up does not require a jump. The speakers and microphone sit on the deck and the existing canopy posts/backdrop keep their own collision.

The local preview puts a hired player in front of the stairs. Walk up and interact to start the rhythm job. Tap or click a cue, use J/K/L, or use D-pad Left/A/D-pad Right. The original short instrumental is generated from the chart with build_practice_music.mjs. The cue window is forgiving and missed cues do not stop the performance. Eight out of twelve saves two Stars; incomplete attempts and lower scores do not pay. No microphone or microphone permissions are used.

The rhythm job replaces the old route in Godot. Existing earned Stars, hiring and old shift history are kept, even if a player saved mid-shift. The server schedules and scores signed-in performances and pays a finished result once. Use the Starlight launcher with -Verify for automated controls, collision, and save checks.
