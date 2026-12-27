extends RefCounted
## One profile transaction for the new record, prize collection and Stars.
const RULES := preload("res://game/network/browser/reef_race.json")
const EMPTY := {"best":0,"out":0,"back":0,"finishes":0,"wins":0,"cups":0}
const TITLES := ["Valley Cup","Jet Fin","Time Turner","Crew Crown"]
const TASKS := ["Finish a race","Under 35 s","Beat your best","Win with friends"]

static func valid(record: Variant) -> bool:
	if not record is Dictionary: return false
	for key in EMPTY:
		if not record.get(key) is int or record[key]<0 or record[key]>1000000000: return false
	return record.wins<=record.finishes and record.cups<=15 and record.best<=RULES.data.limitMs and record.out<=record.best and record.back<=record.best

static func clock(ms: int) -> String:
	if ms<=0: return "—"
	return "%d:%02d.%02d" % [ms/60000,(ms/1000)%60,(ms/10)%100]

static func award(old: Dictionary,ms: int,split: int,won: bool) -> Dictionary:
	var r := old.duplicate()
	var better: bool=r.best>0 and ms<r.best
	var cfg: Dictionary=RULES.data
	var stars := int(cfg.first if r.finishes==0 else cfg.repeat)
	r.finishes+=1
	r.cups|=1
	if ms<cfg.fastMs: r.cups|=2
	if better:
		stars+=int(cfg.improved)
		r.cups|=4
	if won:
		stars+=int(cfg.victory)
		r.cups|=8
		r.wins+=1
	if not r.best or ms<r.best: r.best=ms
	if not r.out or split<r.out: r.out=split
	if not r.back or ms-split<r.back: r.back=ms-split
	return {"record":r,"earned":stars,"newCups":r.cups^old.cups,"pb":ms<old.best or old.best==0}

static func save(profile: RefCounted,run: Dictionary) -> Dictionary:
	if profile==null or run.phase!="finish": return {}
	var data: Dictionary=profile.snapshot()
	var result := award(data.reef_race,run.ms,run.split,not run.solo and run.rank==1 and run.competed)
	if data.stars>profile.MAX_STARS-result.earned: return {}
	data.reef_race=result.record
	data.stars+=result.earned
	return result if profile.commit(data) else {}
