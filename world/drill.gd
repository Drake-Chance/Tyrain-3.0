extends RefCounted

const Gear = preload("res://gear.gd")
const RETURN = Rect2(1152,17,247,46)
const SPECIAL = Rect2(1002,858,232,38)
const LEVELS = [1,4,7,10]
const TARGETS = [Vector2(268,253),Vector2(500,290),Vector2(720,223),Vector2(720,420),Vector2(940,290),Vector2(1172,253)]

var profile
var airframe = -1
var tuning = false
var comparing = false
var sample_ship = {}
var mastering = false
var stage_id = 1
var samples = [0.0,0.0]
var razor_trial = -1
var next_round = .0
var lab
var planning = false
var shipyard = false
var duel = -1
var won = false
var result = ""
var remaining = 0.0
var previous_chart = -1
var secret_selected = false
var story_selected = false
var active = false
var part
var damage = 0.0
var respawns = []

func begin(game,recipe,tier,trial=-1,preview=[],rival=-1,computer=-2):
	if active or game.flying:
		return
	# Swap in an isolated ship. No score, loot, skill or inventory changes cross
	# from the range to the pilot, even if the window closes mid-session.
	profile = game.gear
	stage_id = game.master_panel.option if mastering else 1
	samples.fill(0.0)
	previous_chart = game.frontier.pending
	story_selected = game.pending_story
	secret_selected = game.pending_secret
	game.pending_secret = false
	active = true
	duel = rival
	damage = 0
	respawns.clear()
	var test = Gear.new()
	test.equipped = profile.equipped.duplicate(true)
	airframe = trial
	shipyard = not preview.is_empty()
	test.airframe = trial if trial>=0 else profile.airframe
	test.cargo.resize(test.CAPACITY)
	test.reserve.resize(test.CAPACITY)
	if trial>=0:
		test.supports = profile.supports.duplicate(true)
		test.core = duel if duel>=0 else profile.core
		if computer!=-2:
			test.core = computer
		if shipyard:
			test.equipped = preview.slice(0,8,1,true)
			test.supports = preview.slice(8,11,1,true)
			if duel<0 and not lab and "ship_ui" in game and game.ship_ui.previewing and (
					test.airframe!=profile.airframe or test.core!=profile.core or
					test.equipped!=profile.equipped or test.supports!=profile.supports):
				sample_ship = {"parts":preview.duplicate(true),"airframe":test.airframe,"core":test.core}
		game.gear = test
		game.loadout.hide()
		part = null
		change_level(game,0)
		return
	var spec = Gear.RECIPES[recipe]
	part = test.roll(spec[0],tier,spec[1])
	part.mods.clear()
	part.base = roundi(Gear.POWER[part.slot]*(1+part.tier*.16))
	test.equipped[0] = null
	test.equipped[1] = null
	test.put(test.destination(part),part)
	game.gear = test
	game.workshop.hide()
	change_level(game,0)

func tier_button(i):
	return Rect2(327+i*86,858,76,38)

func comparison(i):
	return Rect2(242+i*228,17,216,46)

func comparison_mode():
	return not sample_ship.is_empty() or comparing or mastering or tuning

func special_ready(game):
	return shipyard and not lab and duel<0 and game.special.kind>=0 and game.ship_ui.previewing

func compare(game,i):
	if not active or not comparison_mode() or i not in [0,1]:
		return
	samples[stage_id] = damage/maxf(1,game.elapsed)
	stage_id = i
	var hardware
	if not sample_ship.is_empty():
		# Each switch starts a fresh, isolated run with the same targets.
		# Frames and computers travel with the preview, including saved ships.
		airframe = profile.airframe if i==0 else sample_ship.airframe
		game.gear.airframe = airframe
		game.gear.core = profile.core if i==0 else sample_ship.core
		hardware = ((profile.equipped+profile.supports) if i==0 else sample_ship.parts).duplicate(true)
	elif comparing:
		var pair = game.comparison
		hardware = (pair.current if i==0 else pair.proposed).duplicate(true)
	elif mastering:
		hardware = game.master_panel.preview(i).duplicate(true)
		game.master_panel.option = i
	else:
		hardware = game.tuning.candidate.duplicate(true)
		if stage_id==0:
			hardware[game.tuning.mount] = game.tuning.item.duplicate(true)
	game.gear.equipped = hardware.slice(0,8)
	game.gear.supports = hardware.slice(8,11)
	change_level(game,0)

