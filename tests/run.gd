extends SceneTree

const Gear = preload("res://gear.gd")
const Game = preload("res://main.gd")
var failures = 0
var checks = 0
var game

func check(condition, what):
	checks += 1
	if not condition:
		push_error(what)
		failures += 1

func _initialize():
	test_all.call_deferred()

func mouse(p, pressed, button=MOUSE_BUTTON_LEFT):
	var event = InputEventMouseButton.new()
	event.button_index = button
	event.position = p
	event.pressed = pressed
	game._input(event)

func press(code):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)

func test_all():
	seed(533)
	var path = "user://test-%d.json"%Time.get_ticks_usec()
	var gear = Gear.new()
	gear.initial()
	check(gear.equipped.size()==8 and gear.cargo.count(null)==18,"Initial inventory")
	var part = gear.cargo[0]
	var mounted = gear.equipped[0]
	var old = gear.stats()
	check(not gear.move_item(0,36) and gear.cargo[0]==part,"Wrong slot is rejected")
	check(gear.move_item(0,32) and gear.cargo[0]==mounted,"Swap equipped gun")
	check(gear.stats()[0]==old[0]-gear.power(mounted)+gear.power(part),"Recalculate damage")
	var power = gear.power(part)
	check(gear.reward(67)==8 and part.level==2 and part.xp==7 and mounted.xp==0,"XP belongs to equipped parts only")
	check(gear.power(part)>power,"Level adds power")
	check(gear.move_item(32,31) and gear.equipped[0]==null,"Unequip")
	check(gear.move_item(31,32) and part.xp==7,"XP persists on re-equip")
	check(not gear.salvage(32) and not gear.upgrade(part),"Protect mounts and check costs")
	check(gear.salvage(3) and gear.scrap==48,"Salvage value")
	check(gear.upgrade(mounted) and mounted.level==2 and gear.scrap==18,"Purchase level")
	gear.add_xp(part,999999)
	check(part.level==10 and part.xp==0 and not gear.upgrade(part),"XP cap")
	while gear.cargo.has(null):
		gear.collect(gear.roll())
	check(not gear.collect(gear.roll(1,2)) and gear.scrap==54,"Overflow salvage")
	check(gear.save_game(path),"Write save")
	var saved = Gear.new()
	check(saved.restore(path) and saved.equipped==gear.equipped and saved.cargo==gear.cargo and saved.stats()==gear.stats() and saved.scrap==54,"Load save")
	DirAccess.remove_absolute(path)
	game = Game.new()
	game.save_path = path
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	mouse(game.slot_rect(0).get_center(),true)
	mouse(game.slot_rect(32).get_center(),false)
	check(game.gear.equipped[0].model==1,"Drag main gun")
	mouse(game.slot_rect(32).get_center(),true,MOUSE_BUTTON_RIGHT)
	check(game.gear.equipped[0]==null,"Right-click unequip")
	press(KEY_E)
	check(game.gear.equipped[0].model==1,"Keyboard equip")
	mouse(Vector2(1190,845),true)
	check(game.flying and not game.dock,"Launch button")
	press(KEY_I)
	game._physics_process(.5)
	check(game.elapsed==0 and game.dock,"Pause inventory")
	press(KEY_I)
	game.fire()
	check(game.shots.size()==2,"Two shots from twin lance")
	game.damage(game.shield+8)
	check(game.shield==0 and game.hull==game.stats[5]-8,"Shield absorbs damage")
	game.immune = 0
	game.damage(999)
	game.step(.016)
	check(game.outcome=="Ship disabled" and not game.flying,"Defeat")
	press(KEY_ENTER)
	check(game.dock,"Return to hangar")
	press(KEY_ENTER)
	# Move a test pilot into firing position to exercise every wave.
	for tick in 7200:
		if not game.enemies.is_empty():
			var target = game.nearest(game.pilot)
			game.pilot.x = move_toward(game.pilot.x,target.pos.x,game.stats[6]/60.0)
		game.step(1.0/60)
		if not game.flying:
			break
	print("Sortie: ",game.outcome," / wave ",game.wave," / ",game.kills," kills / ",game.loot_count," items")
	check(game.outcome=="Sector cleared" and game.wave==4,"Finish boss wave")
	check(game.loot_count>0 and game.gear.equipped[0].level>1,"Combat rewards")
	check(saved.restore(path) and saved.record==game.kills and saved.cargo==game.gear.cargo,"Persist rewards")
	game.change_view()
	game.change_view()
	game.gear.equipped[0] = game.gear.roll(0,3,2)
	game.gear.equipped[1] = game.gear.roll(1,3,0)
	game.gear.equipped[2] = game.gear.roll(2,3,0)
	game.gear.equipped[3] = game.gear.roll(3,3,0)
	game.gear.equipped[5] = game.gear.roll(5,3,0)
	game.gear.equipped[7] = game.gear.roll(7,3,0)
	game.refresh()
	game.fire()
	check(game.shots.size()==7,"Legendary scattergun adds side shots")
	game.stats[2] = 100
	game.shoot(game.pilot,Vector2.UP,10)
	check(game.shots.back().damage==30,"Legendary sensor triples critical hits")
	game.spawn_enemy()
	game.missile_timer = 0
	game.step(.016)
	check(game.shots.filter(func(b): return b.guided).size()==2,"Legendary missile rack")
	var before = game.gear.scrap
	game.hull = 20
	game.shield = 0
	game.destroy(game.enemies[0])
	check(game.gear.scrap==before+6 and game.shield==5 and game.hull==22,"Legendary kill bonuses")
	DirAccess.remove_absolute(path)
	print(checks-failures," of ",checks," checks passed")
	quit(1 if failures else 0)
