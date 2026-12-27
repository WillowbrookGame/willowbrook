# Underwater roadmap · A second adventure beneath Willowbrook

This is an independent, long-term game design for a living underwater city. The [Scuba phase plan](UNDERWATER_WORLD.md) can ship on its own. **Merging Scuba into main does not depend on finishing this roadmap.** Each subsequent district can ship as a complete, playable expansion.

## Release boundary

- **Current Scuba** — Free diving, connected regions, the three carvings and the Heart Beacon already form a complete adventure. The streaming checkpoint and the city checkpoint stand on their own.
- **First optional chapter** — The Manta Nursery is the bridge. Ripple's reunion, the guardian ride, the restored gardens and a return route give it a satisfying ending even if the palace and The Deep never ship.
- **The city adventure** — Start a separate development branch from the integrated Scuba build for future districts. Carry forward existing divers, controls, account saves and the shared ocean. Give the city its own story, scientific instruments, progression, playtests and release milestones.
- **For every release** — Keep the current ocean playable with older account data. Make future doors scenery until their destinations exist. Ship the server and compatible client together. Test a new diver, a returning player and friends at different stages. Keep a route home at every stage.

## Kestrel crew missions

**Later build · Optional Scuba expansion.** Phase 6 can ship with the existing [Kestrel visit](REEF_EDITING.md#lantern-sound-and-kestrel). Crew missions can ship independently of the city districts.

Give friends a shared bridge where they can see each other walking, taking stations and operating the instruments. A sonar ping should show the same contact on everyone's display.

| Station | Job during a survey |
| --- | --- |
| Captain | Steer the submarine and hold it steady for a scan. |
| Navigator | Plot a course around the reef and mark the next safe turn. |
| Sonar operator | Find the shoal, share its bearing and time the scan. |
| Engineer | Balance power between propulsion and sonar as the crew approaches the shoal. |

For example, the sonar operator finds a moving shoal beyond the arch. The navigator marks an intercept, the captain slows alongside it and the engineer diverts power to complete the scan. Show the discovery to the whole crew.

- Let players swap stations and cover vacant roles so solo divers and smaller groups can finish. Keep the existing repair and survey rewards available.
- Award each contributor a team bonus for a successful mission. Save it once per player and mission on the account server, including across reconnects.
- Test late boarding, a crew member disconnecting mid-scan, station handoffs and the ride home with divers on different devices.

## The player's journey

The first dive is about curiosity and movement. Rescues teach observation, then the caverns and nursery teach experiments and prediction. The mature city can sustain a full adventure of its own. It should reward keeping a notebook, comparing evidence and revisiting a machine with a better model of how it works.

## Restoring the Sunken City

**Design target** — The restored city is for experienced players around **16 and up**. Build toward very hard, interconnected STEM puzzles with the atmosphere and freedom of exploration of the early Myst games. Give this city its own history, instruments, architecture and solutions. Use mastery to open deeper systems. Younger divers can still visit, meet friends and explore the outer ruins.

The beacon starts the restoration. The proposals below can evolve independently of the numbered Scuba phases. Each layer should change a place players already know and reveal a new question. Preserve access to earlier activities, the home current and the return boat. Keep each diver's discoveries, instrument settings, restored districts and earned prizes on their account across devices. Keep friends together even when they are at different stages.

| Layer | What the player does | Permanent result |
| --- | --- | --- |
| 1 · Manta Nursery | Lead Ripple through one, two and then three pulsing vents. Compare water cycles with travel times, tune two linked sluices and fly the guardian through the high gates. | The family reunites, the nursery gate opens, coral and fish return, and manta riding becomes available. |
| 2 · Sunken Palace | Survey flooded shafts and rebalance a buoyant lift using measured mass, volume and water density. A raised platform changes the water level elsewhere. | Open the palace galleries and recover a calibrated pressure gauge. |
| 3 · Lost Marketplace | Run the mineral works and repair its water supply. Work out why the filters clog, account for dissolved minerals and redirect flow without draining the nursery. | Gardens flower, workshops reopen and inhabitants return. |
| 4 · Observatory and power district | Compare spectra, triangulate light sources and tune turbines to power the transit arches under changing load. | Restore lighting, streets, transit and the observatory. |
| 5 · The Guardian's Secret | Combine the palace measurements, mineral chemistry and observatory predictions to stabilize the deep gate over a full tide. Fly the manta through the reopened passage. | A thriving underwater metropolis becomes the base for The Deep and future expeditions. |

### Science through exploration

- **Physics and engineering** — Give the lift multiple sealed floats, movable ballast, a marked test tank and a scale. Predict the supported mass from displaced water, test with a small load and account for the lift itself. The final trip must reach the right floor and remain stable while the load changes. A stalled lift is a useful measurement.
- **Chemistry** — In a simulated mineral lab, compare unknown water samples against standards, read concentration and volume, and balance a precipitation reaction. Determine the limiting reactant, predict the solid yield and leave the correct dissolved ion concentration for the next chamber. Later samples vary so memorizing valve positions will fail.
- **Earth science and math** — Map current direction at different depths and use time-series readings to separate a repeating tide from a thermal plume. Infer phase and travel time to predict a safe crossing at a station without a working gauge.
- **Optics and astronomy** — Identify a light source by its spectral lines, correct for refraction at a viewing port and combine bearings from two towers. The solution illuminates a real architectural feature somewhere else in the city.
- **Systems capstone** — Run water, power and transit together. A change to one subsystem changes another. The city must sustain the required conditions through a cycle, with multiple valid configurations and an observable cause for each failure.

### Puzzle and playtest standards

1. Put evidence in the world. A broken machine, a tide mark, a worn diagram or an instrument should pose the question. Let players collect readings with units, annotate photos and keep an expedition notebook across dives.
2. Require prediction, a physical intervention and a visible consequence. Make the underlying simulation consistent. Give each instrument a way to calibrate or check it. Avoid trivia gates, arbitrary passwords, forced guessing and repeated button sequences.
3. Teach one principle in a safe setting, combine principles later, then ask players to transfer them to an unfamiliar problem. Advanced puzzles should take sustained reasoning over multiple rooms or visits. Keep timing generous once the reasoning is correct. Offer optional hints that progress from a useful observation to a worked example.
4. Keep controls legible on tablet, keyboard and controller. Show sound and color cues in more than one way. Allow a solo solution and let friends split measurement and operation roles. A failed experiment should preserve notes and prior restorations.
5. Test known solutions, plausible wrong models, boundary cases, unit conversions and repeat visits. Verify that changes in the initial data require a changed solution. Ask older playtesters to explain **why** their solution worked before counting a puzzle as finished.