func change_level(game,stage):
	if not active or stage<0 or stage>=LEVELS.size():
		return
	if airframe>=0 and stage!=0:
		return
	if part:
		part.level = LEVELS[stage]
	damage = 0
	respawns.clear()
	next_round = .63
	game.launch()
	if shipyard and game.set_power.kind>=0:
		game.charged.reserve = game.charged.MAXIMUM
	if lab and lab.section==lab.SET and lab.index==lab.Powers.ROOT:
		game.hull = maxf(1.0,game.hull-24)
	if lab and lab.section==lab.CHIP and lab.index==3:
		game.hull = maxf(1.0,game.hull-40)
		for i in 5:
			game.drops.append({"pos":Vector2(170+270*i,143),"power":"repair"})
	game.field.planes.clear()
	game.field.targets.clear()
	game.toast_time = 0
	if duel>=0:
		won = false
		result = ""
		remaining = 0
		game.rivals.spawn(game,duel)
		return
	for i in TARGETS.size():
		spawn(game,i)

func stop(game):
	if not active:
		return
	game.flying = false
	game.dock = true
	game.release_controls()
	game.gear = profile
	profile = null
	game.pending_secret = secret_selected
	game.frontier.pending = previous_chart
	game.pending_story = story_selected
	active = false
	game.refresh()
	game.set_music()
	if "ship_ui" in game and game.ship_ui.previewing:
		sample_ship.clear()
		lab = null
		game.rivals.reset()
		duel = -1
		airframe = -1
		shipyard = false
		game.ship_ui.return_trial()
		return
	if duel>=0:
		game.loadout.open(3)
		game.loadout.computer = duel
		game.toast_time = 0
		game.rivals.reset()
		duel = -1
		airframe = -1
	elif shipyard:
		shipyard = false
		airframe = -1
		if lab:
			lab = null
			game.loadout.show()
		elif razor_trial>=0:
			game.front.open(game.Frontend.Page.HIVE)
			game.front.selection = razor_trial
			razor_trial = -1
		elif planning:
			planning = false
			game.loadout.show()
		elif comparing:
			comparing = false
			game.comparison.show()
		elif mastering:
			mastering = false
			game.master_panel.show()
		elif tuning:
			tuning = false
			game.tuning.show()
		else:
			game.yard.show()
	elif airframe>=0:
		game.loadout.open(2)
		game.loadout.hull = airframe
		airframe = -1
	else:
		game.workshop.open()

func spawn(game,i):
	var enemy = game.spawn_enemy("heavy",TARGETS[i].x)
	enemy.pos = TARGETS[i]
	enemy.slot = i
	enemy.hp = 320
	enemy.max = 320

func tick(game,dt):
	if duel>=0:
		game.special.tick(game,dt)
		return
	if lab or ("ship_ui" in game and game.ship_ui.previewing):
		game.special.tick(game,dt)
	if razor_trial>=0 or (lab and lab.incoming()):
		game.immune = 2
		if game.elapsed>=next_round:
			next_round += 2.6
			for i in range(-2,3):
				game.shoot(Vector2(clampf(game.pilot.x+i*90,61,1379),172),Vector2.DOWN*324,1,true,false,"shard")
	for spawn_at in respawns.duplicate():
		if game.elapsed>=spawn_at.time:
			respawns.erase(spawn_at)
			spawn(game,spawn_at.slot)
	for enemy in game.enemies:
		enemy.flash -= dt

func hit(game,enemy,amount):
	damage += minf(enemy.hp,amount)
	if duel<0 and amount>=enemy.hp:
		respawns.append({"slot":enemy.slot,"time":game.elapsed+.75})

func draw(game):
	game.box(0,0,1440,900,Color("06132998"))
	for i in 31:
		game.line(i*48,0,i*48,900,Color("50a4da20"))
	for i in 20:
		game.line(0,i*48,1440,i*48,Color("50a4da20"))
	if duel>=0:
		return
	for point in TARGETS:
		game.ring(point.x,point.y,65,Color("8aeee366"),2)
		game.ring(point.x,point.y,58,Color("60bede55"))

