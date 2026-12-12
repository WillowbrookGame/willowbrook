# Willowbrook companions

In the regular game, adopt a pet at the Vet. In your house, choose an outdoor companion from Home & garden and save the choice. Pets roam around the house, and the selected pet accompanies you outside. Choose **Leave all pets home** to turn following off.

## Playtest

Run `godot --path . --script res://browser-preview/open-pets.gd` from an imported checkout. This starts Town with all 23 pets and an in-memory profile. Use the picker or **[** and **]** to cycle through pets, **P** to send one home or bring it along, and **F** to switch between the player and pet cameras. Use the usual movement controls. The playtest script is excluded from game exports.

## Saved pets

The art lookup uses the existing species key. Each old key points to `models/<species>.glb`, including `polar` for the polar bear. The account and profile formats still identify individual pets by their original IDs. Two adopted dogs remain separate dogs. Older single-pet and one-per-species records keep the same generated IDs. Fish alone is retired. A selected fish leaves the companion slot empty, and fishing inventory is independent.

## Art and motion

The original models share the player builder’s shape tools and color palette. Run the following from the project root with Blender 5.3 and Godot 4.7. Each model has one skinned mesh with a packed palette. Keep embedded image handling at 3 in its import settings.

```sh
blender --background --factory-startup --python-exit-code 1 --python game/pets/source/build_pets.py
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 --script res://game/pets/test_companions.gd
godot --headless --path . --fixed-fps 60 --script res://game/vet/test_varied_visit.gd
node game/network/browser/test_pet_progress_preview.mjs
```

Keep the gait lengths and planted intervals in `catalog.gd` in sync with the generator. The vet uses the dog’s `offer-paw` pose, both front paw bones, and the positive and negative reaction clips. Check the clinic tools and coat marks if the dog's proportions change.
