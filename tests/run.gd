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
	var reward = gear.roll(5,3)
	check(gear.collect(reward) and gear.pending_rewards==[reward] and gear.scrap==54,"Store legendary overflow")
	check(gear.save_game(path),"Write save")
	var saved = Gear.new()
	check(saved.restore(path) and saved.equipped==gear.equipped and saved.cargo==gear.cargo and saved.stats()==gear.stats() and saved.scrap==54,"Load save")
	check(saved.salvage(4) and saved.cargo[4]==reward and saved.pending_rewards.is_empty(),"Deferred delivery on salvage after reload")
	DirAccess.remove_absolute(path)
	game = Game.new()
	game.save_path = path
	root.add_child(game)
	game.set_physics_process(false)
	check(game.front.visible and game.front.page==game.Frontend.Page.TITLE,"Title precedes flight")
	press(KEY_ESCAPE)
	check(game.front.page==game.Frontend.Page.QUIT,"Confirm quit")
	press(KEY_ESCAPE)
	mouse(game.front.title_rect(3).get_center(),true)
	mouse(game.front.setting_rect(1).get_center(),true)
	check(game.front.page==game.Frontend.Page.OPTIONS and not game.options.values.mouse,"Mouse opt out")
	var config = preload("res://ui/options.gd").new()
	config.load_settings(game.options.path)
	check(not config.values.mouse,"Persistent flight options")
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	mouse(game.front.title_rect(0).get_center(),true)
	press(KEY_RIGHT)
	check(game.front.page==game.Frontend.Page.ROUTES and game.front.selection==1,"Select a mission")
	press(KEY_1)
	press(KEY_I)
	check(not game.front.visible and game.dock and game.sector==0,"Refit before launch")
	mouse(game.SETTINGS.get_center(),true)
	press(KEY_ESCAPE)
	check(not game.front.visible and game.dock,"Settings return to ship")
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
	# Only movement in the playfield should steer the ship, never the launch click.
	check(not game.following and game.pilot==Vector2(720,735),"No drift after launch")
	var move = InputEventMouseMotion.new()
	move.position = Vector2(530,480)
	move.relative = Vector2(-10,10)
	game._input(move)
	var previous = game.pilot
	game.steer(.016,Vector2.ZERO,false)
	check(game.pilot.distance_to(move.position)<previous.distance_to(move.position),"Mouse motion steers immediately")
	for i in 40:
		game.steer(.016,Vector2.ZERO,false)
	check(game.pilot.is_equal_approx(move.position),"Mouse stops on target")
	game.steer(.016,Vector2.RIGHT,false)
	check(not game.following and game.pilot.x>530,"Keyboard takes over")
	move.position = Vector2(3,99)
	game._input(move)
	check(game.destination==game.MIN_POS,"Pointer clamps to playfield")
	game.pause_on_blur()
	move.position = Vector2(900,650)
	game._input(move)
	check(game.dock and not game.following,"Focus loss and menu mouse safety")
	press(KEY_ENTER)
	check(not game.following and game.velocity==Vector2.ZERO,"Resume ignores menu position")
	game.shoot(game.pilot,Vector2.UP,18,true)
	game.shoot(game.pilot,Vector2.UP,18)
	mouse(Vector2(720,500),true,MOUSE_BUTTON_RIGHT)
	check(game.pulse_charge==0 and game.shots.size()==1 and not game.shots[0].bad,"RMB pulse clears enemy fire")
	game.hull = 30
	game.shield = 0
	game.take_drop({"power":"repair"})
	game.take_drop({"power":"boost"})
	check(game.hull==58 and game.shield==22 and game.overdrive>0,"Field pickups")
	game.finish(false)
	game.change_view()
	for i in 3:
		mouse(game.route_rect(i).get_center(),true)
		check(game.sector==i,"Select sector %d"%i)
		press(KEY_ENTER)
		press(KEY_I)
		press(KEY_1)
		check(game.sector==i,"Cannot switch sectors midflight")
		press(KEY_I)
		var saw_midboss = false
		var saw_beam = false
		var before_boss = 0
		var seen = {}
		for tick in 60*420:
			# Use mouse destinations, with no teleporting, health overrides or timing skips.
			var target = game.nearest(Vector2(game.pilot.x,560))
			if target and tick%5==0:
				var lane = target.pos.x
				var y = 650+sin(game.elapsed*2.3)*105
				if target.elite:
					lane += cos(target.age*(.68+i*.13))*120
				for beam in game.beams:
					if absf(lane-beam.x)<75:
						lane += -105 if lane>720 else 105
				game.point_ship(Vector2(lane,y))
			if game.shots.filter(func(b): return b.bad).size()>=8:
				game.pulse()
			game.step(1.0/60)
			for e in game.enemies:
				seen[e.kind] = true
				if e.kind=="ace":
					saw_midboss = true
			if game.beams.size()>0:
				saw_beam = true
			if game.wave==7 and before_boss==0:
				before_boss = int(game.elapsed)
			if not game.flying:
				break
		print("Sector ",i+1," / ",game.outcome," / wave ",game.wave," / ",game.kills," kills / ",game.loot_count," items / boss at ",before_boss,"s / total ",int(game.elapsed),"s / hull ",game.hull)
		check(game.outcome=="Sector cleared" and game.wave==7,"Finish boss wave in sector %d"%i)
		check(before_boss>=180 and saw_midboss and saw_beam and seen.size()==7,"Full encounter sequence")
		check(game.loot_count>0 and game.gear.equipped[0].level>1,"Combat rewards")
		check(saved.restore(path) and saved.record>=game.kills and saved.cargo==game.gear.cargo,"Persist rewards")
		check(game.new_record and saved.records[str(i)].wins==1 and saved.records[str(i)].score==game.score,"Persist win and score")
		game.change_view()
	press(KEY_1)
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
	game.spawn_enemy("dart",720,200)
	game.missile_timer = 0
	game.step(.016)
	check(game.shots.filter(func(b): return b.guided).size()==2,"Legendary missile rack")
	var before = game.gear.scrap
	game.hull = 20
	game.shield = 0
	game.destroy(game.enemies[0])
	check(game.gear.scrap==before+6 and game.shield==5 and game.hull==22,"Legendary kill bonuses")
	for j in 4:
		game.destroy(game.spawn_enemy("dart",420))
	check(game.longest_chain==5 and game.multiplier()==2 and game.score==600,"Chain raises multiplier")
	game.immune = 0
	game.damage(1)
	check(game.chain==0 and game.multiplier()==1,"Damage breaks chain")
	game.destroy(game.spawn_enemy("dart",420))
	game.chain_window = .01
	game.step(.02)
	check(game.chain==0 and game.longest_chain==5,"Timer breaks chain")
	var record = game.gear.records["0"].duplicate()
	press(KEY_ESCAPE)
	mouse(game.MENU.get_center(),true)
	press(KEY_ENTER)
	check(game.flying and game.dock and not game.front.visible,"Cancel abort leaves pause active")
	mouse(game.MENU.get_center(),true)
	press(KEY_RIGHT)
	press(KEY_ENTER)
	check(not game.flying and not game.dock and game.outcome=="Flight ended","Voluntary flight end")
	check(game.gear.records["0"]==record,"Abort preserves prior best")
	mouse((game.SECRET_SHIP if game.gear.maps[game.sector] else game.RETURN_SHIP).get_center(),true)
	press(KEY_ESCAPE)
	check(game.front.visible and game.front.page==game.Frontend.Page.TITLE,"Return to title")
	test_surfaces(path)
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(path)
	print(checks-failures," of ",checks," checks passed")
	quit(1 if failures else 0)