func hud(game):
	game.box(0,0,1440,80,game.INK)
	if duel>=0:
		duel_hud(game)
		return
	game.caption(40,48,"FIRING RANGE",23,game.ORANGE)
	if comparison_mode():
		for i in 2:
			var key = ["Up","Down"][i] if game.controls.pad else str(i+1)
			var choice = game.Gear.Mastery.NAMES[game.master_panel.item.slot][i] if mastering else "Current" if i==0 else "Proposed"
			game.button(comparison(i),choice+"   ["+key+"]",i==stage_id)
		var other = samples[1-stage_id]
		game.label(723,47,"Last   %.1f DPS"%other if other>0 else "Switch to compare",16,game.SILVER,true)
	elif airframe>=0:
		game.label(252,49,game.Hull.NAMES[airframe],24,game.Hull.COLORS[airframe],true)
	else:
		game.label(252,49,game.gear.title(part),24,Color(game.gear.COLORS[part.tier]),true)
	if not comparison_mode():
		game.middle(700,48,"%d DAMAGE    /    %d TARGETS"%[roundi(damage),game.kills],18,game.ICE,true)
	var rate = damage/maxf(1,game.elapsed)
	game.right(1082,48,"%.1f DPS"%rate,21,game.GREEN,true)
	var back = "Back to Ship" if "ship_ui" in game and game.ship_ui.previewing else "Return" if airframe>=0 else "Back to foundry"
	game.button(RETURN,back+("    [Start]" if game.controls.pad else "    [Esc]"),true)
	game.box(0,854,1440,46,game.INK)
	if lab:
		lab.trial_hud(game)
		return
	if razor_trial>=0:
		var button = "LT" if game.controls.pad else game.keys.name(5)
		game.caption(41,884,"RAZOR    /    Dash through the pink rounds    ["+button+"]",19,game.SILVER)
		game.middle(838,884,"%d thorns returned"%game.razor.caught,18,game.razor.COLOR,true)
		game.right(1392,883,"Dash   %.1fs"%maxf(0,game.dash),17,game.AQUA,true)
		return
	if airframe>=0:
		game.caption(41,884,("%.1fs     /     %d DAMAGE     /     %d TARGETS"%[game.elapsed,roundi(damage),game.kills]) if comparison_mode() else "TEST FIRE    /    PREVIEW ONLY" if shipyard else "TEST FLIGHT    /    YOUR CURRENT EQUIPMENT",19,game.SILVER)
		game.support.hud(game)
		if special_ready(game):
			var chip = game.special.kind
			var cd = game.special.cooldown
			var key = "Y" if game.controls.pad else game.keys.name(10)
			var label = Gear.Loadouts.SPECIALS[chip]+"    "+("["+key+"]" if cd<=0 else "%d s"%ceili(cd))
			game.button(SPECIAL,label,cd<=0)
			game.meter(SPECIAL.position.x,SPECIAL.end.y-4,SPECIAL.size.x,1.0-cd/game.special.COOLDOWN,Gear.Loadouts.COLOR[chip],4)
		game.right(1392,883,"Dash   %.1fs"%maxf(0,game.dash),17,game.AQUA,true)
		return
	var hint = "F   Auto-fire on" if game.auto_fire else "F   Auto-fire off"
	match part.slot:
		1: hint = "Auto-seeking"
		8: hint = ("LB" if game.controls.pad else game.keys.name(7))+"   Wing command"
		9: hint = ("RS" if game.controls.pad else game.keys.name(9))+("   Rear fire" if game.support.backward else "   Tracking")
	game.caption(41,884,"TEST LEVEL    /    D-PAD" if game.controls.pad else "TEST LEVEL    /    KEYS  1–4",19,game.SILVER)
	for i in 4:
		game.button(tier_button(i),"Lv. %d"%LEVELS[i],part.level==LEVELS[i])
	var pattern = game.gear.pattern(part) if part.slot<2 else "No scrap spent"
	game.label(707,883,pattern,17,game.AQUA,true)
	if game.controls.pad:
		hint = hint.replace("F   ","")
	game.right(1392,883,hint,16,game.SILVER,true)

func update_duel(game,dt):
	if result!="":
		remaining -= dt
		if remaining<=0:
			change_level(game,0)
		return true
	if game.hull>0 and game.rivals.active:
		return false
	result = "Ship disabled" if game.hull<=0 else "Rival down" if won else "Rival escaped"
	remaining = 2.65
	game.sfx("up" if result=="Rival down" else "alarm")
	return true

func duel_hud(game):
	var tint = game.Rivals.COLORS[duel]
	game.caption(38,32,"TRAINING    /    "+Gear.Core.NAMES[duel].to_upper(),19,tint)
	game.label(38,59,"Hull  %d     /     Shield  %d"%[maxi(0,ceili(game.hull)),ceili(game.shield)],17,game.ICE,true)
	if game.rivals.active:
		game.rivals.hud(game)
	game.button(RETURN,"Return    [Start]" if game.controls.pad else "Return    [Esc]",true)
	game.box(0,854,1440,46,game.INK)
	game.label(40,883,"%d hits on port    •    %d damage"%[game.rivals.weak_hits,roundi(damage)],16,game.ICE,true)
	game.support.hud(game)
	game.right(1392,883,"Pulse   "+("Ready" if game.pulse_charge==game.pulse_cost else "Spent")+"    /    Dash   %.1fs"%maxf(0,game.dash),16,game.AQUA,true)
	if result:
		game.frame(Rect2(476,375,488,150),game.PANEL,tint)
		game.middle(720,439,result,32,game.ICE,true)
		game.middle(720,490,"Retry in %.1f s    /    No pilot changes"%remaining,17,tint)
	elif game.elapsed<3.5:
		game.frame(Rect2(466,88,508,40),game.INK,tint)
		game.middle(720,114,game.Rivals.ORDERS[duel],17,tint,true)
