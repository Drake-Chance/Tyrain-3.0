extends RefCounted

const Gear = preload("res://gear.gd")
const RETURN = Rect2(1152,17,247,46)
const LEVELS = [1,4,7,10]
const TARGETS = [Vector2(268,253),Vector2(500,290),Vector2(720,223),Vector2(720,420),Vector2(940,290),Vector2(1172,253)]

var profile
var airframe = -1
var shipyard = false
var previous_chart = -1
var secret_selected = false
var story_selected = false
var active = false
var part
var damage = 0.0
var respawns = []

func begin(game,recipe,tier,trial=-1,preview=[]):
	if active or game.flying:
		return
	# Swap in an isolated ship. No score, loot, skill or inventory changes cross
	# from the range to the pilot, even if the window closes mid-session.
	profile = game.gear
	previous_chart = game.frontier.pending
	story_selected = game.pending_story
	secret_selected = game.pending_secret
	game.pending_secret = false
	active = true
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
		if shipyard:
			test.equipped = preview.slice(0,8,1,true)
			test.supports = preview.slice(8,11,1,true)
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

func change_level(game,stage):
	if not active or stage<0 or stage>=LEVELS.size():
		return
	if airframe>=0 and stage!=0:
		return
	if part:
		part.level = LEVELS[stage]
	damage = 0
	respawns.clear()
	game.launch()
	game.field.planes.clear()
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
	if shipyard:
		shipyard = false
		airframe = -1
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
	for spawn_at in respawns.duplicate():
		if game.elapsed>=spawn_at.time:
			respawns.erase(spawn_at)
			spawn(game,spawn_at.slot)
	for enemy in game.enemies:
		enemy.flash -= dt

func hit(game,enemy,amount):
	damage += minf(enemy.hp,amount)
	if amount>=enemy.hp:
		respawns.append({"slot":enemy.slot,"time":game.elapsed+.75})

func draw(game):
	game.box(0,0,1440,900,Color("06132998"))
	for i in 31:
		game.line(i*48,0,i*48,900,Color("50a4da20"))
	for i in 20:
		game.line(0,i*48,1440,i*48,Color("50a4da20"))
	for point in TARGETS:
		game.ring(point.x,point.y,65,Color("8aeee366"),2)
		game.ring(point.x,point.y,58,Color("60bede55"))

func hud(game):
	game.box(0,0,1440,80,game.INK)
	game.caption(40,48,"FIRING RANGE",23,game.ORANGE)
	if airframe>=0:
		game.label(252,49,game.Hull.NAMES[airframe],24,game.Hull.COLORS[airframe],true)
	else:
		game.label(252,49,game.gear.title(part),24,Color(game.gear.COLORS[part.tier]),true)
	game.middle(700,48,"%d DAMAGE    /    %d TARGETS"%[roundi(damage),game.kills],18,game.ICE,true)
	var rate = damage/maxf(1,game.elapsed)
	game.right(1082,48,"%.1f DPS"%rate,21,game.GREEN,true)
	game.button(RETURN,"Return    [Start]" if game.controls.pad else "Return    [Esc]" if airframe>=0 else "Back to foundry    [Esc]",true)
	game.box(0,854,1440,46,game.INK)
	if airframe>=0:
		game.caption(41,884,"SHIPYARD    /    SIMULATED EQUIPMENT" if shipyard else "TEST FLIGHT    /    YOUR CURRENT EQUIPMENT",19,game.SILVER)
		game.support.hud(game)
		game.right(1392,883,"Dash   %.1fs"%maxf(0,game.dash),17,game.AQUA,true)
		return
	var hint = "F   Auto-fire on" if game.auto_fire else "F   Auto-fire off"
	match part.slot:
		1: hint = "Auto-seeking"
		8: hint = ("LB" if game.controls.pad else game.keys.name(7))+"   Wing command"
		9: hint = ("RS" if game.controls.pad else game.keys.name(9))+("   Rear fire" if game.support.backward else "   Tracking")
	game.caption(41,884,"D-PAD    /    ↑   ↓   ←   →" if game.controls.pad else "TEST LEVEL    /    KEYS  1–4",19,game.SILVER)
	for i in 4:
		game.button(tier_button(i),"Lv. %d"%LEVELS[i],part.level==LEVELS[i])
	var pattern = game.gear.pattern(part) if part.slot<2 else "No scrap spent"
	game.label(707,883,pattern,17,game.AQUA,true)
	if game.controls.pad:
		hint = hint.replace("F   ","")
	game.right(1392,883,hint,16,game.SILVER,true)
