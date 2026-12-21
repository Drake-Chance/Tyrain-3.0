extends Node2D

# The same pilot owns both flights. Keep the current sector alive while its
# pilot is in the fitting bay or on the other side of a gate.
enum State { IDLE, OUTFIT, SORTIE, OPTIONS, STORAGE }
const CENTER = Vector2(720,450)
const TRANSIT = .48

var g
var a
var state = State.IDLE
var site = null
var rank = 0
var sample = 0
var return_page = ""
var return_selection = 0
var return_wing = false
var return_mount = -1
var return_part = null
var transit = 0.0
var inbound = false

func _ready():
	g = get_parent()
	a = g.arcade
	set_process(false)

func active():
	return state!=State.IDLE

func options():
	if active() or not a.visible or a.hud.panel!="pause":
		return
	return_page = "pause"
	suspend_world(State.OPTIONS)
	g.front.open(g.Frontend.Page.OPTIONS,true)
	g.sfx("equip")

func storage():
	if active() or not a.visible or a.hud.panel!="stash" or a.run.map.area!=0:
		return
	return_page = "stash"
	return_mount = -1
	return_part = null
	return_selection = a.hud.selected if a.hud.selected>=0 else a.hud.mounts.previous
	return_wing = a.hud.right_wing
	suspend_world(State.STORAGE)
	g.choose_bay(int(return_selection>=32))
	g.selected = a.hud.address(return_selection)
	g.refit.begin(g)
	g.storage.open()

func close_storage(inspect):
	if state!=State.STORAGE:
		return
	if inspect:
		return_selection = g.selected if g.selected<32 else g.selected-g.gear.RESERVE+32
	resume()

func inspect(marker):
	site = marker
	a.hud.chart.bearing.lead.arrived(a,marker)
	sample = g.gauntlet.sample if site.route=="gauntlet" else g.hive.sample if site.route=="hive" else 0
	rank = 0
	a.hud.open("gate")
	g.sfx("equip")
	var previews = [g.SECTORS]
	match site.route:
		"frontier": previews.append(g.Frontier.MAPS[site.index])
		"hive": previews.append(g.Hive.Terrain)
	Textures.request(previews)

const Textures = preload("res://world/textures.gd")

func adjust(direction):
	if site.route=="sector":
		rank = posmod(rank+direction,g.Commanders.LEVELS.size())
	elif site.route in ["hive","gauntlet"]:
		sample = posmod(sample+direction,g.Gear.Bio.NAMES.size())
	else:
		return
	g.sfx("tick")

func suspend_world(next):
	state = next
	a.stop()
	a.ambience.stop()
	a.hide()
	g.front.hide()
	g.release_controls()
	g.controls.pad = a.controller
	g.held = -1
	g.confirm = false
	g.bulk = false
	g.picker.reset()
	g.toast_time = 0
	g.persist()

func outfit(installed=-1):
	if active() or not a.visible:
		return
	return_page = a.hud.panel
	return_mount = a.hud.mounts.port if return_page=="stash" else -1
	return_part = a.gear.at(a.hud.address(a.hud.selected)) if return_page=="stash" else null
	return_selection = a.hud.selected if a.hud.selected>=0 else a.hud.mounts.previous
	return_wing = a.hud.right_wing
	suspend_world(State.OUTFIT)
	g.dock = true
	g.refresh()
	g.choose_bay(int(return_page=="stash" and return_selection>=32))
	if g.gear.mounted(installed):
		g.picker.select(g,installed)
	elif return_page=="stash" and a.hud.mounts.empty(a.hud):
		g.picker.select(g,return_mount)
	elif return_page=="stash":
		g.selected = a.hud.address(return_selection)
		# Assign the destination after the selected item. Its setter resets
		# the hangar picker so the previous candidate cannot redirect a swap.
		g.picker.port = return_mount
		var item = g.gear.at(g.selected)
		if item and item.slot==8:
			g.picker.wing = g.gear.SUPPORT+int(return_wing)
	g.refit.begin(g)
	g.sfx("equip")

func train():
	if active() or not a.visible or a.hud.panel!="gate":
		return
	return_page = "gate"
	suspend_world(State.OUTFIT)
	g.school.begin(g)

