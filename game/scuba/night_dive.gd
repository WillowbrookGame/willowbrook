extends Node3D
## Night never creates a separate room. The four sites use the
## shared wildlife clock, while each diver lights their own colonies.
const LOG:=preload("res://game/scuba/night_log.gd")
const JELLY:=preload("res://game/scuba/moon_jelly.gd")
const LIGHTS:=preload("res://game/scuba/night_lights.gd")
var reef: Node3D
var account: Node
var lights:=LIGHTS.new()
var groups: Array[Node3D]=[]
var friend: MeshInstance3D
var mask:=0
var near:=-1
var pending:=-1
var arc:=0.0
var _angle:=0.0
var _orbit:=-1
var _wait:=0.0
var _celebrate:=0.0
var _center:=Vector3.ZERO
var _retry:=0.0
var _draw_elapsed:=0.0
var wide:=0.0
var _sites:=15
var _shared:=false
var _next_check:=0

func _sync_sites() -> void:
	if not _shared: return
	var clock: Dictionary=account.world_time()
	_sites=15 if clock.get("phase")=="Night" else int(account.moon_starts)
	lights.set_moonlight(reef.art.moonlight)
	visible=_sites!=0 or reef.art.moonlight>0. or _celebrate>0.
	if near>=0 and not _available(near):
		near=-1
		_orbit=-1
		arc=0.
		wide=0.

func _available(i: int) -> bool:
	return (_sites & (1<<i))!=0


func setup(scene: Node3D,session: Node) -> void:
	name="NightDive"
	reef=scene
	account=session
	reef.add_child(self)
	if account!=null and account.has_signal("bloom_reply"): account.bloom_reply.connect(_reply)
	mask=_read()
	_shared=account!=null and account.get("world_clock")!=null
	add_child(lights)
	lights.setup(reef,_shared)
	_sync_sites()
	var stream: RefCounted=reef.art.stream
	groups.resize(4)
	for i in 4:
		var p:=LOG.site(i)
		stream.add("Moon jelly "+str(i),Rect2(p.x,p.z,0,0),_spawn.bind(i),"",stream.LIFE,_drop.bind(i))
	if mask==15: _companion()

func _read() -> int:
	if account!=null:
		return int(account.night_log) if account.get("admitted") and account.get("night_log")!=null else 0
	return reef._profile.snapshot().get("night_log",0) if reef._profile!=null else 0

func _model(parent: Node3D,shape: Mesh) -> MeshInstance3D:
	var body:=MeshInstance3D.new()
	body.mesh=shape
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(body)
	return body

func _spawn(_asset: Resource,i: int) -> Node3D:
	var colony:=Node3D.new()
	colony.position=LOG.site(i)
	groups[i]=colony
	add_child(colony)
	colony.visible=_available(i)
	var bell:=JELLY.new().build(i)
	for k in 13: _model(colony,bell)
	return colony

func _drop(i: int) -> void:
	groups[i]=null

func _companion() -> void:
	if friend==null:
		friend=_model(self,JELLY.new().build(0))
		friend.name="Moonbell"
		friend.scale=Vector3.ONE*.33
		friend.position=reef.diver.position

func _swimming() -> bool:
	return not reef.cargo.towing and reef.network_scooter().is_empty() and not reef.rescue.working and not reef.kingdom.busy() and not reef.valley.race.active()

func _measure(p: Vector3) -> void:
	near=-1
	var rules: Dictionary=LOG.RULES.data
	for i in 4:
		if mask&(1<<i) or not _available(i): continue
		var delta:=p-LOG.site(i)
		if delta.length()>12.5: continue
		near=i
		var radius:=Vector2(delta.x,delta.z).length()
		if not _swimming() or radius<rules.inner or radius>rules.outer or absf(delta.y)>rules.height: break
		var a:=atan2(delta.z,delta.x)
		var turn:=wrapf(a-_angle,-PI,PI)
		if _orbit!=i or absf(turn)>1.4: arc=0
		else: arc+=turn
		_angle=a
		_orbit=i
		if absf(arc)>=rules.sweep and pending<0 and _retry<=0:
			pending=i
			_wait=5
			if account!=null:
				if not account.has_method("light_bloom") or not account.light_bloom(mask,i): _reply(false)
			else: _reply(LOG.save(reef._profile,mask,i))
		return
	_orbit=-1
	arc=0

func _reply(ok: bool) -> void:
	if pending<0: return
	var site:=pending
	pending=-1
	arc=0
	_orbit=-1
	mask=_read()
	if not ok or (mask&(1<<site))==0:
		_retry=1.4
		reef.city._banner("Circle again to light the jelly")
		return
	near=-1
	_center=LOG.site(site)
	_celebrate=5.6
	reef.art.polyps.set_shader_parameter("celebration",_center)
	reef.nursery._chime(1.31)
	if mask==15: _companion()
	var label: String="Moonbell joins you" if mask==15 else LOG.TITLES[site]+" bloom"
	reef.city._banner(label+"   ·   +%d Stars"%LOG.reward(mask))

func nearest(p: Vector3) -> int:
	var id:=-1
	var best:=INF
	for i in 4:
		if mask&(1<<i) or not _available(i): continue
		var d:=LOG.site(i).distance_squared_to(p)
		if d<best:
			id=i
			best=d
	return id

