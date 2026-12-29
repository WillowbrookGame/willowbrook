extends RefCounted
## Resolve the shared map and insect dependencies in one script load.
## No scenes are instantiated here. The atrium stays behind the Museum door.
const WOODS := preload("woods.gd")
const VALLEY := preload("valley.gd")
const LOBBY := preload("bugs/lobby.gd")
