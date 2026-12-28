extends RefCounted
## A block's permanent address determines its survey, never its load order.
const ORIGIN := Vector3(-144,0,-12)
const STEP := Vector3(-134,0,0)
const EDGE := ORIGIN.x+64.8
const END := -70.
const COUNT := 13 # Same limit as neighborhood-housing.js
const WEST_LIMIT := ORIGIN.x+STEP.x*(COUNT-1)+END-4.
