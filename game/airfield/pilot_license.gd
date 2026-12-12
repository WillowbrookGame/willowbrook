extends RefCounted
## The ordered pass count is also the unlock. Future departures can call
## PilotLicense.licensed(self) without having to load the airfield map.
const COMPLETE := 3
const KEY := "air_mail_courses"


static func passed(host: Node) -> int:
	if OS.has_feature("web"):
		var session := host.get_node("/root/WillowbrookBrowserSession")
		return session.air_mail_courses if session.admitted else 0
	var profile: RefCounted = host.get_tree().get_meta("willowbrook_profile")
	var count: Variant = profile.snapshot().get(KEY,0)
	return count if count is int and count >= 0 and count <= COMPLETE else 0


static func licensed(host: Node) -> bool:
	return passed(host) == COMPLETE


static func record_pass(host: Node, route: int) -> void:
	if route < 0 or route >= COMPLETE or passed(host) != route: return
	if OS.has_feature("web"):
		host.get_node("/root/WillowbrookBrowserSession").complete_mail_course(route)
		return
	var profile: RefCounted = host.get_tree().get_meta("willowbrook_profile")
	var data: Dictionary = profile.snapshot()
	data[KEY] = route + 1
	profile.commit(data)
