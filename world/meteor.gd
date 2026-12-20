extends RefCounted

# The belt is in clear sky after both terrain passes, away from the
# freighter. Two staggered groups fit in the six rock display slots.
const Rocks = preload("res://world/meteor_mesh.gd")
const TIME = 3.0
const GAP = 3.18
const LANES = [395,983,667,1152,300,884,519]
const TINT = [Color("6bdcff"),Color("ffab44"),Color("ff6163")]
const QUOTA = 4
var live = false
var sent = 0
var ore = 0
var cover = 0
var rammed = 0
var prize = null
var slot = -1
var bodies = []
var rig

func reset():
	live = false
	sent = 0
	ore = 0
	cover = 0
	rammed = 0
	slot = -1
	prize = null
	bodies.clear()

func deploy(g,index):
	var direction = 1 if (index+g.sector)%2 else -1
	var x = LANES[(index+g.sector*2)%LANES.size()]
	for i in 3:
		var core = i==0
		var side = [0,-1,1][i]
		var r = 57 if core else 32+(index+2*i)%4*4
		var hp = roundi((206 if core else 76)*[.68,1.0,1.35,1.7][g.difficulty]*(1+g.command.rank*.11))
		var drift = Vector2(direction*(63 if core else 88)-12*side,210+15*i+g.difficulty*14)
		var p = Vector2(x+side*(211+index%3*29)-direction*114,-36-90*i)
		bodies.append({"id":3*(index%2)+i,"core":core,"hp":hp,"max":hp,"pos":p,"v":drift,
			"r":r,"angle":.92*index+i,"spin":direction*(1.07+i*.21),"flash":0.0})
	sent += 1

func select_slot(g):
	var choice = g.gear.priority_slot
	if choice in g.Gear.Bio.TUNING:
		return choice
	# First missing or undertrained socket in the family. Once complete,
	# cycle the available mounts so repeated runs can improve the roll.
	for i in range(2,8):
		var part = g.gear.equipped[i]
		if not part or g.Gear.Bio.family(part)!=g.sector or part.level<7:
			return i
	return 2+g.gear.records.get(g.record_id(),{}).get("wins",0)%6

func award(g):
	prize = g.gear.Affix.mark(g.gear.roll(slot,2 if g.difficulty<3 and g.command.rank<3 else 3,g.sector))
	prize.level = 7
	prize.locked = true
	g.store_drop(prize)
	g.loot_count += 1
	g.score += 5000
	g.field.radio("Level 7    /    "+g.gear.title(prize)+(" queued" if g.gear.locate(prize)<0 else " recovered"))
	g.sfx("up")
	g.persist()

func shatter(g,body,mined):
	bodies.erase(body)
	var color = TINT[g.sector] if body.core else Color("fcd3a8")
	g.burst(body.pos,color,18)
	g.impacts.detonate(body.pos,body.r*1.32)
	g.sfx("detonate",body.pos.x,.86)
	if not mined:
		return
	g.score += 200
	g.gear.scrap += 5
	if not body.core:
		return
	ore += 1
	g.charged.reserve = minf(3,g.charged.reserve+1)
	g.popup(body.pos,"+1 CELL    /    %d MINED"%ore,color)
	if ore==QUOTA:
		award(g)

func tick(g,dt):
	if not live:
		if sent or g.wave!=6 or not g.standard_sector() or g.frontier.active>=0 or g.wave>=g.Routes.BOSS_WAVE:
			return
		live = true
		slot = select_slot(g)
		g.field.radio("Meteor belt    /    Shoot or dash through glowing ore")
	if g.wave>=g.Routes.BOSS_WAVE or g.leg_time>TIME+LANES.size()*GAP+4:
		live = false
		bodies.clear()
		return
	if sent<LANES.size() and g.leg_time>=TIME+sent*GAP:
		deploy(g,sent)
	for body in bodies.duplicate():
		body.flash -= dt
		body.pos += body.v*dt
		if not g.options.values.reduced_motion:
			body.angle += body.spin*dt
		if body.pos.y>930 or body.pos.x>1500 or body.pos.x< -60:
			bodies.erase(body)
		elif body.pos.y>68 and body.pos.distance_squared_to(g.pilot)<pow(body.r+10,2):
			if g.burst_time>0:
				rammed += 1
				shatter(g,body,true)
			else:
				g.damage(23 if body.core else 16,body.pos-g.pilot)
				shatter(g,body,false)
	if sent==LANES.size() and bodies.is_empty():
		live = false
	if DisplayServer.get_name()!="headless":
		if not rig:
			rig = Rocks.new()
			g.add_child(rig)
		rig.position_rocks(bodies,g.sector,TINT[g.sector])

func pierce(g,origin,damage):
	for body in bodies.duplicate():
		if body.pos.y<72 or body.pos.y>origin.y or absf(body.pos.x-origin.x)>body.r+11:
			continue
		body.flash = .083
		body.hp -= damage
		g.impacts.impact(body.pos,Vector2.UP,false)
		if body.hp<=0:
			shatter(g,body,true)

func block(g,b):
	if b.guided and not b.bad:
		return false
	for body in bodies:
		if body.pos.y<72 or body.pos.distance_squared_to(b.pos)>pow(body.r+4,2):
			continue
		g.impacts.impact(b.pos,b.v,b.crit)
		body.flash = .083
		if b.bad:
			cover += 1
		else:
			body.hp -= b.damage
			if body.hp<=0:
				shatter(g,body,true)
		return true
	return false

func hud(g):
	var title = g.Gear.Bio.LINES[g.sector]+" "+g.gear.SLOTS[slot]
	var progress = "RECOVERED" if prize else "MINE %d / %d"%[ore,QUOTA]
	g.middle(684,73,"%s    /    LEVEL 7   %s"%[progress,title.to_upper()],14,g.GREEN if prize else TINT[g.sector],true)

func draw(g):
	if not rig:
		return
	for body in bodies:
		var p = body.pos
		var scale_factor = 2.7*body.r
		var d = Vector2.ONE*scale_factor
		var frame = Rect2(body.id*Rocks.SIDE,0,Rocks.SIDE,Rocks.SIDE)
		var tint = TINT[g.sector] if body.core else Color("ffa268")
		g.draw_texture_rect_region(rig.get_texture(),Rect2(p+Vector2(15,23)-d*.5,d),frame,Color("02050f92"))
		g.halo(p,body.r*2.8,Color(tint,.78 if body.core else .31))
		g.draw_texture_rect_region(rig.get_texture(),Rect2(p-d*.5,d),frame)
		if body.core:
			for i in 4:
				var a = TAU*i/4-.22
				g.draw_arc(p,body.r+8,a,a+.44,12,g.INK,5,true)
				g.draw_arc(p,body.r+8,a,a+.44,12,tint,2,true)
			g.meter(p.x-30,p.y-76,60,float(body.hp)/body.max,tint,4)
