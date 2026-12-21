extends RefCounted

const Art = preload("res://ui/foundry_art.gd")
const Ash = Art.Ash
const Heat = Art.Heat
const Battle = Art.Reel.Battle
const PALE = Color("edf7ff")
const MINT = Art.MINT
const GOLD = Color("ffce79")
const HOT = Color("ff806a")
const EDGE = Rect2(547,94,346,46)
const AVOID = {"Stamp":"Sidestep the charge","Volley":"Slip between the shots",
	"Shatter":"Avoid the fan","Crosscut":"Dodge both waves","Reel":"Fly inside the green ring"}

static func remaining(timer):
	return "%.1f s"%(ceilf(timer*10)*.1)

static func nearest(run):
	if absf(run.pos.y)>298:
		return null
	var west = run.speed.x< -45 or (run.path and run.path[0].x<run.pos.x)
	var closest
	var ahead = 427.
	for h in run.forge.plumes:
		var offset = (h.pos.x-run.pos.x)*(-1 if west else 1)
		if offset>=-h.radius and offset<ahead:
			closest = h
			ahead = offset
	return closest

static func course(run):
	var forge = run.forge
	var jet = nearest(run)
	if jet:
		var side = forge.plumes.find(jet)+1
		var nameplate = "VENT %d OF %d    /    "%[side,forge.plumes.size()]
		if forge.won:
			nameplate = "RECORDER SECURED    /    "+nameplate
		var time = remaining(jet.timer)
		if jet.live and not jet.hit:
			var hint = "Dash through the jet or wait for green" if run.dash<=0 else "Wait for green before crossing"
			return [nameplate+"FIRING    "+time,hint,HOT]
		if jet.live:
			return [nameplate+"SPENT","Cross before the vent reheats",MINT]
		if Heat.warning(jet):
			return [nameplate+"IGNITION IN   "+time,"Keep clear until the jet fires",GOLD]
		return [nameplate+"COOL    "+time,"Cross on green. Amber warns of ignition.",MINT]
	if forge.won:
		return ["RECORDER SECURED    /    BELLWIRE","Take the west lift to Cinder Maru or recall to port",MINT]
	if run.pos.x>=250:
		return ["CASTING BAY    /    THE SECOND RECORDER","Finish "+Ash.PAIR[forge.solo]+" and recover the log" if forge.solo>=0 else "Destroy Hammer and Anvil to recover the log",GOLD]
	if absf(run.pos.y)>=298:
		var side = "NORTH" if run.pos.y<0 else "SOUTH"
		return [side+" GALLERY    /    THE SECOND RECORDER","Head east through the patrols to reach the casting bay",MINT]
	return ["THE SECOND RECORDER    /    CASTING BAY","Go east through the vents or take either side gallery",GOLD]

static func sweep_hint(run,h,key):
	if h.hit:
		return ["Fire to drain the coil shield","SWEEP SPENT",GOLD]
	var delta = run.pos-h.pos
	var radius = delta.length()
	var time = remaining(h.timer)
	if radius<h.inner:
		return ["Stay inside the green ring and fire on the coil",("SWEEP   " if h.live else "REEL   ")+time,MINT]
	if not h.live:
		return ["Fly inside the green ring or prepare to dash","REEL   "+time,GOLD]
	# Only recommend cutting when there is a sweep left to cross. Include
	# the width of the arm on both sides of the remaining arc.
	var angle = fposmod(h.axis.angle_to(delta)*signf(h.turn),TAU)
	var margin = asin(h.band/radius)
	var turn = absf(h.turn)*h.timer/h.duration
	var clear_arc = angle>turn+margin and angle<TAU-margin
	if clear_arc or radius>h.reach+h.band or not Battle.BAY.has_point(run.pos):
		return ["Clear of the sweep    /    Fire on the coil","SWEEP   "+time,MINT]
	var hint = "Dash through the sweep to drain 10% of the coil   "+key if run.dash<=0 else "Get inside the green ring to avoid the sweep"
	return [hint,"SWEEP   "+time,HOT]

static func strategy(run,pad):
	var f = run.forge
	var key = "[RB]" if pad else "[Shift]"
	var ready = run.dash<=0
	if f.stun>0:
		var hit = "Coil broken" if f.solo>=0 and f.coil<=0 else "Wire cut"
		return [hit+"    /    Fire now for 50% more damage","EXPOSED   "+remaining(f.stun),MINT]
	if f.solo>=0:
		var survivor = Ash.PAIR[f.solo]
		if f.transfer>0:
			return [survivor+" is taking "+Ash.PAIR[1-f.solo]+"’s coil    /    Fire now","TRANSFER",GOLD]
		if f.reel:
			return sweep_hint(run,f.reel,key)
		if f.coil>0:
			if f.order:
				return [AVOID[f.order]+"    /    Fire to drain the coil",f.order.to_upper(),GOLD]
			return ["Fire to drain the coil. Cut a live sweep to stun.","SHIELDED",GOLD]
		var action = AVOID.get(f.order,"The shield is gone")
		return [action+"    /    Finish "+survivor,"COIL DOWN",MINT]
	if not f.link:
		return ["Wait for red, then dash across the wire   "+key if ready else "Keep clear of the charging wire","ARMING   "+remaining(f.warm),GOLD]
	var hint = "Dash across the red wire to stun both   "+key
	if not ready:
		hint = AVOID[f.order]+" and avoid the wire" if f.order else "Stay clear of the wire until Dash recharges"
	return [hint,"ARMOR   %d%%"%roundi(Battle.PLATING*100),HOT]