func launch():
	if active() or not a.visible or a.hud.panel!="gate" or not site:
		return
	var run = a.run
	if not run.map.sites.has(site) or run.pos.distance_to(site.pos)>a.Sector.RADIUS or not run.map.clear_ray(run.pos,site.pos):
		return
	if not run.record.gates.prepare(g,site,rank,sample):
		g.sfx("alarm")
		return
	suspend_world(State.SORTIE)
	g.launch()
	g.relay.begin(g,run)
	cross(false)

func resume():
	if not active() or g.flying or g.drill.active:
		return
	var sortie = state==State.SORTIE
	state = State.IDLE
	g.release_controls()
	g.dock = true
	g.refresh()
	g.held = -1
	g.picker.reset()
	g.bulk = false
	g.confirm = false
	g.toast_time = 0
	a.controller = g.controls.pad
	a.stop()
	var run = a.run
	run.record.gates.reset(g)
	run.level = g.difficulty
	run.refresh()
	if sortie:
		# Clear projectiles from the instant of departure, never enemies, loot
		# or damage. Give both pilot and hired crew time to get their bearings.
		run.rounds.clear()
		run.beams.clear()
		run.invincible = maxf(run.invincible,2.75)
		run.wing_guard = maxf(run.wing_guard,2.75)
		run.speed = Vector2.ZERO
		run.blink = 0
		run.dash_trace.clear()
		a.scan(true)
		a.hud.open("")
		g.sfx("dash")
		cross(true)
	else:
		a.hud.open(return_page)
		if return_page=="stash":
			# A sort or transfer may have moved the same item. If the pilot
			# equipped it, the displaced part now occupies its previous cell.
			var found = g.gear.locate(return_part)
			return_part = null
			if found>=0 and not g.gear.mounted(found):
				return_selection = a.hud.mounts.index_of(found)
			a.hud.selected = return_selection
			a.hud.right_wing = return_wing
			if return_mount>=0:
				a.hud.mounts.port = return_mount
				a.hud.mounts.previous = return_selection
				a.hud.mounts.sync(a.hud)
		g.sfx("equip")
	a.show()
	a.score(a.track)
	a.ambience.enter(run.map.area)
	if sortie:
		a.crew.returned(a,g.relay)
		g.relay.end()
		a.radio.left = 0
		a.camera.clear()
		a.hud.loot.clear()
		if g.victory and g.prize:
			# The pilot can fit or sell the prize from the post-flight log.
			var slot = g.gear.locate(g.prize)
			if slot>=0 and not g.gear.mounted(slot):
				a.receive(g.prize,false)
			elif slot<0 and g.gear.pending_rewards.any(func(item):return is_same(item,g.prize)):
				a.receive(g.prize,true)
		var call = a.lantern.returned(a,site,g.victory)
		run.map.check_descent()
		run.convoy.deploy(run)
		# Give a first distress call the channel to itself. Gate clues stay
		# on the gate card, including any signal just found during the flight.
		if call!="":
			run.notice_time = 0
			a.radio.call_in(a,call)
		elif g.victory or g.field.discovered or g.vault.found:
			run.tell(run.record.gates.trail(g.gear,site,g.field.discovered))
		else:
			run.tell("Back in "+a.Sector.NAMES[run.map.area]+"    /    Gate available to retry")
	a.sync()
	g.persist()

func cross(back):
	a.ambience.transit(back)
	inbound = back
	transit = TRANSIT
	set_process(true)
	queue_redraw()

func _process(dt):
	transit = maxf(0,transit-dt)
	queue_redraw()
	if transit<=0:
		set_process(false)

func _draw():
	if transit<=0:
		return
	var t = 1-transit/TRANSIT
	var fade = (1-t)*(1-t)
	draw_rect(Rect2(0,0,1440,900),Color(.012,.04,.074,.92*fade))
	if g.options.values.low_flash or g.options.values.reduced_motion:
		return
	var tint = Color("60e1ff") if inbound else Color("ffb856")
	for i in 96:
		var ray = Vector2.from_angle(i*2.39996)
		var f = fposmod(t*.82+i*.371,.96)
		var r = 45+f*f*950
		draw_line(CENTER+ray*r,CENTER+ray*(r+8+125*f),Color(tint,.52*fade),1+i%3,true)
	for i in 3:
		var radius = 42+(t+i*.074)*(t+i*.074)*1450
		draw_arc(CENTER,radius,0,TAU,112,Color(tint,fade*.74),3,true)
