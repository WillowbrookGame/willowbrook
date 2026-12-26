extends RefCounted
## The same rotation drives framing, the Dive Master and the two tank views.
const ROUTE := preload("res://game/network/browser/reef_survey.json")

static func read(profile: RefCounted, account: Node) -> Dictionary:
	if account != null:
		if account.admitted and account.has_method("send_survey"): return account.reef_survey.duplicate()
		return {}
	if OS.has_feature("web") or profile == null: return {}
	return profile.snapshot().reef_survey

static func pair(done: int) -> Array[Dictionary]:
	var fish: Array = ROUTE.data.fish
	var sites: Array = ROUTE.data.sites
	# Every circuit mixes up the pairings, while still visiting every site.
	return [fish[done % fish.size()],sites[(done+floori(float(done)/fish.size())) % sites.size()]]

static func point(target: Dictionary) -> Vector3:
	return Vector3(target.at[0],target.at[1],target.at[2])

static func submit(profile: RefCounted, account: Node, subject: String, done: int) -> bool:
	var s := read(profile,account)
	if s.is_empty() or s.done!=done or done>=1000000000: return false
	if account!=null: return account.send_survey(subject)
	var next: Dictionary = profile.snapshot()
	var targets := pair(done)
	match subject:
		"start":
			if s.shots!=-1: return false
			next.reef_survey.shots = 0
		"claim":
			if s.shots!=3: return false
			next.reef_survey = {"done":done+1,"shots":-1}
			next.stars += int(ROUTE.data.stars)
		_:
			var bit := 1 if subject==targets[0].id else (2 if subject==targets[1].id else 0)
			if bit==0 or s.shots<0 or s.shots&bit: return false
			next.reef_survey.shots |= bit
			if bit==1 and not next.reef_photos.has(subject):
				next.reef_photos.append(subject)
	return profile.commit(next)