func test_surfaces(path):
	var saved = Gear.new()
	game.gear.maps = [false,false,false]
	game.front.open(game.Frontend.Page.ROUTES)
	press(KEY_TAB)
	press(KEY_ENTER)
	check(game.front.visible and not game.flying,"Uncharted secret cannot launch")
	press(KEY_TAB)
	for zone in 3:
		press(KEY_1+zone)
		press(KEY_ENTER)
		check(game.flying and game.sector==zone and not game.secret,"Start standard sector")
		var field = game.field
		var dish = field.planes[0].sites[1]
		var start = (282-dish.local.y-field.planes[0].base)/field.SPEED
		field.position_planes(start)
		check(field.targets.has(dish) and dish.kind=="relay","Dish appears with terrain")
		var y = dish.pos.y
		field.position_planes(start+.25)
		check(is_equal_approx(dish.pos.y-y,field.SPEED*.25),"Pad and terrain scroll together")
		game.shoot(dish.pos+Vector2(0,5),Vector2.UP*600,999)
		game.update_shots(1.0/60)
		check(dish.hp<=0 and game.gear.maps[zone] and game.field.discovered,"Guns unlock a secret route")
		check(saved.restore(path) and saved.maps[zone],"Map persists immediately")
		var tanks = field.planes[1].sites
		field.position_planes((230-tanks[1].local.y-field.planes[1].base)/field.SPEED)
		var old = game.gear.scrap
		field.strike(game,tanks[1],200)
		check(tanks[1].hp<=0 and tanks[2].hp<=0 and game.gear.scrap==old+20,"Fuel chain reaction")
		field.strike(game,tanks[1],200)
		check(game.gear.scrap==old+20,"No second reward from wrecks")
		game.finish(false)
		mouse(game.SECRET_MENU.get_center(),true)
		check(game.front.visible and game.front.secret_page and game.front.selection==zone,"Open discovered mission from debrief")
		press(KEY_I)
		check(game.dock and game.pending_secret,"Outfitting remembers the selected secret")
		press(KEY_ENTER)
		check(game.secret and game.flying and game.record_id()=="secret-"+str(zone),"Start secret")
		for tick in 5000:
			if tick%9==0:
				var target = null
				for mark in game.field.targets:
					if mark.objective and mark.hp>0 and mark.pos.y<694:
						target = mark
						break
				if not target:
					target = game.nearest(Vector2(game.pilot.x,565))
				if target:
					game.point_ship(Vector2(target.pos.x,725))
			if game.shots.filter(func(b): return b.bad).size()>=7:
				game.pulse()
			game.step(1.0/60)
			if not game.flying:
				break
		print("Secret ",zone+1," / ",game.outcome," / targets ",field.progress," / ",game.debrief)
		check(game.victory and field.progress>=field.QUOTA[zone] and game.elapsed>=field.RAID_TIME,"Complete secret %d in real flight"%zone)
		check(saved.restore(path) and saved.records[game.record_id()].wins==1,"Independent secret record")
		var all_parts = saved.cargo+saved.pending_rewards
		check(all_parts.any(func(part): return part and part.slot==field.PAYOUT[zone] and part.tier==3 and part.level>=4),"Receive leveled legendary")
		press(KEY_ENTER)
		press(KEY_ESCAPE)
		game.front.open(game.Frontend.Page.ROUTES)
	press(KEY_TAB)
	press(KEY_ENTER)
	game.elapsed = game.Field.RAID_TIME
	game.step(1.0/60)
	check(not game.victory and game.outcome=="Objective missed","No win if objective missed")
