extends RefCounted

const Tide = preload("res://world/tide.gd")
const Descent = preload("res://ui/salt_descent.gd")
const Shore = preload("res://ui/salt_coast.gd")
const MINT = Color("80fce1")
const LIME = Color("c1ff83")
const EVADE = {"Geyser":"Move out of the marked row","Shear":"Dodge, then return to center",
	"Bloom":"Cut inside the fan","Flak ring":"Slip through a gap or dash across",
	"Crossfire":"Keep clear of the crossing beams","Broadside":"Fly across the firing line",
	"Guard fan":"Fly between the lanes","Barrage":"Change direction between volleys"}

static func planet(h):
	var t = 0.0 if h.a.options.values.reduced_motion else h.a.clock
	var p = Vector2(989,343)
	Descent.planet(h,p,113,t)
	for i in 4:
		h.draw_arc(p,125,i*PI*.5+.16,i*PI*.5+1.4,32,Color(MINT,.4),1.5,true)
	h.draw_circle(p+Vector2(72,77),32,h.INK)
	Shore.icon(h,p+Vector2(72,77),23)

static func waypoint(state):
	if Tide.won(state):
		if state.taken.has("6/nest"):
			return ["The Ministry fleet has withdrawn.","The nursery is alive again."]
		return ["Dredge Nine is on the seabed.","Follow the lights along the southern coast." if Tide.count(state)==3 else "Cut the last pump to restore the current."]
	if Tide.open(state):
		return ["The shield is down. Sink Dredge Nine.","Check the shallows for signs of life." if Tide.count(state)==3 else "The last pump powers an extra attack."]
	return ["Cut power to two coastal pumps.","The third feeds the dredge’s weapons."]

static func report(h,state):
	for i in 3:
		var done = state.taken.has(Tide.id(i))
		var ink = MINT if done else h.GOLD
		var r = Rect2(732+i*188,608,177,52)
		h.frame(r,Color(ink,.05),Color(ink,.32))
		h.caption(r.position.x+14,631,Tide.NAMES[i].to_upper(),17,ink)
		h.label(r.position.x+14,651,"Offline" if done else "Pumping",15,h.ICE)

static func orders(h):
	var a = h.a
	var run = a.run
	var state = run.record
	var fight = run.tide
	if fight.active and fight.target:
		battle(h,fight)
		return
	var lights = a.brine.target(a)
	var heading = "PUMPS OFFLINE    %d / 3"%Tide.count(state)
	var hint = run.map.objective()
	var ink = MINT
	if not Tide.open(state):
		hint = "Cut another pump to open the shield" if Tide.count(state) else "Destroy any two pumps to expose Dredge Nine"
	if run.pos.distance_to(Tide.DREDGE)<850 and not Tide.open(state):
		heading = "DREDGE NINE    /    SHIELDED"
		hint = "Destroy another pump to cut its shield" if Tide.count(state) else "Destroy two coastal pumps to cut its shield"
		ink = h.GOLD
	elif lights!=null and (run.pos.distance_to(lights)<880 or a.brine.carried or Tide.won(state) or a.hud.chart.bearing.id=="6/nest"):
		heading = "NURSERY    /    LIGHTS   %d / 3"%a.brine.count(state)
		hint = "Fly through the lights in the southern shallows"
		ink = LIME
	elif Tide.won(state):
		if not state.taken.has("6/nest"):
			heading = "DREDGE SUNK    /    ONE PUMP LEFT"
			hint = "Stop the last pump to restore the tide"
		else:
			heading = "NURSERY RESTORED"
	elif Tide.open(state):
		heading += "    /    SHIELD DOWN"
	h.caption(26,835,heading,18,ink)
	h.label(26,875,hint,22,h.ICE,true)

static func tactic(run,controller):
	var f = run.tide
	if f.exposed>0:
		return "Pumps offline    /    Fire into the exposed hull" if f.unpowered else "Fire now    /    50% more damage"
	if f.target.windup>0 and f.order in f.SIGNATURE and run.charge<=0:
		if run.pos.distance_squared_to(f.target.pos)<=360*360:
			return "Pulse now    %s    /    Break the charge"%("[X]" if controller else "[Q]")
	if not f.fields.is_empty() or f.target.windup>0 or f.target.rush>0:
		return EVADE.get(f.order,f.tip)
	return ""

static func battle(h,fight):
	var e = fight.target
	var nameplate = Tide.name_of(fight.index).to_upper()
	var fraction = clampf(e.hp/float(e.max),0,1)
	var danger = not fight.fields.is_empty() or e.windup>0 or e.rush>0
	var tone = h.RED if danger else h.GOLD
	var info = tactic(h.a.run,h.a.controller)
	if fight.exposed>0:
		nameplate += "    /    EXPOSED   %.1f s"%fight.exposed
		tone = MINT
	elif danger and fight.order!="":
		nameplate += "    /    "+fight.order.to_upper()
	elif fight.index==3:
		nameplate += "    /    "+("OVERDRIVE" if fight.stage==2 else "PHASE  1")
	if info=="":
		if fight.index==3:
			info = "Slip through the gap in the wave"
		else:
			info = "Pulse at close range to disrupt a charge" if h.a.run.charge<=0 else "Keep moving while Pulse recharges"
	if fight.screen:
		info += "    /    Resists 42%"
	var size = 22
	while size>16 and h.bold.get_string_size(info,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>694:
		size -= 1
	h.caption(26,835,nameplate,18,tone)
	h.meter(382,822,254,fraction,tone,9)
	for i in range(1,10):
		var x = 382+roundi(i*25.4)
		h.line(x,822,x,831,h.INK,2 if i==5 else 1)
	h.right(709,835,"%d%%"%ceili(fraction*100),18,h.ICE,true)
	h.label(26,875,info,size,h.ICE,true)
