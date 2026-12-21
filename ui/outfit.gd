extends RefCounted

const Gear = preload("res://gear.gd")
const PORTS = Gear.Loadouts.MOUNTS
const EQUIP = Rect2(870,706,155,48)
const LEVEL = Rect2(1036,706,157,48)
const SELL = Rect2(1204,706,167,48)

# One choice drives the art, target, comparison and action. Pointer motion
# only draws a hover edge. In particular, a spare sidekick has two targets.
static func selection(g):
	var kit = g.gear
	var item = kit.at(g.selected)
	var fitted = kit.mounted(g.selected)
	var port = g.selected if fitted else g.fitting_port(item) if item else -1
	var focus = PORTS.find(port)
	var parts = kit.equipped+kit.supports
	var changed = g.refit.timer>0 and g.refit.selection==g.selected and focus in g.refit.mounts
	var spare = item!=null and not fitted
	# Let a removed part visibly leave its socket before showing its preview.
	var removing = spare and changed and not parts[focus]
	var previewing = spare and not removing
	if previewing:
		parts[focus] = item
	var projected = kit.stats_for(parts) if previewing else g.stats
	return {"item":item,"port":port,"focus":focus,"fitted":fitted,"parts":parts,"stats":projected,
		"previewing":previewing,"changed":changed and not previewing,"removing":removing}

static func over(g,rect):
	return not g.controls.keyboard_focus and rect.has_point(g.get_local_mouse_position())

static func width(g,text,size):
	return g.bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x

static func fit(g,text,limit,size):
	while size>12 and width(g,text,size)>limit:
		size -= 1
	return size

# Quiet navigation links leave contrast for the part being fitted.
static func link(g,rect,title,key="",size=16,active=false,disabled=false):
	var hot = over(g,rect) and not disabled
	var tint = g.AQUA if hot or active else g.SILVER
	var ink = g.STEEL.lightened(.33) if disabled else tint if active else g.ICE
	var x = rect.get_center().x
	var y = rect.get_center().y
	if hot or active:
		g.cut_panel(rect,Color(g.AQUA,.13 if hot else .09),6)
		g.box(rect.position.x+7,rect.end.y-2,rect.size.x-14,2,tint)
	var span = 0
	if key and not disabled:
		var cap_width = maxf(22,width(g,key,14)+10)
		span = cap_width+7
		size = fit(g,title,rect.size.x-span-4,size)
		var offset = width(g,title,size)*.5
		var cap = Rect2(roundf(x+offset-cap_width*.5+3.5),roundf(y-11),cap_width,22)
		g.cut_panel(cap,Color(tint,.18),4)
		g.middle(cap.get_center().x,y+5,key,14,tint,true)
	g.middle(x-span*.5,y+size*.33,title,size,ink,true)

static func setting(g,rect,category,title,key,inactive,tint):
	var x = rect.position.x+14
	var y = rect.position.y
	var hot = over(g,rect) and not inactive
	if hot:
		g.cut_panel(rect,Color(tint,.14),6)
	g.caption(x,y+14,category,15,tint if hot else g.DIM)
	g.label(x,y+38,title,20,g.SILVER if inactive else g.ICE,true)
	if not inactive:
		if key:
			g.right(rect.end.x-29,y+34,key,15,tint,true)
		g.chevron(Vector2(rect.end.x-14,y+25),tint,.71)

static func tools(g):
	var pad = g.controls.pad
	var field = g.away_from_port()
	var count = g.gear.pending_rewards.size()
	var title = "Manage" if count==0 else "%d waiting"%count
	g.cut_panel(Rect2(46,101,762,59),Color("0b1929f2"),11)
	g.line(272,113,272,148,g.LINE)
	g.line(536,113,536,148,g.LINE)
	var id = g.gear.airframe
	setting(g,g.SHIP_SELECT,"AIRFRAME",Gear.Hull.NAMES[id],"RB › Y×2" if pad else "P",false,Gear.Hull.COLORS[id])
	setting(g,g.DIFFICULTY,"DIFFICULTY",g.Challenge.NAMES[g.difficulty],"" if pad else "H",g.flying or field,g.AQUA)
	setting(g,g.STORAGE,"STORAGE","Return to port" if field else title,"LB×2" if pad else "R",field,g.AQUA)

static func cradle(g,center):
	g.halo(center,249,Color("1f7cbe56"))
	g.draw_circle(center,151,Color("05112155"))
	for r in [122,144,151]:
		g.ring(center.x,center.y,r,Color("5795c040"))
	for i in 72:
		var u = Vector2.from_angle(TAU*i/72)
		g.draw_line(center+u*145,center+u*(156 if i%6==0 else 151),Color("87caed75"),1,true)
	for i in 4:
		var a = PI*.25+i*PI*.5
		g.draw_arc(center,151,a-.2,a+.2,24,Color("97d5fa94"),2,true)

