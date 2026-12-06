# Puppy care pilot

Talk to the vet and choose **Start clinic shift**, then walk near the puppy rug on the right. Click or tap the puppy to start, or use **Help the puppy** anywhere beside the rug. An owner brings in a muddy puppy. At the rug, use two gentle passes to calm it, wash away the mud, and dry with the towel. Tap the puppy to return it to the owner, then another owner comes in.

Hold anywhere on the puppy and slide slowly across its back with mouse or touch. On a controller, aim with the left stick and hold A to stroke, tap A to hand the puppy back, and press B to step away. A rushed stroke makes the puppy wiggle but never takes progress away. There is no countdown or shift cap. A completed handoff pays two Stars; walking away or canceling does not pay. Signed-in browser pay is awarded once by the account server after it accepts all the care steps. Desktop playtest uses a separate local save.

Adoption, existing clinic furnishings, and the old helper job remain unchanged.

Run the native regression:

    godot --headless --fixed-fps 60 --resolution 1100x730 --path . --quit-after 4600 -s res://game/vet/test_puppy_visit.gd

Run the server tests:

    node game/network/browser/test_vet_progress.mjs
    node game/network/browser/test_vet_websocket.mjs
