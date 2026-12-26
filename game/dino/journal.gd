extends RefCounted
const Run := preload("res://game/dino/run.gd")
const FIELDS := ["cleared","tows","amber","shots","eggs","bones","best","day","week","paint","mount","hatch","fed","released"]
const COSTS := [0,100,400,1000]
var data := {}
var profile: RefCounted
var today := 0
var earned := 0
var gain := 0
var cargo := 0
var ok := true

func _init() -> void:
	for key in FIELDS:data[key] = 0

func read(raw: Dictionary) -> void:
	for key in FIELDS:
		var n: Variant = raw.get(key,0)
		data[key] = clampi(int(n),0,1000000000) if n is int or n is float else 0
	data.cleared &= 127
	data.tows &= 127
	data.paint = mini(data.paint,3)
	data.eggs &= 16383
	data.shots &= 16383
	data.bones &= 127
	data.mount &= data.bones
	data.hatch &= data.eggs
	data.fed &= data.hatch
	data.released &= data.fed

func load_profile(owner: RefCounted) -> void:
	profile = owner
	today = int(Time.get_unix_time_from_system()/86400)
	if OS.has_feature("web"):return
	var saved: Variant = profile.snapshot().get("dino",{})
	if saved is Dictionary:read(saved)

func receive(packet: Dictionary) -> void:
	read(packet.book)
	today = int(packet.today)
	ok = packet.ok
	if packet.action=="result":
		earned = int(packet.earned)
		gain = int(packet.gain)
		cargo = int(packet.cargo)
	if packet.action=="bank" and ok:cargo = 0

func unlocked(level: int,mode: int) -> bool:
	if mode==3:return data.cleared==127
	var key := track(mode)
	return level==0 or bool(data[key]&(1<<(level-1)))

func track(mode: int) -> String:
	return "bones" if mode==4 else ("tows" if mode==5 else "cleared")

func _write(next: Dictionary,stars:=0) -> bool:
	if OS.has_feature("web"):return false
	var state: Dictionary = profile.snapshot()
	state.dino = next
	state.stars += stars
	ok = profile.commit(state)
	if ok:data = next
	return ok

func care(action: int,id: int) -> bool:
	if action<0 or action>4 or id<0 or id>13:return false
	var next := data.duplicate()
	if action==4:
		if id>3 or data.amber<COSTS[id]:return false
		next.paint = id
	else:
		if not data[["eggs","hatch","fed","bones"][action]]&(1<<id):return false
		next[["hatch","fed","released","mount"][action]] |= 1<<id
	return next==data or _write(next)

func bank() -> bool:
	if not cargo:return true
	var next := data.duplicate()
	next.amber = mini(1000000000,next.amber+cargo)
	if not _write(next):return false
	cargo = 0
	return true

func settle(run: Run,slot: int,depth: int) -> void:
	var minimum := gain+5 if depth>0 else 0
	ok = true
	earned = 0
	gain = 0
	if not run.done or not run.win or run.credit[slot]<2 or not unlocked(run.level,run.mode):return
	var next := data.duplicate()
	var bit := 1<<run.tier
	var key := track(run.mode)
	if run.mode!=3 and not data[key]&bit:
		earned += Run.PRIZES[run.tier]
		next[key] |= bit
	today = int(Time.get_unix_time_from_system()/86400)
	if run.shots&(run.shots-1) and today>data.day:
		earned += 2
		next.day = today
	var week := int((today+3)/7)
	if run.saves>=4 and week>data.week:
		earned += 5
		next.week = week
	gain = maxi(minimum,int((run.amber+10*(run.tier+1))*Run.MULT[mini(4,depth)]/2))
	next.amber = mini(1000000000,next.amber+int((gain+1)/2))
	next.eggs |= run.eggs
	next.bones |= run.bones
	next.shots |= run.shots
	if run.mode==3:next.best = maxi(next.best,depth+1)
	if _write(next,earned):cargo += int(gain/2)
	else:
		earned = 0
		gain = 0
