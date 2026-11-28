extends RefCounted
## Town coordinates shared by scene-transition code and its layout.

const WORLD_BOUNDS := Vector2(80, 62)
const SPAWN := Vector3(0, 0.04, 3.5)
const ARENA_DOOR := Vector3(36, 0, -46)
const ARCADE_DOOR := Vector3(0, 0, -47)
const BEACH_DOOR := Vector3(-5, 0, 58)
const BEACH_RETURN := Vector3(-5, 0.04, 55)
const WILLOW_WHEELS := Vector3(14, 0, 1.25)
const WILLOW_WHEELS_DEALER := WILLOW_WHEELS + Vector3(0, 0.05, -3.8)
const WILLOW_WHEELS_TALK_RANGE := 4.3
