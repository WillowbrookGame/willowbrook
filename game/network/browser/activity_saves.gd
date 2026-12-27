extends RefCounted
## Per-account working state. Pending writes survive scene changes and automatic
## reconnects, but never move between players or go to browser storage.
const SECTIONS := ["climb","backpack","snowbell","raft"]
const SAMPLES := ["field_notebook","garden_seeds"]
const GEAR := ["hang_glider","jetpack"]
var player := 0
var enabled := false
var confirmed := {}
var _climb_start := -1
var pending := {}
var failed := {}

func reset() -> void:
	player = 0
	enabled = false
	confirmed.clear()
	_climb_start = -1
	pending.clear()
	failed.clear()

func begin(id: int, data: Variant, saved_start: Variant = null) -> void:
	if id!=player: reset()
	player = id
	enabled = data is Dictionary and id>0
	if not enabled: return
	confirmed = data.duplicate(true)
	_climb_start = int(saved_start) if _whole(saved_start,47) else -1
	for section in pending.keys():
		if pending[section].packet.operation=="import" and confirmed.has(section):
			pending.erase(section)
		else: pending[section].due = 0

func value(section: String, fallback: Variant) -> Variant:
	if not enabled: return fallback
	var v: Variant = pending[section].packet.value if pending.has(section) else confirmed.get(section,fallback)
	return v.duplicate(true) if v is Dictionary else v

func climb_start() -> int:
	if not enabled: return -1
	if pending.has("climb"): return int(pending.climb.packet.get("climbStart",-1))
	return _climb_start

func submit(session: Node, section: String, data: Variant, importing := false, start := -1) -> bool:
	if not session.admitted or session.skate_profile_id()!=player or section not in SECTIONS: return false
	if not enabled:
		failed[section] = true
		return false
	if importing and (confirmed.has(section) or pending.has(section)): return false
	if not valid_section(section,data):
		failed[section] = true
		return false
	failed.erase(section)
	if value(section,null)==data and (start<0 or start==climb_start()): return true
	var packet := {"type":"progress","action":"activitySave","section":section,
		"operation":"import" if importing else "update","requestId":Crypto.new().generate_random_bytes(12).hex_encode(),
		"value":data.duplicate(true) if data is Dictionary else data}
	if section=="climb" and start>=0: packet.climbStart = start
	pending[section] = {"packet":packet,"due":0}
	flush(session,Time.get_ticks_msec())
	return true

func flush(session: Node, now: int) -> void:
	if not session.admitted or not enabled or pending.is_empty(): return
	for section in pending:
		var entry: Dictionary = pending[section]
		if entry.due>now: continue
		entry.due = now+1800
		session._send_packet(entry.packet)

func receive(message: Dictionary) -> void:
	if not enabled or not message.get("activitySaves") is Dictionary: return
	confirmed = message.activitySaves.duplicate(true)
	if message.get("action")!="activitySave": return
	for section in pending.keys():
		if pending[section].packet.requestId!=message.requestId: continue
		if message.ok:
			if section=="climb" and pending.climb.packet.has("climbStart"):
				_climb_start = pending.climb.packet.climbStart
			pending.erase(section)
			failed.erase(section)
		elif not message.retry:
			pending.erase(section)
			failed[section] = true

static func _whole(n: Variant, limit: int) -> bool:
	return (n is float or n is int) and n>=0 and n<=limit and int(n)==n

static func valid_section(section: String, v: Variant) -> bool:
	match section:
		"climb": return _whole(v,50)
		"raft": return _whole(v,80)
		"backpack":
			if not v is Dictionary or v.size()!=2 or not v.get("collected") is Array or v.collected.size()>2: return false
			for id in v.collected:
				if id not in SAMPLES or v.collected.count(id)!=1: return false
			return v.get("selected")=="" or v.get("selected") in GEAR or v.get("selected") in v.collected
		"snowbell":
			if not v is Dictionary or v.size()!=9 or not _whole(v.get("kit"),80) or not _whole(v.get("badges"),15): return false
			if not _whole(v.get("level"),2) or not _whole(v.get("cups"),2147483647): return false
			for key in ["gas","fx_off","music_off"]:
				if not v.get(key) is bool: return false
			if not v.get("records") is Array or v.records.size()!=4 or not v.get("medals") is Array or v.medals.size()!=3: return false
			var total := 0
			for medal in v.medals:
				if not _whole(medal,int(v.cups)): return false
				total += int(medal)
			for i in 4:
				var lap: Variant = v.records[i]
				if not (lap is int or lap is float) or not is_finite(lap) or lap<0 or lap>86400: return false
				if int(v.kit/[1,3,9,27][i])%3==2 and not (int(v.badges)&(1<<i)): return false
			return total<=v.cups
	return false

static func valid(data: Variant) -> bool:
	if data==null: return true # Server preserved an unreadable save.
	if not data is Dictionary: return false
	for section in data:
		if section not in SECTIONS or not valid_section(section,data[section]): return false
	return true

# Read only the former account-specific keys, only for missing sections.
# Never import an anonymous town profile, Star balance or purchased gear.
func migrate(session: Node) -> void:
	if not enabled: return
	for section in SECTIONS:
		if confirmed.has(section) or pending.has(section): continue
		var data: Variant = legacy(section,player,session.saved_flight_gear())
		if data!=null and valid_section(section,data): submit(session,section,data,true)

static func legacy(section: String, id: int, gear: Array, folder := "user://") -> Variant:
	if id<=0: return null
	if section=="climb":
		if not OS.has_feature("web"): return null
		return JavaScriptBridge.eval("try { Number(localStorage.getItem('willowbrook.climb.v2.%d')) || null } catch { null }" % id,true)
	var cfg := ConfigFile.new()
	if section=="backpack":
		var path := folder.path_join("backpack-%s.cfg" % str(id).sha256_text())
		for name in [path,path+".bak"]:
			if cfg.load(name)!=OK: continue
			var raw: Variant = cfg.get_value("profile","data",null)
			if not raw is Dictionary or not raw.get("backpack") is Dictionary: continue
			var bag: Dictionary = raw.backpack
			if not bag.get("collected") is Array: continue
			var selected: Variant = bag.get("selected","")
			if selected not in gear and selected not in bag.collected: selected = ""
			var result := {"collected":bag.collected,"selected":selected}
			if valid_section(section,result): return result
		return null
	if section=="raft":
		if cfg.load(folder.path_join("river_web_%d.cfg" % id))==OK: return cfg.get_value("outfit","kit",0)
		return null
	if section!="snowbell" or cfg.load(folder.path_join("snowbell_%d.cfg" % id))!=OK: return null
	var data := {"records":[],"medals":[],"gas":cfg.get_value("garage","gas",false)}
	for field in ["kit","badges","level","cups"]: data[field] = cfg.get_value("garage",field,1 if field=="level" else 0)
	for key in ["fx_off","music_off"]: data[key] = cfg.get_value("audio",key,false)
	for i in 4: data.records.append(cfg.get_value("laps",str(i),0))
	for i in 3: data.medals.append(cfg.get_value("medals",str(i),0))
	return data
