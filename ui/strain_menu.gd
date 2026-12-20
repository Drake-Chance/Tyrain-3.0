extends RefCounted

const Strain = preload("res://world/strains.gd")
const ENTRY = Rect2(1175,157,185,44)
var active = false
var option = 0
var source
var preview = []

func row(n):
	return Rect2(983,238+91*n,382,82)

func open(yard):
	if not yard.Bio.alien(yard.candidate[yard.mount]):
		yard.notice = "Select the green living blueprint or press Tab to simulate the Brood."
		return
	active = true
	source = yard.candidate[yard.mount]
	preview = yard.candidate.duplicate(true)
	choose(yard,Strain.id(source))

func close(yard):
	active = false
	preview.clear()
	source = null
	yard.rebuild()
	yard.game.sfx("tick")

func choose(yard,n):
	option = posmod(n,3)
	yard.armed = false
	yard.notice = ""
	yard.candidate = preview.duplicate(true)
	if yard.full:
		for item in yard.candidate:
			Strain.change(item,option)
	else:
		Strain.change(yard.candidate[yard.mount],option)
	yard.inspection.update_parts(yard)
	yard.game.sfx("tick")

func status(yard):
	if yard.full:
		return "Simulation only"
	if yard.sources[yard.mode]<0:
		return "Grow the part first"
	if Strain.id(source)==option:
		return "Current strain"
	if yard.game.flying:
		return "Dock to change strain"
	if option and yard.game.gear.spores<Strain.COST:
		return "Need one spore"
	return ""

func apply(yard):
	var reason = status(yard)
	if reason:
		yard.notice = reason
		yard.game.sfx("tick")
		return
	var safety = yard.game.gear.at(yard.sources[yard.mode])
	if not is_same(safety,source):
		close(yard)
		return
	if not yard.armed:
		yard.armed = true
		yard.notice = "Change this copy only. It keeps its level, chip, mastery and location."
		yard.game.sfx("tick")
		return
	Strain.change(source,option)
	if option:
		yard.game.gear.spores -= Strain.COST
	yard.game.update_gear()
	close(yard)
	yard.notice = Strain.NAMES[option]+" strain applied."
	yard.game.sfx("up")

func handle(yard,event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_O,KEY_G: close(yard)
			KEY_UP,KEY_LEFT,KEY_W,KEY_A: choose(yard,option-1)
			KEY_DOWN,KEY_RIGHT,KEY_S,KEY_D: choose(yard,option+1)
			KEY_ENTER,KEY_E,KEY_KP_ENTER: apply(yard)
			KEY_R: yard.trial()
			KEY_I: yard.inspection.toggle(yard)
			_: if yard.inspection.room: yard.inspection.handle(yard,event)
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT:
			var p = event.position
			if yard.BACK.has_point(p):
				close(yard)
			elif yard.APPLY.has_point(p):
				apply(yard)
			elif yard.FLY.has_point(p):
				yard.trial()
			elif yard.SET.has_point(p) or yard.inspection.INSPECT.has_point(p):
				yard.inspection.toggle(yard)
			for i in 3:
				if row(i).has_point(p):
					choose(yard,i)
		if event.position.x>=957:
			if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
				choose(yard,option+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1))
			return
	if yard.inspection.room:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			for control in [yard.inspection.SPREAD,yard.inspection.RESET,yard.inspection.ZOOM_OUT,yard.inspection.ZOOM_IN]:
				if control.has_point(event.position):
					yard.inspection.handle(yard,event)
					return
			# Drag anywhere on the model without switching the active part.
			if yard.inspection.AREA.has_point(event.position):
				yard.inspection.dragging = true
				yard.inspection.start = event.position
			return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			yard.inspection.dragging = false
			return
		yard.inspection.handle(yard,event)

func draw(y):
	var g = y.game
	var pad = g.controls.pad
	var tint = Strain.TINT[option]
	y.frame(Rect2(961,147,426,599),y.PANEL,y.STEEL)
	y.caption(984,181,"LIVING TECH     /     STRAIN",19,tint)
	y.label(983,216,"All eleven mounts" if y.full else g.gear.title(source),24,y.ICE,true)
	var place = "TRIAL" if y.full or y.sources[y.mode]<0 else "FITTED" if y.sources[y.mode]==y.PORTS[y.mount] else "STORED"
	y.right(1362,215,place,14,y.SILVER,true)
	for i in 3:
		var r = row(i)
		var color = Strain.TINT[i]
		y.frame(r,Color("172e42") if i==option else y.INK,color if i==option else y.STEEL if r.has_point(y.get_local_mouse_position()) else y.LINE)
		if i==option:
			y.box(r.position.x,r.position.y,4,82,color)
		var sample = source.duplicate(true)
		Strain.change(sample,i)
		y.icon(sample,r.position+Vector2(45,41),56)
		y.label(1068,r.position.y+32,Strain.NAMES[i],21,color,true)
		if Strain.id(source)==i and not y.full:
			y.right(1349,r.position.y+30,"CURRENT",14,y.SILVER,true)
		var note = ["Standard Brood","Attack at the cost of defense","Protection at the cost of power"][i] if y.full else Strain.describe(source.slot,i)
		y.label(1068,r.position.y+61,note,15,y.ICE)
	y.caption(984,533,"EQUIPPED TOGETHER",17,y.SILVER)
	for n in [1,2]:
		var total = Strain.count(y.candidate,n)
		var ink = Strain.TINT[n] if total>=3 else y.SILVER
		var top = 561+(n-1)*51
		y.label(984,top,Strain.NAMES[n]+("   ×%d"%total if total>=3 else "    %d / 3"%total),16,ink,true)
		y.meter(1126,top-9,232,total/3.0,ink,5)
		y.label(984,top+21,Strain.EFFECT[n],15,ink)
	y.line(983,648,1364,648,y.STEEL)
	y.label(984,675,"Ship totals" if y.full else "Change from current strain",16,y.SILVER,true)
	var stats = g.gear.stats_for(y.candidate)
	var base = g.gear.stats_for(preview)
	var text = ""
	for i in 8:
		if stats[i]!=base[i]:
			text += "   %s %+d%s"%[g.gear.STATS[i],stats[i]-base[i],g.gear.UNITS[i]]
	if y.full:
		text = "DMG %d     Rate %+d%%     Hull %d     Shield %d"%[stats[0],stats[3],stats[5],stats[4]]
	y.label(984,705,text.strip_edges() if text else "No change from the current strain.",16,tint,true)
	var note = "Choose a strain, then test it in the range. Your original equipment stays safe."
	if not y.full and y.sources[y.mode]>=0:
		note = "Changing to Feral or Tidal costs one spore. Returning to Native is free."
	y.middle(720,773,y.notice if y.notice else note,16,y.ORANGE if y.armed else y.SILVER)
	y.button(y.BACK,"Back    [B]" if pad else "Back    [Esc]")
	y.button(y.SET,("Top view" if y.inspection.room else "Inspect in 3D")+("    [LB]" if pad else "    [I]"))
	y.button(y.FLY,"Dock to test" if g.flying else "Test flight    [X]" if pad else "Test flight    [R]",false,g.flying)
	var disabled = status(y)
	var price = "1 spore" if option else "Free"
	var action = ("Confirm" if y.armed else "Change to "+Strain.NAMES[option])+"    /    "+price+("    [A]" if pad else "    [E]")
	y.button(y.APPLY,disabled if disabled else action,disabled=="",disabled!="")