# Direct the eye from the installed part to its projected socket. The wire
# itself remains visible when motion or bright effects are turned down.
static func trace_wire(g,start,elbow,tip):
	if g.options.values.reduced_motion or g.options.values.low_flash:
		return
	var first = start.distance_to(elbow)
	var length = first+elbow.distance_to(tip)
	var progress = fposmod(g.clock,1.65)/1.25
	if progress>=1.0:
		return
	var distance = progress*length
	var p = start.move_toward(elbow,distance) if distance<=first else elbow.move_toward(tip,distance-first)
	var fade = sin(PI*progress)
	g.halo(p,13,Color(g.AQUA,.52*fade))
	g.draw_circle(p,2.5,Color(g.ICE,fade))

static func spare_strip(g,items):
	var picker = g.picker
	var pad = g.controls.pad
	g.box(850,435,538,27,Color("060f1df2"))
	if picker.port<0:
		var help = "Choose a fitted part to find matching spares"
		g.label(858,454,help,15,g.SILVER,true)
		g.right(1381,454,"LT   Switch bay" if pad else "C   Switch bay",15,g.AQUA,true)
		return
	var mount = g.yard.mount_title(PORTS.find(picker.port))
	var index = items.find(g.selected)
	var text = "No spares in either bay"
	if index>=0:
		text = "%d of %d"%[index+1,items.size()]
	elif items:
		text = "%d available"%items.size()
	g.label(858,454,mount+"   /   "+text,15,g.AQUA if items else g.SILVER,true)
	if items:
		var action = "Grid" if picker.listed else "List"
		var stick = "RS up" if picker.listed else "RS down"
		link(g,picker.LIST,action,stick if pad else "Space",15,picker.listed or g.gear.mounted(g.selected))
		link(g,picker.NEXT,"Next","Flick RS" if pad else "PgDn",15)
	link(g,picker.CLEAR,"Show all","",15)

static func primary(g,title):
	# Paused flight already has a primary Resume action in the footer.
	var secondary = g.flying or not g.trip.active() or g.confirm or g.bulk
	var tint = g.AQUA if secondary else g.ORANGE
	var hot = over(g,EQUIP)
	g.cut_panel(EQUIP,tint.lightened(.18) if hot else tint,9)
	if secondary:
		g.cut_panel(EQUIP.grow(-2),Color("17384a"),8)
	else:
		g.box(872,706,143,2,Color("ffbc80"))
	g.middle(EQUIP.get_center().x,736,title+("  [A]" if g.controls.pad else "  [E]"),18,tint if secondary else g.INK,true)

static func corners(g,rect,tint):
	for side in [-1,1]:
		for end in [-1,1]:
			var p = rect.get_center()+rect.size*.5*Vector2(side,end)
			g.draw_line(p,p-Vector2(11*side,0),tint,3)
			g.draw_line(p,p-Vector2(0,11*end),tint,3)

static func secondary(g,rect,title,disabled):
	var hot = over(g,rect) and not disabled
	g.cut_panel(rect,g.AQUA if hot else g.LINE,8)
	g.cut_panel(rect.grow(-1),Color("1e3752") if hot else g.PANEL if disabled else Color("132439"),7)
	g.middle(rect.get_center().x,736,title,fit(g,title,rect.size.x-13,17),g.DIM if disabled else g.ICE,true)

static func differences(g,view,mounted):
	var changes = []
	for stat in 8:
		var delta = view.stats[stat]-g.stats[stat]
		if delta!=0:
			changes.append([stat,delta])
	if view.item.slot>=8:
		var delta = g.gear.power(view.item)-(g.gear.power(mounted) if mounted else 0)
		if delta!=0:
			changes.append([view.item.slot,delta])
	if not changes:
		g.label(1113,607,"Same stats",16,g.DIM)
	var compact = changes.size()>4
	var rows = 5 if changes.size()>8 else 4
	var short = ["Damage","Missile","Crit","Rate","Shield","Hull","Speed","Range","Wing","Rear"]
	for i in changes.size():
		var stat = changes[i][0]
		var delta = changes[i][1]
		var value = "%+d%s"%[delta,Gear.UNITS[stat]]
		var title = short[stat] if compact else Gear.STATS[stat]
		var point = Vector2(1113+i/rows*125,601+i%rows*(16 if rows==5 else 20))
		g.label(point.x,point.y,value+"   "+title,14 if rows==5 else 15 if compact else 16,g.GREEN if delta>0 else g.RED,true)
