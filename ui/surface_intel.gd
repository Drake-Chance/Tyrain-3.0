extends RefCounted

# The flight computer reports known drops without rolling equipment or
# changing any combat state while the pilot reads the paused chart.
const Survey = preload("res://ui/surface_map.gd")
const Tide = Survey.Tide
const Art = Survey.Art
const Bio = preload("res://world/biology.gd")
const Hive = preload("res://world/hive.gd")
const Fight = preload("res://world/tide_fight.gd")
const EPIC = Color("d5a4ff")
const COUNTERS = [
	"Strafe away from the three blasts. Pulse within 360 m during the charge to stop the eruption.",
	"Dodge the first beam, then slip between the closing beams. Pulse within 360 m to interrupt.",
	"Get inside the fan or flank the lift. Pulse within 360 m during the charge to stop the bloom."]
const BREAKER = "Fly through the gap in the wave to stun the dredge. A perfect dash through the crest also works."
const BACKWASH = "Cross the moving gap or a second wave can hit from the flank. Dodge sideways when the dredge rams."
const LIGHTS = [
	"Fly over the glowing point to restore your shield. Follow the next two lights to the nursery.",
	"Fly over the second light to recharge Dash and Pulse. The last light marks the nest.",
	"Cross the heart of the nest to recover living thrusters."]

static func detail(a,item,step,pinned):
	var run = a.run
	if item.kind=="descent":
		return "Descend to Saltglass. The west exit leads back to Picket Drift."
	if item.kind=="brine":
		return "Plot a course through every light. Steer to take control." if item.trail else "Fly through the nest to recover the living jets."
	if item.kind=="cache":
		return "Recover supplies and repair your hull."
	if item.kind=="gate":
		return "Return to Picket Drift. Destroyed pumps stay offline."
	if item.id!=step.id:
		return "Shielded. Course leads to "+step.title+" first."
	if item.tide==3:
		return "Sink Dredge Nine for a living sidekick and 180 scrap."
	if Tide.won(run.record):
		return "Shut down the last pump to bring the shallows back to life."
	return "Disable "+Fight.SIGNATURE[item.tide]+" and cut power to the local guns."

static func paragraph(h,text,y):
	var lines = h.Radio.wrap_lines(h,text,378,18)
	for i in lines.size():
		h.label(902,y+i*24,lines[i],18,h.ICE)

static func preview(gear,slot):
	var piece = {"slot":slot,"model":Bio.MODELS[slot],"tier":3,"level":6,"living":true}
	Tide.Salvage.prepare(gear,piece,Tide.Salvage.BOSS if slot==8 else Tide.Salvage.WITNESS)
	return piece

static func cargo(h,slot):
	var gear = h.a.gear
	var color = EPIC if slot<0 else Bio.BIO
	var caption = "PUMP    /    +45 SCRAP" if slot<0 else "DREDGE    /    +180 SCRAP" if slot==8 else "NURSERY SALVAGE"
	h.frame(Rect2(902,493,378,117),Color("101e30"),h.LINE)
	h.caption(917,521,caption,17,color)
	var p = Vector2(948,562)
	if slot<0:
		var priority = gear.priority_slot
		var name = gear.SLOTS[priority].to_lower() if priority>=0 else "part"
		h.draw_circle(p,26,Color(EPIC,.09),true,-1,true)
		h.ring(p.x,p.y,26,Color(EPIC,.55),1.4)
		Survey.cache(h,p,14)
		h.label(989,558,"Epic "+name,22,h.ICE,true)
		h.label(989,585,"Your priority slot" if priority>=0 else "Random equipment slot",17,h.SILVER)
	else:
		var part = preview(gear,slot)
		h.icon(part,p,55)
		h.right(1264,521,"LV %d"%part.level,16,h.SILVER,true)
		h.label(989,558,Bio.NAMES[slot],22,h.ICE,true)
		h.label(989,585,"Pulse hatches a swarm." if slot==8 else "Dash sheds explosive spores.",17,h.SILVER)

static func descent(h,survey):
	var state = h.a.run.record
	var status = "PUMPS OFFLINE    /    %d OF 3"%Tide.count(state) if state.seen(Tide.ZONE) else "OPTIONAL DESCENT    /    1–3 MIN"
	h.caption(902,232,status,18,Survey.MINT)
	h.right(1279,232,"Saltglass",24,h.ICE,true)
	var rect = Rect2(902,251,378,137)
	survey.coast(h,rect,false)
	for i in 4:
		var p = Survey.project(rect,Tide.position(i))
		if state.taken.has(Tide.id(i)):
			Survey.offline(h,p,7)
		elif i==3:
			Survey.dredge(h,p,10,not Tide.open(state))
		else:
			Survey.pump(h,p,8,Art.COLORS[i])
	var text = "Cut any two pumps to expose Dredge Nine. The last pump powers one extra attack."
	if Tide.open(state):
		text = "The dredge has lost its shield. Sink it in the eastern basin."
	if Tide.won(state):
		text = "Dredge Nine is on the seabed. Shut down the last pump to restore the southern current."
		if Tide.count(state)==3:
			text = "The current has returned. Follow the lights to a hidden nursery."
		if state.taken.has("6/nest"):
			text = "The nursery is safe. You can return to the coast for any supplies left behind."
	paragraph(h,text,418)
	if not Tide.won(state):
		cargo(h,8)
	elif not state.taken.has("6/nest") and Tide.count(state)==3:
		cargo(h,6)
	else:
		h.caption(902,529,"DREDGE SUNK",18,h.GREEN)
		h.label(902,561,"Pumps offline    %d / 3"%Tide.count(state),21,h.ICE,true)

