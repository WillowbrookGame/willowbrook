# Willowbrook roadmap

This is the maintainers' shortlist, not a release schedule. Open a GitHub issue using **Suggest an idea** for new ideas. Maintainers add accepted proposals here with a link to the issue. Unchecked means planned or being explored, not assigned. Check an item off after its implementation is merged and verified; link the PR. A merge is not a deployment.

## Game and expansions

See the [underwater roadmap](game/scuba/UNDERWATER_ROADMAP.md) for the longer-term city adventure and its independent releases.

- [ ] Reef photo scavenger hunt: the Dive Master gives players a list of fish and reef sights to photograph. Keep free diving available.
- [ ] Boat rentals: make the beach rental shop and docks playable, with optional Stars-based rentals.
- [ ] Fishing collection book: record discoveries even after the fish are sold. [Issue #19](https://github.com/WillowbrookGame/willowbrook/issues/19)
- [ ] More ways to spend Stars: cosmetic rod styles, beach decorations, and housing items such as rugs, shelves, and lamps.
- [ ] More expressive NPCs: prototype a wave, sitting, and work gestures on one existing rig, then check browser and tablet performance.
- [ ] Avatar outfits: keep current avatars free, and show unlockable outfits only for compatible avatar families.
- [ ] Prototype one articulated toy-style character rig and a seated animation. [Issue #18](https://github.com/WillowbrookGame/willowbrook/issues/18)
- [ ] Better swim animations: prototype a rig with independent ankles and knees so the feet and fins move together.
- [ ] Optional self-hosted asset imports: link to creators, keep licenses with every asset, and make imports upgrades rather than prerequisites.

### Arcade games and adventures

- [x] **Snowbell Rally kart racing upgrades** — Race the four-track [Island Cup](game/snowbell/README.md) solo or with family. Take branching shortcuts, land sky spins, use playful power-ups and customize your kart in the garage. [PR #276](https://github.com/WillowbrookGame/willowbrook/pull/276)
- [x] **Wildwater Rapids** — Paddle solo or with family through six river regions in Firefly Woods. Rescue 12 species, care for them in the [sanctuary](game/rapids/README.md#rescue-sanctuary) and choose a friend to ride on your raft. [PR #280](https://github.com/WillowbrookGame/willowbrook/pull/280)
- [ ] **Dino Island** — Fly to a fossil site, photograph dinosaurs, assemble a museum skeleton and escape a stampede by jeep. Explore hatching eggs and tending a shared sanctuary.
- [ ] **Rooftop Rush** — Swing between buildings with a grappling hook. Chain wall runs, awning bounces and glass-roof slides to beat a rooftop time trial.
- [ ] **The Incredible Shrinking Adventure** — A museum machine shrinks the player to ant size. Ride a beetle through the garden, scale furniture and escape a robot vacuum on the way home.
- [ ] **Midnight at the Museum** — Team up with torches to catch mischievous ghosts, solve puzzles in rooms that rearrange each night and return wandering exhibits before sunrise.
- [ ] **Crash Test Carnival** — Build silly stunt vehicles, tackle loops and launch from ramps or cannons. Compete for distance and precision with playful tumbles and quick resets.
- [ ] **Treasure Seas** — Sail from Shell Beach to changing islands. Follow treasure maps, dive for shipwrecks, weather storms and play water-cannon battles with a family crew.

For activities that award Stars, explore host-verified daily challenges and one-time milestones. Keep repeat-play rewards cosmetic so new players can compete on equal terms.

## Community and hosting

- [x] Launch a standalone, informational [Willowbrook website](https://willowbrookgame.com/) with family setup and contributor pages.
- [x] Publish [private LAN HTTPS hosting instructions](deploy/DOCKER.md#optional-private-lan-https-for-a-second-device) and document backups and upgrades. Keep loopback-only hosting as the default. [PR #1](https://github.com/WillowbrookGame/willowbrook/pull/1)
- [ ] Follow the published private LAN HTTPS recipe from start to finish with a real tablet. Consider a setup helper once the guide is proven.
- [ ] Explore one-click cloud hosting: let families launch their own invite-only Willowbrook server so friends can join without opening ports on the home network. Start with DigitalOcean, then evaluate Linode and Vultr. Reuse the same portable install and verify backups and upgrades before pursuing listings.

## Contributor setup and releases

- [x] Add screenshots and a playable-activities overview above the [README quick start](README.md).
- [x] Document and run the standalone Node smoke test on PRs without secrets, write access, or deployments. [PR #12](https://github.com/WillowbrookGame/willowbrook/pull/12)
- [x] Add [private vulnerability reporting](SECURITY.md), a [public-safe bug report form](.github/ISSUE_TEMPLATE/bug.yml), and a [Code of Conduct](CODE_OF_CONDUCT.md).
- [x] Document one runnable headless Godot test for contributors. [PR #42](https://github.com/WillowbrookGame/willowbrook/pull/42), [Issue #14](https://github.com/WillowbrookGame/willowbrook/issues/14)
- [ ] Automate the documented headless Godot checks separately from the Node smoke test.
- [ ] Publish one clearly named Docker bundle per new alpha with a standalone checksum. Keep existing Alpha 1 links valid.
- [x] Add a Linux browser source build ([issue #15](https://github.com/WillowbrookGame/willowbrook/issues/15)).
- [ ] Validate the source build on macOS. Fix temporary staging cleanup and avoid duplicate splash settings in the Windows build.
- [ ] Explore prebuilt amd64 and arm64 container images after the standard build is repeatable. Verify ARM hosting and document whether the optional online Paintball worker is supported before publishing images. [Issue #16](https://github.com/WillowbrookGame/willowbrook/issues/16)

## Browser performance

- [ ] Profile first approach and retirement, long sessions, ferry and ridge hitches, controls and Paintball loads using the [M6.1 results and follow-ups](tools/mainland_m5/M6-integration.md).
- [ ] Follow up on the [W9 shared world checks](tools/island_i1/W9-integration.md). Verify longer sessions, recovery and rollback, then prioritize movement, camera and loading issues using playtest feedback.
- [ ] Follow up on the remaining Scuba turn pauses, intermittent first-swim stall and crowded dive cues. Recheck Town startup, Woods and Island turns, the cargo route and Balloon Climb saves using the [updated Lenovo results and checklist](browser-preview/LENOVO_PLAYTEST.md).
- [ ] Add cache revalidation for public game assets. Keep account and Parent Desk responses uncached. Test repeat loads and confirm an upgrade fetches the new bundle.
- [ ] Convert the beach wave loop to Ogg, preserve asset credits, check the loop in-browser, and measure the difference in the exported pack and browser download. [Issue #13](https://github.com/WillowbrookGame/willowbrook/issues/13)
- [ ] Measure proxy compression and duplicate binary assets after the above work. Change them only if measured savings are worthwhile, and keep license notices and Godot resources intact.

## Maintenance checklist

- [ ] **Parent Desk framing and CSP:** Prevent other sites from embedding the Parent Desk and restrict what it can load. Verify Parent Desk sign-in and invitations over HTTPS, and smoke-test the game and embedded arcade separately so their browser requirements are not accidentally blocked.
- [ ] **Docker image trimming:** Exclude tests and editor-only files after checking what Node and the optional Paintball worker actually use. Compare image sizes, then verify first start, Parent Desk, and the optional Paintball worker on a clean build. [Issue #17](https://github.com/WillowbrookGame/willowbrook/issues/17)
- [x] **Restart after Docker comes back:** Both Compose services use `unless-stopped`. In [PR #1](https://github.com/WillowbrookGame/willowbrook/pull/1), both restarted once Docker came back, saved data was recovered, and normal shutdown was clean.
- [ ] **Restart follow-up:** Verify that a deliberately stopped stack stays stopped across a reboot and that the single-writer lock works.