static func instrument(h,x,index,e):
	var f = h.a.run.forge
	var coil = index<0
	var value = f.coil/float(f.capacity) if coil else e.hp/float(e.max)
	var fraction = clampf(value,0,1)
	var title = "Coil" if coil else Ash.PAIR[index]
	var ink = Art.Reel.COIL if coil else Art.COLORS[index]
	var center = Vector2(x+24,836)
	if coil:
		Art.Rigs.part(h,Transform2D(0,center),Art.Rigs.PISTON,Vector2.ONE*40,h.ICE if f.coil else h.STEEL)
		h.draw_set_transform(Vector2.ZERO)
	else:
		Art.model(h,center,23,index)
		if is_same(h.a.run.target,e):
			for i in 4:
				var a = i*PI*.5
				h.draw_arc(center,24,a+.28,a+1.27,8,Color(ink,.92),1.9,true)
	h.label(x+55,843,title,20,ink,true)
	h.right(x+308,843,"%d%%"%ceili(100*fraction),18,h.ICE,true)
	h.meter(x+144,831,110,fraction,ink,10)
	for i in range(1,5):
		h.box(x+143+22*i,831,2,10,h.INK)
	if not coil and e.windup>0:
		h.meter(x+144,845,110,1-e.windup/e.duration,HOT,3)

static func link(h,forge):
	var x = 375
	var tint = MINT if forge.stun>0 else HOT if forge.link else GOLD
	if forge.solo>=0:
		if forge.coil>0:
			h.draw_polyline(PackedVector2Array([Vector2(x+4,826),Vector2(x-5,836),
				Vector2(x+4,836),Vector2(x-4,846)]),tint,2.6,true)
		else:
			h.line(x-6,842,x+6,830,MINT,2)
			h.line(x-6,830,x+6,842,MINT,2)
		return
	for side in [-1,1]:
		var pad = 14 if forge.stun>0 else 10
		h.ring(x+side*pad,836,7,tint,2.2)
		if not forge.stun:
			h.line(x,836,x+side*pad,836,tint,3)
		else:
			h.line(x+side*2,835,x+side*4,835-side*5,MINT,2)

static func fit(face,copy,width,point_size):
	while point_size>16 and face.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x>width:
		point_size -= 1
	return point_size

static func orders(h):
	var run = h.a.run
	var f = run.forge
	if not f.active:
		var route = course(run)
		h.caption(26,835,route[0],18,route[2])
		h.label(26,875,route[1],fit(h.bold,route[1],696,22),h.ICE,true)
		return
	# The pair can orbit across the top edge. Keep both health bars in the
	# cockpit so neither attacks nor a low-flying ship can cover a readout.
	var i = maxi(0,f.solo)
	instrument(h,26,i,f.twins[i])
	instrument(h,412,-1 if f.solo>=0 else 1,f.twins[1])
	link(h,f)
	var tip = strategy(run,h.a.controller)
	var width = h.bold.get_string_size(tip[1],HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	h.label(26,881,tip[0],fit(h.bold,tip[0],670-width,21),PALE,true)
	h.right(721,880,tip[1],17,tip[2],true)

static func crosses(rect,a,b):
	var half = rect.size*.5
	var delta = rect.get_center()-(a+b)*.5
	var line = (b-a)*.5
	var n = line.orthogonal()
	var span = half+line.abs()
	return absf(delta.x)<=span.x and absf(delta.y)<=span.y and absf(n.dot(delta))<=n.abs().dot(half)

static func danger(run,d,rect):
	var f = run.forge
	if not f.active:
		return false
	var zone = rect.grow(12)
	for e in f.twins:
		if e and zone.grow(74).has_point(e.pos+d):
			return true
	if f.solo<0 and (f.link or f.warm>0) and not f.twins.has(null):
		if crosses(zone.grow(f.band),f.twins[0].pos+d,f.twins[1].pos+d):
			return true
	if f.reel and not f.reel.hit and crosses(zone.grow(f.reel.band),f.reel.a+d,f.reel.b+d):
		return true
	if f.order=="Stamp" and crosses(zone.grow(73),f.twins[0].pos+d,f.twins[0].tip+d):
		return true
	return false

static func clear(run,d):
	if EDGE.grow(71).has_point(run.pos+d):
		return false
	var reel = run.forge.reel
	if reel and EDGE.grow(reel.reach).has_point(reel.pos+d):
		return false
	return not danger(run,d,EDGE)

static func draw(h):
	var run = h.a.run
	var f = run.forge
	if not f.active or not f.order or not clear(run,h.a.offset()):
		return Rect2()
	var e = f.twins[f.source]
	if not e or e.windup<=0:
		return Rect2()
	var title = f.order+"    /    "+AVOID[f.order]
	h.cut_panel(EDGE,Color(HOT,.87),9)
	h.cut_panel(EDGE.grow(-1),Color("0d1225ed"),8)
	h.middle(720,EDGE.position.y+27,title,fit(h.bold,title,320,18),PALE,true)
	h.meter(559,EDGE.end.y-7,322,1-e.windup/e.duration,HOT,3)
	return EDGE