func status() -> String:
	if pending>=0: return "Saving bloom…"
	if _sites==0: return ""
	if near>=0 and _swimming():
		var dy: float=LOG.site(near).y-reef.diver.position.y
		if absf(dy)>LOG.RULES.data.height: return "Rise to the jelly" if dy>0 else "Dive to the jelly"
		if _orbit<0: return "Swim along the light ring"
		return "Circle the jelly   ·   %d%%"%mini(100,roundi(100*absf(arc)/float(LOG.RULES.data.sweep)))
	if not _swimming() or reef.caverns.current>=0 or reef.city.inside or reef.deep.inside or reef.canyon._inside or reef.finder.goal()!="": return ""
	var count:=0
	for i in 4: count+=(mask>>i)&1
	if count==0: return "Circle the moon jellies"
	return "Sonar   ·   Jellies %d / 4"%count if count<4 else "Moonbell is following"

func _colony(i: int,t: float,p: Vector3) -> void:
	var group:=groups[i]
	if group==null: return
	group.visible=_available(i) or (_celebrate>0. and group.position==_center)
	if not group.visible: return
	var lit: bool=(mask&(1<<i))!=0
	var shade: Color=LOG.COLORS[i]
	var pulse:=.5+.5*cos(t*1.14+i)
	var opening:=1.0
	if group.position==_center and _celebrate>0: opening=smoothstep(0,3.4,5.6-_celebrate)
	for j in group.get_child_count():
		var bell:=group.get_child(j) as MeshInstance3D
		bell.visible=lit or j<4
		if not bell.visible: continue
		if j==0:
			bell.mesh.surface_get_material(0).set_shader_parameter("bloom",.38 if lit else 0.)
			bell.scale=Vector3.ONE*(1.14+.18*pulse+.28*(1-opening))
			bell.position=Vector3.UP*(.27*sin(t*1.33)+.13)
		else:
			var a:=t*(.21+.009*j)+j*2.4
			var r: float=(2.8+j*.66 if lit else 1.56)*opening
			bell.position=Vector3(cos(a)*r,clampf(.85*sin(j*72.+t)+.15*j,-1.3,1.93),sin(a)*r)
			bell.scale=Vector3.ONE*(.24+.061*(j%5))*maxf(.02,opening)
		var at:=group.position+bell.position
		var size:=bell.scale.x
		lights.dot(at+Vector3.UP*.33*size,size*5.38,Color(shade,.44))
		lights.dot(at+Vector3.UP*.72*size,size*.89,Color(shade,.58))
	if not lit and group.position.distance_squared_to(p)<576:
		for j in 36:
			var a:=j*TAU/36
			var point:=group.position+Vector3(cos(a)*4.4,.11*sin(t*2+j*.52),sin(a)*4.4)
			var filled:=_orbit==i and fposmod((_angle-a)*signf(arc),TAU)<=absf(arc)
			lights.dot(point,1.22 if filled else .79,Color("#ffed89") if filled else Color(shade,.74))

func update(dt: float,blocked: bool) -> void:
	if _shared and Time.get_ticks_msec()>=_next_check:
		_next_check=Time.get_ticks_msec()+100
		_sync_sites()
	if not visible and pending<0: return
	_retry=maxf(0,_retry-dt)
	if pending>=0:
		_wait-=dt
		if _wait<=0: _reply(false)
	elif account!=null and mask!=_read():
		mask=_read()
		if mask==15: _companion()
	var p: Vector3=reef.diver.position
	var t: float=reef.wildlife.clock
	if not blocked: _measure(p)
	elif _orbit>=0:
		arc=0
		_orbit=-1
	wide=lerpf(wide,.65 if near>=0 and _swimming() else 0.,1-exp(-dt*4.5))
	_celebrate=maxf(0,_celebrate-dt)
	_draw_elapsed+=dt
	if _draw_elapsed<1.0/30.0 and dt>0: return
	var elapsed:=_draw_elapsed
	lights.begin(elapsed,t,p)
	_draw_elapsed=0
	for i in 4: _colony(i,t,p)
	if _celebrate>0:
		var r:=(5.6-_celebrate)*4.8
		reef.art.polyps.set_shader_parameter("radius",r)
		for j in 84:
			var a:=j*TAU/84+t*.26
			var pos:=_center+Vector3(cos(a)*r,1.62*sin(j*3.+t)+.24*r,sin(a)*r)
			lights.dot(pos,1.35,Color(LOG.COLORS[j%4],minf(.63,_celebrate)*smoothstep(.5,3.6,r)))
	else: reef.art.polyps.set_shader_parameter("radius",-20)
	if friend!=null:
		friend.visible=reef.art.night and mask==15 and p.y< -1 and reef.deep.air<0 and not reef.boarding.visible
		if friend.visible:
			var target:=p+Vector3(1.57,.71+.25*sin(t*2),.58).rotated(Vector3.UP,reef._yaw)
			target.y=clampf(target.y,reef.art.floor_at(target)+.75,-.5)
			friend.position=target if friend.position.distance_to(target)>8 else friend.position.lerp(target,1-exp(-elapsed*4))
			lights.dot(friend.position,1.9,LIGHTS.SEAFOAM)
	lights.finish()