static func title(h,tag,name,status,ink,i):
	var p = Vector2(1219,280)
	h.draw_circle(p,60,Color(ink,.09),true,-1,true)
	for j in 4:
		var angle = PI*.5*j
		h.draw_arc(p,60,angle-.51,angle+.51,18,Color(ink,.65),1.8,true)
	if i>=0:
		Art.model(h,p,46,i)
	else:
		for j in 7:
			var axis = Vector2.from_angle(j*TAU/7)
			Hive.sprite(h,Hive.EGG,p+axis*36,22,Survey.MINT)
		Hive.sprite(h,Hive.GOLD,p,43,Survey.LIME)
	h.caption(902,242,tag,18,ink)
	h.label(902,283,name,27,h.ICE,true)
	h.label(902,317,status,18,h.SILVER)
	h.line(902,352,1280,352,h.LINE)

static func nursery(h):
	var n = h.a.brine.count(h.a.run.record)
	title(h,"LIVING SIGNAL","Tidal nursery","Lights found    %d / 3"%n,Survey.LIME,-1)
	h.caption(902,383,"FOLLOW THE CURRENT",17,Survey.LIME)
	paragraph(h,LIGHTS[n],411)
	cargo(h,6)
	h.label(902,652,"Each light saves your progress.",17,h.SILVER)

static func plant(h,e):
	var i = e.tide
	var status = "Hull    %d%%"%ceili(e.hp*100.0/e.max)
	title(h,"COASTAL PUMP    /    0%d"%(i+1),Tide.name_of(i),status,Art.COLORS[i],i)
	h.caption(902,383,Fight.SIGNATURE[i].to_upper(),17,Art.COLORS[i])
	paragraph(h,COUNTERS[i],411)
	cargo(h,-1)
	var hint = "Cut two pumps to break the dredge shield."
	if Tide.open(h.a.run.record):
		hint = "Silence all three to restore the current."
	h.label(902,652,hint,17,Survey.MINT)

static func dredge(h):
	var run = h.a.run
	var state = run.record
	var boss = run.tide.sites[3]
	var shielded = not Tide.open(state)
	if not boss:
		title(h,"MINISTRY DREDGE","Dredge Nine","Sunk",Survey.OFF,3)
		h.caption(902,383,"COASTAL SURVEY",17,Survey.MINT)
		if Tide.count(state)<3:
			paragraph(h,"One pump is still draining the seabed. Shut it down to restore the current.",411)
			cargo(h,-1)
		else:
			paragraph(h,"The nursery is safe. Collect any remaining supplies and leave by the west exit.",411)
			h.frame(Rect2(902,493,378,117),Color("101e30"),h.LINE)
			h.caption(917,522,"RECOVERED ON THIS WARRANT",17,Survey.MINT)
			for j in 2:
				var slot = 8 if j==0 else 6
				var p = Vector2(939+174*j,566)
				h.icon(preview(h.a.gear,slot),p,43)
				h.label(p.x+31,p.y+6,Bio.NAMES[slot],17,h.ICE,true)
		return
	var status = "Shielded" if shielded else "Exposed    /    %d%% hull"%ceili(boss.hp*100.0/boss.max)
	title(h,"MINISTRY DREDGE","Dredge Nine",status,Survey.RED,3)
	var hint = "The last pump powers an extra attack."
	if shielded:
		h.caption(902,379,"DISABLE ANY TWO PUMPS",17,Survey.MINT)
		for i in 3:
			var p = Vector2(915,403+30*i)
			var off = state.taken.has(Tide.id(i))
			if off:
				Survey.offline(h,p,8)
			else:
				Survey.pump(h,p,9,Art.COLORS[i])
			h.label(940,p.y+6,Tide.NAMES[i],18,h.SILVER if off else h.ICE)
			h.right(1278,p.y+6,"Offline" if off else Fight.SIGNATURE[i],17,Survey.OFF if off else Art.COLORS[i],true)
	else:
		h.caption(902,383,"BACKWASH    /    PHASE 2" if boss.enraged else "BREAKER    /    PHASE 1",17,Survey.RED)
		paragraph(h,BACKWASH if boss.enraged else BREAKER,411)
		var i = run.tide.power
		hint = Tide.NAMES[i]+" still powers "+Fight.SIGNATURE[i]+"." if i>=0 else "No pumps. Fire when the dredge vents."
	cargo(h,8)
	h.label(902,652,hint,17,Survey.MINT)

static func card(h,site):
	if site and site.kind=="brine":
		nursery(h)
	elif site and site.get("tide",-1) in [0,1,2]:
		plant(h,site)
	elif h.a.brine.target(h.a)!=null and (Tide.won(h.a.run.record) or (not site and h.a.brine.count(h.a.run.record)>0)):
		nursery(h)
	else:
		dredge(h)
