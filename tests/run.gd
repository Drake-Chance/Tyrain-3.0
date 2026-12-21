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
	check(gear.reward(67)==11 and part.level==2 and part.xp==7 and mounted.xp==0,"XP belongs to equipped parts only")
	check(gear.power(part)>power,"Level adds power")
	check(gear.move_item(32,31) and gear.equipped[0]==null,"Unequip")
	check(gear.move_item(31,32) and part.xp==7,"XP persists on re-equip")
	check(not gear.salvage(32) and not gear.upgrade(part),"Protect mounts and check costs")
	check(gear.salvage(3) and gear.scrap==48,"Salvage value")
	check(gear.upgrade(mounted) and mounted.level==2 and gear.scrap==18,"Purchase level")
	gear.add_xp(part,999999)
	check(part.level==10 and part.xp==0 and not gear.upgrade(part),"XP cap")
	while gear.free_slot()>=0:
		gear.collect(gear.roll())
	check(not gear.collect(gear.roll(1,2)) and gear.scrap==54,"Overflow salvage")
	var reward = gear.roll(5,3)
	check(gear.collect(reward) and gear.pending_rewards==[reward] and gear.scrap==54,"Store legendary overflow")
	check(gear.save_game(path),"Write save")
	var saved = Gear.new()
	check(saved.restore(path) and saved.equipped==gear.equipped and saved.cargo==gear.cargo and saved.stats()==gear.stats() and saved.scrap==54,"Load save")
	check(saved.salvage(4) and saved.cargo[4]==reward and saved.pending_rewards.is_empty(),"Deferred delivery on salvage after reload")
	DirAccess.remove_absolute(path)
	# Legacy flight and hangar fixtures exercise all the spare slots. The actual
	# fresh pilot and title path are covered separately in explore_title.gd.
	var kit = Gear.new()
	kit.initial()
	check(kit.save_game(path),"Seed outfitting fixture with the full training kit")
	game = Game.new()
	game.save_path = path
	root.add_child(game)
	game.set_physics_process(false)
	check(game.front.visible and game.front.page==game.Frontend.Page.TITLE,"Title precedes flight")
	press(KEY_ESCAPE)
	check(game.front.page==game.Frontend.Page.QUIT,"Confirm quit")
	press(KEY_ESCAPE)
	mouse(game.front.title_rect(2).get_center(),true)
	mouse(game.front.setting_rect(1).get_center(),true)
	check(game.front.page==game.Frontend.Page.OPTIONS and not game.options.values.mouse,"Mouse opt out")
	var config = preload("res://ui/options.gd").new()
	config.load_settings(game.options.path)
	check(not config.values.mouse,"Persistent flight options")
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	game.front.open(game.Frontend.Page.ROUTES)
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
	check(game.dock and game.ship_ui.visible and not game.following,"Focus loss and menu mouse safety")
	press(KEY_I)
	check(not game.dock and not game.following and game.velocity==Vector2.ZERO,"Resume ignores menu position")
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
		var writes = game.save_count
		var saw_midboss = false
		var saw_beam = false
		var before_boss = 0
		var seen = {}
		for tick in 60*420:
			# Use mouse destinations, with no teleporting, health overrides or timing skips.
			var target = game.nearest(Vector2(game.pilot.x,560))
			if game.tide.active and tick%5==0:
				game.point_ship(Vector2(game.tide.walls.center(game.tide.t),650+sin(game.elapsed*2.3)*105))
			elif target and tick%5==0:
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
		print("Reward updates saved ",game.save_count-writes," times for ",game.kills," kills")
		check(game.save_count-writes<game.kills/2,"Flight batches routine reward saves")
		check(game.outcome=="Sector cleared" and game.wave==7,"Finish boss wave in sector %d"%i)
		check(game.tide.sent==2 and game.tide.evaded==2,"Follow both tides in sector %d"%i)
		var expected = ["dart","weaver","dive","heavy","rail","ace","boss","pod","lancer","guard","bomber","rival","officer"]
		check(before_boss>=180 and saw_midboss and saw_beam and expected.all(func(kind): return seen.has(kind)),"Full encounter sequence in sector %d"%i)
		# Howitzer can fall before launching its first mine. The other officers
		# always arrive with their satellites.
		if i!=1:
			check(seen.has("auxiliary"),"Commander escort in sector %d"%i)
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
	mouse(game.ship_ui.END.get_center(),true)
	press(KEY_ENTER)
	check(game.flying and game.dock and not game.front.visible,"Cancel abort leaves pause active")
	mouse(game.ship_ui.END.get_center(),true)
	press(KEY_RIGHT)
	press(KEY_ENTER)
	check(not game.flying and not game.dock and game.outcome=="Flight ended","Voluntary flight end")
	check(game.gear.records["0"]==record,"Abort preserves prior best")
	mouse((game.SECRET_SHIP if game.gear.maps[game.sector] else game.RETURN_SHIP).get_center(),true)
	press(KEY_ESCAPE)
	check(game.front.visible and game.front.page==game.Frontend.Page.TITLE,"Return to title")
	test_surfaces(path)
	test_foundry(path)
	test_flight_feel()
	test_campaign(path)
	test_profile(path)
	test_support(path)
	test_fleet(path)
	test_loadouts(path)
	test_specials(path)
	test_frontier(path)
	test_controls()
	test_school(path)
	test_ships(path)
	test_music_and_impacts()
	test_relics(path)
	test_storage(path)
	test_bindings()
	test_shipyard(path)
	test_hunts(path)
	test_rivals(path)
	test_logbook(path)
	test_hive(path)
	test_tuning(path)
	test_overrun(path)
	test_convoy(path)
	test_inspection(path)
	test_affixes(path)
	test_charged()
	test_vault(path)
	test_links(path)
	test_specialists(path)
	test_mastery(path)
	test_journal(path)
	test_flagships(path)
	test_orders(path)
	test_thrust(path)
	test_dread(path)
	test_compare(path)
	test_squads(path)
	test_arrival(path)
	test_planets(path)
	test_showcase(path)
	test_gauntlet(path)
	test_salvage(path)
	test_pressure(path)
	test_batteries(path)
	test_sets(path)
	test_meteor(path)
	test_planner(path)
	test_terrain(path)
	test_claws(path)
	test_manual(path)
	test_wyrm(path)
	test_defense(path)
	test_damage(path)
	test_install(path)
	test_vanguard(path)
	test_cutter_clocks()
	test_tides()
	test_switchbacks()
	test_centered_turns(path)
	test_guide(path)
	test_mount_picker(path)
	test_fit_list(path)
	test_owned_parts(path)
	test_fire_preview(path)
	test_local_music(path)
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(path)
	print(checks-failures," of ",checks," checks passed")
	quit(1 if failures else 0)

func click_part(p):
	mouse(p,true)
	mouse(p,false)

func test_local_music(path):
	var score = game.music
	var j = game.front.jukebox
	var bank = score.local
	var original = [bank.folder,bank.portable]
	var base = ProjectSettings.globalize_path("user://tracks-%d"%Time.get_ticks_usec())
	bank.folder = base.path_join("personal")
	bank.portable = base.path_join("portable")
	for directory in [bank.portable,bank.folder]:
		check(DirAccess.make_dir_recursive_absolute(directory)==OK,"Create isolated music directory")
	var local_file = bank.folder.path_join("Updraft.WAV")
	var other_file = bank.portable.path_join("updraft.wav")
	var draft = base.path_join("New idea.wav")
	var broken = bank.folder.path_join("daybreak.ogg")
	var too_short = bank.folder.path_join("siege.wav")
	var invalid = FileAccess.open(broken,FileAccess.WRITE)
	invalid.store_string("Not an audio file. ".repeat(12))
	invalid.close()
	var fixture = AudioStreamWAV.new()
	fixture.format = AudioStreamWAV.FORMAT_16_BITS
	fixture.mix_rate = 16000
	for pair in [[local_file,3],[other_file,4],[draft,6],[too_short,1]]:
		var data = PackedByteArray()
		data.resize(fixture.mix_rate*2*pair[1])
		for sample in range(0,data.size(),2):
			data.encode_s16(sample,roundi(3200*sin(TAU*330*sample/(2.0*fixture.mix_rate))))
		fixture.data = data
		check(fixture.save_to_wav(pair[0])==OK,"Write music fixture")
	var bytes = FileAccess.get_file_as_bytes(draft)
	game.flying = false
	game.dock = true
	game.front.open(game.Frontend.Page.TITLE)
	game.persist()
	var snapshot = FileAccess.get_file_as_bytes(path)
	j.track = 0
	bank.scan()
	check(bank.files.size()==3 and bank.source(1)==local_file,"Match titles case insensitively and prefer personal folder")
	check(bank.stems[13]=="lightsout" and bank.stems.size()==score.TRACKS.size(),"Every track has a portable filename")
	check(not bank.resolve(4) and bank.errors.has(4),"Reject a short sample in a song slot")
	game.get_window().files_dropped.emit(PackedStringArray([draft]))
	check(bank.dropped.is_empty(),"Ignore dropped files outside the jukebox")
	press(KEY_J)
	check(bank.errors.has(0) and score.players[0].stream==score.TRACKS[0],"Malformed music falls back to original")
	press(KEY_RIGHT)
	var player = score.players[1]
	check(player.stream is AudioStreamWAV and score.duration(1)==3,"Use local track duration")
	if player.stream is AudioStreamWAV:
		check(player.stream.loop_end==48000 and player.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"Loop the full WAV")
	mouse(j.LIBRARY.get_center(),true)
	check(j.personal,"Open personal music page")
	mouse(j.REPEAT.get_center(),true)
	check(j.editor.opened and bank.mix.intro(bank,1)==0,"Personal mixes default to a full loop")
	mouse(j.editor.TIMELINE.get_center(),true)
	check(player.stream.loop_begin==24000 and bank.mix.intro(bank,1)==1500,"The midpoint of a three second WAV is frame 24000")
	press(KEY_RIGHT)
	mouse(j.editor.QUIETER.get_center(),true)
	check(player.stream.loop_begin==25600 and bank.mix.trim(bank,1)==-1,"Move loop start by 100ms and reduce only this song")
	j.position = 2.985
	press(KEY_P)
	check(bank.mix.intro(bank,1)==2000,"Allow at least one second to loop")
	press(KEY_HOME)
	check(player.stream.loop_begin==0 and bank.mix.trim(bank,1)==0,"Reset mix defaults")
	press(KEY_ESCAPE)
	check(j.personal and not j.editor.opened,"Back out of editor to the current song")
	press(KEY_SPACE)
	mouse(j.ORIGINAL.get_center(),true)
	check(not j.paused and not bank.enabled(1) and player.stream==score.TRACKS[1],"Switch to built-in track while paused")
	press(KEY_I)
	check(bank.enabled(1) and score.duration(1)==3,"Restore local song")
	game.get_window().files_dropped.emit(PackedStringArray([draft,local_file]))
	check(j.failed and bank.dropped.is_empty(),"Only one song per drop")
	game.get_window().files_dropped.emit(PackedStringArray([draft]))
	check(not j.failed and bank.dropped.get(1)==draft and player.stream.get_length()==6,"Preview a session draft")
	var existing = FileAccess.get_file_as_bytes(local_file)
	press(KEY_K)
	check(j.failed and bank.dropped.has(1) and FileAccess.get_file_as_bytes(local_file)==existing,"Keep never overwrites existing music")
	game.get_window().files_dropped.emit(PackedStringArray([broken]))
	check(j.failed and player.stream.get_length()==6 and bank.source(1)==draft,"A broken drop preserves the draft")
	press(KEY_ESCAPE)
	check(not j.personal and score.preview==1,"Return to grid")
	press(KEY_TAB)
	game.get_window().files_dropped.emit(PackedStringArray([local_file]))
	check(j.fx and not j.personal and bank.source(1)==draft,"Effects cannot replace songs")
	press(KEY_ESCAPE)
	check(FileAccess.get_file_as_bytes(path)==snapshot,"Auditioning music leaves the pilot untouched")
	game.front.hide()
	game.gear = Gear.new()
	game.gear.initial()
	game.sector = 0
	game.launch()
	check(score.current==1 and player.stream.get_length()==6,"Draft follows the pilot into the correct sector")
	game.finish(false)
	game.front.open(game.Frontend.Page.TITLE)
	press(KEY_J)
	press(KEY_C)
	press(KEY_DELETE)
	check(not bank.dropped.has(1) and player.stream.get_length()==3,"Forget draft restores personal file")
	DirAccess.remove_absolute(local_file)
	mouse(j.RESCAN.get_center(),true)
	check(bank.source(1)==other_file and player.stream.get_length()==4,"Rescan falls back to portable file")
	DirAccess.remove_absolute(other_file)
	press(KEY_U)
	check(bank.source(1)=="" and player.stream==score.TRACKS[1],"Removing override restores the score")
	game.get_window().files_dropped.emit(PackedStringArray([draft]))
	press(KEY_L)
	j.position = 1.178
	press(KEY_P)
	var event = InputEventKey.new()
	event.keycode = KEY_RIGHT
	event.pressed = true
	event.shift_pressed = true
	game._input(event)
	event.shift_pressed = false
	event.ctrl_pressed = true
	game._input(event)
	check(bank.mix.intro(bank,1)==1189 and player.stream.loop_begin==19024,"Fine adjustments place the loop at the expected sample")
	for i in 20:
		press(KEY_DOWN)
	check(bank.mix.trim(bank,1)==-18,"Limit local track attenuation")
	for i in 26:
		press(KEY_UP)
	check(bank.mix.trim(bank,1)==6,"Limit local track boost")
	press(KEY_DOWN)
	mouse(j.editor.APPLY.get_center(),true)
	var kept = bank.folder.path_join("updraft.wav")
	check(not j.failed and bank.source(1)==kept and not bank.dropped.has(1),"Keep creates a named personal song")
	check(FileAccess.get_file_as_bytes(kept)==bytes and player.stream.get_length()==6,"Personal song matches the original")
	var next_launch = load("res://world/local_music.gd").new()
	next_launch.folder = bank.folder
	next_launch.setup(score.NAMES)
	var loaded = next_launch.resolve(1)
	check(loaded.get_length()==6,"Kept track is ready for the next launch")
	check(loaded.loop_begin==19024 and next_launch.mix.trim(next_launch,1)==5,"Loop and volume persist with the song")
	press(KEY_HOME)
	press(KEY_S)
	check(not j.failed,"Save an updated mix separately")
	press(KEY_L)
	press(KEY_I)
	check(score.players[1].stream==score.TRACKS[1] and score.song_level(1)==score.gain,"The built-in track is independent")
	var mix_file = bank.mix.location(bank.folder,bank.stems[1])
	var conflict = FileAccess.open(mix_file,FileAccess.WRITE)
	conflict.store_string('{"artist":"other project"}')
	conflict.close()
	press(KEY_I)
	press(KEY_L)
	press(KEY_S)
	check(j.failed and FileAccess.get_file_as_string(mix_file)=='{"artist":"other project"}',"Preserve unrelated files in the mix folder")
	check(FileAccess.get_file_as_bytes(draft)==bytes,"Preview and forget never write to the dropped file")
	press(KEY_J)
	check(not j.editor.opened and game.front.page==game.Frontend.Page.TITLE,"Return to title from the editor")
	for file in [mix_file,mix_file.get_base_dir(),kept,draft,broken,too_short,bank.portable,bank.folder,base]:
		check(DirAccess.remove_absolute(file)==OK,"Remove temporary test file")
	bank.folder = original[0]
	bank.portable = original[1]
	bank.scan()

func test_mount_picker(path):
	var g = Gear.new()
	g.initial()
	game.gear = g
	game.front.hide()
	game.flying = false
	game.dock = true
	game.choose_bay(0)
	game.refit.begin(game)
	game.refresh()
	var picker = game.picker
	var ports = Gear.Loadouts.MOUNTS
	for id in 4:
		g.airframe = id
		game.options.values.reduced_motion = id%2==0
		for n in ports.size():
			var index = ports[n]
			var card = game.slot_rect(index).get_center()
			click_part(card)
			check(game.selected==index and picker.port==index,"Select card %d on airframe %d"%[n,id])
			for side in [-1,1] if game.Hardware.paired(n) else [1]:
				var spot = game.refit.anchor(game,picker.origin(game),n,side)
				check(game.slot_at(spot)==index,"Direct hotspot %d on airframe %d"%[n,id])
				click_part(spot)
				check(game.selected==index and picker.port==index and not game.yard.visible,"Click ship %d on airframe %d"%[n,id])
			check(g.alternatives(index).all(func(address): return picker.matches(g,g.at(address))),"Mark each suitable spare")
	g.airframe = 0
	g.reserve[6] = g.cargo[9].duplicate(true)
	g.reserve[6].locked = true
	game.persist()
	var before = FileAccess.get_file_as_bytes(path)
	click_part(game.slot_rect(32).get_center())
	check(g.alternatives(32)==[0,9,46] and g.alternatives(0).is_empty(),"Only matching spares from both bays")
	press(KEY_PAGEDOWN)
	check(game.selected==0 and picker.port==32 and not game.confirm,"First spare")
	click_part(picker.NEXT.get_center())
	check(game.selected==9 and picker.port==32 and game.bay==0,"Next fit within cargo")
	mouse(game.slot_rect(9).get_center(),true,MOUSE_BUTTON_WHEEL_DOWN)
	check(game.selected==46 and game.bay==1 and picker.port==32,"Wheel across bays")
	press(KEY_PAGEDOWN)
	check(game.selected==0 and game.bay==0,"Wrap back to cargo")
	press(KEY_PAGEUP)
	check(game.selected==46 and game.bay==1,"Wrap back to reserve")
	axis(JOY_AXIS_LEFT_X,.5)
	axis(JOY_AXIS_LEFT_X,0)
	axis(JOY_AXIS_RIGHT_X,.81)
	axis(JOY_AXIS_RIGHT_X,.84)
	check(game.selected==0 and picker.port==32,"One matching spare per right stick flick")
	axis(JOY_AXIS_RIGHT_X,0)
	axis(JOY_AXIS_RIGHT_X,-.87)
	axis(JOY_AXIS_RIGHT_X,0)
	check(game.selected==46 and picker.port==32,"Right stick can go back across bays")
	click_part(game.BAYS[0].get_center())
	check(picker.port==32 and game.selected==32 and game.bay==0,"Bay click keeps the selected mount")
	press(KEY_C)
	check(game.selected==46 and picker.port==32 and game.bay==1,"Key targets matching reserve item")
	press(KEY_X)
	check(game.comparison.copies==g.alternatives(32) and game.comparison.selected==2,"Compare follows the exact reserve copy")
	press(KEY_ESCAPE)
	click_part(picker.CLEAR.get_center())
	check(picker.port<0 and game.selected==46 and before==FileAccess.get_file_as_bytes(path),"Clear and browse without changing inventory")
	var left = g.supports[0]
	var right_wing = g.supports[1]
	var replacement = g.graft(8)
	replacement.level = 10
	g.reserve[17] = replacement
	click_part(game.slot_rect(Gear.SUPPORT+1).get_center())
	click_part(game.slot_rect(57).get_center())
	check(game.fitting_port(replacement)==73 and game.fitting_port(g.cargo[9])==32,"Retain right wing without stealing other types")
	press(KEY_X)
	check(game.comparison.mount==9 and is_same(game.comparison.proposed[9],replacement),"Compare on explicit right wing")
	press(KEY_ESCAPE)
	press(KEY_O)
	check(game.yard.mount==9 and game.yard.sources[game.yard.mode]==57 and game.yard.availability(game.yard.mode)=="Reserve","Shipyard points to chosen spare")
	press(KEY_ESCAPE)
	press(KEY_V)
	check(game.tuning.mount==9,"Tune on chosen wing")
	press(KEY_ESCAPE)
	press(KEY_U)
	check(game.master_panel.mount==9,"Specialize on chosen wing")
	press(KEY_ESCAPE)
	click_part(picker.CLEAR.get_center())
	check(picker.port<0 and game.fitting_port(replacement)==73,"Show all keeps the displayed equip destination")
	press(KEY_E)
	check(is_same(g.supports[1],replacement) and is_same(g.supports[0],left) and is_same(g.reserve[17],right_wing),"Equip on right wing and store exactly its old sidekick")
	click_part(game.slot_rect(73).get_center())
	mouse(game.slot_rect(57).get_center(),true,MOUSE_BUTTON_RIGHT)
	check(is_same(g.supports[1],right_wing) and is_same(g.supports[0],left),"Right click respects right mount")
	var old = g.supports[2]
	g.supports[2] = null
	click_part(game.slot_rect(74).get_center())
	check(picker.port==74 and game.held<0 and not g.alternatives(74),"Empty mount with no matches")
	g.cargo[21] = old
	press(KEY_PAGEDOWN)
	press(KEY_E)
	check(is_same(g.supports[2],old) and g.cargo[21]==null,"Fill empty rear gun across bays")
	var main = g.cargo[0]
	var to_port = game.refit.anchor(game,picker.origin(game),0,1)
	mouse(game.slot_rect(0).get_center(),true)
	mouse(to_port,false)
	check(is_same(g.equipped[0],main),"Drag straight onto a weapon")
	click_part(game.slot_rect(32).get_center())
	click_part(game.slot_rect(1).get_center())
	check(picker.port<0 and game.selected==1,"Selecting unrelated gear releases the previous filter")
	game.front.open(game.Frontend.Page.TITLE)

func test_fit_list(path):
	var g = Gear.new()
	g.initial()
	game.gear = g
	game.flying = false
	game.dock = true
	game.front.hide()
	game.choose_bay(0)
	game.refresh()
	game.refit.begin(game)
	var picker = game.picker
	press(KEY_SPACE)
	check(not picker.listed,"No list without a selected mount")
	for i in 32:
		g.cargo[i] = g.roll(0,i%4,i%6)
		g.reserve[i] = g.cargo[i].duplicate(true)
		g.reserve[i].chip = i%4
		g.reserve[i].level = 1+i%10
	g.reserve[31].locked = true
	g.builds.slots[0] = g.equipped+g.supports
	g.builds.slots[0][0] = g.reserve[31]
	game.persist()
	var snapshot = FileAccess.get_file_as_bytes(path)
	var grid = game.slot_rect(32).get_center()
	click_part(grid)
	click_part(picker.LIST.get_center())
	check(game.selected==0 and picker.listed,"List starts on first matching spare")
	var items = g.alternatives(32)
	var full = game.comparison.totals(g.equipped+g.supports)
	for i in items.size():
		var id = items[i]
		var target = picker.row(i).get_center()
		check(game.slot_at(target)==id and picker.page(items,game.selected)==i/5,"Pointer sees correct row %d"%i)
		click_part(target)
		check(game.selected==id and game.bay==int(id>=40) and picker.listed,"Exact spare in either bay")
		var copy = g.equipped+g.supports
		copy[0] = g.at(id)
		var fitted = game.comparison.totals(copy)
		var changes = picker.delta(game,id)
		for n in 11:
			check(changes[n]==fitted[n]-full[n],"List and full comparison agree on stat %d"%n)
		if i%5==4:
			click_part(picker.NEXT_PAGE.get_center())
	check(game.selected==71 and game.slot_at(picker.row(4).get_center())<0,"Blank row cannot select hidden cargo")
	click_part(game.BULK.get_center())
	check(not game.bulk and game.selected==71,"Hidden salvage button cannot receive clicks")
	press(KEY_X)
	check(game.comparison.visible and game.comparison.selected==63,"Full comparison follows pinned copy")
	press(KEY_ESCAPE)
	check(picker.listed and game.selected==71,"Return to same page")
	press(KEY_DOWN)
	check(game.selected==0,"List wraps across both full bays")
	press(KEY_LEFT)
	check(game.selected==68,"Last partial page by keyboard")
	press(KEY_RIGHT)
	check(game.selected==0,"First page by keyboard")
	press(KEY_UP)
	check(game.selected==71,"Previous spare across bay boundary")
	press(KEY_SPACE)
	check(not picker.listed and game.bay==1 and game.selected==71,"Closing list keeps exact reserve selection")
	axis(JOY_AXIS_LEFT_X,.5)
	axis(JOY_AXIS_LEFT_X,0)
	axis(JOY_AXIS_RIGHT_Y,.9)
	axis(JOY_AXIS_RIGHT_Y,0)
	check(picker.listed and game.selected==71,"Controller opens list without changing selection")
	tap(JOY_BUTTON_B)
	check(not picker.listed and game.browsing_gear(),"Controller returns to grid")
	check(FileAccess.get_file_as_bytes(path)==snapshot,"Browsing 64 rows does not change inventory or save")
	for n in Gear.Loadouts.MOUNTS.size():
		var index = Gear.Loadouts.MOUNTS[n]
		var kind = g.mount_type(index)
		g.cargo.fill(null)
		g.reserve.fill(null)
		var part = g.graft(kind)
		g.reserve[26] = part
		click_part(game.slot_rect(index).get_center())
		press(KEY_SPACE)
		check(picker.listed and game.selected==66 and game.bay==1,"List on each mount %d"%n)
		check(game.fitting_port(part)==index,"List respects physical position %d"%n)
		press(KEY_E)
		check(is_same(g.at(index),part) and not picker.listed,"Fit exact living part %d"%n)
		g.reserve.fill(null)
		click_part(game.slot_rect(index).get_center())
		press(KEY_SPACE)
		check(not picker.listed,"Empty list leaves grid visible")
	game.front.open(game.Frontend.Page.TITLE)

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
		var all_parts = saved.cargo+saved.reserve+saved.pending_rewards
		check(all_parts.any(func(part): return part and part.slot==field.PAYOUT[zone] and part.tier==3 and part.level>=4),"Receive leveled legendary")
		press(KEY_ENTER)
		press(KEY_ESCAPE)
		game.front.open(game.Frontend.Page.ROUTES)
	press(KEY_TAB)
	press(KEY_ENTER)
	game.elapsed = game.Field.RAID_TIME
	game.step(1.0/60)
	check(not game.victory and game.outcome=="Objective missed","No win if objective missed")

func test_foundry(path):
	var inv = Gear.new()
	inv.initial()
	var original = inv.cargo[0]
	var old = {"version":1,"gear":inv.equipped,"cargo":inv.cargo,"scrap":1512,"record":230,
		"records":{"1":{"wins":4,"score":2000}},"maps":[true,false,true]}
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	check(inv.restore(path) and inv.cargo[0]==original and inv.reserve.count(null)==32,"Legacy save gains empty reserve")
	check(inv.maps==[true,false,true] and inv.records["1"].wins==4 and inv.scrap==1512,"Discovery and wins survive migration")
	check(inv.move_item(0,40) and inv.at(40)==original and not inv.move_item(40,34),"Reserve uses mount safety")
	check(inv.move_item(40,32) and inv.at(32)==original,"Equip from reserve")
	inv.at(40).locked = true
	check(not inv.salvage(40),"Pinned reserve cannot be salvaged")
	for i in 9:
		var cost = inv.scrap
		var address = inv.craft(i,1)
		var item = inv.at(address)
		check(address>=0 and item.slot==Gear.RECIPES[i][0] and item.model==Gear.RECIPES[i][1] and inv.scrap==cost-Gear.COST[1],"Blueprint %d"%i)
	var cost = inv.scrap
	check(inv.craft(-1,1)==-1 and inv.craft(4,3)==-1 and inv.scrap==cost,"Reject invalid or unaffordable build")
	check(inv.save_game(path),"Save crafted equipment")
	var clone = Gear.new()
	check(clone.restore(path) and clone.cargo==inv.cargo and clone.reserve==inv.reserve and clone.protected_item(clone.at(40)),"All gun types and pins round trip")
	game.gear = clone
	var common = clone.roll(3,0)
	common.locked = true
	clone.reserve[1] = common
	clone.reserve[2] = clone.roll(3,0)
	clone.reserve[3] = clone.roll(0,1)
	game.change_view()
	press(KEY_C)
	check(game.bay==1 and game.slot_at(game.slot_rect(40).get_center())==40,"Reserve tab input")
	mouse(game.BULK.get_center(),true)
	check(game.bulk and clone.scrap==cost,"Bulk salvage previews first")
	mouse(game.BULK.get_center(),true)
	check(clone.scrap==cost+12 and clone.at(41)==common and clone.at(43)!=null,"Bulk excludes pinned and rare parts")
	mouse(game.SORT_BAY.get_center(),true)
	check(clone.locate(common)==41 and clone.at(43)==null,"Pins first and no empty gaps")
	press(KEY_L)
	check(not clone.protected_item(clone.at(game.selected)),"Unpin from keyboard")
	press(KEY_T)
	check(game.bay==0 and clone.at(game.selected)!=null,"Transfer selects the destination")
	press(KEY_G)
	mouse(game.workshop.entry(4).get_center(),true)
	mouse(game.workshop.tier(2).get_center(),true)
	press(KEY_ENTER)
	check(game.workshop.armed and clone.scrap==cost+12,"Foundry confirms price")
	press(KEY_ESCAPE)
	check(game.workshop.visible and not game.workshop.armed,"Cancel payment")
	press(KEY_ENTER)
	press(KEY_ENTER)
	check(not game.workshop.visible and clone.scrap==cost+12-Gear.COST[2] and clone.at(game.selected).model==4,"Build selects new railgun")
	press(KEY_E)
	check(clone.equipped[0].model==4,"Equip new Sunrail")
	for mode in [3,4,5]:
		clone.equipped[0] = clone.roll(0,1,mode)
		game.launch()
		game.stats[2] = 0
		game.stats[0] = 10
		var a = game.spawn_enemy("heavy",720,630)
		var b = game.spawn_enemy("heavy",720,466)
		var c = game.spawn_enemy("heavy",850,455)
		game.fire()
		check(game.reload>0,"Set cooldown on model %d"%mode)
		if mode==3:
			for tick in 7:
				game.update_shots(1.0/60)
			check(a.hp<a.max and b.hp<b.max and c.hp<c.max and game.arsenal.traces.size()==2,"Arc jumps exactly twice")
		elif mode==4:
			check(a.hp<a.max and b.hp<b.max and c.hp==c.max,"Rail penetrates a column only")
		else:
			check(game.shots.size()==3 and game.shots[1].pos.x!=game.shots[2].pos.x,"Twin escort drones")
		game.finish(false)
	for mode in 3:
		game.launch()
		clone.equipped[1] = clone.roll(1,1,mode)
		game.stats[2] = 0
		game.stats[1] = 20
		game.spawn_enemy("heavy",720,734)
		var neighbor = game.spawn_enemy("heavy",825,712)
		game.arsenal.missiles(game,mode)
		check(game.shots.size()==(2 if mode==1 else 1) and game.missile_timer>0,"Payload pattern %d"%mode)
		for tick in 4:
			game.update_shots(1.0/60)
		check((neighbor.hp<neighbor.max)==(mode==2),"Only Hornet deals splash damage")
		game.finish(false)
	game.change_view()
	var snapshot = FileAccess.get_file_as_bytes(path)
	var prior = game.gear
	var inventory = prior.equipped.duplicate(true)
	press(KEY_G)
	for entry in Gear.RECIPES.size():
		game.workshop.select(entry)
		press(KEY_R)
		check(game.drill.active and not is_same(game.gear,prior) and game.flying,"Enter isolated range")
		var stray_shots = false
		for tick in 240:
			game.step(1.0/60)
			if game.drill.part.slot==1 and game.shots.any(func(b): return not b.guided):
				stray_shots = true
		if game.drill.part.slot==1:
			check(not stray_shots,"Missile trial excludes backup gun damage")
		check(game.drill.damage>0 and game.gear.scrap==0,"Trial %d hits targets without rewards"%entry)
		game.persist()
		if entry==4:
			game.pause_on_blur()
		else:
			press(KEY_ESCAPE)
		check(game.dock and game.workshop.visible and is_same(game.gear,prior) and game.gear.equipped==inventory,"Return to unchanged profile")
	check(snapshot==FileAccess.get_file_as_bytes(path),"No range changes saved")
	press(KEY_ESCAPE)
	press(KEY_ENTER)
	press(KEY_I)
	press(KEY_G)
	press(KEY_R)
	check(game.flying and not game.drill.active and game.ship_ui.visible and game.ship_ui.page=="craft","Cannot overwrite flight with a trial")
	press(KEY_I)

func test_flight_feel():
	game.options.values = game.options.DEFAULTS.duplicate()
	game.gear = Gear.new()
	game.gear.initial()
	game.sector = 1
	game.launch()
	check(game.music.current==2 and game.music.gain>0,"Flight music follows sector")
	check(game.music.TRACKS.all(func(track): return track.loop and track.get_length()>39),"Looping music loaded")
	check(game.sounds.size()==58 and game.sounds.has("centered") and game.sounds.values().all(func(s): return s.stream and s.stream.get_length()>0),"Playable effects bank")
	check(game.volume("twin")<game.volume("blast") and game.volume("blast")<game.volume("alarm"),"Combat mix priorities")
	game.set_option("music",false)
	check(game.music.gain==0 and not game.muted,"Music can be silenced separately")
	game.set_option("music",true)
	game.muted = true
	game.set_music()
	check(game.music.gain==0,"Master mute overrides score")
	game.start_wave(7)
	check(game.music.current==4,"Flagship cue")
	game.launch()
	var dt = 1.0/60
	for side in [-1,1]:
		game.point_ship(Vector2(720+685*side,600))
		for i in 12:
			game.steer(dt,Vector2.ZERO,false)
		check(is_equal_approx(game.bank,float(side)),"Roll follows actual lateral movement")
		check(game.muzzle(0,-34).x==game.pilot.x,"Nose holds heading at full roll")
		game.shots.clear()
		game.arsenal.shoot(game,1)
		var a = game.shots[0]
		var b = game.shots[1]
		check(a.v.x==0 and b.v.x==0 and a.pos.y==b.pos.y and is_equal_approx(b.pos.x-a.pos.x,2*48*game.flight_fx.SCALE*cos(PI*6/21)),"Twin barrels roll without turning")
		game.options.values.reduced_motion = true
		check(game.muzzle(-12,-14,3.6).x==game.pilot.x-12,"Reduced motion holds neutral pose")
		game.options.values.reduced_motion = false
		for i in 140:
			game.steer(dt,Vector2.ZERO,false)
		check(game.pilot==game.destination and game.bank==0,"Roll recovers at cursor")
		for i in 40:
			game.steer(dt,Vector2.RIGHT*side,false)
		check(game.bank==0,"Ship at wall levels itself")
	game.release_controls()
	game.point_ship(Vector2(game.pilot.x,340))
	game.steer(dt,Vector2.ZERO,false)
	check(game.bank==0,"Vertical flight stays level")
	game.shots.clear()
	var heavy = game.spawn_enemy("heavy",200,286)
	game.fan(heavy,3,0,320,.22,10)
	check(game.shots.map(func(b): return b.fx)==["flak","torpedo","flak"],"Heavy fires mixed ordnance")
	var shell = game.shots[1]
	check(shell.v.length()<shell.speed,"Torpedo has a launch phase")
	for i in 40:
		game.advance_round(shell,dt)
	check(is_equal_approx(shell.v.length(),320.0*game.Challenge.SPEED[game.difficulty]) and shell.tail.size()==8,"Torpedo reaches cruise and has bounded wake")
	game.shoot(heavy.pos,Vector2.DOWN*240,10,true,false,"seeker")
	var seeker = game.shots.back()
	game.advance_round(seeker,.1)
	check(is_equal_approx(Vector2.DOWN.angle_to(seeker.v),-.076),"Hostile seeker obeys turn limit")
	for i in 52:
		game.advance_round(seeker,dt)
	var heading = seeker.v.normalized()
	game.pilot = Vector2(90,710)
	game.advance_round(seeker,.2)
	check(heading.is_equal_approx(seeker.v.normalized()),"Seeker loses lock")
	game.shoot(Vector2(720,560),Vector2.UP*620,35,false,true,"rocket")
	var missile = game.shots.back()
	game.advance_round(missile,.05)
	check(missile.v.x==0 and missile.v.length()>310,"Friendly rocket clears the rail before steering")
	game.advance_round(missile,dt)
	check(is_equal_approx(Vector2.UP.angle_to(missile.v),-13.0*dt),"Rocket changes course gradually")
	missile.age = 5.1
	game.update_shots(dt)
	check(not game.shots.has(missile),"Round lifespan is bounded")
	game.finish(false)
	check(game.music.current==0,"Debrief returns to menu score")

func test_campaign(path):
	seed(719)
	game.gear = Gear.new()
	game.gear.initial()
	game.gear.move_item(0,32)
	game.options.values.auto_fire = true
	game.muted = true
	game.change_view()
	press(KEY_ESCAPE)
	game.front.open(game.Frontend.Page.STORY)
	check(game.front.page==game.Frontend.Page.STORY and game.front.selection==0,"Open first chapter")
	press(KEY_3)
	press(KEY_ENTER)
	press(KEY_I)
	check(game.front.visible and not game.flying,"Locked chapters reject launch and outfitting")
	press(KEY_1)
	press(KEY_I)
	check(game.pending_story and not game.pending_secret and game.dock,"Story outfitting")
	press(KEY_G)
	press(KEY_R)
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	check(game.pending_story and not game.drill.active,"Range preserves story selection")
	var saved = Gear.new()
	for i in 3:
		var id = "story-"+str(i)
		press(KEY_ENTER)
		check(game.story.active and game.flying and game.sector==i and game.record_id()==id,"Chapter %d launches"%i)
		var seen = []
		var radio = false
		for tick in 60*450:
			if not game.flying:
				break
			var story = game.story
			if story.operation!="" and story.operation not in seen:
				seen.append(story.operation)
				check(game.music.current==5+story.phase and game.field.planes.back().campaign,"Objective has its own music and terrain")
			if game.wave==7 and story.hold>0:
				radio = true
			if tick%5==0:
				var target = game.nearest(Vector2(game.pilot.x,560))
				if story.operation in ["sabotage","sweep","escort"]:
					var hazards = game.enemies.filter(func(e): return e.kind in ["mine","node"] and e.pos.y>86)
					if hazards.size()>0:
						target = hazards[0]
				if not story.pods.is_empty() and story.pods[0].y>342:
					game.point_ship(story.pods[0]+Vector2.DOWN*41)
				elif target:
					var lane = target.pos.x
					if target.elite:
						lane += cos(target.age*(.68+i*.13))*120
					for beam in game.beams:
						if absf(lane-beam.x)<75:
							lane += -105 if lane>720 else 105
					game.point_ship(Vector2(lane,650+sin(game.elapsed*2.3)*105))
			if game.shots.filter(func(b): return b.bad).size()>=8:
				game.pulse()
			game.step(1.0/60)
		print("Chapter ",i+1," / ",game.outcome," / ",seen," / ",int(game.elapsed),"s / ",game.story.medals," medals / ",game.hull," hull")
		check(game.victory and game.elapsed>255 and seen==game.Story.TASKS[i] and radio,"Two operations and a finale")
		check(game.story.achieved==3,"Both chapter objectives achievable")
		check(saved.restore(path) and saved.badges[i]==3 and saved.records[id].wins==1 and not saved.records.has(str(i)),"Isolated chapter record")
		press(KEY_ENTER)
		check(game.front.page==game.Frontend.Page.STORY and game.front.selection==mini(2,i+1),"Next chapter selected")
	check(game.Story.unlocked(game.gear)==3,"Campaign completed")
	press(KEY_1)
	press(KEY_ENTER)
	game.start_wave(2)
	game.story.begin_operation(game)
	game.story.finish_operation(game)
	check(game.music.current==1,"Sector score resumes after rescue")
	check(game.story.medals==0 and game.wave==3,"Missed rescue allows progress")
	game.start_wave(4)
	game.story.begin_operation(game)
	for i in 5:
		var mine = game.spawn_enemy("mine")
		mine.pos = game.story.ferry
		mine.pursuit = true
		game.story.immunity = 0
		game.move_enemy(mine,.01)
	game.story.finish_operation(game)
	check(game.story.integrity==0 and game.story.medals==0 and game.wave==5,"Diverted ferry denies escort medal")
	game.finish(false)
	check(saved.restore(path) and saved.badges==[3,3,3],"Replay loss preserves medals")
	game.change_view()
	press(KEY_I)
	press(KEY_2)
	press(KEY_ENTER)
	check(not game.story.active and game.record_id()=="1","Switch from story to free flight")
	game.finish(false)

func test_profile(path):
	var original = FileAccess.get_file_as_bytes(path)
	var data = JSON.parse_string(original.get_string_from_utf8())
	var legacy = path+".v2"
	data.erase("badges")
	data.version = 2
	data.scrap = 7739
	var file = FileAccess.open(legacy,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	game.save_path = path+".v7"
	var pilot = game.save_path
	game.gear = Gear.new()
	game.load_profile([legacy,path],true)
	check(game.gear.scrap==7739 and game.gear.badges==[0,0,0],"V2 pilot preferred and badges initialized")
	check(original==FileAccess.get_file_as_bytes(path) and JSON.parse_string(FileAccess.get_file_as_string(legacy)).version==2,"Legacy saves untouched")
	check(FileAccess.get_file_as_bytes(pilot)==FileAccess.get_file_as_bytes(pilot+".bak"),"First v7 session protected")
	game.gear.scrap = 8501
	game.gear.badges[1] = 3
	game.persist()
	game.gear = Gear.new()
	game.load_profile([legacy],true)
	check(game.gear.scrap==8501 and game.gear.badges[1]==3,"Current profile takes priority")
	file = FileAccess.open(pilot,FileAccess.WRITE)
	file.store_string("{")
	file.close()
	game.gear = Gear.new()
	game.load_profile([legacy],true)
	check(game.gear.scrap==8501 and game.gear.badges[1]==3 and game.toast.contains("backup"),"Restore last good session after corruption")
	var check_save = Gear.new()
	check(check_save.restore(pilot) and check_save.badges[1]==3,"Restored progress saved to current path")
	for item in DirAccess.get_files_at("user://"):
		if item.begins_with(pilot.get_file()+".corrupt-"):
			check(FileAccess.get_file_as_string("user://"+item)=="{","Corrupt file preserved")
			DirAccess.remove_absolute("user://"+item)
	for item in [pilot,pilot+".bak",legacy]:
		DirAccess.remove_absolute(item)
	game.save_path = path

func test_support(path):
	var inventory = Gear.new()
	inventory.initial()
	var left = Gear.SUPPORT
	var right = left+1
	var rear = left+2
	check(inventory.supports.size()==3 and inventory.at(left).model==0 and inventory.at(right).model==1 and inventory.at(rear).slot==9,"Starter sidekicks and rear turret")
	check(inventory.move_item(left,right) and inventory.at(left).model==1,"Swap both wings")
	check(not inventory.move_item(rear,right) and not inventory.move_item(left,32) and not inventory.move_item(0,left),"Mount type safety")
	check(inventory.move_item(left,41) and inventory.destination(inventory.at(41))==left,"First empty wing")
	check(inventory.move_item(41,left) and not inventory.salvage(left) and not inventory.salvage(rear),"Mounted weapons protected")
	inventory.scrap = 6*Gear.COST[3]
	for i in range(9,15):
		var part = inventory.at(inventory.craft(i,3))
		check(part and part.slot==Gear.RECIPES[i][0] and part.model==Gear.RECIPES[i][1],"Craft support gear %d"%i)
	inventory.reward(68)
	inventory.at(left).locked = true
	check(inventory.scrap==0 and inventory.craft(14,3)==-1,"Six legendary builds consume exactly six recipe costs")
	check(inventory.save_game(path),"V6 profile written")
	var copy = Gear.new()
	check(copy.restore(path) and copy.supports==inventory.supports and copy.at(left).level==2 and copy.at(left).locked,"V6 mounts, XP and pins round trip")
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	data.supports[0] = data.supports[2]
	var broken = FileAccess.open(path,FileAccess.WRITE)
	broken.store_string(JSON.stringify(data))
	broken.close()
	check(not copy.restore(path) and copy.supports==inventory.supports,"Reject a rear gun saved to the wing")
	data.erase("supports")
	data.cargo.fill(null)
	data.version = 3
	data.badges = [3,1,2]
	var legacy = FileAccess.open(path,FileAccess.WRITE)
	legacy.store_string(JSON.stringify(data))
	legacy.close()
	check(copy.restore(path) and copy.badges==[3,1,2] and copy.at(right).model==1,"V3 story medals and new starter kit")
	while copy.free_slot()>=0:
		copy.collect(copy.roll(2,1))
	var deferred = copy.roll(8,3,2)
	copy.add_xp(deferred,260)
	copy.collect(deferred)
	check(copy.save_game(path) and inventory.restore(path) and inventory.pending_rewards==[deferred],"Full bays retain wing reward")
	check(inventory.salvage(41) and inventory.at(41)==deferred and inventory.pending_rewards.is_empty(),"Delivery into first free reserve slot")
	game.gear = Gear.new()
	game.gear.initial()
	game.gear.scrap = 2700
	game.gear.cargo[1] = game.gear.roll(8,3,2)
	game.front.hide()
	game.dock = true
	game.choose_bay(0)
	game.refresh()
	for i in range(left,rear+1):
		check(game.slot_at(game.slot_rect(i).get_center())==i,"Mount is clickable")
	mouse(game.slot_rect(1).get_center(),true)
	mouse(game.slot_rect(right).get_center(),false)
	check(game.gear.at(right).model==2 and game.gear.at(1).model==1,"Drag to right wing")
	press(KEY_E)
	check(not game.gear.at(right),"Unequip wing")
	mouse(game.slot_rect(1).get_center(),true,MOUSE_BUTTON_RIGHT)
	check(game.gear.at(right) and game.gear.at(right).model==1,"Equip to free right wing")
	game.launch()
	press(KEY_Z)
	press(KEY_Z)
	check(game.shots.size()==7 and game.support.charge==[0.0,1.0],"Comet discharges once")
	game.shield = 0
	mouse(game.support.COMMANDS[1].get_center(),true)
	check(game.shield>30 and game.support.charge[1]==0,"Mender restores shields on click")
	game.support.tick(game,1.0,false)
	check(game.support.charge[0]>0 and game.support.charge[0]<1,"Wing recharge")
	press(KEY_I)
	var fraction = game.support.charge[0]
	press(KEY_Z)
	game.swap(left,right)
	press(KEY_I)
	check(game.support.charge[0]==fraction,"Refit and pause preserve charge")
	press(KEY_V)
	game.shots.clear()
	game.support.tick(game,.1,true)
	check(game.support.backward and game.shots.size()==2 and game.shots[0].v.y>0,"Aft streams")
	mouse(Vector2(456,280),true,MOUSE_BUTTON_MIDDLE)
	check(not game.support.backward,"Middle button switches to tracking")
	game.gear.supports = [null,null,game.gear.roll(9,2,2)]
	game.shots.clear()
	game.support.cooldown.fill(0)
	game.support.command(game,2)
	game.support.tick(game,.1,true)
	check(game.shots.size()==1 and game.shots[0].fx=="spore" and game.shots[0].drifting,"Rear mine launched")
	var mine = game.shots[0]
	game.advance_round(mine,.5)
	check(mine.v.length()<50,"Mine decelerates")
	game.finish(false)
	game.change_view()
	press(KEY_G)
	game.workshop.select(0)
	press(KEY_TAB)
	check(game.workshop.recipe==9 and game.workshop.entries().size()==6,"Foundry support page")
	press(KEY_TAB)
	game.workshop.select(2)
	var disk = FileAccess.get_file_as_bytes(path)
	press(KEY_R)
	for i in 4:
		press(KEY_1+i)
		game.fire()
		check(game.drill.part.level==1+i*3 and game.shots.size()==5+2*i,"Scatter evolution level %d"%(1+3*i))
	mouse(game.drill.tier_button(0).get_center(),true)
	check(game.drill.part.level==1 and game.shots.is_empty() and game.drill.damage==0,"Reset range by mouse")
	press(KEY_ESCAPE)
	for recipe in 9:
		game.workshop.select(recipe)
		press(KEY_R)
		press(KEY_4)
		if recipe<6:
			game.fire()
			check(game.shots.size()==[3,4,11,1,0,5][recipe],"Evolved primary %d"%recipe)
			if recipe==3:
				check(game.shots.front().jumps==5,"Maximum arc depth")
			if recipe==4:
				check(game.arsenal.traces.size()==3,"Triple rail")
		else:
			game.arsenal.missiles(game,recipe-6)
			check(game.shots.size()==[4,5,1][recipe-6],"Evolved launcher %d"%recipe)
			if recipe==8:
				check(game.shots[0].radius==275,"Hornet blast growth")
		press(KEY_ESCAPE)
	check(disk==FileAccess.get_file_as_bytes(path),"Evolution tests leave save untouched")

func test_fleet(path):
	game.workshop.hide()
	game.gear = Gear.new()
	game.gear.initial()
	game.sector = 0
	game.pending_secret = false
	game.pending_story = false
	game.set_option("difficulty",1)
	game.front.open(game.Frontend.Page.ROUTES)
	press(KEY_H)
	var config = preload("res://ui/options.gd").new()
	config.load_settings(game.options.path)
	check(game.difficulty==2 and config.values.difficulty==2,"Veteran selection persists")
	game.front.open(game.Frontend.Page.STORY)
	mouse(game.front.LEVEL.get_center(),true)
	check(game.difficulty==3,"Ace by mouse")
	game.front.hide()
	mouse(game.DIFFICULTY.get_center(),true)
	check(game.difficulty==0,"Wrap to Cadet in outfitting")
	game.launch()
	check(game.record_id()=="cadet-0","Cadet record key")
	var shield = game.shield
	game.damage(10)
	check(is_equal_approx(game.shield,shield-6.0),"Cadet incoming damage")
	game.shoot(Vector2.ZERO,Vector2.DOWN*100,10,true)
	check(is_equal_approx(game.shots.back().v.length(),80.0),"Cadet shot speed")
	press(KEY_H)
	game.set_option("difficulty",2)
	check(game.difficulty==0,"Lock difficulty in flight")
	press(KEY_I)
	mouse(game.DIFFICULTY.get_center(),true)
	press(KEY_H)
	check(game.difficulty==0,"Pause cannot switch difficulty")
	press(KEY_I)
	game.finish(false)
	game.set_option("difficulty",2)
	game.launch()
	for i in 10:
		game.destroy(game.spawn_enemy("dart"))
	check(game.earned_xp==39,"Veteran bonus XP rounds across the full flight")
	game.start_wave(2)
	game.fleet.encounter(game)
	check(game.fleet.approach>1 and game.enemies.is_empty(),"Rear approach is telegraphed")
	game.fleet.tick(game,2.0)
	check(game.enemies.size()==2 and game.enemies.front().pos.y>900 and not game.nearest(game.pilot),"Both fighters start below the field")
	var fighter = game.enemies.front()
	game.move_enemy(fighter,1.0)
	check(fighter.pos.y<game.pilot.y and game.nearest(game.pilot)==fighter,"Rear fighter enters target range")
	game.move_enemy(fighter,4.0)
	check(not game.enemies.has(fighter),"Rear fighter leaves the map")
	game.enemies.clear()
	game.shots.clear()
	var bomber = game.spawn_enemy("bomber",420,334)
	bomber.cd = 0
	game.move_enemy(bomber,.01)
	check(game.shots.size()==3 and game.shots.all(func(b): return b.fx=="torpedo" and b.bad),"Bombers launch three torpedoes")
	var drone = game.spawn_enemy("guard",380,312)
	var hp = bomber.hp
	game.strike(bomber,100.0)
	check(bomber.hp==hp-36 and drone.flash>0,"Guard absorbs damage")
	game.strike(drone,999)
	game.strike(bomber,100.0)
	check(bomber.hp==hp-136,"Destroying guard removes protection")
	game.finish(false)
	game.pending_story = true
	game.launch()
	game.start_wave(7)
	var boss = game.enemies.front()
	var pod = game.fleet.stations.front()
	var right = game.fleet.stations.back()
	check(game.enemies.size()==3 and is_same(pod.host,boss) and boss.stations==2,"Linked stations spawn with the flagship")
	var health = boss.hp
	game.strike(boss,100)
	check(boss.hp==health-64,"Two weapons protect the core")
	boss.pos = Vector2(720,220)
	pod.pos = Vector2(580,222)
	pod.cd = 0
	game.move_enemy(pod,.02)
	check(game.shots.size()==5 and game.shots[0].fx=="flak" and game.shots[0].pos.distance_to(pod.pos)>39,"Cannon fires from the muzzle")
	game.warning_beam(pod,320)
	game.warning_beam(right,510)
	game.strike(pod,9999)
	game.strike(boss,100)
	check(boss.hp==health-146 and boss.stations==1 and game.beams.size()==1 and is_same(game.beams[0].owner,right),"A weapon takes its beam and armor bonus offline")
	game.strike(right,9999)
	game.strike(boss,100)
	check(boss.hp==health-246 and boss.stations==0 and game.beams.is_empty(),"Exposed core takes full damage")
	game.hull = 0
	game.strike(boss,99999)
	check(game.fleet.ending and game.flying and game.hull>0 and game.shots.is_empty(),"Final hit wins a trade and clears threats")
	game.damage(999)
	press(KEY_I)
	game.pause_on_blur()
	check(game.flying and not game.dock and game.hull==1,"Finale cannot be interrupted")
	for i in 138:
		if game.flying:
			game.step(1.0/60)
	check(game.victory and game.outcome=="Chapter cleared" and not game.fleet.ending and game.fleet.explosions==11,"Flagship destruction completes chapter")
	var pay = game.gear.scrap
	game.finish(true)
	check(game.gear.scrap==pay and game.gear.records["veteran-story-0"].wins==1,"Single finale payout")
	var saved = Gear.new()
	check(saved.restore(path) and game.Story.unlocked(saved)==1 and saved.records.has("cadet-0") and saved.records.has("veteran-0"),"Shared unlocks with separate records on disk")
	game.set_option("difficulty",1)
	game.launch()
	check(game.fleet.stations.is_empty() and game.record_id()=="0","Relaunch clears linked weapons and preserves original keys")
	game.finish(false)

func test_loadouts(path):
	var inv = Gear.new()
	inv.initial()
	inv.scrap = 3000
	var fits = inv.builds
	check(not fits.install(inv,32,1) and fits.stock==[1,1,1,1],"No chips before level four")
	inv.reward(250)
	var prior = inv.stats()
	check(fits.install(inv,32,1) and fits.stock[1]==0 and inv.scrap==3000,"First free socket")
	check(not fits.install(inv,32,1) and not fits.install(inv,0,2),"No duplicate or stored chip purchase")
	check(fits.install(inv,33,1) and inv.scrap==2890,"Build a second chip")
	check(fits.install(inv,34,1) and inv.stats()[5]==prior[5]+24 and inv.stats()[4]==prior[4]+18,"Three-chip stat bonus")
	check(fits.install(inv,34,2) and fits.stock[1]==1 and fits.stock[2]==0 and inv.stats()[5]==prior[5],"Changing chip returns previous one")
	check(fits.install(inv,34,-1) and fits.stock[2]==1,"Removal returns stock")
	inv.scrap = 0
	fits.install(inv,34,1)
	check(not fits.install(inv,35,1) and not inv.at(35).has("chip"),"No scrap, no purchase")
	fits.assign(inv,0)
	var main = inv.at(32)
	var left = inv.at(72)
	var right = inv.at(73)
	inv.move_item(72,73)
	inv.move_item(32,0)
	inv.move_item(0,53)
	fits.assign(inv,1)
	check(not inv.salvage(53) and fits.holds(main),"Saved chip part protected after transfer")
	var duplicate = main.duplicate(true)
	inv.put(0,duplicate)
	inv.sort_bay(0)
	inv.sort_bay(1)
	check(not fits.holds(duplicate) and fits.holds(main),"Equal rolls have separate ownership")
	check(fits.recall(inv,0) and is_same(inv.at(32),main) and is_same(inv.at(72),left) and is_same(inv.at(73),right),"Recall exact gear and swap sidekicks after sort")
	inv.reward(360)
	check(fits.recall(inv,1) and is_same(inv.at(72),right) and fits.slots[0][0].level==main.level,"Saved ships share actual levels")
	check(inv.save_game(path),"Save three ship slots")
	var saved = Gear.new()
	check(saved.restore(path) and saved.builds.stock==fits.stock and saved.builds.current(saved,1),"Saved positions survive reload")
	check(saved.builds.recall(saved,0) and saved.at(32)==main and saved.stats()==inv.stats_for(fits.slots[0]),"Recall from loaded cargo")
	check(saved.builds.recall(saved,1) and saved.builds.current(saved,1),"Shared gear remains in both builds")
	var info = JSON.parse_string(FileAccess.get_file_as_string(path))
	var file = FileAccess.open(path,FileAccess.WRITE)
	info.loadouts.slots[0][9] = info.loadouts.slots[0][8]
	file.store_string(JSON.stringify(info))
	file.close()
	check(not saved.restore(path) and saved.builds.current(saved,1),"Duplicate references cannot duplicate a wing")
	info.loadouts.slots[0] = []
	info.gear[1].chip = 8
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(info))
	file.close()
	check(not saved.restore(path),"Reject impossible chip indices")
	var empty = Gear.new()
	empty.initial()
	empty.move_item(37,30)
	empty.builds.assign(empty,0)
	empty.move_item(30,37)
	empty.builds.assign(empty,1)
	while empty.free_slot()>=0:
		empty.collect(empty.roll())
	var kit = empty.equipped.duplicate(true)
	var bay = empty.cargo.duplicate(true)
	check(not empty.builds.recall(empty,0) and empty.equipped==kit and empty.cargo==bay,"No space for displaced gear leaves full bays intact")
	var original = empty.at(32)
	empty.move_item(0,32)
	check(empty.builds.recall(empty,1) and is_same(empty.at(32),original) and empty.free_slot()<0,"Swap through full bays")
	empty.move_item(0,32)
	empty.equipped[0].tier = 0
	empty.builds.assign(empty,2)
	var protected_gun = empty.equipped[0]
	empty.move_item(0,32)
	empty.recycle(0,true)
	check(is_same(empty.at(0),protected_gun) and not empty.salvage(0),"Stored common gear survives bulk salvage")
	empty.builds.slots[2] = []
	check(empty.salvage(0),"Clearing the last reference releases salvage protection")
	game.gear = Gear.new()
	game.gear.initial()
	game.gear.scrap = 1000
	game.gear.reward(260)
	game.change_view()
	game.selected = 32
	game.front.hide()
	game.front.open(game.Frontend.Page.GUIDEBOOK)
	press(KEY_TAB)
	check(game.front.selection==1,"Equipment manual by keyboard")
	mouse(game.front.manual_tab(2).get_center(),true)
	check(game.front.selection==2,"Tactics manual by mouse")
	game.front.hide()
	press(KEY_K)
	check(game.loadout.visible and game.loadout.page==0,"Open chip sockets from outfitting")
	press(KEY_2)
	press(KEY_ENTER)
	check(game.gear.at(32).chip==1,"Fit by keyboard")
	mouse(game.loadout.part_row(1).get_center(),true)
	mouse(game.loadout.card(1).get_center(),true)
	mouse(game.loadout.ACTION.get_center(),true)
	check(game.loadout.armed=="buy" and game.gear.scrap==1000,"Confirm before charging scrap")
	press(KEY_ESCAPE)
	check(not game.loadout.armed and game.loadout.visible,"Esc cancels purchase")
	press(KEY_ENTER)
	press(KEY_ENTER)
	check(game.gear.scrap==890 and game.gear.at(33).chip==1,"Confirmed buy")
	press(KEY_R)
	check(game.gear.builds.stock[1]==1 and not game.gear.at(33).has("chip"),"Remove by keyboard")
	press(KEY_TAB)
	press(KEY_3)
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	check(not game.loadout.visible and game.gear.builds.current(game.gear,2),"Save a ship from keyboard")
	game.toggle_item(0)
	mouse(game.BUILDS.get_center(),true)
	mouse(game.loadout.PAGES[1].get_center(),true)
	mouse(game.loadout.profile(2).get_center(),true)
	mouse(game.loadout.ACTION.get_center(),true)
	check(game.gear.builds.current(game.gear,2) and saved.restore(path) and saved.builds.current(saved,2),"Recall by mouse saves the ship")
	press(KEY_DELETE)
	press(KEY_ESCAPE)
	check(not game.gear.builds.slots[2].is_empty(),"Cancel clear")
	press(KEY_DELETE)
	press(KEY_DELETE)
	check(game.gear.builds.slots[2].is_empty(),"Clear saved ship keeps items")
	press(KEY_ESCAPE)

func test_specials(path):
	for kind in 4:
		game.gear = Gear.new()
		game.gear.initial()
		game.gear.reward(280)
		game.gear.scrap = 900
		var builds = game.gear.builds
		for i in 6:
			builds.install(game.gear,32+i,kind)
		game.launch()
		check(game.special.kind==kind and game.special.cooldown==0,"Set %d activates with six chips"%kind)
		game.hull -= 50
		var old_hull = game.hull
		if kind%2==0:
			press(KEY_E)
		else:
			mouse(game.special.ACTION.get_center(),true)
		check(game.special.active==kind and game.special.cooldown>0,"Trigger special %d"%kind)
		game.special.tick(game,.01)
		var previous = game.special.cooldown
		press(KEY_E)
		check(game.special.cooldown==previous,"Special %d cannot repeat"%kind)
		match kind:
			0:
				for i in 4:
					game.special.tick(game,.61)
				check(game.shots.size()==25 and game.shots.all(func(b): return b.guided),"Five guided barrages")
			1:
				game.shoot(game.pilot+Vector2.UP*50,Vector2.DOWN*250,19,true,false,"seeker")
				game.update_shots(.01)
				check(not game.shots[0].bad and game.shots[0].v.y<0 and game.hull==old_hull,"Mirror turns enemy shot around")
			2:
				var a = game.spawn_enemy("heavy",300,287)
				var b = game.spawn_enemy("heavy",970,300)
				game.special.tick(game,.71)
				check(a.hp<a.max and b.hp<b.max and game.arsenal.traces.size()==2,"Lightning reaches both ships")
			3:
				game.drops.append({"pos":Vector2(130,300),"power":"boost"})
				game.step(.016)
				check(game.hull==old_hull+40 and game.drops[0].pos.x>130,"Recovery pulls remote loot and heals")
		press(KEY_I)
		game.gear.builds.install(game.gear,32,-1)
		game.update_gear()
		press(KEY_I)
		check(game.special.kind<0 and game.special.active<0 and game.special.cooldown>0,"Set %d unequipped without free recharge"%kind)
		game.finish(false)
	game.launch()
	var writes = game.save_count
	game.destroy(game.spawn_enemy("dart"))
	check(game.save_count==writes and game.save_due>0,"Ordinary kill queues rewards")
	game.save_tick(4.1)
	check(game.save_count==writes+1 and game.save_due<0,"Deferred checkpoint commits once")
	game.start_wave(7)
	var chips = game.gear.builds.stock.duplicate()
	game.destroy(game.fleet.stations.front())
	var loaded = Gear.new()
	check(loaded.restore(path) and loaded.builds.stock[game.sector]==chips[game.sector]+1,"Destroying a pod banks a chip immediately")
	game.finish(false)

func test_frontier(path):
	var f = game.frontier
	var chart = game.front.chart
	var saved = Gear.new()
	seed(714)
	game.gear = Gear.new()
	game.gear.initial()
	game.options.values.mouse = true
	game.options.values.auto_fire = true
	game.options.values.difficulty = 1
	game.front.open(game.Frontend.Page.CHART)
	check(game.front.page==game.Frontend.Page.CHART and game.front.selection==0 and chart.spheres[0].visible,"First arrival at chart")
	mouse(chart.POINTS[3],true)
	press(KEY_ENTER)
	press(KEY_I)
	check(game.front.selection==3 and game.front.visible and not game.flying,"Locked chart stops both launch and refit")
	press(KEY_H)
	check(game.difficulty==2,"Chart difficulty switch")
	press(KEY_1)
	press(KEY_I)
	check(f.pending==0 and game.dock and not game.front.visible,"Outfitting on Iona")
	press(KEY_G)
	press(KEY_R)
	check(game.drill.active and f.active<0 and not game.story.active,"No planet in weapon trial")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	check(f.pending==0 and not game.drill.active,"Trial restores itinerary")
	press(KEY_ENTER)
	check(game.flying and f.active==0 and game.record_id()=="veteran-frontier-0","Launch on Veteran")
	for i in f.GOAL[0]+2:
		f.count(game)
	check(game.chips_earned==[f.PAYOUT[0]] and saved.restore(path) and saved.builds.stock[1]==2,"Exactly one bonus immediately banked")
	game.finish(false)
	press(KEY_ENTER)
	check(game.front.visible and game.front.selection==0 and not f.unlocked(game.gear,1),"Bonus survives defeat, progression requires a clear")
	var test_profile = Gear.new()
	test_profile.records["cadet-frontier-0"] = {"wins":1}
	test_profile.records["ace-frontier-2"] = {"wins":1}
	check(f.unlocked(test_profile,1) and f.unlocked(test_profile,3),"Nacre branch opens final destination across settings")
	game.options.values.difficulty = 1
	for n in 4:
		seed(305)
		press(KEY_1+n)
		press(KEY_ENTER)
		check(f.active==n and game.flying and not game.story.active and not game.secret and f.score==0 and not f.earned,"Launch fresh planet %d"%n)
		check(game.music.current==game.music.FRONTIER+n and game.field.planes.all(func(plane):return plane.planet==n),"Dedicated artwork and score %d"%n)
		fly_planet(n)
		print("Chart ",n+1," / ",game.outcome," / ",int(game.elapsed)," s / ",f.score," targets / ",game.debrief)
		check(game.victory and game.elapsed>140 and game.elapsed<300,"Planet %d full flight"%n)
		check(f.earned and f.score>=f.GOAL[n] and game.chips_earned.has(f.PAYOUT[n]),"Optional bonus %d"%n)
		check(saved.restore(path) and saved.records.get(f.record(n),{}).get("wins")==1,"Persist record for "+f.NAMES[n])
		press(KEY_ENTER)
		check(game.front.visible and game.front.page==game.Frontend.Page.CHART,"Return to chart")
		if n==0:
			check(f.unlocked(saved,1) and f.unlocked(saved,2) and not f.unlocked(saved,3),"Both branching destinations available")
		elif n==1:
			check(f.unlocked(saved,3),"Red Mesa also unlocks final destination")
	press(KEY_4)
	press(KEY_ENTER)
	var engine = game.spawn_enemy("engine",720,400)
	var nose = engine.pos+Vector2.DOWN*63
	check(f.hit_train(engine,nose,0) and not f.hit_train(engine,nose+Vector2(47,0),0),"Capsule collision for train")
	var shot = {"pos":nose,"v":Vector2.UP}
	check(f.blocked(engine,shot) and not f.blocked(engine,{"pos":nose,"v":Vector2.RIGHT}),"Front armor allows flanking fire")
	engine.age = 2
	check(not f.blocked(engine,shot),"Engine shield cycles off")
	var boss = game.spawn_enemy("boss")
	for amount in [0,3,7]:
		f.score = amount
		f.earned = amount>=f.GOAL[3]
		game.beams.clear()
		boss.cycle = 2
		f.boss_attack(game,boss)
		check(game.beams.size()==(7 if amount==0 else 5 if amount==3 else 3),"Destroyed coils weaken Sundown at %d"%amount)
	game.finish(false)
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	check(not chart.spheres[0].visible,"Planet sprites hidden outside chart")
	game.front.open(game.Frontend.Page.ROUTES)
	press(KEY_1)
	press(KEY_ENTER)
	check(game.flying and f.active<0 and f.pending<0 and game.record_id()=="0","Leave planet selection for standard flight")
	game.finish(false)

func fly_planet(n):
	for tick in 60*360:
		if not game.flying:
			break
		if tick%6==0:
			var target = game.nearest(game.pilot)
			for e in game.enemies+game.field.targets:
				if e.kind==game.frontier.TYPES[n] and e.pos.y>=80 and e.pos.y<780:
					target = e
					break
			if target:
				var x = target.pos.x
				if target.get("elite",false):
					x += cos(target.age*(.68+game.sector*.13))*110
				for beam in game.beams:
					if absf(x-beam.x)<64:
						x += 90 if x<720 else -90
				game.point_ship(Vector2(x,700+sin(game.elapsed*2.2)*96))
			if game.shots.filter(func(b):return b.bad).size()>7:
				game.pulse()
			if game.shield<22:
				game.support.command(game,1)
		game.step(1.0/60)

func pad_button(id,down=true):
	var event = InputEventJoypadButton.new()
	event.device = 2
	event.button_index = id
	event.pressed = down
	game._input(event)

func tap(id):
	pad_button(id)
	pad_button(id,false)

func axis(id,value):
	var event = InputEventJoypadMotion.new()
	event.device = 2
	event.axis = id
	event.axis_value = value
	game._input(event)

func test_controls():
	var control = game.controls
	game.gear = Gear.new()
	game.gear.initial()
	game.gear.scrap = 500
	game.options.values = game.options.DEFAULTS.duplicate()
	game.choose_bay(0)
	game.front.open(game.Frontend.Page.TITLE)
	press(KEY_F1)
	check(control.guide and control.section==control.EXPLORE,"Title controls default to Explore")
	press(KEY_RIGHT)
	check(control.guide and control.section==0 and game.front.selection==0,"Guide intercepts input")
	tap(JOY_BUTTON_BACK)
	check(not control.guide and control.pad,"View returns to menu")
	axis(JOY_AXIS_LEFT_Y,.71)
	axis(JOY_AXIS_LEFT_Y,.53)
	check(game.front.selection==1,"Analog menu flick and hysteresis")
	control._process(.35)
	check(game.front.selection==2,"Hold to repeat")
	axis(JOY_AXIS_LEFT_Y,0)
	tap(JOY_BUTTON_DPAD_UP)
	tap(JOY_BUTTON_A)
	check(game.front.page==game.front.Page.GUIDEBOOK and game.front.selection==game.front.EXPLORE_TAB,"Open Explore guide by pad")
	tap(JOY_BUTTON_B)
	game.front.open(game.Frontend.Page.ROUTES)
	tap(JOY_BUTTON_X)
	check(game.dock and not game.front.visible,"Enter hangar by pad from route briefing")
	for bay in 2:
		var found = {32:true}
		for step in 20:
			for id in found.keys():
				for key in control.ARROWS:
					found[control.next_slot(id,bay,key)] = true
		check(found.size()==43 and found.has(bay*40+31) and found.has(74) and not found.has((1-bay)*40),"Reach every mount and bay %d slot"%bay)
	press(KEY_LEFT)
	check(game.selected==36 and not control.pad,"Navigate from cargo to right mounts")
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_LEFT)
	check(game.selected==74,"Reach rear turret")
	press(KEY_C)
	press(KEY_C)
	tap(JOY_BUTTON_Y)
	check(game.gear.at(0).level==2 and game.gear.scrap==470,"Upgrade with pad")
	tap(JOY_BUTTON_X)
	tap(JOY_BUTTON_RIGHT_STICK)
	check(not game.confirm and game.gear.protected_item(game.gear.at(0)),"Pin protects controller salvage")
	axis(JOY_AXIS_TRIGGER_RIGHT,.85)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	check(game.bay==1 and game.selected==40,"Transfer with trigger")
	tap(JOY_BUTTON_A)
	check(game.selected==32 and game.gear.equipped[0].level==2,"Equip from reserve")
	axis(JOY_AXIS_TRIGGER_LEFT,.86)
	axis(JOY_AXIS_TRIGGER_LEFT,0)
	check(game.bay==0,"Change bays with trigger")
	tap(JOY_BUTTON_RIGHT_STICK)
	check(game.confirm,"Salvage waits for confirmation")
	tap(JOY_BUTTON_DPAD_RIGHT)
	check(not game.confirm,"Navigation disarms salvage")
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	tap(JOY_BUTTON_Y)
	check(game.loadout.visible and game.loadout.page==1,"Controller builds tab")
	tap(JOY_BUTTON_B)
	tap(JOY_BUTTON_LEFT_SHOULDER)
	tap(JOY_BUTTON_X)
	tap(JOY_BUTTON_DPAD_RIGHT)
	check(game.drill.active and game.drill.part.level==10,"Controller level 10 range")
	tap(JOY_BUTTON_START)
	tap(JOY_BUTTON_B)
	tap(JOY_BUTTON_START)
	check(game.flying and not game.drill.active and not game.dock,"Launch via Start")
	game.point_ship(Vector2(860,625))
	axis(JOY_AXIS_LEFT_X,.08)
	game.step(.016)
	check(game.following,"Controller drift does not cancel mouse steering")
	axis(JOY_AXIS_LEFT_X,.60)
	game.step(.016)
	check(not game.following and is_equal_approx(control.direction().x,.5),"Stick half speed after radial dead zone")
	axis(JOY_AXIS_LEFT_Y,1.0)
	check(is_equal_approx(control.direction().length(),1),"Diagonal speed cap")
	tap(JOY_BUTTON_B)
	game.step(.016)
	check(game.dash>0 and not control.dash_requested,"One dash per press")
	tap(JOY_BUTTON_X)
	check(game.pulse_charge==0,"X clears threats")
	tap(JOY_BUTTON_RIGHT_STICK)
	check(game.support.backward,"Thumbstick switches turret")
	var elapsed = game.elapsed
	tap(JOY_BUTTON_BACK)
	game._physics_process(.2)
	check(control.guide and game.elapsed==elapsed,"Guide pauses combat clock")
	tap(JOY_BUTTON_B)
	pad_button(JOY_BUTTON_A)
	check(control.firing(),"Controller trigger held")
	control.connection(2,false)
	check(game.dock and not control.firing() and control.direction()==Vector2.ZERO,"Disconnect clears inputs and pauses")
	tap(JOY_BUTTON_START)
	check(game.front.visible and game.front.page==game.Frontend.Page.ABORT,"End flight still requires confirmation")
	tap(JOY_BUTTON_DPAD_RIGHT)
	tap(JOY_BUTTON_A)
	check(not game.flying,"Confirm return with controller")
	game.set_option("stick_deadzone",8)
	game.set_option("low_flash",true)
	var saved = preload("res://ui/options.gd").new()
	saved.load_settings(game.options.path)
	check(saved.values.stick_deadzone==8 and saved.values.low_flash,"Persist comfort settings")

func test_school(path):
	var school = game.school
	var pilot = game.gear
	game.front.open(game.Frontend.Page.TITLE)
	game.persist()
	var original = FileAccess.get_file_as_string(path)
	school.begin(game)
	check(school.active and game.gear!=pilot and game.flying,"Training loaner ship")
	game.gear.scrap += 42
	game.damage(5000)
	check(game.hull==game.stats[5],"Training cannot kill a new pilot")
	game.persist()
	game.pause_on_blur()
	check(school.active and game.dock and FileAccess.get_file_as_string(path)==original,"Focus loss and window saves never write loaner gear")
	press(KEY_ESCAPE)
	check(not school.active and game.gear==pilot and game.front.visible,"Leave school safely")
	var scrap = pilot.scrap
	for trial in 2:
		school.begin(game)
		var seen = []
		var missiles = false
		for tick in 60*110:
			if not school.active:
				break
			if school.stage not in seen:
				seen.append(school.stage)
			if tick%5==0 and school.age>=1.84 and school.delay<=0:
				match school.stage:
					0,1:
						game.point_ship(school.GATES[school.gate])
						if school.stage==1 and not school.boosted:
							tap(JOY_BUTTON_B)
					2:
						if not game.field.targets.is_empty():
							game.point_ship(Vector2(game.field.targets.front().pos.x,776))
					3: press(KEY_Q)
					4: press(KEY_Z)
					5:
						var target = game.nearest(game.pilot)
						if target:
							game.point_ship(Vector2(target.pos.x,705))
			game.step(1.0/60)
			if school.stage==4 and school.delay>0 and game.shots.any(func(s): return s.guided):
				missiles = true
		print("Breakwater course ",trial+1," / ",seen," / ",int(school.elapsed)," s / ",game.kills-school.kills," interceptions")
		check(school.report and seen==[0,1,2,3,4,5] and missiles,"Six training lessons with live command salvo")
		check(game.gear==pilot and game.gear.scrap==scrap+90 and school.issued==(trial==0),"One certification award across replays")
		var saved = Gear.new()
		check(saved.restore(path) and saved.records.get("school",{}).get("wins")==trial+1 and saved.equipped==pilot.equipped,"Personal ship restored after school")
		tap(JOY_BUTTON_B if trial==0 else JOY_BUTTON_A)
		check(not school.report and game.front.visible==(trial==0) and game.ship_ui.visible==(trial==1),"School report returns to title or the shared Ship screen")
		if trial==1:
			tap(JOY_BUTTON_B)
			check(game.front.visible and not game.ship_ui.visible,"Leaving Ship from school goes to title")
		if school.active:
			school.stop(game,false)
			return

func test_ships(path):
	var frames = game.Hull
	var menu = game.loadout
	game.gear = Gear.new()
	game.gear.initial()
	game.front.hide()
	game.dock = true
	game.sector = 0
	game.options.values = game.options.DEFAULTS.duplicate()
	var gear = game.gear
	var base = gear.stats()
	var equipment = gear.equipped.duplicate(true)
	game.refresh()
	game.persist()
	var before = FileAccess.get_file_as_string(path)
	press(KEY_P)
	check(menu.visible and menu.page==2 and menu.hull==0,"Open airframes directly")
	for i in 4:
		mouse(menu.model_rect(i).get_center(),true)
		press(KEY_ENTER)
		check(gear.airframe==0 and menu.hull==i,"No locked model access %d"%i)
		press(KEY_R)
		check(game.drill.active and game.gear!=gear and game.gear.airframe==i and game.gear.equipped==equipment,"Test flight uses a copy of mounted parts")
		for j in 160:
			game.step(1.0/60)
		check(game.drill.damage>0 and game.following==false,"Firing range hits with model %d"%i)
		press(KEY_ESCAPE)
		check(menu.visible and menu.page==2 and menu.hull==i and game.gear==gear and FileAccess.get_file_as_string(path)==before,"Return from preview %d"%i)
	press(KEY_ESCAPE)
	press(KEY_ENTER)
	game.finish(true)
	check(game.unlocked_ship==1 and frames.unlocked(gear,1) and not frames.unlocked(gear,2),"Rift victory unlocks Shrike")
	press(KEY_ENTER)
	mouse(game.SHIP_SELECT.get_center(),true)
	press(KEY_2)
	mouse(menu.ACTION.get_center(),true)
	check(gear.airframe==1 and game.stats[5]==base[5]-28 and game.stats[6]==base[6]+78 and game.dash_seconds==1.5,"Shrike stats and quick dash")
	check(frames.hit(0,Vector2(16,0),17) and not frames.hit(1,Vector2(16,0),17) and frames.hit(2,Vector2(19,0),17),"Airframe width changes collision")
	press(KEY_TAB)
	check(menu.page==3,"Rival cores follow airframes")
	press(KEY_TAB)
	press(KEY_TAB)
	press(KEY_1)
	press(KEY_ENTER)
	check(gear.builds.frames[0]==1 and gear.builds.current(gear,0),"Loadout saves ship")
	gear.records["ace-secret-0"] = {"score":8765,"wins":1}
	gear.records["cadet-frontier-3"] = {"score":1234,"wins":1}
	press(KEY_TAB)
	press(KEY_3)
	press(KEY_ENTER)
	check(gear.airframe==2 and game.stats[5]==base[5]+62 and not gear.builds.current(gear,0),"Secret unlocks Bastille at any difficulty")
	press(KEY_ESCAPE)
	press(KEY_ENTER)
	for i in 3:
		game.shots.clear()
		game.arsenal.missiles(game,0)
		check(game.shots.size()==(3 if i==2 else 1),"Bastille missile salvo %d"%i)
	press(KEY_I)
	press(KEY_P)
	press(KEY_1)
	press(KEY_ENTER)
	check(gear.airframe==2 and not game.ship_ui.success and game.ship_ui.status.contains("gate flight"),"A saved loadout cannot change ships in flight")
	mouse(game.ship_ui.builds.slot(game.ship_ui.builds.FRAME,3).get_center(),true)
	press(KEY_ENTER)
	press(KEY_F2)
	check(gear.airframe==2 and not game.drill.active,"No preview or ship switch during flight")
	press(KEY_ESCAPE)
	game.finish(false)
	press(KEY_ENTER)
	press(KEY_P)
	press(KEY_4)
	press(KEY_ENTER)
	check(gear.airframe==3 and game.stats[7]==base[7]+70 and game.pulse_cost==8,"Boneyard unlocks Oriel")
	press(KEY_ESCAPE)
	press(KEY_ENTER)
	game.pulse()
	for i in 8:
		game.destroy(game.spawn_enemy("dart"))
	check(game.pulse_charge==8,"Oriel fills its pulse after eight kills")
	game.finish(false)
	press(KEY_ENTER)
	var saved = Gear.new()
	check(saved.restore(path) and saved.airframe==3 and saved.builds.frames[0]==1,"Ship and loadout round trip")
	check(saved.builds.recall(saved,0) and saved.airframe==1,"Recall saved ship")
	var old = JSON.parse_string(FileAccess.get_file_as_string(path))
	old.version = 5
	old.erase("airframe")
	old.loadouts.erase("frames")
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	check(saved.restore(path) and saved.airframe==0 and saved.builds.frames==[0,0,0] and saved.builds.current(saved,0),"V5 builds default to Kestrel")
	old.version = 6
	old.airframe = 9
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	check(not saved.restore(path) and saved.airframe==0,"Reject malformed airframe before changing inventory")
	old.airframe = 1
	old.loadouts.frames = [0.1,2,3]
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	check(not saved.restore(path) and saved.airframe==0,"Reject malformed loadout frame")
	game.persist()

func test_music_and_impacts():
	game.front.open(game.Frontend.Page.TITLE)
	var music = game.music
	var j = game.front.jukebox
	var total = music.TRACKS.size()
	check(total==16 and music.BPM.size()==total and music.PLACES.size()==total and music.NAMES.size()==total,"Each song has an index, tempo and placement")
	var bars = {0:32,1:56,2:40,3:48,4:48,7:40,8:48,9:40,10:48}
	for track in bars:
		var expected = bars[track]*240.0/music.BPM[track]
		check(absf(music.TRACKS[track].get_length()-expected)<.025,"Jukebox tempo matches the MIDI bars and audio length for "+music.NAMES[track])
	check(AudioServer.get_bus_effect_count(0)>0 and AudioServer.get_bus_effect(0,0) is AudioEffectHardLimiter,"Peak limiter on master bus")
	var old_save = FileAccess.get_file_as_string(game.save_path)
	press(KEY_J)
	check(game.front.page==game.Frontend.Page.JUKEBOX and music.preview==0,"J opens jukebox")
	press(KEY_LEFT)
	check(music.current==total-1 and j.track==total-1,"Wrap back to last track")
	press(KEY_SPACE)
	check(j.paused,"Pause selected track")
	press(KEY_R)
	check(not j.paused and j.position==0.0,"Restart paused track")
	press(KEY_L)
	check(j.repeat,"Switch to repeat")
	for i in total:
		mouse(j.region(i).get_center(),true)
		check(music.current==i and music.preview==i and j.track==i,"Play track %d from grid"%i)
	press(KEY_M)
	check(game.muted and music.gain==0 and music.current==total-1,"Mute preserves selection")
	press(KEY_M)
	mouse(j.SWITCH.get_center(),true)
	check(j.fx and music.preview==-2 and music.current==-1,"Isolate effects")
	for i in music.EFFECTS.size():
		check(j.region(i).end.y<j.TRANSPORT.position.y,"All effect buttons clear transport controls")
		mouse(j.region(i).get_center(),true)
		check(j.effect==i and game.sounds.has(music.EFFECTS.keys()[i]),"Audition effect %d"%i)
	press(KEY_RIGHT)
	check(j.effect==0,"Wrap effects")
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	tap(JOY_BUTTON_DPAD_RIGHT)
	check(not j.fx and music.current==0,"Controller track selection")
	tap(JOY_BUTTON_B)
	check(music.preview==-1 and music.current==0 and game.front.page==game.Frontend.Page.TITLE,"Leave jukebox")
	mouse(game.front.title_rect(3).get_center(),true)
	press(KEY_TAB)
	press(KEY_ESCAPE)
	check(music.current==0 and FileAccess.get_file_as_string(game.save_path)==old_save,"Listening does not modify the pilot")
	game.front.hide()
	for i in 3:
		game.gear.maps[i] = true
		game.pending_secret = true
		game.sector = i
		game.launch()
		check(music.current==music.RAIDS+i and music.TRACKS[music.current].get_length()>game.Field.RAID_TIME,"Original music lasts the raid %d"%i)
		game.finish(false)
	game.launch()
	var vfx = game.impacts
	game.damage(3,Vector2.LEFT)
	check(vfx.contact=="shield" and is_equal_approx(absf(vfx.angle),PI),"Directional shield impact")
	game.damage(500,Vector2.RIGHT)
	check(vfx.contact=="shield","Immunity preserves incoming direction")
	game.immune = 0.0
	game.damage(game.shield+1)
	check(game.shield==0 and vfx.contact=="fracture","Depletion and armor hits separated")
	game.immune = 0
	game.damage(1)
	check(vfx.contact=="hit","Unshielded damage cue")
	var site = {"kind":"fuel","pos":Vector2(133,144)}
	vfx.detonate(site.pos,81,site,true)
	var first = vfx.burns.front()
	check(vfx.burns.size()==4 and vfx.burns[1].age<0,"Fuel secondaries have separate ignition times")
	site.pos += Vector2(0,38)
	vfx.tick(game,.11)
	check(vfx.center(first)==site.pos and vfx.burns[1].age>0 and vfx.burns[2].age<0,"Secondary blasts stay attached to a moving structure")
	var kills = game.kills
	for i in 180:
		vfx.detonate(Vector2.ZERO,100,null,true)
		vfx.impact(Vector2.ZERO,Vector2.UP,false)
	check(vfx.burns.size()==vfx.MAX_BURSTS and vfx.marks.size()==vfx.MAX_MARKS,"Effects pool is bounded")
	vfx.tick(game,1.4)
	check(vfx.burns.is_empty() and vfx.marks.is_empty() and game.kills==kills,"Cosmetic events expire without extra damage")
	game.finish(false)

func test_relics(path):
	var library = Gear.Relics
	game.gear = Gear.new()
	var inv = game.gear
	inv.initial()
	game.refresh()
	game.front.hide()
	game.dock = true
	game.sector = 0
	game.options.values = game.options.DEFAULTS.duplicate()
	game.persist()
	inv.scrap = 2*library.PRICE
	check(inv.reproduce(0)==-1 and inv.reproduce(12)==-1,"No purchases before the win")
	press(KEY_G)
	mouse(game.workshop.trophies.GROUP.get_center(),true)
	var page = game.workshop.trophies
	check(page.active and page.selection==0,"Relics tab")
	press(KEY_UP)
	press(KEY_ENTER)
	check(page.selection==9 and not game.workshop.armed,"Wrap to locked shield recipe")
	press(KEY_TAB)
	check(game.workshop.recipe==0 and not page.active,"Foundry tabs cycle")
	press(KEY_ESCAPE)
	for i in 10:
		game.sector = i if i<3 else i-7 if i>=7 else 0
		if i in range(3,7):
			game.frontier.pending = i-3
		elif i>=7:
			inv.maps[game.sector] = true
			game.pending_secret = true
		game.launch()
		game.finish(true)
		var address = library.best(inv,i)
		var part = inv.at(address)
		check(address>=0 and is_same(part,game.prize) and part.relic==i and part.slot==library.SLOTS[i] and part.model==library.MODELS[i],"Route %d rewards exact named item"%i)
		check(library.access(inv,i) and inv.protected_item(part) and not inv.salvage(address),"First copy protected %d"%i)
		check(part.level==(4 if i>=7 else 1) and part.mods.size()==2 and part.tier==3,"Legendary power and bonuses %d"%i)
		for stage in 3:
			check(library.value(i,stage)<library.value(i,stage+1),"Relic %d milestone %d raises power"%[i,stage+1])
	var saved = Gear.new()
	check(saved.restore(path) and saved.cargo==inv.cargo,"Every relic round trips")
	check(not library.valid({"relic":2.5}) and not library.valid({"relic":25}),"No fractional or invalid relic IDs")
	var bad = game.prize.duplicate(true)
	bad.relic = 3
	check(not library.valid(bad),"Cannot attach White Keel to a shield")
	var early = Gear.new()
	early.initial()
	early.records = {"ace-story-1":{"wins":2}}
	check(library.access(early,1) and not library.access(early,2),"Earlier story achievements count on all difficulties")
	game.dock = true
	game.selected = library.best(inv,2)
	press(KEY_J)
	check(page.active and page.selection==2 and page.earned.count(true)==10,"J inspects the selected relic and its unlocks")
	var scrap = inv.scrap
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	check(inv.scrap==scrap and not game.workshop.armed and game.workshop.visible,"Rebuild cancellation")
	press(KEY_ENTER)
	press(KEY_ENTER)
	var copy = inv.at(game.selected)
	check(inv.scrap==scrap-library.PRICE and copy.relic==2 and not inv.protected_item(copy) and copy.level==1,"Purchase duplicate without altering original")
	press(KEY_J)
	press(KEY_R)
	check(not game.workshop.visible and inv.at(game.selected).relic==2 and inv.protected_item(inv.at(game.selected)),"Locate original item by name")
	for i in 10:
		var item = inv.at(library.best(inv,i))
		inv.add_xp(item,99999)
		check(inv.move_item(inv.locate(item),inv.destination(item)),"Equip relic %d"%i)
	game.sector = 0
	game.launch()
	game.steer(1.0/60,Vector2.LEFT,true)
	check(game.shots.size()==6 and game.shots.all(func(s):return s.guided),"Crosswind releases six rockets")
	game.shots.clear()
	game.arsenal.missiles(game,2)
	var bomb = game.shots.front()
	game.shots.clear()
	var e = game.spawn_enemy("heavy",700,433)
	game.arsenal.impact(game,bomb,e)
	check(game.shots.size()==12 and game.shots.all(func(s): return s.fx=="buck"),"Caldera fragments")
	game.shots.clear()
	game.support.charge.fill(0.0)
	game.stats[2] = 100
	e.hp = 9999
	for i in 5:
		game.shoot(e.pos,Vector2.UP*14,1.0)
		game.update_shots(.016)
	check(is_equal_approx(game.support.charge[1],.17) and is_equal_approx(game.support.charge[0],.17),"Crown Glass critical counter")
	game.immune = 0
	game.shield = 0
	game.damage(9999)
	check(game.hull==ceilf(game.stats[5]*.30) and game.immune==2.0 and game.relics.rescued,"White Keel catches first lethal blow")
	var duplicate = inv.relic(3)
	inv.equipped[5] = duplicate
	game.refresh()
	game.immune = 0
	game.damage(9999)
	check(game.hull<=0,"Swapping to a second Keel cannot grant another rescue")
	game.launch()
	game.support.command(game,2)
	game.support.command(game,2)
	check(game.shots.size()==11,"Switchback shares switch cooldown")
	game.relics.tick(3.2)
	game.support.command(game,2)
	check(game.shots.size()==22,"Switchback rear volley recharges")
	game.shield = 0
	game.support.command(game,0)
	check(game.shield==30,"Firefly volley restores shield")
	game.pulse_charge = 0
	game.take_drop({"item":inv.roll(2,0)})
	check(game.pulse_charge==5,"Far Field pickup recharges pulse")
	game.shots.clear()
	for i in 4:
		game.fire()
	var arcs = game.shots.filter(func(s):return s.fx=="arc")
	check(arcs.size()==1 and arcs[0].jumps==5,"Undertow fourth volley arc")
	for i in 10:
		game.destroy(game.spawn_enemy("dart"))
	check(game.chain==10 and game.overdrive==5,"Mantle grants overdrive")
	game.shots.clear()
	game.shoot(game.pilot+Vector2(100,0),Vector2.UP,1,true)
	game.shoot(game.pilot+Vector2(360,0),Vector2.UP,1,true)
	game.shoot(game.pilot+Vector2(60,0),Vector2.UP,1,false)
	game.shield = 1
	game.damage(12)
	check(game.shots.size()==2 and game.relics.veil==224 and game.relics.discharge>0,"Night Veil removes only nearby hostile rounds")
	game.finish(false)
	check(not game.prize,"Defeat gives no relic")
	while inv.free_slot()>=0:
		inv.collect(inv.roll())
	scrap = inv.scrap
	check(inv.reproduce(1)==-1 and inv.scrap==scrap,"Full hold blocks purchases")
	game.launch()
	game.finish(true)
	check(library.awaiting(inv,0) and saved.restore(path) and library.awaiting(saved,0),"Overflow relic held until a slot opens")
	game.persist()

func test_storage(path):
	var gear = Gear.new()
	gear.initial()
	game.gear = gear
	game.refresh()
	game.front.hide()
	game.dock = true
	game.choose_bay(0)
	var modal = game.storage
	gear.cargo.fill(null)
	gear.reserve.fill(null)
	var saved = gear.equipped[0]
	gear.builds.assign(gear,0)
	gear.move_item(32,0)
	gear.cargo[1] = gear.relic(2)
	gear.cargo[2] = gear.roll(1,1)
	gear.cargo[3] = gear.roll(1,2)
	gear.cargo[4] = gear.roll(2,1)
	gear.cargo[4].locked = true
	gear.cargo[5] = gear.roll(2,0)
	gear.add_xp(gear.cargo[5],80)
	gear.reserve[0] = gear.roll(1,0)
	gear.reserve[1] = gear.roll(2,2)
	gear.add_xp(gear.reserve[1],300)
	gear.reserve[1].chip = 1
	game.persist()
	var before = FileAccess.get_file_as_string(path)
	mouse(game.STORAGE.get_center(),true)
	check(modal.visible and modal.display.size()==8,"Manage both bays")
	press(KEY_G)
	check(modal.marked.size()==2 and modal.total()==36 and modal.marked.has(2) and modal.marked.has(40),"Quick selection excludes pins, leveled, legendary, chip and saved parts")
	press(KEY_DELETE)
	press(KEY_ESCAPE)
	check(modal.visible and not modal.confirm and before==FileAccess.get_file_as_string(path),"Cancel without writing")
	press(KEY_X)
	press(KEY_TAB)
	press(KEY_TAB)
	check(modal.mount==1 and modal.display.size()==3 and modal.marked.is_empty(),"Mount filter")
	mouse(modal.cell(modal.display.find(3)).get_center(),true,MOUSE_BUTTON_RIGHT)
	check(modal.marked.has(3),"Mark epic manually")
	press(KEY_C)
	press(KEY_G)
	check(modal.display==[40] and modal.marked.size()==2 and modal.total()==48,"Filter preserves exact selection")
	press(KEY_DELETE)
	press(KEY_RIGHT)
	check(not modal.confirm,"Changing focus cancels confirmation")
	press(KEY_DELETE)
	press(KEY_DELETE)
	check(gear.scrap==48 and not gear.at(3) and not gear.at(40) and is_same(gear.at(0),saved) and modal.display.is_empty(),"Salvage just the two marked parts")
	var replay = Gear.new()
	check(replay.restore(path) and replay.scrap==48 and replay.builds.holds(replay.at(0)),"Preserve saved references across cleanup and load")
	press(KEY_ESCAPE)
	tap(JOY_BUTTON_LEFT_SHOULDER)
	tap(JOY_BUTTON_LEFT_SHOULDER)
	check(modal.visible and not game.workshop.visible,"Controller shortcut from Foundry")
	tap(JOY_BUTTON_Y)
	tap(JOY_BUTTON_START)
	tap(JOY_BUTTON_B)
	check(modal.marked.size()==1 and not modal.confirm,"Controller previews and cancels")
	gear.cargo[2].locked = true
	press(KEY_DELETE)
	press(KEY_DELETE)
	check(gear.scrap==48 and gear.at(2) and modal.marked.is_empty(),"Recheck protections before spending")
	mouse(modal.cell(modal.display.find(41)).get_center(),true)
	tap(JOY_BUTTON_X)
	check(not modal.visible and game.bay==1 and game.selected==41,"Inspect across bays")
	game.choose_bay(0)
	game.selected = 1
	mouse(game.RELIC_TAB.get_center(),true)
	check(game.workshop.visible and game.workshop.trophies.selection==2,"Relic card opens description")
	press(KEY_ESCAPE)
	press(KEY_R)
	for id in [0,1,2,41]:
		mouse(modal.cell(modal.display.find(id)).get_center(),true,MOUSE_BUTTON_RIGHT)
	check(modal.marked.is_empty(),"Manual marks respect protections")
	press(KEY_R)
	while gear.free_slot()>=0:
		gear.collect(gear.roll(6,0))
	var pending = gear.relic(0)
	gear.collect(pending)
	press(KEY_R)
	check(modal.display.size()==64,"All 64 cells reachable")
	press(KEY_G)
	press(KEY_DELETE)
	press(KEY_DELETE)
	check(gear.locate(pending)>=0 and gear.pending_rewards.is_empty() and gear.at(5).level==2,"Deliver pending relic after full batch")
	press(KEY_ESCAPE)

func test_bindings():
	game.front.open(game.Frontend.Page.OPTIONS)
	var keys = game.keys
	var opt = game.options
	var before = FileAccess.get_file_as_bytes(game.save_path)
	mouse(keys.EDIT.get_center(),true)
	check(keys.active and keys.codes==keys.DEFAULT,"Key editor from Settings")
	check(not keys.restore([1,2]) and not keys.restore("wrong"),"Reject malformed binding list")
	var duplicate = keys.DEFAULT.duplicate()
	duplicate[2] = KEY_A
	check(not keys.restore(duplicate) and keys.codes==keys.DEFAULT,"Reject duplicate key config as a unit")
	mouse(keys.cell(6).get_center(),true)
	var old_mute = game.muted
	press(KEY_M)
	check(game.muted==old_mute and keys.capturing and keys.name(6)=="Q","Capture rejects reserved global controls")
	press(KEY_ESCAPE)
	check(keys.active and not keys.capturing,"Cancel capture")
	press(KEY_ENTER)
	press(KEY_Z)
	check(keys.name(6)=="Z" and keys.name(7)=="Q","Swap occupied pulse and wing keys")
	press(KEY_DOWN)
	press(KEY_ENTER)
	press(KEY_L)
	check(keys.name(7)=="L" and keys.name(6)=="Z","Set dedicated wing key")
	for pair in [[0,KEY_T],[1,KEY_G],[2,KEY_Y],[3,KEY_H],[4,KEY_5],[5,KEY_CTRL],[8,KEY_J],[9,KEY_N],[10,KEY_U]]:
		mouse(keys.cell(pair[0]).get_center(),true)
		press(pair[1])
	check(keys.movement()=="T G Y H" and keys.guide(1).ends_with("5") and keys.manual(3).ends_with("Z"),"Guide and manual follow movement, fire and pulse")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	check(not keys.active and game.front.page==game.Frontend.Page.TITLE,"Back twice to title")
	game.set_option("low_flash",true)
	var profile = preload("res://ui/options.gd").new()
	profile.load_settings(opt.path)
	check(profile.bindings.codes==keys.codes and profile.values.low_flash,"Settings preserve customized keys")
	check(before==FileAccess.get_file_as_bytes(game.save_path),"Settings never edit pilot")
	game.gear = Gear.new()
	game.gear.initial()
	game.sector = 0
	game.front.hide()
	game.launch()
	press(KEY_Q)
	check(game.pulse_charge==game.pulse_cost,"Unbound old pulse key is inactive")
	press(KEY_Z)
	check(game.pulse_charge==0 and game.support.charge[0]==1,"Z maps to pulse only")
	press(KEY_L)
	check(game.support.charge[0]==0.0,"Custom command key")
	press(KEY_N)
	check(game.support.backward and not game.front.visible,"Custom rear aim does not open chart")
	tap(JOY_BUTTON_RIGHT_STICK)
	check(not game.support.backward,"Controller commands stay independent")
	press(KEY_I)
	check(game.dock,"Pause is always available")
	press(KEY_E)
	check(game.dock,"Keyboard action remaps do not affect menus")
	mouse(game.ship_ui.PREFS.get_center(),true)
	press(KEY_K)
	check(keys.active,"Open flight keys while paused")
	press(KEY_DELETE)
	press(KEY_ESCAPE)
	check(keys.active and keys.codes!=keys.DEFAULT,"Default reset is cancelable")
	press(KEY_DELETE)
	press(KEY_DELETE)
	profile.load_settings(opt.path)
	check(profile.bindings.codes==keys.DEFAULT and profile.values.low_flash,"Reset flight keyboard only")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	press(KEY_I)
	check(not game.dock and game.flying,"Resume after settings")
	game.finish(false)

func test_fire_preview(path):
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.front.hide()
	game.dock = true
	game.flying = false
	game.selected = 32
	game.refresh()
	game.persist()
	var autoshoot = game.auto_fire
	var saved = FileAccess.get_file_as_bytes(path)
	var old_projectiles = game.shots.duplicate(true)
	var old_timer = game.reload
	var old_volley = game.arsenal.volley
	var yard = game.yard
	press(KEY_O)
	mouse(yard.TestFire.BUTTON.get_center(),true)
	var preview = yard.preview
	check(preview and preview.visible and preview.pulses==1 and preview.shots.size()==1,"Click to fire the fitted gun")
	if not preview:
		yard.hide()
		return
	press(KEY_RIGHT)
	check(preview.visible and preview.shots.size()==2 and preview.gear.equipped[0].model==1,"Switch to Twin Lance during a burst")
	press(KEY_ESCAPE)
	check(not preview.visible and yard.visible,"Escape ends the burst")
	for slot in 2:
		yard.select_port(slot)
		for i in yard.choices.size():
			yard.change(i)
			var item = yard.candidate[slot]
			seed(8300+i)
			var next_random = randf()
			seed(8300+i)
			press(KEY_SPACE)
			check(preview.visible and preview.selected_slot==slot and not is_same(preview.gear.equipped[slot],item),"Isolated preview of "+gear.title(item))
			check(preview.pulses==1 and (not preview.shots.is_empty() or not preview.arsenal.traces.is_empty()),"Immediate volley for "+gear.title(item))
			if slot==1:
				check(preview.shots[0].guided and preview.arsenal.volley==0,"Only fire the rack")
			else:
				check(preview.arsenal.salvos==0 and is_equal_approx(preview.interval,preview.arsenal.RATE[item.model]/(1+preview.stats[3]*.01)),"Fire rate matches the real gun")
			for step in 32:
				preview.animate(.1)
			check(not preview.visible and preview.pulses>=2,"Timed stop after a full burst")
			check(not preview.marks.is_empty(),"Show impact positions for "+gear.title(item))
			check(randf()==next_random,"Gun trials consume no combat randomness")
	yard.select_port(4)
	press(KEY_SPACE)
	check(not preview.visible,"No test fire from a shield")
	yard.select_port(0)
	press(KEY_C)
	axis(JOY_AXIS_TRIGGER_RIGHT,.88)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	check(preview.visible and preview.parts[0]==gear.cargo[0],"Controller trigger previews selected spare")
	press(KEY_I)
	check(yard.inspection.room and not preview.visible,"3D cancels live fire")
	press(KEY_SPACE)
	check(yard.inspection.expanded and not preview.visible,"Space still separates parts in 3D")
	press(KEY_ESCAPE)
	press(KEY_SPACE)
	game.pause_on_blur()
	check(not preview.visible,"Loss of focus stops audio trigger")
	check(game.shots==old_projectiles and game.arsenal.volley==old_volley and game.reload==old_timer,"Testing at the dock leaves mission projectiles and timers intact")
	press(KEY_SPACE)
	press(KEY_R)
	check(not preview.visible and game.drill.active,"Flight range stops the preview")
	game.drill.stop(game)
	press(KEY_ESCAPE)
	check(game.auto_fire==autoshoot and FileAccess.get_file_as_bytes(path)==saved,"Settings and pilot file unchanged")
	game.picker.reset()

func test_owned_parts(path):
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.flying = false
	game.dock = true
	game.front.hide()
	game.selected = Gear.CAPACITY
	game.refresh()
	var yard = game.yard
	game.persist()
	var before = FileAccess.get_file_as_bytes(path)
	press(KEY_O)
	check(yard.visible and not yard.owned and yard.spares==[0,9],"Every stock main gun is offered")
	press(KEY_C)
	check(yard.owned and yard.candidate[0]==gear.cargo[0] and yard.sources==[32,0,9],"Browse real copies instead of blueprints")
	press(KEY_LEFT)
	check(yard.mode==0 and is_same(yard.candidate[0],gear.equipped[0]),"Recheck current gear without leaving copies")
	tap(JOY_BUTTON_START)
	check(not yard.owned and yard.choices.size()==7,"Start returns to designs")
	var inventory = []
	for address in range(gear.END):
		if gear.mounted(address):
			continue
		var q = gear.roll(0,2,0)
		q.level = 1+(address%10)
		q.locked = (address%4)==0
		gear.put(address,q)
		inventory.append(q)
	yard.select_port(0)
	mouse(yard.BROWSE.get_center(),true)
	check(yard.paged() and yard.sources.size()==65 and yard.spares.size()==64,"Two full bays of the same model")
	for i in 64:
		var id = yard.sources[yard.mode]
		var item = inventory[i]
		check(is_same(yard.candidate[0],item) and is_same(gear.at(id),item),"Every duplicate is reachable in order")
		check(yard.mode in yard.visible_choices() and yard.visible_choices().size()<=5,"Keep selected copy on the current page")
		press(KEY_RIGHT)
	check(yard.mode==0 and yard.page_start()==0,"Wrap to the mounted part")
	mouse(yard.PREVIOUS.get_center(),true)
	check(yard.page_start()==60 and yard.visible_choices().back()==64,"Previous page wraps to the reserve")
	mouse(yard.NEXT.get_center(),true)
	check(yard.mode==0,"Next page wraps to start")
	mouse(yard.PREVIOUS.get_center(),true)
	press(KEY_I)
	mouse(yard.option(63).get_center(),true)
	check(yard.inspection.room and is_same(yard.candidate[0],inventory[62]),"Preview a specific duplicate in 3D")
	press(KEY_C)
	check(not yard.owned and is_same(yard.candidate[0],inventory[62]),"Designs keeps the displayed copy")
	tap(JOY_BUTTON_START)
	check(yard.owned and yard.mode==63,"Opening spares restores the displayed copy and page")
	check(FileAccess.get_file_as_bytes(path)==before,"Preview never writes the pilot file")
	var old = gear.equipped[0]
	var funds = gear.scrap
	press(KEY_E)
	check(is_same(gear.equipped[0],inventory[62]) and is_same(gear.reserve[30],old),"Fit that copy and preserve the old part in its slot")
	check(gear.scrap==funds and yard.owned and yard.mode==0,"Fitting is free and returns focus to the installed item")
	for i in 64:
		if i!=62:
			check(is_same(inventory[i],gear.cargo[i] if i<32 else gear.reserve[i-32]),"Other copies stay put")
	press(KEY_ESCAPE)
	yard.select_port(1)
	check(not yard.owned and not yard.spares,"No spares falls back to blueprint view")
	press(KEY_C)
	check(not yard.owned,"Cannot enter empty selection")
	gear.reserve[7] = gear.roll(8,3,2)
	gear.reserve[7].locked = true
	var spare = gear.reserve[7]
	var left = gear.supports[0]
	yard.select_port(9)
	press(KEY_C)
	press(KEY_E)
	check(is_same(gear.supports[1],spare) and is_same(gear.supports[0],left),"Use exact pinned copy on right wing")
	check(game.selected==Gear.SUPPORT+1 and game.picker.port==game.selected,"Outfitting highlight follows the newly fitted wing")
	press(KEY_TAB)
	check(yard.full and not yard.owned,"Set simulation excludes real gear")
	press(KEY_ESCAPE)
	check(game.picker.matches(gear,gear.reserve[7]),"Displaced wing remains visible in reserve")
	game.picker.reset()

func test_shipyard(path):
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.front.hide()
	game.dock = true
	game.sector = 0
	game.flying = false
	game.set_option("difficulty",1)
	game.refresh()
	game.selected = 32
	game.persist()
	var before = FileAccess.get_file_as_bytes(path)
	var yard = game.yard
	mouse(yard.ENTRY.get_center(),true)
	check(yard.visible and yard.mount==0 and yard.mode==0,"Shipyard from hangar")
	var unique = {}
	for i in 11:
		mouse(yard.tile(i).get_center(),true)
		check(yard.mount==i and yard.choices.size()==(7 if i==0 else 4),"Every mount has variants %d"%i)
		for n in yard.choices.size():
			mouse(yard.option(n).get_center(),true)
			var part = yard.candidate[i]
			var cell = game.Hardware.tile(part)
			if i!=9:
				check(not unique.has(cell),"Unique equipment art "+gear.title(part))
			unique[cell] = true
			check(gear.mount_type(yard.PORTS[i])==part.slot and yard.mode==n,"Select preview "+gear.title(part))
		check(Gear.Bio.alien(yard.candidate[i]),"Organic part available for "+str(i))
	check(unique.size()==43,"43 distinct visible equipment designs")
	var nose = yard.CENTER+game.Hardware.port(gear.airframe,2,1)*yard.zoom()
	mouse(nose,true)
	check(yard.mount==2,"Click sensor directly on enlarged ship")
	mouse(yard.SET.get_center(),true)
	check(yard.full and Gear.Bio.counts(yard.candidate)[3]==11,"All Brood simulation")
	press(KEY_E)
	check(not yard.full and gear.scrap==0,"Simulation cannot charge")
	press(KEY_TAB)
	press(KEY_R)
	check(game.drill.active and game.drill.shipyard and not yard.visible and game.gear!=gear,"Isolate Shipyard trial")
	for tick in 240:
		game.step(1.0/60)
	check(game.drill.damage>0 and game.biology.active[3]==11,"Simulated Brood can attack")
	game.gear.equipped[0].base += 1
	check(yard.candidate[0].base!=game.gear.equipped[0].base,"Trial uses an independent copy")
	press(KEY_ESCAPE)
	check(yard.visible and yard.full and is_same(game.gear,gear) and before==FileAccess.get_file_as_bytes(path),"Leave trial without writing progress")
	press(KEY_TAB)
	yard.select_port(6)
	yard.change(3)
	press(KEY_ENTER)
	check(not yard.armed and gear.spores==0,"Insufficient spores")
	gear.spores = 4
	gear.scrap = 420
	var old = gear.equipped[6]
	var candidate = yard.candidate[6]
	press(KEY_E)
	check(yard.armed and gear.spores==4,"Confirmation required")
	press(KEY_ESCAPE)
	check(not yard.armed and yard.visible and gear.scrap==420,"Cancel culture")
	press(KEY_E)
	press(KEY_E)
	check(is_same(game.gear,gear) and gear.spores==0 and gear.scrap==180 and gear.locate(old)>=0,"Grow once and store old thrusters")
	check(gear.equipped[6]==candidate and gear.equipped[6].locked,"Exact preview fitted and pinned")
	var copy = Gear.new()
	check(copy.restore(path) and copy.equipped==gear.equipped and copy.stats()==game.stats,"Living equipment saved")
	yard.select_port(1)
	var replacement = gear.cargo[5]
	yard.change(1)
	press(KEY_E)
	check(is_same(gear.equipped[1],replacement) and gear.scrap==180,"Fit owned part for free")
	yard.select_port(0)
	yard.change(3)
	press(KEY_E)
	press(KEY_E)
	check(gear.scrap==0 and gear.equipped[0].model==3,"Exact mechanical blueprint purchase")
	press(KEY_ESCAPE)
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	tap(JOY_BUTTON_LEFT_SHOULDER)
	check(yard.visible and not game.loadout.visible,"Controller yard shortcut")
	tap(JOY_BUTTON_Y)
	tap(JOY_BUTTON_X)
	check(game.drill.shipyard,"Controller yard trial")
	game.pause_on_blur()
	check(not game.drill.active and yard.visible and is_same(gear,game.gear),"Focus loss restores pilot")
	tap(JOY_BUTTON_B)
	gear.spores = 5
	gear.scrap = 280
	for i in 32:
		gear.cargo[i] = gear.roll(1)
		gear.reserve[i] = gear.roll(0)
	press(KEY_O)
	yard.select_port(4)
	yard.change(3)
	press(KEY_E)
	press(KEY_E)
	check(gear.scrap==280 and gear.spores==5 and not Gear.Bio.alien(gear.equipped[4]),"Full storage blocks paid replacement")
	press(KEY_ESCAPE)
	for i in 11:
		var index = gear.builds.MOUNTS[i]
		gear.put(index,gear.graft(gear.mount_type(index)))
	check(gear.save_game(path) and copy.restore(path) and copy.spores==5 and copy.supports==gear.supports,"Alien save round-trip")
	var corrupted = JSON.parse_string(FileAccess.get_file_as_string(path))
	corrupted.gear[0].model = 3
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(corrupted))
	file.close()
	check(not copy.restore(path) and copy.equipped==gear.equipped,"Incompatible graft is rejected before mutation")
	game.launch()
	var lab = game.biology
	check(lab.active[3]==11 and lab.kills==0,"Biology fitted and reset")
	for repeat in 3:
		game.fire()
	check(game.shots.filter(func(s): return s.fx=="larva").size()==2,"Fang bloom third volley")
	game.shots.clear()
	game.arsenal.missiles(game,2)
	var bomb = game.shots.front()
	lab.scatter(game,bomb,Vector2(240,180))
	check(game.shots.filter(func(s): return s.fx=="spine").size()==6,"Egg sac spine count")
	game.hull = 50
	for i in 6:
		lab.critical(game)
	check(game.hull==52,"Hunt eye repairs on sixth critical")
	var interval = game.reload
	game.shield = 0
	game.fire()
	check(game.reload<interval,"Heart speeds up while exposed")
	game.shots.clear()
	lab.fracture(game)
	lab.fracture(game)
	check(game.shots.size()==5,"Spore veil has a cooldown")
	game.shots.clear()
	for i in 8:
		lab.on_kill(game)
	check(game.hull==72 and game.shots.size()==12,"Carapace and four-part Brood healing and swarm")
	game.shots.clear()
	lab.dash(game)
	check(game.shots.size()==3 and game.shots.all(func(s): return s.drifting),"Molt jets leave three mines")
	lab.collect(game)
	check(game.hull==80,"Tendrils consume a pickup")
	game.shots.clear()
	lab.command(game,1)
	check(game.shots.size()==4,"Hatchling adds four larvae")
	lab.command(game,2)
	lab.command(game,2)
	check(game.shots.size()==5 and game.shots.back().fx=="spore","Stinger cooldown")
	game.finish(true)
	check(gear.spores==6 and game.spores_earned==1,"Pilot clear spore reward")
	game.options.values.difficulty = 3
	game.launch()
	check(game.spores_earned==0 and lab.cooldown==0,"Sortie state resets")
	game.finish(true)
	check(copy.restore(path) and copy.spores==9,"Ace clear banks three spores")
	game.launch()
	game.finish(false)
	check(gear.spores==9,"No bonus from abandoning a mission")

func test_hunts(path):
	game.gear = Gear.new()
	var inv = game.gear
	inv.initial()
	game.refresh()
	game.set_option("difficulty",1)
	game.dock = true
	game.front.open(game.Frontend.Page.ROUTES)
	var f = game.front
	var hunt = game.siege
	mouse(f.HUNTS.get_center(),true)
	check(f.hunts and not f.secret_page,"Reach carriers by mouse")
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(not f.hunts and f.secret_page,"Secret chart exits hunts")
	tap(JOY_BUTTON_LEFT_SHOULDER)
	check(f.hunts and not f.secret_page,"Controller shoulder opens carriers")
	press(KEY_H)
	check(game.difficulty==2,"Difficulty selection on carrier screen")
	game.set_option("difficulty",1)
	for i in 3:
		press(KEY_1+i)
		press(KEY_I)
		check(game.dock and hunt.pending==i,"Carrier refit preserves target")
		if i==0:
			mouse(Vector2(640,846),true)
			check(f.visible and f.hunts,"Click carrier strip to change targets")
			press(KEY_I)
			press(KEY_O)
			press(KEY_R)
			check(game.drill.active and hunt.active==-1 and hunt.pending==0,"Ship trial isolated from pending hunt")
			press(KEY_ESCAPE)
			press(KEY_ESCAPE)
			check(game.gear==inv and hunt.pending==0,"Trial returns to hunt")
		press(KEY_ENTER)
		check(game.flying and hunt.active==i and hunt.pending<0 and game.record_id()=="hunt-"+str(i),"Launch carrier")
		check(not game.secret and not game.story.active and game.frontier.active<0,"Carrier isolated from campaign")
		var spray = hunt.sweep
		game.elapsed = 13
		hunt.center.y = hunt.CENTER_Y[0]
		hunt.placement(game,.016)
		check(hunt.covers(hunt.parts[0].pos) and not hunt.covers(Vector2(18,250)),"Obscured targets are masked under the hull")
		game.pilot = Vector2(710,680)
		spray.arm(game)
		check(spray.active and spray.warning>1 and spray.lanes(350).size()==(1 if i==1 else 2),"Telegraph carrier-specific route")
		press(KEY_I)
		var elapsed = game.elapsed
		game._physics_process(1.0)
		check(game.dock and game.elapsed==elapsed and spray.warning>1,"Pause freezes carrier clock")
		press(KEY_I)
		game.pilot.x = spray.closest(game.pilot)
		spray.warning = 0
		spray.y = 665
		spray.tick(game,.02)
		check(spray.passes==1 and spray.hits==0 and game.score==450,"Follow the indicated safe path")
		spray.arm(game)
		spray.warning = 0
		spray.y = 665
		game.pilot.x = 51
		game.immune = .3
		spray.tick(game,.02)
		check(spray.hits==0 and spray.jam==0,"Dash window protects pilot")
		spray.arm(game)
		spray.warning = 0
		spray.y = 665
		game.immune = 0
		spray.tick(game,.02)
		check(spray.hits==1 and spray.jam>4 and game.shield==game.stats[4]-56,"Sweep jams a direct hit once")
		var depleted = game.shield
		game.arsenal.impact(game,{"fx":"repair"},hunt.parts[0])
		check(game.shield==depleted,"Jam blocks passive repair")
		game.support.command(game,1)
		check(spray.jam==0 and game.shield>depleted,"Mender command clears jam")
		game.pulse_charge = 0
		for stage in 3:
			check(hunt.phase==stage and hunt.parts.size()==3-stage,"Carrier hardpoint count")
			hunt.center.y = hunt.CENTER_Y[stage]
			hunt.placement(game,.1)
			hunt.barrage(game)
			check(game.shots.size()+game.beams.size()>0,"Carrier returns fire")
			for part in hunt.parts.duplicate():
				check(part.pos.is_equal_approx(hunt.center+part.offset),"Deck attachment")
				game.strike(part,999999)
			check(hunt.parts.is_empty() and not spray.active and game.beams.is_empty(),"Hardpoint destruction stops outgoing fire")
			if stage<2:
				check(game.pulse_charge==game.pulse_cost and hunt.countdown>1,"Phase break restores pulse")
				hunt.tick(game,1.4)
		check(game.fleet.ending and hunt.destroyed.size()==6 and game.flying,"All six sections destroyed")
		for n in 181:
			if game.flying:
				game.step(1.0/60)
		check(game.victory and game.outcome=="Carrier down" and game.chips_earned.size()==2,"Carrier victory and resources")
		var item = game.prize
		check(Gear.Bio.alien(item) and item.locked and item.level==4 and item.relic==Gear.Bio.PARENTS[i] and inv.title(item)==Gear.Bio.HYBRIDS[i],"Pinned level 4 hybrid")
		check(inv.records[game.record_id()].wins==1 and not inv.records.has(str(i)) and not Gear.Relics.access(inv,item.relic),"No main or secret record from hunt")
		var saved = Gear.new()
		check(saved.restore(path) and saved.at(inv.locate(item))==item,"Living relic survives save")
		check(inv.move_item(inv.locate(item),inv.destination(item)),"Equip living relic")
		press(KEY_ENTER)
		check(f.visible and f.hunts and f.selection==i,"Return to selected hunt")
	press(KEY_H)
	press(KEY_ENTER)
	check(game.record_id()=="veteran-hunt-2" and game.biology.active[3]==3,"Hybrid set counts on Veteran")
	for i in 4:
		game.fire()
	check(game.shots.any(func(s): return s.fx=="arc") and game.shots.any(func(s): return s.fx=="larva"),"Borealis fires both special volleys")
	game.shots.clear()
	game.arsenal.missiles(game,2)
	var bomb = game.shots.front()
	check(bomb.brood and bomb.fragments>0,"Sunspore has spines and fragments")
	game.shots.clear()
	game.shoot(game.pilot,Vector2.DOWN,14,true)
	game.damage(ceilf(game.shield)+1)
	check(game.shots.all(func(s): return s.fx=="larva") and game.shots.size()==6 and game.relics.veil>0,"Duskthorn clears shots and hatches larvae")
	game.elapsed = hunt.LIMIT
	game.step(.016)
	check(game.outcome=="Carrier escaped" and not game.prize and inv.records["veteran-hunt-2"].wins==0,"Timeout grants no reward")
	press(KEY_ENTER)
	press(KEY_ENTER)
	game.hull = 0
	game.step(.016)
	check(not game.victory and game.outcome=="Ship disabled" and not game.prize,"Defeat grants no hybrid")
	press(KEY_ENTER)
	press(KEY_I)
	press(KEY_2)
	press(KEY_ENTER)
	check(hunt.active==-1 and hunt.pending==-1 and game.record_id()=="veteran-1" and not hunt.sweep.active,"Free flight clears carrier state")
	game.finish(false)
	var malformed = JSON.parse_string(FileAccess.get_file_as_string(path))
	malformed.gear[0].relic = 9
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(malformed))
	file.close()
	check(not inv.restore(path) and inv.equipped[0].relic==7,"Reject incompatible living relic before replacing inventory")

func test_rivals(path):
	game.gear = Gear.new()
	var inv = game.gear
	inv.initial()
	game.set_option("difficulty",1)
	game.dock = true
	game.front.hide()
	game.sector = 0
	game.refresh()
	var base = game.stats.duplicate()
	game.persist()
	var before = FileAccess.get_file_as_bytes(path)
	var menu = game.loadout
	mouse(game.RIVAL_PAGE.get_center(),true)
	check(menu.visible and menu.page==3,"Rivals from ship outfitting")
	var sim = game.drill
	var opponents = game.rivals
	for index in 6:
		press(KEY_1+index)
		press(KEY_ENTER)
		check(menu.computer==index and inv.core==-1,"Only recovered cores can be fitted")
		press(KEY_R)
		check(sim.active and sim.duel==index and game.gear!=inv and game.gear.core==index,"Duel lends matching core")
		var rival = opponents.active
		check(rival and rival.id==index,"Duel opponent")
		game.step(.016)
		game.strike(rival,rival.max)
		game.step(.016)
		check(sim.result=="Rival down" and not inv.cores[index] and game.loot_count==0,"Training cannot grant cores")
		for frame in 162:
			game.step(1.0/60)
		check(sim.result=="" and opponents.active and game.kills==0,"New duel clears score and opponent")
		game.hull = 0
		game.step(.016)
		check(sim.result=="Ship disabled","Duel defeat is reversible")
		press(KEY_ESCAPE)
		check(not sim.active and sim.duel==-1 and menu.visible and menu.page==3 and menu.computer==index,"Return to rival selection")
		check(game.gear==inv and game.stats==base and FileAccess.get_file_as_bytes(path)==before,"Duel leaves inventory and save untouched")
	press(KEY_ESCAPE)
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	for i in 3:
		tap(JOY_BUTTON_Y)
	tap(JOY_BUTTON_DPAD_DOWN)
	tap(JOY_BUTTON_X)
	check(sim.duel==1 and game.controls.pad,"Controller duel")
	tap(JOY_BUTTON_START)
	tap(JOY_BUTTON_B)
	check(not menu.visible and not sim.active,"Controller exits duel")
	for index in 6:
		game.sector = index/2
		game.launch()
		game.start_wave(2 if index%2==0 else 5)
		game.beat = 1
		game.leg_time = 5
		game.dispatch()
		var unit = opponents.active
		check(unit.id==index and unit.kind=="rival","Rivals scheduled by wave and route")
		var offset = opponents.point(unit).x
		var multiplier = opponents.adjust(game,unit,1,offset,Vector2.UP,false)
		check(multiplier==2.25 and rivals_alive(game)==1,"Marked port multiplier")
		if index==0:
			check(opponents.adjust(game,unit,1,unit.pos.x,Vector2.UP,false)<opponents.adjust(game,unit,1,unit.pos.x,Vector2.DOWN,false),"Bow armor rewards flanking")
		if index==1:
			game.pilot = Vector2(625,775)
			unit.age = .6
			unit.pos = game.pilot
			game.move_enemy(unit,.016)
			check(game.shield==game.stats[4] and not opponents.can_collide(unit),"No collision during ambush warning")
			unit.age = 1.9
			game.move_enemy(unit,.016)
			check(game.shield<game.stats[4] and opponents.can_collide(unit),"Charge has contact damage")
		game.warning_beam(unit,690)
		game.strike(unit,unit.max)
		check(not opponents.active and game.beams.is_empty() and inv.cores[index],"Kill stops lasers and earns core")
		var loaded = Gear.new()
		check(loaded.restore(path) and loaded.cores[index] and game.flying,"Core persists at kill time")
		opponents.spawn(game,index)
		var scrap = inv.scrap
		game.strike(opponents.active,999999)
		check(inv.scrap==scrap+123,"Subsequent bounties pay scrap")
		game.finish(false)
		check(inv.cores[index] and inv.records[str(game.sector)].wins==0,"Survive abort without route win")
		press(KEY_ENTER)
	game.launch()
	opponents.spawn(game,3)
	var runner = opponents.active
	runner.age = 24
	runner.pos.y = -60
	game.move_enemy(runner,.05)
	check(not opponents.active and rivals_alive(game)==0 and game.kills==0,"Retreat leaves no ghost or reward")
	game.finish(false)
	press(KEY_ENTER)
	check(inv.cores.count(true)==6,"Six unlocked cores")
	# Twelve rival kills have leveled the equipped parts. Compare each core
	# against the same upgraded ship.
	base = inv.stats()
	for index in 6:
		press(KEY_Y)
		mouse(menu.core_row(index).get_center(),true)
		mouse(menu.ACTION.get_center(),true)
		check(inv.core==index and game.stats!=base,"Fit core and apply tradeoff")
		var loaded = Gear.new()
		check(loaded.restore(path) and loaded.core==index,"Flight computer saved")
		press(KEY_ESCAPE)
		game.launch()
		match index:
			0:
				game.shield = 0
				game.pulse()
				check(game.shield==minf(40,game.stats[4]) and game.shots.size()==8 and game.stats[3]==maxi(-50,base[3]-20),"Rebound shield and counterattack")
			1:
				game.steer(.016,Vector2.LEFT,true)
				check(game.arsenal.traces.size()==2 and is_equal_approx(game.dash_seconds,1.8) and game.stats[4]==maxi(0,base[4]-30),"Redline rails and dash")
			2:
				game.arsenal.missiles(game,0)
				check(is_equal_approx(game.missile_timer,.86/1.6) and game.stats[3]==maxi(-50,base[3]-28),"Battery missile interval")
			3:
				var enemy = game.spawn_enemy("dart")
				enemy.pos = Vector2(580,240)
				game.support.charge[0] = 0
				game.support.tick(game,1.0,true)
				check(is_equal_approx(game.support.cooldown[0],.61/1.55) and is_equal_approx(game.support.charge[0],1.3/(12-.22*(inv.supports[0].level-1))) and game.stats[0]==base[0]-8,"Tandem charge and firing speed")
			4:
				for i in 4:
					game.fire()
				check(game.shots.filter(func(b): return b.fx=="arc").size()==3 and game.stats[1]==roundi(base[1]*.65),"Prism arc shots")
			5:
				for i in 5:
					game.fire()
				check(game.shots.filter(func(b): return b.fx=="larva").size()==2 and game.stats[5]==base[5]-48,"Chrysalis swarm and hull")
		press(KEY_I)
		press(KEY_P)
		mouse(game.ship_ui.builds.slot(game.ship_ui.builds.CORE,game.ship_ui.builds.REMOVAL).get_center(),true)
		press(KEY_ENTER)
		press(KEY_F2)
		check(game.flying and not sim.active and inv.core==index,"Cores locked in flight")
		press(KEY_ESCAPE)
		game.finish(false)
		press(KEY_ENTER)
	inv.builds.assign(inv,0)
	check(inv.builds.current(inv,0),"Saved ship includes active core")
	press(KEY_Y)
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	check(inv.core==-1 and game.stats==base and not inv.builds.current(inv,0),"Unfit restores standard core")
	game.launch()
	press(KEY_I)
	press(KEY_P)
	press(KEY_1)
	press(KEY_ENTER)
	check(inv.core==-1 and not game.ship_ui.success and game.ship_ui.status.contains("gate flight"),"Recall cannot bypass flight restriction")
	press(KEY_ESCAPE)
	game.finish(false)
	press(KEY_ENTER)
	check(inv.builds.recall(inv,0) and inv.core==5 and inv.builds.current(inv,0),"Recall restores core")
	inv.save_game(path)
	var loaded = Gear.new()
	check(loaded.restore(path) and loaded.builds.current(loaded,0) and loaded.core==5,"Saved computer restored")
	var malformed = JSON.parse_string(FileAccess.get_file_as_string(path))
	malformed.cores[5] = false
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(malformed))
	file.close()
	check(not loaded.restore(path) and loaded.core==5 and loaded.cores[5],"Reject active unearned core before mutation")
	malformed.erase("core")
	malformed.erase("cores")
	malformed.loadouts.erase("cores")
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(malformed))
	file.close()
	check(loaded.restore(path) and loaded.core==-1 and loaded.cores.count(true)==0 and loaded.builds.current(loaded,0),"Playtest 18 defaults preserve saved loadouts")

func rivals_alive(pilot):
	return pilot.enemies.filter(func(unit): return unit.kind=="rival").size()

func test_logbook(path):
	game.front.hide()
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.set_option("difficulty",1)
	game.sector = 0
	game.dock = true
	game.recorder.history.clear()
	var book = game.recorder
	var view = game.flight_log
	var channels = game.Logbook
	game.launch()
	var s = book.session
	check(s.total==0 and book.parts.is_empty() and s.source[2]=="Comet","Flight log reset and named weapons")
	var target = game.spawn_enemy("dart")
	target.pos = Vector2(720,376)
	target.hp = 16
	game.strike(target,12)
	game.strike(target,100,channels.RIGHT)
	game.strike(target,30)
	check(s.total==16 and s.damage[0]==12 and s.damage[3]==4 and s.kills==1,"No double-count or overkill")
	var escort = game.spawn_enemy("guard")
	escort.pos = Vector2(802,300)
	target = game.spawn_enemy("dart")
	target.pos = Vector2(710,300)
	game.strike(target,20,channels.LEFT)
	check(is_equal_approx(s.damage[2],7.2),"Log applies escort armor before counting")
	game.enemies.clear()
	game.shots.clear()
	game.field.targets.clear()
	target = game.spawn_enemy("heavy")
	target.pos = Vector2(620,442)
	game.arsenal.impact(game,{"damage":40,"channel":1,"fx":"bomb"},{"pos":Vector2(635,442)})
	check(s.damage[1]==26,"Warhead credits splash to missile rack")
	game.arsenal.impact(game,{"damage":20,"channel":8,"fx":"arc"},{"pos":Vector2(635,442)})
	check(s.damage[8]==15,"Arc jumps preserve the firing system")
	game.arsenal.rail(game,Vector2(620,706),1,channels.CORE)
	check(s.damage[8]>15 and s.damage[0]==12,"Dash rails credit the core")
	game.support.tick(game,1.0,true)
	for channel in [channels.LEFT,channels.RIGHT,channels.AFT]:
		check(game.shots.any(func(b):return b.channel==channel),"Wing and aft identity %d"%channel)
	game.shots.clear()
	gear.equipped[1] = gear.hybrid(1)
	game.arsenal.missiles(game,2)
	game.arsenal.impact(game,game.shots.front(),target)
	check(game.shots.any(func(b):return b.channel==channels.MISSILES) and game.shots.any(func(b):return b.channel==channels.RELICS) and game.shots.any(func(b):return b.channel==channels.LIVING),"Hybrid fragments, warheads and spines have distinct sources")
	game.shield = 3
	game.damage(20)
	game.damage(20)
	check(s.wrecks==1 and s.hits==1 and s.shield==3 and s.hull==17,"Shield and hull losses capped with immunity")
	var fuel = {"kind":"fuel","pos":Vector2(621,440),"hp":13,"radius":29,"local":Vector2.ZERO,"objective":false}
	var old_hp = target.hp
	game.field.targets = [fuel]
	game.field.strike(game,fuel,15,channels.AFT)
	check(s.damage[4]==13 and s.damage[9]==minf(85,old_hp) and s.ground==1,"Ground impact and chain damage separated")
	check(is_equal_approx(s.total,s.damage.reduce(func(a,b): return a+b,0.0)),"Source totals reconcile")
	press(KEY_I)
	mouse(game.ship_ui.LOG.get_center(),true)
	check(view.visible and game.dock and game.flying and view.display.is_empty(),"Pause opens empty report")
	press(KEY_ENTER)
	press(KEY_UP)
	press(KEY_TAB)
	check(view.visible and view.rates and book.last.is_empty(),"No earlier sortie")
	press(KEY_ESCAPE)
	gear.equipped[0] = gear.roll(0,1,1)
	game.refresh()
	press(KEY_I)
	check(s.source[0]=="Mixed" and s.refits==1,"Report records midflight swaps")
	game.elapsed = 60
	game.drops.clear()
	for i in 26:
		game.take_drop({"item":gear.roll(i%8,1)})
	var living = gear.graft(6)
	game.take_drop({"item":living})
	game.finish(false)
	check(s.duration==60 and s.accepted==27 and s.outcome=="Ship disabled","Complete session retained")
	mouse(view.report_button().get_center(),true)
	check(view.visible and is_same(view.display[0].item,living),"Recovery sorted to living tech")
	press(KEY_PAGEDOWN)
	check(view.index==24,"Page through a large haul")
	press(KEY_PAGEUP)
	tap(JOY_BUTTON_X)
	check(view.visible and gear.protected_item(living),"The report alone cannot change parts")
	tap(JOY_BUTTON_A)
	check(game.dock and game.bay==1 and game.ship_ui.visible and not view.visible and is_same(gear.at(game.selected),living),"Inspect reserve part by identity")
	tap(JOY_BUTTON_LEFT_STICK)
	check(not gear.protected_item(living),"Unpin from Ship")
	tap(JOY_BUTTON_LEFT_STICK)
	var saved = Gear.new()
	check(saved.restore(path) and saved.at(game.selected).locked,"Pin persisted")
	mouse(game.ship_ui.tab(5).get_center(),true)
	press(KEY_S)
	press(KEY_ESCAPE)
	press(KEY_D)
	press(KEY_ENTER)
	check(is_same(gear.at(game.selected),living),"Log follows items after sorting")
	press(KEY_P)
	press(KEY_F2)
	check(not game.drill.active,"Debrief does not grant range access")
	press(KEY_ESCAPE)
	press(KEY_ENTER)
	press(KEY_Y)
	press(KEY_R)
	for i in 20:
		game.step(.016)
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	check(is_same(s,book.session) and book.parts.size()==27 and not book.recording,"Duel leaves report untouched")
	game.launch()
	check(is_same(book.last,s) and book.parts.is_empty() and book.session.total==0,"Repeat route can compare damage")
	game.elapsed = 1
	game.finish(false)
	press(KEY_ENTER)
	game.launch()
	check(is_same(book.last,s),"Aborting in under ten seconds preserves previous baseline")
	game.finish(false)
	press(KEY_ENTER)
	game.set_option("difficulty",2)
	game.launch()
	check(book.last.is_empty(),"Separate comparisons by difficulty")
	while gear.free_slot()>=0:
		gear.collect(gear.roll())
	var cheap = gear.roll(2,0)
	var rare = gear.hybrid(2)
	game.take_drop({"item":cheap})
	game.take_drop({"item":rare})
	game.finish(true)
	check(book.session.overflow==1 and book.session.scrap==gear.price(cheap) and book.session.accepted==2,"Track overflow, queued item and clear prize")
	tap(JOY_BUTTON_Y)
	check(view.visible and view.where(rare)=="Queued" and view.where(cheap)=="Salvaged","Controller opens result and separates queued from salvaged")
	tap(JOY_BUTTON_A)
	check(view.visible and not game.dock,"Unavailable part stays in report")
	tap(JOY_BUTTON_B)
	press(KEY_ENTER)
	press(KEY_K)
	tap(JOY_BUTTON_RIGHT_STICK)
	check(view.visible and not game.loadout.visible,"Controller reopens log from chip sockets")
	press(KEY_ESCAPE)

func test_hive(path):
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.dock = true
	game.set_option("difficulty",1)
	var hive = game.hive
	var menu = game.front.hive_menu
	var book = game.recorder
	game.front.open(game.Frontend.Page.HIVE)
	check(game.front.page==game.Frontend.Page.HIVE and game.front.selection==hive.sample,"Hive opens at the selected sample")
	tap(JOY_BUTTON_DPAD_UP)
	check(game.front.selection==5,"Controller selects living hull")
	tap(JOY_BUTTON_B)
	check(game.front.page==game.Frontend.Page.TITLE,"Controller closes Hive")
	game.front.open(game.Frontend.Page.HIVE)
	for i in 10:
		mouse(menu.slot(i).get_center(),true)
		check(game.front.selection==i,"Choose Brood reward %d"%i)
	press(KEY_0)
	press(KEY_I)
	check(hive.sample==9 and hive.pending and not game.front.visible,"Select Stinger then refit")
	press(KEY_2)
	check(not hive.pending and game.sector==1,"Free flight cancels Hive")
	press(KEY_ESCAPE)
	game.front.open(game.Frontend.Page.HIVE)
	press(KEY_H)
	press(KEY_9)
	press(KEY_ENTER)
	check(game.flying and hive.active and hive.sample==8 and game.record_id()=="veteran-hive","Hive has independent difficulty and score")
	check(game.music.current==game.music.HIVE and book.session.name=="The Hive","Descent music and flight log")
	check(game.field.planes.is_empty() and game.siege.active<0 and game.frontier.active<0 and not game.story.active and not game.secret,"Hive route isolation")
	var initial_spores = gear.spores
	var egg = hive.spawn(game,hive.EGG,550,254)
	egg.cd = 0
	game.move_enemy(egg,.01)
	check(game.enemies.size()==3 and game.enemies[1].species==hive.MOTH,"Incubator spawns moths")
	var spike = hive.spawn(game,hive.THORN,350,310)
	game.strike(spike,9999)
	check(game.shots.size()==15 and game.shots[0].fx=="shard","Thorn death releases a radial hazard")
	var cocoon = hive.spawn(game,hive.GOLD,770,330)
	game.strike(cocoon,9000)
	check(hive.pot==1 and gear.spores==initial_spores and hive.cocoons==1,"Gold spores remain at risk")
	press(KEY_I)
	check(game.dock and not hive.choice,"Pause Hive flight")
	press(KEY_I)
	game.leg_time = 44
	game.step(1.0/60)
	var now = game.elapsed
	game.step(1.0)
	press(KEY_I)
	check(hive.choice and game.elapsed==now and not game.dock and hive.pot==2 and game.enemies.is_empty(),"Choice freezes combat and captures the chamber")
	game.pause_on_blur()
	check(hive.choice and not game.dock,"Losing focus cannot bypass the decision")
	tap(JOY_BUTTON_DPAD_LEFT)
	tap(JOY_BUTTON_A)
	check(hive.confirm and hive.selected==2 and gear.spores==initial_spores,"Extraction needs a second input")
	tap(JOY_BUTTON_B)
	check(not hive.confirm and hive.choice,"Cancel extraction")
	mouse(menu.option(2).get_center(),true)
	mouse(menu.CONFIRM.get_center(),true)
	check(not game.flying and hive.extracted and gear.spores==initial_spores+2 and game.outcome=="Extracted","Extraction pays once")
	check(gear.records["veteran-hive"].wins==0 and not game.prize,"Extracting cannot claim boss loot")
	var saved = Gear.new()
	check(saved.restore(path) and saved.spores==gear.spores,"Extracted spores persist")
	press(KEY_ENTER)
	check(game.front.visible and game.front.page==game.Frontend.Page.HIVE and game.front.selection==8,"Retry retains selected reward")
	press(KEY_ENTER)
	hive.pot = 11
	game.hull = 0
	game.step(.016)
	check(not game.flying and not game.victory and gear.spores==initial_spores+2 and game.debrief.contains("11 spores lost"),"Death forfeits only this sortie's pot")
	press(KEY_ENTER)
	press(KEY_ENTER)
	hive.pot = 15
	game.finish(false)
	check(gear.spores==initial_spores+2,"Aborting does not pay the pot")
	press(KEY_ENTER)
	press(KEY_ENTER)
	hive.enter(game,4)
	game.leg_time = 120
	game.step(.016)
	check(hive.timed_out and not game.flying and game.outcome=="Nest sealed" and gear.spores==initial_spores+2,"Queen's clock expires")
	press(KEY_ENTER)
	press(KEY_ENTER)
	check(not hive.timed_out and hive.pot==0 and hive.mutations.is_empty() and not hive.heart,"Attempt resets")
	var channel = game.Logbook
	hive.mutations = [0]
	check(hive.outgoing(100,channel.GUN,0)==150 and hive.outgoing(100,channel.MISSILES,0)==75,"Bite trades missiles for gun damage")
	hive.mutations = [1]
	check(hive.outgoing(100,channel.GUN,0)==85 and hive.outgoing(100,channel.MISSILES,0)==180,"Fission tradeoff")
	hive.mutations = [2]
	check(hive.outgoing(100,channel.LEFT,0)==200 and hive.outgoing(100,channel.AFT,0)==200 and hive.outgoing(100,channel.GUN,0)==90,"Symbiosis supports auxiliary fire")
	hive.mutations = [4]
	check(hive.incoming(100)==76 and hive.outgoing(100,channel.CORE,0)==90,"Shell affects incoming and outgoing damage")
	hive.mutations = [6]
	check(hive.incoming(100)==125 and hive.outgoing(100,channel.RELICS,0)==140,"Frenzy trades defense for output")
	hive.mutations = [7]
	game.hull -= 30
	var before = game.hull
	game.strike(hive.spawn(game,0,777,343),10000)
	check(game.hull==before+3 and hive.outgoing(100,channel.LIVING,0)==200,"Feast feeds on kills and boosts living attacks")
	hive.mutations.clear()
	var delay = game.dash_seconds
	hive.deck = [3,6,5,4,1,2,0,7]
	for n in 4:
		game.leg_time = hive.LENGTH[n]
		game.step(1.0/60)
		check(hive.choice and hive.chamber==n,"Survived chamber %d"%n)
		tap(JOY_BUTTON_A)
		tap(JOY_BUTTON_A)
		check(hive.mutations.size()==n+1 and hive.chamber==n+1 and not hive.choice,"Apply mutation once")
		check(game.shield==game.stats[4] and game.pulse_charge==game.pulse_cost,"Resupply restores shields and pulse")
		if n==0:
			check(game.hull==game.stats[5],"Regrowth repairs 35 percent")
			game.hull -= 22
			game.pulse()
			check(game.hull==game.stats[5]-10,"Regrowth repairs with pulse")
		if n==1:
			game.shield -= 20
			game.steer(.01,Vector2.RIGHT,true)
			check(game.dash_seconds==delay*.5 and game.shield==game.stats[4]-10,"Quickening accelerates dash and fills shield")
	check(hive.mutations==[3,5,1,0] and hive.eyes.size()==2 and game.music.current==game.music.HIVE+1,"Queen and two eyes with boss music")
	hive.warn(game)
	game.immune = 0
	var shield = game.shield
	hive.tick(game,1.1)
	check(game.shield==shield and hive.corrosion==0,"Pools warn before damage")
	hive.tick(game,.5)
	check(game.shield<shield and hive.corrosion>0,"Corrosive pool strikes after warning")
	hive.mutations.append(7)
	before = game.hull
	game.strike(hive.spawn(game,0,778,354),10000)
	check(game.hull==before,"Corrosion blocks Feast repairs")
	var heart = hive.heart
	var current = book.session.total
	game.strike(heart,900000)
	check(heart.hp==heart.max and book.session.total==current,"Sealed heart cannot inflate damage log")
	game.strike(hive.eyes[0],900000)
	game.strike(heart,900000)
	check(heart.hp==heart.max and hive.eyes.size()==1,"Both eyes required")
	game.strike(hive.eyes[0],900000)
	check(hive.eyes.is_empty() and game.pulse_charge==game.pulse_cost,"Heart exposed")
	while gear.free_slot()>=0:
		gear.collect(gear.roll())
	game.strike(heart,900000)
	check(game.fleet.ending and game.enemies.is_empty() and game.shots.filter(func(b): return b.bad).is_empty(),"Empress death stops attack")
	for i in 140:
		if game.flying:
			game.step(1.0/60)
	check(not game.flying and game.victory and hive.cleared==5 and gear.records["veteran-hive"].wins==1,"Empress victory")
	check(game.spores_earned==8 and gear.spores==initial_spores+10,"Veteran perfect descent pays 4 chamber and 4 boss spores")
	check(game.prize.level==9 and game.prize.slot==8 and game.prize.living and game.prize.locked and game.prize in gear.pending_rewards,"Pinned level 9 living reward survives full inventory")
	check(saved.restore(path) and saved.spores==gear.spores and saved.pending_rewards==gear.pending_rewards,"Persist queen reward")
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	check(game.front.page==game.front.Page.TITLE,"Hive results back out to the title")
	game.front.open(game.Frontend.Page.ROUTES)
	press(KEY_ENTER)
	check(not hive.active and hive.mutations.is_empty() and not hive.eyes and hive.corrosion==0 and game.dash_seconds==delay,"No mutation carries into free flight")
	game.finish(false)

func test_tuning(path):
	seed(212)
	game.front.hide()
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.dock = true
	game.flying = false
	game.selected = 32
	game.bay = 0
	var part = gear.hybrid(0)
	part.level = 10
	part.chip = 2
	part.mods = {"1":7,"4":9}
	gear.equipped[0] = part
	game.refresh()
	var menu = game.tuning
	var tune = Gear.Tune
	gear.builds.assign(gear,0)
	gear.builds.assign(gear,1)
	var old = gear.stats()
	press(KEY_V)
	check(menu.visible and menu.item==part and menu.source==1,"Open tuning on a mounted hybrid")
	check(menu.sources==[1,4] and not tune.allowed(part,1,0) and not tune.allowed(part,1,4),"Exclude primary and other bonus")
	press(KEY_TAB)
	check(menu.source==4,"Switch bonus to replace")
	mouse(menu.target_rect(3).get_center(),true)
	press(KEY_4)
	check(menu.after[4]==old[4]-9 and menu.after[3]==old[3]+12,"Preview shows whole ship with actual lost stat")
	press(KEY_ENTER)
	check(not menu.armed and not part.has("tune") and gear.scrap==0,"Unaffordable tuning blocked")
	gear.scrap = 2400
	press(KEY_ENTER)
	check(not menu.armed and not part.has("tune") and gear.scrap==2400,"Spore cost enforced independently")
	gear.spores = 8
	gear.save_game(path)
	var raw = FileAccess.get_file_as_string(path)
	var trial = menu.after.duplicate()
	press(KEY_R)
	check(game.drill.tuning and game.drill.active and game.stats==trial and not menu.visible,"Trial uses the proposed equipment")
	check(game.gear!=gear and not is_same(game.gear.equipped[0],part),"Trial never borrows original items")
	for i in 90:
		game.step(1.0/60)
	var trial_total = game.drill.damage
	press(KEY_1)
	check(trial_total>0 and is_equal_approx(game.drill.samples[1],trial_total/1.5) and game.stats==old and game.elapsed==0 and game.drill.damage==0,"Compare against current hardware in a fresh range")
	tap(JOY_BUTTON_DPAD_DOWN)
	check(game.drill.stage_id==1 and game.stats==trial,"Controller returns to proposal")
	mouse(game.drill.comparison(0).get_center(),true)
	check(game.drill.stage_id==0 and game.stats==old,"Mouse switches to baseline")
	press(KEY_ESCAPE)
	check(game.gear==gear and menu.visible and game.stats==old and FileAccess.get_file_as_string(path)==raw,"Trial returns to the proposal with no save or cost")
	press(KEY_ENTER)
	press(KEY_LEFT)
	check(menu.armed and menu.target==3 and not part.has("tune"),"Confirm locks the chosen stat")
	press(KEY_ESCAPE)
	check(menu.visible and not menu.armed and gear.scrap==2400,"Escape cancels purchase")
	mouse(menu.APPLY.get_center(),true)
	mouse(menu.APPLY.get_center(),true)
	check(not menu.visible and game.stats==trial and part.tune.target==3 and part.tune.source==4,"Mouse applies preview")
	check(gear.scrap==2100 and gear.spores==2 and part.locked,"Charge scrap and spores once")
	check(part.mods=={"1":7,"4":9} and part.chip==2 and part.relic==7 and part.living,"Original roll, chip and hybrid properties intact")
	check(gear.builds.current(gear,0) and gear.builds.current(gear,1),"Both saved ships reference the tuned item")
	var saved = Gear.new()
	check(saved.restore(path) and saved.stats()==trial and saved.builds.current(saved,0) and saved.equipped[0].tune==part.tune,"Tuning survives JSON round trip")
	check(not tune.install(gear,part,4,3,3) and not tune.install(gear,part,1,3,3),"No duplicate charge and no second affix")
	check(not tune.install(gear,part,4,5,0) and gear.scrap==2100,"No accidental downgrade")
	tap(JOY_BUTTON_LEFT_SHOULDER)
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(menu.visible and not game.workshop.visible and menu.grade==3,"Controller opens tuned part")
	tap(JOY_BUTTON_Y)
	check(menu.source==4,"Source stays fixed until reset")
	menu.select_target(5)
	tap(JOY_BUTTON_A)
	tap(JOY_BUTTON_A)
	check(not menu.visible and gear.scrap==1800 and gear.spores==2 and part.tune.target==5,"Moving a graded bonus preserves spore investment")
	mouse(menu.ENTRY.get_center(),true)
	press(KEY_DELETE)
	check(menu.resetting and menu.after==old and part.has("tune"),"Preview factory reset")
	press(KEY_ESCAPE)
	check(not menu.resetting and part.has("tune"),"Reset is cancellable")
	tap(JOY_BUTTON_START)
	tap(JOY_BUTTON_A)
	check(not menu.visible and not part.has("tune") and part.locked and game.stats==old and gear.scrap==1800 and gear.spores==2,"Restore exact original, no refund")
	var wing = gear.supports[1]
	game.selected = Gear.SUPPORT+1
	press(KEY_V)
	check(menu.visible and menu.mount==9 and menu.sources==[-1] and is_same(menu.candidate[8],gear.supports[0]),"Blank right wing tunes independently")
	press(KEY_3)
	check(menu.grade==0 and not tune.install(gear,wing,-1,4,1),"Grade gated by item level")
	menu.select_target(4)
	press(KEY_ENTER)
	press(KEY_ENTER)
	check(wing.tune.target==4 and game.stats[4]==old[4]+17 and gear.scrap==1725 and wing.locked,"Level one part gains shield")
	var sample = gear.cargo[0]
	sample.level = 7
	var source = tune.sources(sample).front()
	var target = 1
	while not tune.allowed(sample,source,target):
		target += 1
	gear.spores = 4
	check(tune.install(gear,sample,source,target,1) and gear.spores==3,"Level four grade costs one spore")
	check(tune.install(gear,sample,source,target,2) and gear.spores==1,"Higher grade charges difference")
	check(not tune.install(gear,sample.duplicate(true),source,target,2),"Unowned copy rejected")
	gear.save_game(path)
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	for bad in [null,[],{},{"source":-1,"target":1,"grade":1},{"source":-1,"target":8,"grade":0},{"source":0,"target":3,"grade":0},{"source":-1,"target":3,"grade":-1},{"source":-1,"target":3.2,"grade":0},{"source":-1,"target":2,"grade":true}]:
		data.supports[1].tune = bad
		var f = FileAccess.open(path,FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
		check(not saved.restore(path),"Reject malformed or over-level tuning")
	gear.save_game(path)
	game.selected = 0
	game.launch()
	press(KEY_I)
	press(KEY_U)
	press(KEY_F2)
	check(game.ship_ui.page=="upgrade" and game.flying and game.dock and not game.drill.active,"No nested trials in a paused sortie")
	press(KEY_ESCAPE)
	game.finish(false)

func test_overrun(path):
	seed(251)
	game.sector = 0
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.dock = true
	game.set_option("difficulty",1)
	game.front.open(game.Frontend.Page.ROUTES)
	var battle = game.command
	var front = game.front
	var signature = Gear.Signature
	check(front.rank==0 and not front.hunts,"Normal sectors by default")
	tap(JOY_BUTTON_LEFT_STICK)
	check(front.rank==1,"Controller opens Overrun")
	press(KEY_C)
	check(front.rank==0 and front.hunts,"Hunts cancel Overrun")
	mouse(front.RANK.get_center(),true)
	check(front.rank==1 and not front.hunts,"Rank button returns to regular sectors")
	press(KEY_TAB)
	check(front.rank==0 and front.secret_page,"Secret missions cancel Overrun")
	for i in 5:
		press(KEY_G)
		check(front.rank==i+1 and not front.secret_page,"Overrun rank %d"%(i+1))
	press(KEY_2)
	press(KEY_I)
	check(battle.pending==5 and not front.visible,"Refit before Overrun")
	press(KEY_1)
	check(battle.pending==0,"Number key selects standard patrol")
	press(KEY_ESCAPE)
	check(front.page==front.Page.TITLE,"Exit outfitting to title")
	front.open(front.Page.ROUTES)
	for i in 6:
		press(KEY_G)
	check(front.rank==0,"Cycle back to standard")
	for level in 4:
		for wave in [1,4,6]:
			game.options.values.difficulty = level
			battle.rank = 0
			game.story.active = false
			battle.begin(game)
			game.wave = wave
			game.beat = 1
			battle.intercept(game)
			var expect = (level>0 and wave==4) or (level>=2 and wave==6) or level==3
			check((battle.approach>0)==expect,"Commander schedule difficulty %d wave %d"%[level,wave])
	game.options.values.difficulty = 1
	press(KEY_1)
	press(KEY_G)
	press(KEY_ENTER)
	check(battle.rank==1 and game.record_id()=="overrun-0-1" and game.recorder.session.name.contains("Overrun"),"Separate score and log for rank")
	game.wave = 1
	game.beat = 1
	battle.intercept(game)
	check(battle.approach>0 and not battle.leader,"Arrival warning")
	battle.tick(game,1.7)
	check(battle.leader and battle.pattern==0 and battle.satellites.size()==2,"Shield group enters")
	var unit = battle.leader
	var hp = unit.hp
	game.strike(unit,100)
	check(is_equal_approx(unit.hp,hp-12.0),"Two drones absorb 88 percent")
	game.strike(battle.satellites[0],99999)
	game.strike(unit,100)
	check(is_equal_approx(unit.hp,hp-58.0),"Single drone absorbs 54 percent")
	game.strike(battle.satellites[0],99999)
	game.strike(unit,100)
	check(is_equal_approx(unit.hp,hp-158.0),"Both drones down")
	game.strike(unit,99999)
	check(not battle.leader and battle.defeated==1 and battle.satellites.is_empty(),"Captain death clears escort")
	game.wave = 4
	battle.intercept(game)
	battle.tick(game,1.7)
	battle.shoot(game)
	check(battle.pattern==1 and battle.satellites.size()==2,"Howitzer deploys two mines")
	var mine = battle.satellites.back()
	game.strike(battle.satellites.front(),99999)
	check(battle.satellites.size()==1,"Mine can be disarmed")
	game.pilot = mine.target
	game.immune = 0
	var health = game.hull+game.shield
	battle.support(game,2.61)
	check(battle.satellites.is_empty() and game.hull+game.shield<health,"Undisarmed mine detonates")
	game.strike(battle.leader,99999)
	game.wave = 6
	battle.intercept(game)
	battle.tick(game,1.7)
	battle.leader.age = 5
	battle.link_clock = 2.14
	battle.support(game,.02)
	check(battle.pattern==2 and not battle.linked,"Link warns before energizing")
	game.pilot = (battle.satellites[0].pos+battle.satellites[1].pos)*.5
	game.immune = 0
	health = game.hull+game.shield
	battle.support(game,.45)
	check(battle.linked and game.hull+game.shield<health,"Hot link causes damage")
	game.strike(battle.satellites.front(),99999)
	check(not battle.linked,"Destroy one prism to sever link")
	battle.leader.age = battle.TIME+1
	battle.leader.pos.y = -161
	battle.tick(game,.1)
	check(not battle.leader and not battle.satellites and battle.escaped==1 and battle.defeated==2,"Surviving squad escapes, no free kill")
	var previous = gear.scrap
	var gained = gear.spores
	game.finish(true)
	var reward = gear.cargo.filter(func(part): return part and part.has("signature"))
	check(reward.size()==1 and reward[0].level==6 and reward[0].locked and gear.title(reward[0])=="Sentry","Two of three wins pinned signature")
	check(game.prize.relic==0 and gear.spores==gained+2 and gear.scrap==previous+150,"Sector relic and extra rewards")
	check(gear.records["overrun-0-1"].wins==1 and not gear.records.has("0"),"Keep Overrun records independent")
	press(KEY_ENTER)
	check(front.visible and front.rank==1 and front.selection==0,"Return to chosen rank")
	for j in 4:
		press(KEY_G)
	press(KEY_3)
	press(KEY_ENTER)
	check(battle.rank==5 and game.sector==2 and battle.defeated==0,"Fresh ranked sortie")
	game.elapsed = 15
	battle.flank_attack(game,.01)
	var lanes = battle.flanks.duplicate()
	check(lanes.size()==3 and game.shots.is_empty(),"Twelve rounds telegraphed by three lanes")
	game.pilot.y = 175
	battle.flank_attack(game,1.8)
	check(game.shots.size()==12 and game.shots[0].pos==lanes.front() and game.shots[0].bad and game.shots[0].v.y==0,"Flank locks cannot track evasive input")
	game.pulse()
	check(game.shots.is_empty(),"Pulse intercepts flanking shots")
	game.finish(true)
	check(not game.debrief.contains("Stormglass"),"Clearing without two commanders awards no bonus weapon")
	press(KEY_ENTER)
	press(KEY_G)
	press(KEY_ENTER)
	check(battle.rank==0 and not battle.flanks and game.record_id()=="2","No leaked modifiers on retry")
	gear.supports[0] = signature.weapon(gear,0,5)
	gear.equipped[1] = signature.weapon(gear,1,5)
	gear.equipped[0] = signature.weapon(gear,2,5)
	game.refresh()
	game.shield = game.stats[4]
	game.support.command(game,0)
	check(game.signatures.screens[0]==3 and game.support.charge[0]==0,"Sentry can deploy at full shield")
	game.shoot(game.support.position[0],Vector2.DOWN*90,19,true)
	check(game.signatures.block(game,game.shots.back()) and game.shots.is_empty(),"Wing screen catches hostile shots")
	game.signatures.tick(game,3.01)
	check(game.signatures.screens[0]<=0,"Screens expire")
	game.arsenal.missiles(game,1)
	check(game.shots.all(func(b): return b.fx=="rocket"),"Backdraft normal first salvo")
	game.shots.clear()
	game.arsenal.missiles(game,1)
	check(game.shots.all(func(b): return b.fx=="bomb" and b.radius==198),"Backdraft explosive second salvo")
	game.shots.clear()
	game.arsenal.volley = 2
	game.fire()
	check(game.shots.filter(func(b): return b.fx=="arc").size()==3,"Stormglass splits third volley")
	game.finish(false)
	var save = Gear.new()
	check(save.restore(path) and save.equipped[0].signature==2 and save.equipped[1].signature==1 and save.supports[0].signature==0,"All three weapon types persist")
	var bad = gear.graft(0)
	bad.signature = 2
	check(not signature.valid(bad),"Reject a living item bearing another weapon's mark")
	for v in [-1,3,1,2.5,"2",true]:
		var copy = gear.equipped[0].duplicate(true)
		copy.signature = v
		check(not signature.valid(copy),"Reject invalid signature")

func test_convoy(path):
	seed(115)
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.front.hide()
	game.set_option("difficulty",1)
	var field = game.field
	var traffic = field.convoy
	for z in 3:
		game.sector = z
		game.launch()
		var spores = gear.spores
		check(traffic.groups.size()==4 and traffic.secured==0,"Four supply lines per sector")
		for i in 4:
			var pack = traffic.groups[i]
			var plane = field.planes[i]
			var units = plane.sites.slice(-3)
			var curve = pack.path
			var route = pack.route
			var start = curve.sample_baked(0)*traffic.SCALE
			var end = curve.sample_baked(curve.get_baked_length())*traffic.SCALE
			start.y += plane.base+pack.start*field.SPEED
			end.y += plane.base+(pack.start+(curve.get_baked_length()-156)/traffic.SPEED[route])*field.SPEED
			check((start.y<30 or start.x< -50 or start.x>1490) and (end.y>905 or end.x< -50 or end.x>1490),"Enter and leave outside play area %d"%route)
			game.elapsed = pack.start+[11,6.4,5.8,4,3.9,3.8][route]
			field.tick(game,.02)
			check(units.all(func(e):return e in field.targets),"Three interceptable vehicles %d"%route)
			var local = units[1].local
			var pos = units[1].pos
			field.position_planes(game.elapsed+.25)
			check(local.distance_to(units[1].local)>12,"Moving relative to ground")
			field.position_planes(game.elapsed)
			check(pos.is_equal_approx(units[1].pos),"Vehicle path tied to terrain clock")
			if i==0:
				game.shots.clear()
				traffic.tick(game,units[0],1.41)
				check(game.shots.size()==3 and game.shots[0].fx==traffic.AMMO[z],"Three themed rounds")
				game.shoot(units[0].pos,Vector2.UP*700,900,false,true,"rocket")
				field.hit(game,game.shots.back())
				check(units[0].hp==units[0].max,"Seeking weapons ignore moving ground targets")
			for n in [2,0,1]:
				game.shoot(units[n].pos,Vector2.UP*700,800)
				field.hit(game,game.shots.back())
			check(pack.won and pack.guards==0 and traffic.secured==i+1 and gear.spores==spores+i+1,"Two escorts first preserves the shipment")
			field.strike(game,units[1],999)
			field.position_planes(game.elapsed+.35)
			check(local==units[1].local and gear.spores==spores+i+1,"Wreck stops and cannot be looted twice")
		var saved = Gear.new()
		check(saved.restore(path) and saved.spores==gear.spores and saved.cargo.any(func(e): return Gear.Bio.alien(e) and e.slot==traffic.REWARD[z] and e.locked),"Four shipments save a protected living part")
		game.finish(false)
	game.sector = 0
	game.command.pending = 2
	game.launch()
	var team = field.planes.front().sites.slice(-3)
	game.elapsed = 16.16
	field.tick(game,.02)
	var before = gear.spores
	var target = game.spawn_enemy("heavy",500)
	target.pos = team[1].pos
	var previous = target.hp
	field.strike(game,team[1],999)
	check(team.all(func(u):return u.hp<=0) and gear.spores==before and target.hp<previous,"Cargo first consumes sample and blasts escorts and aircraft")
	check(game.recorder.session.ground==3 and traffic.groups.front().lost,"Three separate ground kills recorded")
	game.finish(false)
	gear.maps[0] = true
	game.pending_secret = true
	game.launch()
	check(traffic.groups.is_empty() and traffic.secured==0 and field.planes.all(func(p):return p.sites.size()==3),"Secret objectives unaffected")
	game.finish(false)

func test_inspection(path):
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.front.hide()
	game.flying = false
	game.dock = true
	game.selected = 32
	game.refresh()
	game.persist()
	var before = FileAccess.get_file_as_bytes(path)
	var yard = game.yard
	var view = yard.inspection
	press(KEY_O)
	mouse(view.INSPECT.get_center(),true)
	check(yard.visible and view.room and view.room.pieces.size()==11,"Open inspection rig with all mounts")
	var rig = view.room
	check(rig.stage.get_child_count()>=17 and rig.hull.mesh.get_surface_count()==1,"3D hull and modular fittings")
	var first = rig.pieces.front().front()
	var normal = view.point(first)
	check(normal!=view.point(rig.pieces[0].back()),"Two distinct gun ports")
	mouse(view.SPREAD.get_center(),true)
	view.step(yard,1)
	check(view.amount==1 and normal.distance_to(view.point(first))>10 and view.point(first)!=view.point(first,true),"Separate the main gun from its attachment")
	var sensor = view.point(rig.pieces[2].front())
	mouse(sensor,true)
	mouse(sensor,false)
	check(yard.mount==2 and rig.focused==2,"Pick projected sensor")
	var p = view.AREA.get_center()
	mouse(p,true)
	var drag = InputEventMouseMotion.new()
	drag.relative = Vector2(121,81)
	drag.position = p+drag.relative
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(drag)
	mouse(drag.position,false)
	view.step(yard,.1)
	check(view.yaw!=view.YAW and view.tilt!=view.TILT and yard.mount==2 and not view.dragging,"Orbit independently from picking")
	for i in 8:
		mouse(p,true,MOUSE_BUTTON_WHEEL_UP)
	view.step(yard,.1)
	check(view.ratio==2.5 and view.point(rig.pieces[2].front()).distance_to(p)<1,"Zoom around the chosen socket")
	mouse(view.RESET.get_center(),true)
	view.step(yard,.5)
	check(view.ratio==1 and view.amount==0 and view.yaw==view.YAW,"Restore camera")
	var left = view.point(rig.pieces[0].front())
	mouse(left,true)
	mouse(left,false)
	view.zoom(1.5)
	view.step(yard,.1)
	check(yard.mount==0 and rig.side_focus==-1 and view.point(rig.pieces[0].front()).distance_to(p)<1,"Zoom toward the clicked barrel")
	yard.select_port(2)
	press(KEY_RIGHT)
	check(yard.mode==1 and yard.candidate[2].model==1,"Compare without leaving inspection")
	press(KEY_TAB)
	check(yard.full and rig.vines.get_child_count()>=11,"Brood vessels have physical conduits")
	press(KEY_TAB)
	check(not yard.full and rig.vines.get_child_count()==0,"Switch back without leftover veins")
	check(before==FileAccess.get_file_as_bytes(path),"Inspection never writes the profile")
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	axis(JOY_AXIS_RIGHT_X,.83)
	view.step(yard,.5)
	check(view.expanded and view.yaw!=view.YAW,"Controller separation and orbit")
	axis(JOY_AXIS_RIGHT_X,0)
	tap(JOY_BUTTON_LEFT_SHOULDER)
	check(not view.room and yard.visible,"Controller returns to plan view")
	for id in [1,2,3]:
		gear.airframe = id
		gear.core = id
		press(KEY_I)
		check(view.room.variant==id and view.room.pieces.size()==11,"Build inspection rig for airframe %d"%id)
		press(KEY_ESCAPE)
	check(yard.visible and not view.room,"Escape closes only the active layer")
	gear.airframe = 0
	gear.core = -1
	press(KEY_I)
	press(KEY_R)
	check(game.drill.active and not yard.visible and not view.room,"Inspection to firing range frees viewport")
	press(KEY_ESCAPE)
	check(yard.visible and not view.room and game.dock,"Return to plan after trial")
	press(KEY_ESCAPE)

func test_affixes(path):
	seed(1729)
	game.gear = Gear.new()
	var gear = game.gear
	game.front.hide()
	game.sector = 0
	game.flying = false
	game.dock = true
	game.set_option("difficulty",1)
	gear.initial()
	var traits = game.traits
	var ids = {}
	for i in 120:
		var sample = Gear.Affix.mark(gear.roll(-1,i%4))
		if sample.tier==2:
			ids[sample.affix] = true
		elif sample.has("affix"):
			ids["bad"] = true
	check(ids.size()==8 and not ids.has("bad"),"Only epic field loot gains one of eight traits")
	for i in 8:
		var item = gear.roll(i,2,0)
		item.affix = i
		gear.equipped[i] = item
		for n in 4:
			item.level = 1+3*n
			check(traits.valid(item) and traits.grade(item)==n+1 and traits.detail(item)!="","Trait at grade %d"%n)
	gear.supports[1] = gear.roll(8,2,1)
	gear.supports[1].affix = traits.LUNGE
	game.launch()
	check(traits.active==[4,4,4,4,4,4,4,4],"Best copy of each trait wins")
	var foe = game.spawn_enemy("heavy",720)
	foe.max = 10000
	foe.hp = foe.max
	foe.pos = game.pilot+Vector2.UP*261
	game.strike(foe,100)
	check(foe.hp==9900,"Outside Lunge range")
	foe.pos.y += 2
	game.strike(foe,100)
	check(foe.hp==9725,"Lunge gun damage")
	game.velocity = Vector2.ZERO
	traits.tick(game,.72)
	game.strike(foe,100)
	check(foe.hp==9485 and traits.near,"Anchor and Lunge add together")
	game.velocity = Vector2(20,0)
	traits.tick(game,.02)
	game.strike(foe,100,game.Logbook.MISSILES)
	check(foe.hp==9385 and traits.idle==0,"Moving unlocks Anchor and gun bonuses ignore missiles")
	foe.hp = 3500
	game.strike(foe,100,game.Logbook.MISSILES)
	check(is_equal_approx(foe.hp,3305.0),"Cull scales against damaged aircraft")
	game.strike(foe,100,game.Logbook.AFT)
	check(is_equal_approx(foe.hp,3205.0),"Cull does not affect rear shots")
	game.steer(1.0/60,Vector2.RIGHT,true)
	check(game.shots.size()==5 and game.shots.all(func(b): return b.guided and b.channel==game.Logbook.MISSILES),"Salvo dash fires five rockets")
	game.shots.clear()
	game.immune = 0
	for i in 4:
		game.shoot(game.pilot+Vector2(39,-4),Vector2.DOWN*300,2,true)
		game.update_shots(.02)
	check(traits.grazes==0 and is_equal_approx(game.overdrive,3.0),"Four separate close passes earn overdrive")
	game.update_shots(.02)
	check(traits.grazes==0,"A round can graze only once")
	game.shots.clear()
	game.support.charge = [0.0,.67]
	game.take_drop({"item":gear.roll()})
	check(game.support.charge==[.5,1.0],"Pickup charges each wing up to its limit")
	for i in 5:
		var ship = game.spawn_enemy("dart")
		ship.pos = Vector2(135,145)
		game.strike(ship,999)
	check(game.shots.size()==14 and game.shots.all(func(b):return b.channel==game.Logbook.POWERS),"Wildfire launches an outward volley after five kills")
	game.shield = 0
	game.hull = 32
	game.damage(12)
	check(is_equal_approx(game.hull,96.0) and traits.spent,"Reprieve triggers once on low hull")
	var part = gear.equipped[6]
	gear.equipped[6] = null
	game.refresh()
	gear.equipped[6] = part
	game.refresh()
	game.immune = 0
	game.hull = 32
	game.damage(12)
	check(game.hull==20 and traits.spent,"Refitting cannot grant a second repair")
	game.finish(false)
	var saved = Gear.new()
	check(saved.restore(path) and saved.equipped==gear.equipped and saved.supports==gear.supports,"All traits survive a round trip")
	game.launch()
	check(traits.spent==false and traits.idle==0 and traits.grazes==0,"Flight resets trait state")
	game.finish(false)
	for value in [true,-1,8,2.1,"4",null]:
		var bad = gear.equipped[0].duplicate(true)
		bad.affix = value
		check(not Gear.Affix.valid(bad),"Invalid epic trait")
	var wrong = gear.graft(1)
	wrong.affix = 0
	check(not Gear.Affix.valid(wrong),"Living legendary cannot carry an epic trait")
	var numbers = []
	for mask in 4:
		var preview = (gear.equipped+gear.supports).duplicate(true)
		for n in preview.size():
			if n>1 or not (mask&(1<<n)):
				preview[n].erase("affix")
			if n in [1,8,9,10]:
				preview[n] = null
		# Mount Anchor on the reactor so only the main gun fires in this trial.
		if mask&2:
			preview[3].affix = traits.ANCHOR
		game.drill.begin(game,0,0,0,preview)
		game.point_ship(Vector2(720,616))
		game.pilot = Vector2(720,616)
		game.stats[2] = 0
		game.auto_fire = true
		for enemy in game.enemies:
			enemy.hp = 100000
			enemy.max = 100000
		for i in 600:
			game.step(1.0/60)
		numbers.append(snappedf(game.drill.damage/10,.01))
		game.drill.stop(game)
		game.yard.hide()
	print("Range DPS at 196 units / standard, Lunge, Anchor, both ",numbers)
	check(numbers[0]>0 and absf(numbers[1]/numbers[0]-1.75)<.01,"Measured Lunge bonus in range")
	check(numbers[2]/numbers[0]>1.5 and numbers[2]/numbers[0]<1.65,"Anchor includes the time to hold position")
	check(absf(numbers[3]-numbers[1]-numbers[2]+numbers[0])<.1,"Distinct effects combine additively over a ten second trial")

func test_charged():
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.front.hide()
	game.sector = 0
	game.set_option("difficulty",1)
	var charge = game.charged
	for mode in 6:
		gear.equipped[0] = gear.roll(0,2,mode)
		game.launch()
		check(charge.reserve==0 and charge.traces.is_empty(),"No charge on launch")
		for i in 6:
			var target = game.spawn_enemy("heavy")
			target.pos = Vector2(720,190+83*i)
			target.max = 8000
			target.hp = 8000
		charge.tick(game,7.79)
		check(floori(charge.reserve)==2,"Two whole cells")
		charge.tick(game,.03)
		check(charge.reserve==3,"Full level one charge")
		mouse(game.support.COMMANDS[2].get_center(),true)
		check(not charge.requested,"Clicking another command preserves reserve")
		match mode:
			0,3: press(KEY_SPACE)
			1,4: mouse(Vector2(510,395),true)
			2: tap(JOY_BUTTON_A)
			5:
				axis(JOY_AXIS_TRIGGER_RIGHT,.81)
				axis(JOY_AXIS_TRIGGER_RIGHT,0)
		charge.tick(game,.01)
		check(charge.last==mode and charge.paid==3 and charge.reserve==0 and not charge.requested,"Spend charge on mode %d"%mode)
		match mode:
			0: check(charge.traces.size()==1 and game.enemies.all(func(e):return e.hp<e.max),"Plasma pierces rows")
			1: check(charge.traces.size()==2 and charge.traces[0].points[0].x<720 and charge.traces[0].points[1].x>720,"Twin beams converge")
			2: check(game.shots.size()==17 and game.shots[0].v.x<0 and game.shots.back().v.x>0,"Full fan body and angles")
			3: check(charge.traces.size()==6 and game.enemies.all(func(e):return e.hp<e.max),"Cascade hits each target once")
			4: check(charge.traces.size()==7 and game.recorder.session.total>0,"Sunrail broadside")
			5: check(game.shots.size()==8 and game.shots.all(func(b):return b.guided and b.channel==game.Logbook.GUN),"Guided drone swarm attributed to gun")
		charge.tick(game,.31)
		check(charge.traces.is_empty() and charge.flash<=0,"Burst marks fade")
		game.finish(false)
	gear.equipped[0] = gear.roll(0,2,0)
	gear.equipped[0].level = 10
	game.launch()
	charge.tick(game,5.8)
	check(charge.reserve==3,"Faster at max level")
	game.damage(4)
	check(charge.reserve==2,"Take a hit to lose one cell")
	game.damage(4)
	check(charge.reserve==2,"Immunity also protects charge")
	press(KEY_SPACE)
	press(KEY_I)
	check(game.dock and not charge.requested,"Pause drops queued discharge")
	gear.equipped[0] = gear.roll(0,2,2)
	game.refresh()
	press(KEY_I)
	var old_keys = game.keys.codes.duplicate()
	game.keys.codes[4] = KEY_J
	press(KEY_SPACE)
	check(not charge.requested,"Reassigned fire key no longer discharges")
	press(KEY_J)
	charge.tick(game,.1)
	check(charge.paid==2 and charge.last==2 and charge.reserve>0 and charge.reserve<.1,"Refit keeps partial charge and remapped input")
	game.keys.codes = old_keys
	gear.equipped[0] = null
	charge.tick(game,12)
	check(charge.reserve<.1,"No charging on backup fire")
	game.finish(false)
	game.drill.begin(game,0,1)
	charge.tick(game,10)
	mouse(Vector2(620,620),true)
	game.step(1.0/60)
	check(charge.paid==3 and game.drill.damage>0,"Full discharge in the range")
	game.drill.stop(game)
	game.workshop.hide()

func test_vault(path):
	game.gear = Gear.new()
	var inv = game.gear
	inv.initial()
	game.refresh()
	game.set_option("difficulty",1)
	var vault = game.vault
	var f = game.front
	var saved = Gear.new()
	var field = game.field
	game.dock = true
	f.open(game.Frontend.Page.ROUTES)
	press(KEY_TAB)
	mouse(f.VAULTS.get_center(),true)
	press(KEY_ENTER)
	press(KEY_I)
	check(f.visible and f.vault_page and not game.flying,"Closed vault rejects refit and launch")
	tap(JOY_BUTTON_RIGHT_STICK)
	check(f.secret_page and not f.vault_page,"Controller returns to secret missions")
	for n in 3:
		inv.maps[n] = true
		press(KEY_1+n)
		press(KEY_ENTER)
		check(game.flying and game.secret and vault.active<0,"Start secret search")
		for plane in field.planes:
			for site in plane.sites:
				if site.objective:
					field.strike(game,site,1800)
					if field.progress<6:
						check(vault.life==0.0,"No ring before all six")
		check(field.progress==6 and field.cleared and vault.life>0,"Final marked site exposes ring")
		var point = vault.gate
		game.pilot = Vector2(712,790)
		vault.claim(game,10.1)
		check(not inv.vaults[n],"Uncollected key can expire")
		vault.reveal(game,point)
		game.pilot = vault.gate
		vault.claim(game,.01)
		check(vault.found and vault.life==0 and saved.restore(path) and saved.vaults[n],"Key saved on contact")
		game.finish(false)
		check("Vault unlocked" in game.debrief and inv.vaults[n],"Discovery survives failure")
		press(KEY_TAB)
		if n==1:
			tap(JOY_BUTTON_RIGHT_STICK)
		else:
			press(KEY_V)
		check(f.vault_page and f.selection==n,"Vault page selects this sector")
		press(KEY_I)
		check(vault.pending==n and game.dock,"Refit for guardian")
		if n==0:
			game.drill.begin(game,0,1)
			check(vault.active<0 and vault.pending==0,"Trial preserves pending vault")
			game.drill.stop(game)
			game.workshop.hide()
			mouse(Vector2(640,846),true)
			check(f.vault_page,"Click vault bar")
		press(KEY_ENTER)
		check(game.flying and vault.active==n and game.enemies.size()==3,"Start guardian")
		check(field.planes.is_empty() and not game.command.enabled and not game.secret,"Arena has no sector spawns")
		check(game.record_id()=="vault-"+str(n) and game.recorder.session.name==vault.NAMES[n],"Vault has own record")
		var core = vault.core
		for tick in 150:
			game.step(1.0/60)
		check(vault.seals.size()==2 and core.hp==core.max and not is_same(game.nearest(core.pos),core),"Guided weapons prefer exposed seals")
		game.shots.clear()
		vault.pattern(game)
		check([game.shots,vault.vents,game.beams][n].size()>=2,"Guardian patterns")
		for stage in 2:
			var hp = core.hp
			for part in vault.seals.duplicate():
				game.strike(core,999999)
				check(core.hp==hp,"One seal is enough to stop lethal damage")
				game.strike(part,999999)
			game.strike(core,999999)
			game.step(1.0/60)
			if stage==0:
				check(vault.phase==1 and core.hp==core.max*.5 and vault.seals.size()==2,"Phase cannot be skipped with a critical")
		for tick in 90:
			if game.flying:
				game.step(1.0/60)
		check(game.victory and vault.broken==4 and game.outcome=="Guardian defeated","Vault victory")
		var part = game.prize
		check(part.vault==n and inv.title(part)==inv.Affix.SPECIMENS[n] and part.locked and part.level==6,"Pinned named specimen")
		check(saved.restore(path) and saved.records[game.record_id()].wins==1 and saved.cargo.any(func(item): return item and item.get("vault",-1)==n and item.affix==inv.Affix.TRAITS[n]),"Save and restore fixed trait")
		var wrong = part.duplicate(true)
		wrong.affix = (part.affix+1)%8
		check(not inv.Affix.valid(wrong),"Specimen rejects forged trait")
		press(KEY_ENTER)
		check(f.visible and f.vault_page and f.selection==n,"Debrief returns to the vault")
		press(KEY_TAB)
	press(KEY_V)
	press(KEY_ENTER)
	game.elapsed = vault.LIMIT
	game.step(.01)
	check(game.outcome=="Vault sealed" and game.prize==null,"No reward on timeout")
	press(KEY_ENTER)
	press(KEY_TAB)
	press(KEY_TAB)
	press(KEY_ENTER)
	check(vault.active<0 and vault.seals.is_empty() and vault.vents.is_empty() and not game.secret and not vault.found,"Clean next sector")
	for i in 3:
		inv.equipped[inv.Affix.SLOTS[i]] = inv.specimen(i,3)
	game.refresh()
	game.hull = 13
	game.overdrive = 1
	for i in 3:
		game.biology.critical(game)
	check(game.hull==17,"Tideglass repairs after three overdrive criticals")
	var target = game.spawn_enemy("heavy")
	target.pos = Vector2(720,330)
	game.traits.dash(game)
	check(game.shots.size()==4 and game.shots.all(func(b): return b.fx=="bomb" and b.brood),"Caldera fires four living bombs at grade three")
	game.arsenal.impact(game,game.shots[0],target)
	check(game.shots.filter(func(b): return b.fx=="spine").size()==6,"Six spines per impact")
	game.traits.hit(game)
	game.traits.hit(game)
	check(game.traits.spent and game.shots.filter(func(b): return b.fx=="spore").size()==8,"Afterimage rescue casts one ring")
	game.finish(false)

func test_links(path):
	var fx = game.reactions
	game.gear = Gear.new()
	var inv = game.gear
	inv.initial()
	game.refresh()
	game.dock = true
	game.front.hide()
	game.selected = 32
	game.set_option("difficulty",1)
	press(KEY_K)
	var menu = game.loadout
	check(menu.visible and not menu.links.shown,"Socket list opens")
	mouse(menu.links.TAB.get_center(),true)
	check(menu.links.shown and menu.links.index==0,"Weapon links by mouse")
	tap(JOY_BUTTON_DPAD_RIGHT)
	tap(JOY_BUTTON_A)
	check(not menu.links.shown and menu.mount==1,"Inspect missile socket with controller")
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(menu.links.shown and menu.links.index==1,"Link view by controller")
	press(KEY_5)
	check(not menu.links.shown and menu.mount==10,"Rear gun shortcut")
	press(KEY_L)
	mouse(menu.links.tile(2).get_center(),true)
	check(menu.mount==8 and not menu.links.shown,"Port wing shortcut")
	press(KEY_L)
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	check(not menu.visible and game.dock,"Link panel leaves socket selection intact")
	var weapon = inv.equipped[0]
	var rack = inv.equipped[1]
	weapon.level = 7
	rack.level = 7
	inv.equipped[4].level = 4
	inv.equipped[4].chip = 3
	for chip in [-1,0,1,2,3]:
		if chip>=0:
			weapon.chip = chip
			rack.chip = chip
		game.launch()
		check(not fx.enabled,"Hull colors never prime a link")
		var e = game.spawn_enemy("heavy")
		e.pos = Vector2(690,215)
		var hp = e.hp
		game.strike(e,12,game.Logbook.GUN)
		game.strike(e,12,game.Logbook.MISSILES)
		check(e.hp==hp-24 and fx.counts.count(0)==6,"Empty and matching sockets keep base damage")
		game.finish(false)
	for n in 6:
		var colors = fx.PAIRS[n]
		weapon.chip = colors[0]
		rack.chip = colors[1]
		game.launch()
		check(fx.enabled and fx.cooldown<=0 and fx.counts.count(0)==6,"Fresh links")
		var e = game.spawn_enemy("heavy")
		e.pos = Vector2(720,348)
		e.hp = 20000
		e.mark = 644.0
		e.max = e.hp
		for i in 4:
			var foe = game.spawn_enemy("heavy")
			foe.pos = Vector2(835+i*86,318)
			foe.hp = 2500
		game.strike(e,10,game.Logbook.GUN)
		game.strike(e,10,game.Logbook.GUN,colors[1])
		game.strike(e,10,game.Logbook.POWERS)
		check(fx.counts[n]==0,"Same mount and secondary damage never link")
		game.elapsed += fx.WINDOW+.01
		game.strike(e,10,game.Logbook.GUN)
		check(fx.counts[n]==0,"Expired marks stay expired")
		game.shield = 0
		var before = e.hp
		game.strike(e,100,game.Logbook.MISSILES)
		check(fx.counts[n]==1 and fx.cooldown>0,"Trigger link %d"%n)
		check(e.mark==644.0,"Chip mark does not change rival aim")
		check(is_equal_approx(float(before-e.hp),130.0 if n==0 else 100.0),"Breach applies on triggering shot")
		game.refresh()
		game.strike(e,10,game.Logbook.GUN)
		game.strike(e,10,game.Logbook.MISSILES)
		check(fx.counts[n]==1,"Refitting cannot clear cooldown")
		match n:
			fx.BREACH:
				game.elapsed += 3.1
				before = e.hp
				game.strike(e,100)
				check(e.hp==before-100,"Breach expires")
			fx.ARC:
				check(fx.arcs.size()==3,"Three lightning arcs")
				fx.tick(game,.05)
				var subtotal = game.recorder.session.total
				check(game.enemies.filter(func(foe): return foe.hp<2500).size()==3,"Arc damages separate targets")
				fx.tick(game,.02)
				check(subtotal==game.recorder.session.total,"Lightning only strikes once")
			fx.FLARE:
				check(game.shots.size()==10 and game.shots.all(func(s): return s.channel==game.Logbook.POWERS and s.socket<0),"No recursion from shrapnel")
			fx.TRANSFER:
				check(game.shield==10,"Induction restores shields")
			fx.STASIS:
				game.shoot(e.pos,Vector2(100,0),1,true)
				game.shoot(e.pos+Vector2(0,300),Vector2(100,0),1,true)
				var p = game.shots[0].pos
				game.update_shots(.1)
				check(is_equal_approx(game.shots[0].pos.x-p.x,.35*(game.shots[1].pos.x-p.x)),"Stasis affects only nearby hostile rounds")
			fx.SURGE:
				check(game.charged.reserve==.5,"Surge adds half a cell")
		fx.tick(game,2.1)
		check(fx.zones.is_empty() and fx.bursts.is_empty() and fx.arcs.is_empty(),"Temporary effects expire")
		game.strike(e,1,game.Logbook.MISSILES)
		game.strike(e,1,game.Logbook.GUN)
		check(fx.counts[n]==2,"Reverse order works")
		game.finish(false)
		check(game.recorder.session.links[n]==2,"Flight log stores reaction count")
	game.launch()
	game.shoot(game.pilot,Vector2.UP*700,10)
	weapon.chip = 0
	game.refresh()
	check(game.shots.back().socket==2 and fx.color(game.Logbook.GUN)==0,"In-flight refit preserves already fired payloads")
	game.finish(false)
	var copy = Gear.new()
	check(copy.restore(path) and fx.read(copy.equipped+copy.supports)==fx.socket,"Links derive from saved equipment")

func test_specialists(path):
	game.gear = Gear.new()
	game.gear.initial()
	game.refresh()
	game.front.open(game.Frontend.Page.GUIDEBOOK)
	for i in 4:
		press(KEY_TAB)
	check(game.front.selection==4,"Specialists accessible by keyboard")
	press(KEY_TAB)
	check(game.front.selection==5,"Illustrated interceptions page")
	press(KEY_TAB)
	check(game.front.selection==6,"Refit guide")
	press(KEY_TAB)
	check(game.front.selection==7,"Practice guide")
	press(KEY_TAB)
	check(game.front.selection==game.front.EXPLORE_TAB,"Explore guide")
	press(KEY_TAB)
	check(game.front.selection==0,"Manual wraps")
	mouse(game.front.manual_tab(4).get_center(),true)
	check(game.front.selection==4,"Specialists accessible by pointer")
	game.front.hide()
	var s = game.specialists
	game.sector = 0
	for difficulty in 4:
		game.set_option("difficulty",difficulty)
		game.launch()
		for wave in range(1,7):
			game.wave = wave
			for beat in 8:
				game.beat = beat
				s.dispatch(game)
		check(s.sent==2*difficulty,"Specialist count at difficulty %d"%difficulty)
		game.finish(false)
	game.set_option("difficulty",1)
	game.command.pending = 3
	game.launch()
	game.beat = 5
	s.dispatch(game)
	check(s.sent==1 and game.enemies.size()==1,"Overrun calls first specialist")
	game.finish(false)
	var saved = game.Gear.new()
	for n in 6:
		game.launch()
		var e = s.spawn(game,n)
		for tick in 76:
			game.move_enemy(e,1.0/60)
		check(e.phase=="lock" and e.stagger==0,"Specialist opens with warning")
		var attack = [game.Logbook.GUN,game.Logbook.MISSILES,game.Logbook.RIGHT][s.WEAK[n]]
		game.strike(e,e.limit*.20,game.Logbook.POWERS)
		check(e.phase=="lock" and e.stagger<e.limit*.21,"Ordinary damage builds partial stagger")
		game.strike(e,e.limit*.28,attack)
		check(e.phase=="stunned" and s.breaks==1 and e.disrupted,"Matching counter interrupts %d"%n)
		game.strike(e,99999)
		check(game.drops.size()==1 and game.drops[0].has("item") and s.wins==1,"Specialist pays out one part")
		var item = game.drops[0].item
		check(item.tier==2 and item.affix==s.TRAIT[n] and item.chip==s.CHIPS[n] and item.level==4,"Socketed trait payout")
		game.finish(false)
		check(saved.restore(path) and saved.cargo.any(func(p): return p and p.get("affix",-1)==s.TRAIT[n] and p.get("chip",-1)==s.CHIPS[n]),"Specialist reward survives restart")
		game.launch()
		game.pilot = Vector2(720,617)
		e = s.spawn(game,n)
		e.pos = Vector2(720,196)
		s.prepare(game,e)
		game.move_enemy(e,1.5)
		for i in 66:
			game.move_enemy(e,1.0/60)
		match n:
			0: check(game.shots.filter(func(b): return b.fx=="seeker").size()==4,"Kite seeker volley")
			1: check(game.shield==game.stats[4]-34,"Siphon drains shield in marked zone")
			2: check(game.shield==game.stats[4]-32,"Prism strikes only once")
			3: check(game.shield==game.stats[4]-33,"Razorbill crossing strike")
			4: check(game.shots.size()==28,"Two Locust rings")
			5:
				for i in 32:
					game.move_enemy(e,1.0/60)
				check(game.shots.size()==36,"Nine spiraling Pulsar salvos")
		for i in 900:
			if not e in game.enemies:
				break
			game.move_enemy(e,1.0/60)
		check(not e in game.enemies and s.routed==1 and game.drops.is_empty(),"Specialist retreats after two attacks")
		game.finish(false)
	game.launch()
	var e = s.spawn(game,2)
	e.pos = Vector2(720,205)
	s.prepare(game,e)
	game.pilot = Vector2(811,735)
	game.move_enemy(e,1.5)
	game.move_enemy(e,.2)
	check(game.shield==game.stats[4],"Dodge between sight lines")
	game.strike(e,99999)
	check(game.drops.is_empty() and s.wins==1,"No socketed part without interruption")
	game.finish(false)
	game.change_view()
	var gear = game.gear
	while gear.free_slot()!=-1:
		gear.collect(gear.roll(5,1))
	var spare = gear.roll(1,2)
	spare.affix = 4
	spare.chip = 0
	spare.level = 4
	check(gear.collect(spare) and gear.pending_rewards.size()==1,"Chipped epic waits in full storage")
	game.persist()
	check(saved.restore(path) and saved.pending_rewards.size()==1 and saved.pending_rewards.front().chip==0,"Pending chip preserved on disk")
	gear.put(0,null)
	gear.deliver_rewards()
	game.selected = 0
	game.storage.open()
	var count = gear.builds.stock[0]
	spare.locked = true
	press(KEY_U)
	check(spare.has("chip"),"Pin protects chip from storage removal")
	spare.locked = false
	mouse(game.storage.RECOVER.get_center(),true)
	check(not spare.has("chip") and gear.builds.stock[0]==count+1 and gear.can_recycle(spare),"Remove a stored chip without equipping")
	tap(JOY_BUTTON_RIGHT_STICK)
	check(saved.restore(path) and not saved.cargo[0].has("chip") and saved.builds.stock[0]==count+1,"No double recovery and stock saved")
	press(KEY_ESCAPE)

func test_mastery(path):
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.refresh()
	game.front.hide()
	game.dock = true
	game.sector = 0
	game.set_option("difficulty",1)
	var menu = game.master_panel
	var skills = game.mastery
	var copy = Gear.new()
	var part = gear.equipped[0]
	part.level = 10
	game.selected = 32
	gear.scrap = 230
	game.persist()
	var raw = FileAccess.get_file_as_string(path)
	press(KEY_U)
	check(menu.visible and menu.option==0,"Open mastery for maxed weapon")
	tap(JOY_BUTTON_DPAD_RIGHT)
	tap(JOY_BUTTON_X)
	check(game.drill.mastering and game.drill.active and game.gear!=gear and skills.branch[0]==1,"Controller starts mastery trial")
	press(KEY_1)
	check(game.drill.stage_id==0 and skills.branch[0]==0,"Compare first branch")
	mouse(game.drill.comparison(1).get_center(),true)
	check(skills.branch[0]==1,"Compare second branch by pointer")
	press(KEY_ESCAPE)
	check(menu.visible and not game.drill.mastering and game.gear==gear and not part.has("mastery") and FileAccess.get_file_as_string(path)==raw,"Trial spends nothing")
	tap(JOY_BUTTON_A)
	check(not menu.visible and part.mastery==1 and gear.scrap==230 and part.locked,"First branch choice is free and pinned")
	mouse(Vector2(1100,728),true)
	mouse(menu.card(0).get_center(),true)
	mouse(menu.APPLY.get_center(),true)
	check(menu.armed and gear.scrap==230 and part.mastery==1,"Paid change requests confirmation")
	press(KEY_ESCAPE)
	check(menu.visible and not menu.armed,"Cancel branch switch")
	press(KEY_ENTER)
	press(KEY_ENTER)
	check(part.mastery==0 and not menu.visible and gear.scrap==110,"Change branch for 120 scrap")
	check(copy.restore(path) and copy.equipped[0].mastery==0,"Mastery on disk")
	press(KEY_U)
	press(KEY_2)
	press(KEY_ENTER)
	check(not menu.armed and part.mastery==0 and gear.scrap==110,"Insufficient scrap keeps current branch")
	press(KEY_ESCAPE)
	var bad = part.duplicate(true)
	bad.level = 9
	check(not Gear.Mastery.valid(bad),"Reject mastery below level 10")
	bad.level = 10
	bad.mastery = 2
	check(not Gear.Mastery.valid(bad),"Reject unknown branch")
	game.selected = 0
	gear.cargo[0].level = 10
	press(KEY_U)
	press(KEY_ENTER)
	check(gear.cargo[0].mastery==0 and skills.branch[0]==0,"Stored item keeps its own branch")
	for choice in [0,1]:
		for item in gear.equipped+gear.supports:
			item.level = 10
			item.mastery = choice
		game.launch()
		check(skills.branch.count(choice)==11 and skills.guard==0,"All eleven mastery slots active")
		var e = game.spawn_enemy("heavy")
		e.pos = Vector2(720,240)
		e.max = 6000
		e.hp = 6000
		e.elite = true
		game.stats[2] = 0
		game.stats[3] = 0
		game.fire()
		var seconds = game.arsenal.RATE[0]*(.8 if choice==0 else 1.0)
		check(is_equal_approx(game.reload,seconds),"Rapid fire")
		game.shots.clear()
		game.arsenal.missiles(game,0)
		check(game.shots.size()==(7 if choice==0 else 4),"Cluster rockets")
		game.shots.clear()
		game.strike(e,100,game.Logbook.MISSILES)
		check(is_equal_approx(float(6000-e.hp),125.0 if choice==0 else 145.0),"Siege and first strike")
		e.hp = 1200
		game.strike(e,100)
		check(e.hp==(1100 if choice==0 else 1065),"Execution bonus in final third")
		game.shield = 0
		e.elite = false
		e.hp = 3200
		game.charged.tick(game,1.91)
		check(is_equal_approx(game.charged.reserve,1.40 if choice==0 else 1.0),"Fast charge")
		game.charged.unleash(game)
		var spent = game.stats[0]*game.charged.SCALE[1]*1.14*(1.5 if choice else 1)
		check(game.charged.paid==1,"Exactly one nominal charge period discharges a whole cell")
		check(game.shield==(0 if choice else 8) and is_equal_approx(3200-e.hp,spent),"Charged damage and shielding")
		game.charged.reserve = 0
		game.pulse()
		check(game.charged.reserve==choice*2,"Pulse fills two cells with Reserve")
		game.shield = 20
		game.immune = 0
		game.shoot(game.pilot+Vector2(100,122),Vector2.DOWN,10,true)
		game.shoot(game.pilot+Vector2(312,0),Vector2.DOWN,10,true)
		game.damage(50)
		check(game.shots.size()==(1 if choice else 2),"Shield break clears only nearby shots")
		check(game.hull==game.stats[5]-(30 if choice else 24),"Plating only reduces hull damage")
		var hp = game.hull
		skills.tick(game,4.9)
		check(game.hull==hp,"No early regeneration")
		skills.tick(game,.25)
		check(game.hull==hp+choice,"Regrowth after a safe interval")
		game.shots.clear()
		game.immune = 0
		game.steer(.01,Vector2.RIGHT,true)
		check(is_equal_approx(game.immune,.65 if choice else .35) and game.overdrive==(.8 if not choice else 0.0),"Dash branch")
		var scrap = gear.scrap
		game.charged.reserve = 0
		game.take_drop({"item":gear.roll(4,1),"pos":game.pilot})
		check(gear.scrap==scrap+(0 if choice else 20) and game.charged.reserve==choice,"Collector branch")
		game.support.charge[1] = 0
		game.support.command(game,0)
		check(game.shots.size()==(7 if choice else 11) and game.support.charge[1]==(.4 if choice else 0.0),"Wing command branch")
		game.shots.clear()
		game.support.cooldown = [1.0,1.0,0.0]
		game.support.tick(game,.01,true)
		check(game.shots.size()==(2 if choice else 4),"Crossfire turret")
		game.shots.clear()
		for i in 2:
			game.shoot(game.pilot+Vector2(0,78),Vector2.UP*100,18,true)
		game.update_shots(.01)
		check(game.shots.size()==(1 if choice else 2),"Tail guard intercepts at most one")
		game.refresh()
		check((skills.guard>0)==bool(choice),"Refit cannot reset guard cooldown")
		game.finish(false)
	check(copy.restore(path) and (copy.equipped+copy.supports).all(func(item): return item.mastery==1),"Complete mastered ship restored")

func test_journal(path):
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.refresh()
	var c = game.front
	var j = c.journal
	c.open(c.Page.TITLE)
	game.persist()
	var raw = FileAccess.get_file_as_string(path)
	c.open(c.Page.JOURNAL)
	check(c.page==c.Page.JOURNAL and j.total==36 and j.cleared==0 and j.picked().id=="0","New pilot index")
	tap(JOY_BUTTON_DPAD_LEFT)
	check(j.page==6 and j.row==0,"Browse to final Overrun page")
	tap(JOY_BUTTON_DPAD_UP)
	check(j.picked().rank==5,"Wrap by rank")
	tap(JOY_BUTTON_A)
	check(c.page==c.Page.ROUTES and c.rank==5 and c.selection==2 and not game.flying,"Open Neon V briefing with pad")
	c.open(c.Page.JOURNAL)
	mouse(j.tab(2).get_center(),true)
	mouse(j.tile(4).get_center(),true)
	var vault = j.picked()
	check(vault.id=="vault-1" and j.destination(gear,vault).id=="1","First find the Ember dish")
	mouse(c.ACTION.get_center(),true)
	check(c.page==c.Page.ROUTES and c.selection==1 and not c.vault_page and not c.secret_page and not c.hunts and c.rank==0,"Locked vault leads to sector without launching")
	check(FileAccess.get_file_as_string(path)==raw,"Browse without changing the save")
	gear.maps[1] = true
	c.open(c.Page.JOURNAL)
	j.select(c,2,4)
	press(KEY_ENTER)
	check(c.secret_page and not c.vault_page and c.selection==1,"Unsealed map leads to correct secret")
	gear.vaults[1] = true
	c.open(c.Page.JOURNAL)
	j.select(c,2,4)
	press(KEY_ENTER)
	check(c.vault_page and c.selection==1,"Discovered vault can be selected")
	c.open(c.Page.JOURNAL)
	check(j.destination(gear,j.groups[0][5]).id=="story-0","First available campaign chapter")
	check(j.destination(gear,j.groups[1][3]).id=="frontier-0","Iona before branches")
	gear.records["ace-frontier-0"] = {"wins":2,"score":72230}
	check(j.destination(gear,j.groups[1][3]).id=="frontier-1","Lead to Red Mesa after Iona")
	gear.records["cadet-frontier-2"] = {"wins":1,"score":189562}
	check(j.destination(gear,j.groups[1][3]).id=="frontier-3","Nacre also unlocks the Boneyard")
	gear.records["0"] = {"wins":3,"score":187015}
	gear.records["ace-0"] = {"wins":1,"score":282815}
	gear.records["story-0"] = {"wins":0,"score":7210}
	c.open(c.Page.JOURNAL)
	check(j.cleared==3 and j.groups[0][0].wins==4 and j.groups[0][0].stats[3].score==282815,"All levels counted with separate scores, failed runs excluded")
	check(j.picked().id=="1","Suggest the next unplayed sector")
	var ids = {}
	gear.maps.fill(true)
	gear.vaults.fill(true)
	for group in j.groups:
		for item in group:
			ids[item.id] = true
			gear.records[item.id] = {"wins":2,"score":58791}
	check(ids.size()==j.total,"Unique mission and rank record keys")
	c.open(c.Page.JOURNAL)
	check(j.cleared==36 and j.picked().id=="0","All routes cleared still opens")
	var level = game.difficulty
	for g in j.groups.size():
		for i in j.groups[g].size():
			c.open(c.Page.JOURNAL)
			j.select(c,g,i)
			var item = j.picked()
			var part = j.prize(c,item)
			check(not gear.title(part).is_empty() and j.tip(c,item).length()>10 and j.instruction(c,item,item).length()>10,"Preview reward "+item.id)
			j.go(c)
			check(not game.flying and level==game.difficulty and c.page!=c.Page.JOURNAL,"Briefing keeps level and requires launch "+item.id)
			c.open_hangar()
			check(not c.visible,"Unlocked briefing opens hangar "+item.id)
			game.launch()
			check(game.record_id()==game.Challenge.record(item.id,level),"Journal matches record on launch "+item.id)
			game.finish(false)
	c.open(c.Page.JOURNAL)
	press(KEY_ESCAPE)
	check(c.page==c.Page.TITLE,"Journal closes")

func test_flagships(path):
	game.front.hide()
	game.gear = Gear.new()
	game.gear.initial()
	game.refresh()
	var a = game.fleet.counter
	for i in 3:
		for level in 4:
			game.options.values.difficulty = level
			game.sector = i
			game.launch()
			game.enemies.clear()
			game.wave = 7
			var boss = game.spawn_enemy("boss",720)
			game.fleet.flagship(game,boss)
			boss.age = 3.2
			boss.pos = Vector2(720,212)
			boss.hp = boss.max*.66
			game.pilot = Vector2(586,660)
			a.tick(game,.1)
			check((a.kind>=0)==(level>=2),"Early counterattack confined to Veteran and Ace")
			boss.hp = boss.max*.49
			a.tick(game,.1)
			if level==0:
				check(a.kind<0 and not a.host,"Cadet sector boss on original patterns")
				game.finish(false)
				continue
			check(a.kind==i and a.t<0 and not a.danger(game.pilot),"Wind-up cannot harm pilot")
			check(a.warn>=1,"At least a second of notice")
			game.move_enemy(boss,.1)
			check(boss.pos==a.origin,"Boss holds position during pattern")
			var safe = game.pilot
			var danger = game.pilot
			a.t = .52
			if i==0:
				safe = a.origin+Vector2.from_angle(a.heading)*a.radius()
				danger = a.origin+Vector2.from_angle(a.heading+a.width+.05)*a.radius()
				check(not a.danger(danger+Vector2.DOWN*85),"Ring interior and exterior safe")
			elif i==1:
				safe = game.pilot+Vector2(0,-180)
				var center = game.pilot
				for j in 7:
					a.t = a.vent_start(j)-.017
					check(not a.danger(a.vents[j]),"Vent outside its own time window")
					a.t += .02
					check(a.danger(a.vents[j]),"Vent live during eruption")
				a.t = .52
			else:
				var dir = a.axis(0)
				danger = a.origin+dir*400
				safe = a.origin+dir.rotated(PI/6)*400
				a.t += .42
				check(not a.danger(danger),"Beam vacates old lane")
				a.t = .52
			check(a.danger(danger) and not a.danger(safe),"Marked attack and safe lane "+str(i))
			game.immune = .24
			game.pilot = danger
			a.tick(game,.001)
			check(a.clean,"Dash protection counts as evasion")
			game.pilot = safe
			a.t = a.DURATION[i]-.01
			a.tick(game,.02)
			check(a.kind<0 and a.open==4.0 and a.dodged==1,"Reward one full evasion")
			var hp = boss.hp
			game.strike(boss,100)
			check(is_equal_approx(hp-boss.hp,86.4),"Evasion bonus multiplied by intact pod armor")
			a.tick(game,4.1)
			check(a.open==0 and a.kind<0,"Evasion window expires before next attack")
			a.begin(game)
			game.immune = 0
			game.damage(1)
			check(a.clean,"Earlier shots do not cancel an evasion")
			game.immune = 0
			a.t = .21
			if i==0:
				game.pilot = a.origin+Vector2.from_angle(a.heading+1.25)*a.radius()
			elif i==2:
				game.pilot = a.origin+a.axis(0)*200
			a.tick(game,.001)
			check(not a.clean and game.immune>0,"The marked hazard cancels evasion and deals damage")
			a.t = a.DURATION[i]-.01
			a.tick(game,.02)
			check(a.dodged==1 and a.open==0,"Taking damage forfeits window")
			a.begin(game)
			game.strike(boss,100000)
			check(game.fleet.ending and boss.hp<=0,"Charge does not grant invulnerability")
			game.finish(false)
	game.command.pending = 3
	game.options.values.difficulty = 0
	game.launch()
	game.fleet.flagship(game,game.spawn_enemy("boss"))
	check(a.host and a.attacks==0,"Cadet can opt into the counterattacks in Overrun")
	game.finish(false)
	game.frontier.pending = 0
	game.options.values.difficulty = 3
	game.launch()
	game.fleet.flagship(game,game.spawn_enemy("boss"))
	check(a.host and a.host.planet==0,"Planet bosses also watch for a phase change")
	game.finish(false)

func test_orders(path):
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.refresh()
	game.front.hide()
	game.dock = true
	game.selected = 32
	var stored = gear.cargo.duplicate(true)
	var store = game.storage
	var rules = store.orders
	check(gear.auto_salvage==0 and gear.priority_slot==-1,"Loot filters default to off")
	game.persist()
	var raw = FileAccess.get_file_as_string(path)
	press(KEY_R)
	press(KEY_L)
	check(store.visible and rules.active,"Open loot settings")
	tap(JOY_BUTTON_DPAD_RIGHT)
	tap(JOY_BUTTON_LEFT_SHOULDER)
	check(rules.choice==0 and rules.rule==2,"Controller can set mount and salvage rule")
	tap(JOY_BUTTON_A)
	check(rules.armed and gear.auto_salvage==0,"Confirm enabling or raising salvage threshold")
	tap(JOY_BUTTON_B)
	press(KEY_ESCAPE)
	check(not rules.active and FileAccess.get_file_as_string(path)==raw,"Cancel does not change preferences")
	mouse(rules.ENTRY.get_center(),true)
	mouse(rules.tile(9).get_center(),true)
	mouse(rules.mode(2).get_center(),true)
	mouse(rules.APPLY.get_center(),true)
	press(KEY_UP)
	check(not rules.armed and rules.choice==7,"Editing clears pending confirmation")
	press(KEY_DOWN)
	press(KEY_ENTER)
	press(KEY_ENTER)
	check(gear.priority_slot==9 and gear.auto_salvage==2 and gear.cargo==stored,"Apply rule only to future finds")
	var old = Gear.new()
	check(old.restore(path) and old.auto_salvage==2 and old.priority_slot==9,"Persist both loot settings")
	press(KEY_ESCAPE)
	game.options.values.difficulty = 1
	game.launch()
	var expected = gear.scrap
	var a = gear.roll(0,0)
	var b = gear.roll(6,1)
	var wanted = gear.roll(9,0)
	for item in [a,b]:
		expected += gear.price(item)
		game.take_drop({"item":item})
		check(gear.locate(item)<0 and gear.scrap==expected,"Salvage rule pays the normal amount")
	check(game.recorder.session.filtered==2 and game.recorder.session.overflow==0 and game.recorder.parts[0].filtered,"Report filtered pickups apart from overflow")
	var chipped = gear.roll(4,1)
	chipped.chip = 2
	var pinned = gear.roll(0,1)
	pinned.locked = true
	var upgraded = gear.roll(2,0)
	upgraded.level = 2
	for item in [wanted,gear.roll(1,2),gear.relic(2),gear.graft(1),chipped,pinned,upgraded]:
		game.take_drop({"item":item})
		check(gear.locate(item)>=0 and gear.scrap==expected,"Filter respects higher rarity, levels and protections")
	gear.auto_salvage = 1
	check(gear.filtered(a) and not gear.filtered(b),"Common-only mode leaves rares")
	for i in 10:
		gear.priority_slot = i
		for n in 12:
			var item = game.field_part(n%4)
			check((n%3!=2 or item.slot==i) and item.tier==n%4,"Every third random drop uses the selected mount without changing rarity")
	var full = Gear.new()
	full.initial()
	full.priority_slot = 3
	for bay in [full.cargo,full.reserve]:
		bay.fill(gear.roll(5,0))
	var target = gear.roll(3,2)
	check(full.collect(target) and full.pending_rewards==[target],"Matching epic waits when full")
	check(not full.collect(gear.roll(6,2)) and full.pending_rewards.size()==1,"Other epic overflow retains usual behavior")
	game.finish(false)
	game.launch()
	check(game.random_drops==0,"Fresh count on next sortie")
	game.finish(false)
	var data = JSON.parse_string(raw)
	for entry in [[null,null],[123,5],["0","1"],[2.1,1.5],[false,true]]:
		data.priority = entry[0]
		data.salvage = entry[1]
		var file = FileAccess.open(path,FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
		check(old.restore(path) and old.auto_salvage==0 and old.priority_slot==-1,"Invalid preferences disable filtering")

func test_thrust(path):
	game.front.hide()
	game.gear = Gear.new()
	game.gear.initial()
	game.refresh()
	var fx = game.flight_fx
	game.options.values.reduced_motion = false
	var gear = game.gear
	gear.equipped[0] = gear.roll(0,1,1)
	for frame in 4:
		gear.airframe = frame
		gear.equipped[1] = gear.roll(1,1,0)
		game.launch()
		check(fx.trail.is_empty() and fx.tubes==[0.0,0.0] and fx.barrels==0,"Reset trail and discharge timers")
		for angle in [-1.0,0.0,1.0]:
			game.bank = angle
			game.shots.clear()
			game.arsenal.shoot(game,1)
			check(game.shots.size()==2 and fx.barrels>0,"Paired cannon flash")
			for i in 2:
				var side = i*2-1
				var pos = game.Hardware.port(frame,0,side,int(angle*6))
				var scale = fx.SCALE*game.Hull.SPAN[frame]
				check(game.shots[i].pos.is_equal_approx(game.pilot+(pos-Vector2(0,78*.45))*scale) and game.shots[i].v.x==0,"Twin launch follows rolled gun without changing heading")
				var out = game.Hull.OUTLET[frame]
				var expected = Vector2(game.Airframe.project(side*out.x,out.z,int(angle*6)),out.y)
				check(fx.nozzle(game,side).is_equal_approx(game.pilot+expected*scale),"Exhaust stays on projected engine")
			game.arsenal.salvos = 0
			for i in 2:
				game.shots.clear()
				game.arsenal.missiles(game,0)
				var p = game.Hardware.port(frame,1,2*i-1,int(angle*6))
				var expected = game.pilot+(p-Vector2(0,64*.45))*fx.SCALE*game.Hull.SPAN[frame]
				check(game.shots.front().pos.is_equal_approx(expected) and fx.tubes[i]>0,"Single salvo alternates between launchers")
			check(fx.mount(game,10,1).is_equal_approx(game.pilot+game.Hardware.port(frame,10,1,int(angle*6))*fx.SCALE*game.Hull.SPAN[frame]),"Turret shares preview socket")
		for n in 120:
			game.elapsed += 1.0/60
			fx.tick(game,1.0/60)
		check(fx.trail.size() in [13,14] and fx.barrels==0 and fx.tubes==[0.0,0.0],"No stale flare or unbounded exhaust")
		game.options.values.reduced_motion = true
		fx.tick(game,.016)
		check(fx.pose(game)==0 and fx.trail.is_empty(),"Reduced motion disables the trail and roll")
		game.options.values.reduced_motion = false
		game.finish(false)

func test_dread(path):
	seed(185)
	game.front.hide()
	var field = game.field
	var d = field.dread
	for index in 12:
		var sector = index%3
		var mode = floori(index/3.0)
		var side = index%2
		game.options.values.difficulty = mode
		game.gear = Gear.new()
		var gear = game.gear
		gear.initial()
		game.sector = sector
		var full = index in [2,5,10,11]
		if full:
			while gear.free_slot()>=0:
				gear.collect(gear.roll())
		var rank = 5 if index>=10 else 0
		game.command.pending = rank
		gear.priority_slot = index-2 if index>=2 else -1
		game.launch()
		game.elapsed = d.START-1
		field.tick(game,.1)
		check(d.enabled and d.loaded and not d.active and d.side<0 and d.prize==null and d.guards==0,"Sector pass resets and preloads")
		game.elapsed = d.START+1.0
		field.tick(game,.02)
		var slot = gear.priority_slot if gear.priority_slot>=0 else d.DEFAULTS[sector]
		check(d.active and d.slot==slot and d.zone==sector and field.targets.is_empty(),"Approach picks priority mount once")
		gear.priority_slot = -1
		var bay = d.sites[side]
		var core = d.sites[4]
		var opposite = d.sites[1-side]
		var stock = gear.builds.stock[d.chip]
		var spores = gear.spores
		game.elapsed = d.START+12
		game.pilot = Vector2(720,750)
		field.tick(game,.01)
		game.pilot.x = bay.pos.x
		field.tick(game,.14)
		field.strike(game,bay,9999)
		check(not d.exposed(side) and bay.hp==bay.max and field.targets.is_empty(),"Stray fire cannot select a bay")
		field.tick(game,.23)
		check(d.exposed(side) and field.targets==[bay],"Dwell selects just one incoming cargo bay")
		game.shoot(bay.pos,Vector2.UP*700,9000,false,true,"rocket")
		field.hit(game,game.shots.back())
		check(bay.hp==bay.max,"Guided missiles stay airborne")
		field.strike(game,core,9000)
		check(core.hp==core.max and d.prize==null,"Reactor sealed on approach")
		game.shoot(bay.pos,Vector2.UP*700,9000)
		field.hit(game,game.shots.back())
		field.strike(game,opposite,9000)
		check(d.side==side and field.broken==1 and opposite.hp<=0 and d.guards==side*2,"Opposite bay sealed immediately")
		check(gear.builds.stock[d.chip]==stock+1-side and gear.spores==spores+side,"Chip or spore secured once")
		var saved = Gear.new()
		check(saved.restore(path) and saved.builds.stock==gear.builds.stock and saved.spores==gear.spores,"Bay reward saved before reactor")
		game.elapsed = d.START+15
		field.tick(game,.02)
		if side:
			check(field.targets==d.sites.slice(2,4),"Turret pair guards living parts")
			field.strike(game,d.sites[3],9999)
			field.strike(game,core,9999)
			check(d.guards==1 and core.hp==core.max,"Both turrets required")
			field.strike(game,d.sites[2],9999)
		field.tick(game,.02)
		check(d.exposed(4) and field.targets==[core],"Only exposed reactor is targetable")
		game.shots.clear()
		field.tick(game,2.8)
		check((mode==0 and game.shots.is_empty()) or (mode>0 and game.shots.size()==5 and game.shots.all(func(s):return s.bad)),"Aimed five round salvo above Cadet")
		field.strike(game,core,9999)
		field.strike(game,core,9999)
		var item = d.prize
		check(item and item.slot==slot and item.level==mini(10,4+mode+rank) and item.locked,"Pinned exact mount and challenge level")
		check(Gear.Bio.alien(item) if side else (item.tier==2 and item.has("affix") and item.chip==d.chip and item.model==d.model),"Living gear or socketed epic with trait")
		check(game.recorder.session.accepted==1 and game.recorder.session.ground==2+2*side and game.loot_count==1 and game.random_drops==0,"One direct award and accurate ground kills")
		check(saved.restore(path) and (item in saved.pending_rewards if full else item in saved.cargo),"Recovered part persists in storage or queue")
		game.elapsed = d.FINISH
		field.tick(game,.02)
		check(d.escaped and not d.active and field.targets.is_empty(),"Interception window ends cleanly")
		game.finish(false)
	game.sector = 0
	game.options.values.difficulty = 1
	game.launch()
	game.elapsed = d.FINISH+1
	field.tick(game,.02)
	check(d.escaped and d.side<0 and game.loot_count==0,"Fly past without taking a side")
	game.finish(false)
	game.gear.maps[0] = true
	for mode in 3:
		game.pending_secret = mode==0
		game.pending_story = mode==1
		if mode==2:
			game.siege.pending = 0
		game.launch()
		game.elapsed = d.START+13
		field.tick(game,.02)
		check(not d.enabled and not d.active and d.sites.is_empty(),"Secret, story and carrier routes stay clear")
		game.finish(false)

func test_compare(path):
	seed(4321)
	game.front.hide()
	game.flying = false
	game.dock = true
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.refresh()
	game.choose_bay(0)
	game.persist()
	var raw = FileAccess.get_file_as_string(path)
	var old = gear.equipped[0]
	var spare = gear.cargo[0]
	var ui = game.comparison
	press(KEY_X)
	check(ui.visible and ui.mount==0 and ui.copies==[0,9] and is_same(ui.proposed[0],spare),"Select actual stored copy for comparison")
	mouse(ui.card(1).get_center(),true)
	check(ui.selected==1 and is_same(ui.proposed[0],gear.cargo[9]),"Select another copy by picture")
	press(KEY_LEFT)
	var before = ui.values[0].slice(0,8)
	var after = ui.values[1].slice(0,8)
	check(before==game.stats and before!=after and is_same(ui.current[0],old),"Current ship stays fitted while comparing")
	press(KEY_R)
	check(not ui.visible and game.drill.comparing and game.drill.active and game.stats==after and game.gear!=gear,"Enter range with proposed ship")
	game.gear.equipped[0].xp = 37
	game.drill.damage = 900
	game.elapsed = 3
	press(KEY_1)
	check(game.stats==before and game.drill.samples==[0.0,300.0] and game.elapsed==0,"Bank measured DPS before switching to current")
	mouse(game.drill.comparison(1).get_center(),true)
	check(game.stats==after and game.gear.equipped[0].xp==0,"Range switches to a fresh copy")
	press(KEY_ESCAPE)
	check(ui.visible and not game.drill.comparing and game.gear==gear and game.stats==before and FileAccess.get_file_as_string(path)==raw,"Comparison flight restores original without saving")
	mouse(ui.FIT.get_center(),true)
	check(not ui.visible and game.stats==after and is_same(gear.equipped[0],spare) and is_same(gear.cargo[0],old),"Swap exact parts after flying")
	# An identical model and rolls may be pinned in another preset. Swap
	# only the exact address chosen from reserve, even when paging.
	for i in 23:
		gear.reserve[i] = spare.duplicate(true)
	var target = gear.reserve[19]
	game.choose_bay(1)
	game.selected = Gear.RESERVE+19
	mouse(ui.OPEN.get_center(),true)
	check(ui.visible and ui.selected==21 and is_same(ui.proposed[0],target),"Selected reserve copy opens on correct page")
	mouse(ui.card(0).get_center(),true)
	check(ui.selected==14 and is_same(ui.proposed[0],gear.reserve[12]),"Second page resolves address")
	mouse(ui.NEXT.get_center(),true)
	press(KEY_E)
	check(not is_same(gear.equipped[0],target) and is_same(gear.reserve[13],spare) and game.bay==1,"Equip across reserve pages")
	game.gear = Gear.new()
	gear = game.gear
	gear.initial()
	game.choose_bay(0)
	for i in 6:
		gear.equipped[i].chip = 0
		gear.equipped[i].level = 4
	for i in 3:
		gear.supports[i].chip = 1+i
		gear.supports[i].level = 4
	gear.cargo[0].chip = 1
	gear.cargo[0].level = 4
	game.refresh()
	press(KEY_X)
	check(ui.changes==[[false,"Special    /    Firestorm"]],"Lose special but keep linked main and launcher colors")
	gear.equipped[1].erase("chip")
	ui.choose(0)
	check(ui.changes.size()==3 and ui.changes.all(func(row):return not row[0] and "Weapon link" in row[1]),"All three links lost when last Ember weapon leaves")
	gear.equipped[2] = gear.graft(2)
	gear.reserve[0] = gear.graft(5)
	ui.select_port(5,Gear.RESERVE)
	check(ui.changes.any(func(row):return row[0] and "Brood 2" in row[1]) and ui.changes.any(func(row):return not row[0] and "Glacier 5" in row[1]),"Swap reveals living gain and chassis threshold loss")
	press(KEY_ESCAPE)
	gear.reserve[1] = gear.graft(8)
	game.selected = Gear.RESERVE+1
	game.bay = 1
	var wing = gear.reserve[1]
	var left = gear.supports[0]
	var right = gear.supports[1]
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	tap(JOY_BUTTON_LEFT_STICK)
	check(ui.visible and ui.mount==8 and is_same(ui.proposed[8],wing),"Controller opens with stored wing")
	tap(JOY_BUTTON_DPAD_DOWN)
	check(ui.mount==9 and is_same(ui.proposed[9],wing) and is_same(ui.proposed[8],left),"Switch side without losing selection")
	tap(JOY_BUTTON_X)
	tap(JOY_BUTTON_DPAD_UP)
	check(game.drill.comparing and game.gear.supports[1]==right,"Controller selects fitted wing")
	tap(JOY_BUTTON_DPAD_DOWN)
	check(game.gear.supports[1]==wing and not is_same(game.gear.supports[1],wing),"Controller previews isolated alternative")
	tap(JOY_BUTTON_START)
	tap(JOY_BUTTON_A)
	check(not ui.visible and is_same(gear.supports[1],wing) and is_same(gear.supports[0],left) and is_same(gear.reserve[1],right),"Apply specifically to right wing")
	var saved = Gear.new()
	check(saved.restore(path) and saved.supports==gear.supports and saved.reserve==gear.reserve,"Selected wing persists")
	gear.reserve[1] = null
	gear.supports[0] = null
	game.selected = Gear.SUPPORT
	press(KEY_X)
	press(KEY_R)
	press(KEY_E)
	check(ui.visible and ui.copies.is_empty() and not game.drill.active and gear.supports[0]==null,"Empty mount and no spares are safe")
	press(KEY_ESCAPE)
	game.launch()
	game.change_view()
	mouse(game.ship_ui.parts.cell(0).get_center(),true)
	press(KEY_F2)
	check(game.ship_ui.visible and game.dock and game.flying and not game.drill.active,"Paused flight stays isolated from range")
	var preview = gear.stats_for(game.ship_ui.candidate)
	press(KEY_E)
	check(game.ship_ui.visible and game.dock and game.stats==preview,"Can fit while paused")
	press(KEY_ESCAPE)
	game.finish(false)
	game.dock = true
	game.gear = Gear.new()
	gear = game.gear
	gear.initial()
	for i in 11:
		var address = ui.Ports[i]
		var type = gear.mount_type(address)
		var item = gear.graft(type)
		gear.reserve[i] = item
		game.selected = address
		press(KEY_X)
		ui.select_port(i,Gear.RESERVE+i)
		check(ui.mount==i and is_same(ui.proposed[i],item),"Preview addresses every mount %d"%i)
		check(ui.modifiers(item).count("+")==3 and ui.description(item).size()<=6,"Show base power and both bonuses for slot %d"%i)
		press(KEY_E)
		check(is_same(gear.at(address),item) and game.stats==ui.values[1].slice(0,8),"Fits and totals agree for mount %d"%i)
	game.controls.reset()

func test_squads(path):
	seed(1386)
	game.front.hide()
	game.flying = false
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	var squads = game.squadrons
	for z in 3:
		game.sector = z
		for mode in 4:
			game.options.values.difficulty = mode
			game.launch()
			check(squads.sent==0 and squads.stopped==0 and squads.members.is_empty(),"Squadron resets")
			for wave in range(1,7):
				game.wave = wave
				game.beat = 1
				check(squads.scheduled(game)==(mode>0 and wave!=3),"No new formations on Cadet or at freighter pass")
				game.beat = 2
				check(not squads.scheduled(game),"Only at second beat")
			if mode==0:
				game.finish(false)
				continue
			game.wave = 1
			game.beat = 1
			game.leg_time = 5
			game.dispatch()
			check(squads.members.size()==5 and squads.leader and squads.pattern==z,"First coordinated formation matches sector")
			check(game.enemies.size()>5 and game.beat==2,"Ordinary reinforcements delayed behind linked craft")
			for n in 102:
				squads.tick(game,1.0/60)
			check(squads.members.all(func(e):return e.pos.is_equal_approx(squads.station(e.squad)) and e.dir.is_normalized()),"Formation arrives on station and locks heading")
			var aim_point = squads.target
			var guard = squads.members.front()
			var heading = guard.dir
			game.pilot.x += 216
			squads.tick(game,.35)
			check(heading.is_equal_approx(guard.dir) and squads.target==aim_point,"Visible lock never tracks your dodge")
			var escort = squads.members[4]
			game.strike(escort,99999)
			check(squads.members.size()==4 and squads.leader and not squads.stopped,"An escort can be destroyed on its own")
			game.charged.reserve = 1.62
			game.strike(squads.leader,99999)
			check(squads.stopped==1 and game.kills==5 and not squads.leader and squads.members.is_empty(),"Breaking link detonates all remaining wingmen")
			check(is_equal_approx(game.charged.reserve,2.62) and game.score>=1500 and game.recorder.session.damage[game.Logbook.SURFACE]>0,"One cell, bonus points and recorded collateral damage")
			squads.tick(game,2)
			check(squads.released==0 and game.shots.filter(func(b):return b.bad).is_empty(),"Interrupted volley never launches")
			game.finish(false)
			check(game.recorder.session.squads==[1,1],"Flight log stores skill objective")
			game.launch()
			squads.deploy(game)
			for n in 202:
				squads.tick(game,1.0/60)
			check(squads.released==[2,3,1][z] and game.shots.size()==[20,15,15][z],"Complete timed salvo")
			check(game.shots.all(func(b):return b.bad and b.v.length()>0 and b.fx in ["shard","tracer","torpedo","flak"]),"All live fire uses physical round types")
			game.strike(squads.leader,99999)
			check(squads.members.size()==4 and not squads.stopped and game.charged.reserve==0,"Too late for leader bonus after launch")
			squads.tick(game,2.5)
			check(not squads.leader and squads.members.is_empty() and not game.enemies and squads.escaped==4,"Peel away leaves no stale targets")
			game.finish(false)
	game.options.values.difficulty = 0
	game.command.pending = 3
	game.launch()
	game.beat = 1
	check(squads.scheduled(game),"Overrun retains linked formations at all difficulties")
	game.finish(false)
	game.options.values.difficulty = 1
	game.gear.maps[game.sector] = true
	game.pending_secret = true
	game.launch()
	game.beat = 1
	check(not squads.scheduled(game),"No interference with raids")
	game.finish(false)

func test_arrival(path):
	seed(185)
	game.front.hide()
	var fx = game.fleet.arrival
	for z in 7:
		game.gear = Gear.new()
		game.gear.initial()
		if z>=3:
			for i in 4:
				game.gear.records[game.Frontier.record(i)] = {"score":200,"wins":1}
			game.frontier.pending = z-3
		else:
			game.sector = z
		game.options.values.difficulty = 1
		game.options.values.reduced_motion = false
		game.launch()
		check(not fx.texture and fx.plates.is_empty(),"No previous hull debris")
		game.start_wave(7)
		var flagship = game.enemies.front()
		check(flagship.get("planet",-1)==maxi(z-3,-1),"Uses intended flagship")
		var parts = game.fleet.stations
		var last = 0.0
		for i in 90:
			for ship in game.enemies:
				game.move_enemy(ship,1.0/60)
			var arm = fx.arm(flagship.age)
			check(arm>=last and arm<=1 and is_equal_approx(parts[0].pos.x+parts[1].pos.x,flagship.pos.x*2),"Stations deploy evenly without moving off center")
			last = arm
		check(last==1 and flagship.pos.distance_to(parts[0].pos)>136,"Both weapons extend fully")
		var chip = game.gear.builds.stock[game.sector]
		game.strike(parts[0],99999)
		check(game.gear.builds.stock[game.sector]==chip+1 and flagship.stations==1,"Announced chip and defense reduction")
		game.strike(flagship,999999)
		check(game.fleet.ending and game.fleet.wreck==flagship and fx.plates.is_empty(),"Initial blast keeps the hull intact")
		for i in 97:
			game.step(1.0/60)
		var design = game.Frontier.ARMADA[z-3] if z>=3 else game.CARRIERS[z]
		var k = design[2]/design[0].size.x
		check(fx.plates.size()==fx.COLS*fx.ROWS and fx.texture==(game.Frontier.FLEET if z>=3 else game.FLEET),"The correct atlas breaks into twelve pieces")
		var area = 0
		for piece in fx.plates:
			var aligned = true
			for edge in 4:
				var pixel = (piece.uv[edge]-design[1])*k
				var pos = piece.offset.rotated(-fx.tilt)+piece.shape[edge]
				aligned = aligned and pos.distance_to(pixel)<.001
				var next = (edge+1)%4
				area += piece.shape[edge].cross(piece.shape[next])*.5
			check(aligned and piece.v.dot(piece.offset)>0,"Fracture vertices match intact pixels and move outward")
		check(absf(area-design[0].get_area()*k*k)<.5,"No missing plate area")
		game.options.values.reduced_motion = true
		fx.split(game,flagship)
		check(not fx.texture and fx.plates.is_empty(),"Reduced motion skips split")
		for i in 41:
			if game.flying:
				game.step(1.0/60)
		check(game.victory and not game.flying and not game.fleet.ending,"Exactly one victory after the split")
	game.options.values.reduced_motion = false

func test_planets(path):
	seed(566)
	game.gear = Gear.new()
	game.gear.initial()
	for n in 4:
		game.gear.records[game.Frontier.record(n)] = {"score":100,"wins":1}
	game.front.hide()
	game.options.values.mouse = true
	var attack = game.fleet.counter
	var pattern = attack.planets
	for world in 4:
		for difficulty in 4:
			game.options.values.difficulty = difficulty
			game.frontier.pending = world
			game.launch()
			game.start_wave(7)
			var boss = game.enemies[0]
			boss.age = 4.0
			boss.pos = Vector2(722,190)
			boss.hp = boss.max*.44
			game.pilot = Vector2(652,605)
			attack.tick(game,.001)
			if difficulty==0:
				check(not attack.host and attack.kind<0,"Keep Cadet planet attacks unchanged")
				game.finish(false)
				continue
			check(attack.host==boss and attack.kind==world+3 and attack.t< -1.5,"Each planet gets its own warning")
			check(not attack.danger(game.pilot),"Warnings are harmless")
			attack.t = .81
			var point
			var edge
			match world:
				0:
					point = Vector2(pattern.gap(0)-193,pattern.crest(0,attack.t))
					edge = Vector2(pattern.gap(0)+pattern.opening()+16,point.y)
				1:
					point = Vector2(pattern.rail_x(0,pattern.engine(0,attack.t)),pattern.engine(0,attack.t))
					attack.t += pattern.track_start(1)
					point.x = pattern.rail_x(1,point.y)
					edge = point
				2:
					point = pattern.bud(0,attack.t)
					edge = point+point.direction_to(pattern.focus)*(pattern.pollen()-22)
				3:
					point = Vector2(pattern.center(attack.t)+317,611)
					edge = Vector2(pattern.center(attack.t)+pattern.shelter(attack.t)+29,point.y)
			check(attack.danger(point) and attack.danger(edge),"Active target and outer danger zone")
			game.frontier.earned = true
			pattern.prepare(game)
			check(not attack.danger(edge),"Ground targets weaken every planetary superweapon")
			game.frontier.earned = false
			pattern.prepare(game)
			game.pilot = point
			game.immune = 0
			attack.tick(game,.001)
			check(not attack.clean and game.immune>0,"Taking damage costs the opening")
			for keyboard in [false,true]:
				for x in [89,652,1355]:
					game.release_controls()
					game.pilot = Vector2(x,604)
					game.immune = 0
					attack.begin(game)
					var start = game.pilot
					for frame in 420:
						if attack.kind<0:
							break
						var goal = start
						match world:
							0:
								var gap = 0
								while gap<2 and pattern.crest(gap,attack.t)>start.y+36:
									gap += 1
								goal.x = pattern.gap(gap)
							1: goal.x += 109 if x<720 else -109
							2: goal = pattern.focus
							3: goal.x = pattern.center(attack.t)
						var motion = Vector2.ZERO
						if keyboard:
							for axis in 2:
								if absf(game.pilot[axis]-goal[axis])>12:
									motion[axis] = signf(goal[axis]-game.pilot[axis])
						else:
							game.point_ship(goal)
						game.steer(1.0/60,motion,false)
						attack.tick(game,1.0/60)
					check(attack.kind==-1 and attack.open==4 and attack.clean,"Starter ship safe path on %s, difficulty %d, x=%d, keyboard=%s"%[game.Frontier.NAMES[world],difficulty,x,keyboard])
					attack.open = 0
			game.finish(false)

func test_showcase(path):
	seed(702)
	game.gear = Gear.new()
	var g = game.gear
	g.initial()
	game.front.hide()
	game.flying = false
	game.dock = true
	game.selected = 32
	var yard = game.yard
	var view = yard.growth
	var strains = game.strains
	for address in yard.PORTS:
		var kind = g.mount_type(address)
		var part = g.graft(kind)
		g.put(address,part)
		for option in [1,2]:
			var old = g.stats()
			var expected = old.duplicate()
			strains.change(part,option)
			var mods = strains.CHANGES[option][kind]
			expected[mods[0]] += mods[1]
			expected[mods[2]] += mods[3]
			expected[2] = mini(100,expected[2])
			expected[4] = maxi(0,expected[4])
			expected[7] = maxi(45,expected[7])
			check(g.stats()==expected,"Strain changes both advertised totals for mount %d option %d"%[address,option])
			check(part.living and g.Bio.valid(part) and g.Bio.family(part)==3,"Strains retain their Brood set")
			strains.change(part,0)
			check(not part.has("strain") and g.stats()==old,"Native restores the original roll")
		for invalid in [-1,0,3,1.3,false,"1",null]:
			var broken = part.duplicate(true)
			broken.strain = invalid
			check(not g.Bio.valid(broken),"Reject unknown or malformed living strain")
		var fake = g.roll(kind,3,0)
		fake.strain = 1
		check(not g.Bio.valid(fake),"Mechanical equipment cannot have strains")
	g.builds.assign(g,0)
	g.spores = 2
	var gun = g.at(32)
	gun.level = 10
	gun.mastery = 0
	gun.chip = 2
	game.update_gear()
	var saved = FileAccess.get_file_as_bytes(path)
	press(KEY_O)
	mouse(view.ENTRY.get_center(),true)
	check(view.active and view.source==gun and view.option==0,"Open strains on a living part")
	press(KEY_DOWN)
	check(view.option==1 and yard.candidate[0].strain==1 and not gun.has("strain"),"Preview without modifying copy")
	press(KEY_E)
	check(yard.armed and g.spores==2 and not gun.has("strain"),"Changing a strain takes confirmation")
	press(KEY_UP)
	check(not yard.armed,"Changing selection cancels payment")
	press(KEY_ESCAPE)
	press(KEY_TAB)
	tap(JOY_BUTTON_LEFT_STICK)
	check(view.active and yard.full,"Controller opens full Brood simulation")
	tap(JOY_BUTTON_DPAD_DOWN)
	check(view.option==1 and strains.count(yard.candidate,1)==11,"All eleven Feral")
	press(KEY_E)
	check(not yard.armed and g.spores==2,"Cannot purchase a simulated fleet")
	press(KEY_R)
	check(game.drill.active and strains.feral==11,"Range uses simulated Feral set")
	game.shots.clear()
	game.steer(.016,Vector2.RIGHT,true)
	var volley = game.shots.filter(func(b): return b.get("feral",false))
	check(volley.size()==7 and volley.all(func(b): return b.channel==game.Logbook.LIVING and b.guided),"Feral dash triggers seven guided larvae")
	game.steer(.016,Vector2.RIGHT,true)
	check(game.shots.filter(func(b): return b.get("feral",false)).size()==7,"No repeat while dash is recharging")
	press(KEY_ESCAPE)
	check(view.active and yard.visible and is_same(game.gear,g) and g.spores==2,"Return to preview without changes")
	press(KEY_DOWN)
	press(KEY_R)
	check(game.drill.active and strains.tidal==11,"Simulated Tidal fleet")
	game.charged.reserve = 3
	game.charged.unleash(game)
	check(strains.shells==[6.0,6.0,6.0],"Every fired cell buys one shell")
	strains.tick(2)
	strains.charge(game,1)
	check(strains.shells==[4.0,4.0,6.0],"New shell replaces only the oldest at cap")
	game.shots.clear()
	for i in 3:
		game.shoot(game.pilot+Vector2.UP*52,Vector2.DOWN*400,15,true)
		game.update_shots(.008)
		check(strains.shells.size()==2-i and not game.shots,"One hostile round consumes exactly one shell")
	strains.charge(game,2)
	strains.tick(6.01)
	check(not strains.shells,"Six second expiration")
	strains.charge(game,1)
	press(KEY_ESCAPE)
	check(not strains.shells and saved==FileAccess.get_file_as_bytes(path),"Trial cannot carry shells or overwrite the save")
	press(KEY_ESCAPE)
	press(KEY_TAB)
	press(KEY_G)
	press(KEY_DOWN)
	press(KEY_E)
	press(KEY_E)
	check(not view.active and gun.get("strain")==1 and g.spores==1,"Pay one spore only on confirmation")
	check(gun.mastery==0 and gun.chip==2 and gun.level==10,"Existing progress preserved")
	var copy = Gear.new()
	check(copy.restore(path) and copy.at(32).strain==1 and copy.spores==1 and copy.builds.current(copy,0),"Saved builds reference the same evolved copy")
	press(KEY_G)
	mouse(view.row(2).get_center(),true)
	for i in 2:
		mouse(yard.APPLY.get_center(),true)
	check(not view.active and gun.strain==2 and g.spores==0,"Mouse-only switch to Tidal")
	press(KEY_G)
	press(KEY_UP)
	press(KEY_E)
	press(KEY_E)
	check(not yard.armed and gun.strain==2 and g.spores==0,"Cannot overdraw spores")
	press(KEY_UP)
	press(KEY_E)
	press(KEY_E)
	check(not gun.has("strain") and g.spores==0,"Restoring Native is free")
	press(KEY_ESCAPE)
	for i in 6:
		strains.change(g.equipped[i],1 if i<3 else 2)
	game.refresh()
	check(strains.feral==3 and strains.tidal==3,"Mix both three-piece sets")
	strains.charge(game,3)
	strains.change(g.equipped[4],0)
	game.refresh()
	check(not strains.shells and strains.tidal==2,"Removing a set clears its defenses")

func test_gauntlet(path):
	game.gear = Gear.new()
	var gear = game.gear
	gear.initial()
	game.dock = true
	game.set_option("difficulty",1)
	var run = game.gauntlet
	var c = game.front
	c.open(c.Page.ROUTES)
	press(KEY_Q)
	press(KEY_2)
	press(KEY_I)
	check(run.pending and run.sample==1 and not c.visible,"Choose a Crowned part before outfitting")
	press(KEY_ENTER)
	check(run.active and game.flying and game.record_id()=="gauntlet" and game.recorder.session.name=="Gauntlet","Separate score and log")
	check(not game.story.active and game.siege.active<0 and not game.hive.active and not game.command.rank and not game.secret,"Gauntlet route isolation")
	for i in 7:
		check(not run.choice and run.stage==i and game.wave==7 and game.leg_time==0,"Fresh timer for fight %d"%i)
		check(game.field.targets.is_empty() and game.field.planes.all(func(p): return p.sites.is_empty()),"No bonus objectives in gauntlet")
		if game.enemies.is_empty():
			check(false,"Missing flagship")
			return
		var boss = game.enemies[0]
		check(boss.boss and boss.hp==boss.max and game.frontier.active==maxi(-1,run.ORDER[i]),"Full boss hull and planet")
		game.strike(boss,99999999)
		for tick in 136:
			if game.fleet.ending:
				game.step(1.0/60)
		check(run.cleared==i+1,"Record flagship destruction")
		if i==6:
			break
		var before = game.elapsed
		game.step(.5)
		game.pause_on_blur()
		press(KEY_I)
		check(run.choice and not game.dock and game.elapsed==before and game.drops.is_empty(),"Intermission stops time and banks gear")
		game.shield = 1
		game.hull = 44
		game.dash = 1.25
		game.pulse_charge = .1
		var old_damage = run.damage()
		if i==0:
			tap(JOY_BUTTON_DPAD_RIGHT)
			tap(JOY_BUTTON_DPAD_LEFT)
			tap(JOY_BUTTON_A)
			check(run.risks==0 and game.hull==44+ceilf(game.stats[5]*run.REPAIR) and game.shield==game.stats[4] and game.pulse_charge==game.pulse_cost,"Repair, recharge, rearm")
		else:
			if i==1:
				mouse(c.gauntlet_menu.card(1).get_center(),true)
				mouse(c.gauntlet_menu.START.get_center(),true)
			else:
				press(KEY_RIGHT)
				press(KEY_ENTER)
			check(run.risks==i and run.damage()>old_damage and game.hull==44 and game.shield==1 and is_equal_approx(game.pulse_charge,.1),"Carry damage and power on risk")
		check(game.dash==1.25 and game.shots.is_empty() and game.beams.is_empty(),"Keep dash cooldown and end hostile fire")
	check(game.victory and game.outcome=="Gauntlet cleared" and not game.flying and gear.records.keys()==["gauntlet"],"Gauntlet victory does not unlock other destinations")
	var saved = Gear.new()
	check(saved.restore(path) and saved.records.gauntlet.wins==1 and game.prize in saved.cargo and game.prize.level==9 and game.prize.slot==1 and game.prize.crown==5,"Award chosen part and preserve rank")
	press(KEY_ENTER)
	check(c.page==c.Page.GAUNTLET,"Return directly to gauntlet")
	press(KEY_H)
	press(KEY_ENTER)
	check(run.active and game.flying and run.risks==0 and run.cleared==0 and game.record_id()=="veteran-gauntlet","New run on Veteran")
	game.leg_time = 75
	game.step(.01)
	check(not game.flying and not game.victory and game.outcome=="Time expired" and not game.prize and gear.records[game.record_id()].wins==0,"Timeout pays no trophy")
	press(KEY_ENTER)
	press(KEY_I)
	press(KEY_1)
	check(not run.pending,"Changing sector cancels the gauntlet")
	press(KEY_ENTER)
	check(not run.active and game.wave==1 and game.frontier.active<0,"No timers or risk after leaving")
	game.finish(false)
	for n in 10:
		run.sample = n
		for count in 7:
			run.risks = count
			var prize = run.prize(game)
			check(prize.level==4+count and prize.locked and prize.crown==count and prize.get("chip",-1)==(n%4 if count>=3 else -1) and prize.affix==Gear.Affix.CROWN[n],"Reward for %d risks on %d"%[count,n])
			game.strains.change(prize,count%3)
			gear.cargo[0] = prize
			check(gear.save_game(path) and saved.restore(path) and saved.cargo[0]==prize,"Crown and organic strain persist")
	for malformed in ["bad",7,-1,1.5]:
		gear.cargo[0].crown = malformed
		check(gear.save_game(path) and not saved.restore(path),"Reject malformed Crown rank")
	gear.cargo[0].crown = 6
	gear.cargo[0].affix = Gear.Affix.ANCHOR
	check(gear.save_game(path) and not saved.restore(path),"Crowned parts have fixed traits")

func test_salvage(path):
	var gear = Gear.new()
	game.gear = gear
	gear.initial()
	game.front.hide()
	game.sector = 0
	game.launch()
	var loot = game.field_loot
	var c = game.comparison
	press(KEY_TAB)
	check(not game.dock and not c.visible and not loot.active(),"Empty quick compare does not pause")
	for slot in 10:
		for tier in 4:
			var item = gear.roll(slot,tier)
			var before = gear.equipped+gear.supports
			var after = before.duplicate()
			var port = Gear.Loadouts.MOUNTS.find(gear.destination(item))
			after[port] = item
			loot.preview(gear,item)
			var index = loot.target if loot.target<8 else port
			check(loot.port==port and c.totals(after)[index]-c.totals(before)[index]==loot.delta,"Pickup delta includes all bonuses on mount %d"%port)
	var a = gear.roll(4,1)
	var b = a.duplicate(true)
	game.take_drop({"item":a})
	game.take_drop({"item":b})
	check(loot.new_part(a) and loot.new_part(b) and is_same(b,loot.latest(gear)) and loot.active(),"Duplicated rolls retain individual identity")
	gear.move_item(gear.locate(b),Gear.RESERVE+18)
	gear.sort_bay(1)
	game.refresh()
	press(KEY_TAB)
	var ship = game.ship_ui
	check(game.dock and game.bay==1 and ship.visible and is_same(ship.candidate[4],b) and not loot.new_part(b) and loot.new_part(a),"Select exact reserve item through transfer and sort")
	check(not loot.active() and is_same(loot.latest(gear),a),"Next unread pickup")
	press(KEY_E)
	check(game.dock and ship.visible and is_same(gear.equipped[4],b),"Fit from reserve without restarting flight")
	press(KEY_I)
	tap(JOY_BUTTON_LEFT_STICK)
	check(game.bay==0 and game.dock and ship.visible and is_same(ship.candidate[4],a),"Gamepad selects next pickup in cargo")
	tap(JOY_BUTTON_B)
	check(not game.dock and not loot.latest(gear),"No duplicate notifications")
	var graft = gear.graft(8)
	game.take_drop({"item":graft})
	game.shield = 0
	game.charged.reserve = 1
	mouse(loot.BAR.get_center(),true)
	check(not game.charged.requested and game.dock and ship.visible and is_same(ship.candidate[8],graft),"Click pickup for wing comparison without discharging")
	press(KEY_ESCAPE)
	var epic = gear.roll(6,2)
	epic.affix = Gear.Affix.SLIPSTREAM
	game.take_drop({"item":epic})
	loot.tick(5)
	check(not loot.active() and is_same(loot.latest(gear),epic),"Review after card expires")
	gear.auto_salvage = 1
	game.take_drop({"item":gear.roll(0,0)})
	check(is_same(loot.latest(gear),epic),"Salvaging common gear leaves newest kept item intact")
	gear.put(gear.locate(epic),null)
	check(not loot.latest(gear),"Skip salvaged items")
	gear.cargo.fill(a)
	gear.reserve.fill(a)
	game.take_drop({"item":gear.roll(7,3)})
	check(gear.pending_rewards.size()==1 and not loot.active() and loot.recent.is_empty(),"Full storage never offers an inaccessible item")
	game.finish(false)
	gear.initial()
	game.launch()
	check(not loot.active() and not loot.latest(gear),"Reset cards at launch")
	game.finish(false)
	gear = Gear.new()
	game.gear = gear
	gear.initial()
	game.dock = true
	var fx = game.refit
	for model in 4:
		gear.airframe = model
		fx.begin(game)
		for port in 11:
			var spot = gear.builds.MOUNTS[port]
			var kind = gear.mount_type(spot)
			var part = gear.roll(kind,3)
			var original = gear.stats()
			gear.put(spot,part)
			fx.commit(game)
			var after = gear.stats()
			check(fx.mounts==[port] and fx.still and fx.timer>0,"Highlight one physical mount on model %d"%model)
			for n in 8:
				check(fx.difference[n]==after[n]-original[n],"Fitted total delta")
			var origin = Vector2(427,317)
			for side in [-1,1]:
				var p = fx.anchor(game,origin,port,side)
				check(Rect2(240,160,380,319).has_point(p),"Highlight inside hangar diagram")
			gear.put(spot,part.duplicate(true))
			fx.commit(game)
			check(is_same(fx.installed[port],gear.at(spot)),"Detect equal copies fitted")
			fx.tick(game,3)
			check(fx.timer==0,"Complete short mount effect")
			game.selected = 1 if game.selected!=1 else 2
			fx.tick(game,.01)
			check(not fx.still,"Resume previews on selection change")
	game.refresh()

func test_pressure(path):
	var inv = Gear.new()
	game.gear = inv
	inv.initial()
	game.front.hide()
	game.sector = 0
	var fx = game.fractures
	for difficulty in 4:
		game.options.values.difficulty = difficulty
		game.launch()
		check(fx.active==(difficulty!=0) and not fx.pieces and not fx.sent,"Reset fragments and keep Cadet unchanged")
		var original = game.shield
		var h = game.hull
		game.damage(10)
		var paid = original-game.shield
		check(game.hull==h and is_equal_approx(paid,10*game.Challenge.DAMAGE[difficulty]),"No extra damage on impact")
		if not difficulty:
			check(not fx.lost and fx.cap(game)==game.stats[4],"No disruption for Cadet")
			game.finish(false)
			continue
		check(fx.pieces.size()==1 and fx.lost==floori(paid),"Damage ejects spent charge only")
		game.damage(8)
		check(fx.sent==1,"Invulnerability suppresses repeat fragments")
		game.shield += 200
		check(game.shield==fx.cap(game) and game.shield==original-fx.lost,"Recharge respects missing capacity")
		var saved = fx.pieces.front()
		fx.tick(game,.25)
		check(fx.caught==0,"Fragment must leave the ship")
		var radius = fx.reach(game)
		game.pilot = saved.landing+Vector2(radius+8,3)
		fx.tick(game,.2)
		check(fx.caught==0,"Outside collection range")
		game.pilot = saved.landing
		fx.tick(game,.05)
		check(fx.caught==1 and not fx.pieces and fx.lost==0 and fx.recovered==saved.value and is_equal_approx(game.shield,original-saved.value*.5),"Return half charge and all capacity")
		game.immune = 0
		game.shield = original
		game.damage(500)
		check(fx.held(game)==floori(original*fx.LOCK[difficulty]) and fx.cap(game)>0,"Keep a minimum usable shield")
		game.hull = h
		game.pilot = Vector2(720,720)
		var held = fx.lost
		fx.tick(game,6)
		check(fx.pieces.is_empty() and fx.lost==held,"Expired fragments cost space for this wave")
		game.refresh()
		game.shield = 1000
		check(game.shield==game.stats[4]-held,"Refreshing the build cannot clear the loss")
		game.start_wave(2)
		check(fx.lost==0 and fx.sent==2 and fx.cap(game)==game.stats[4],"Next wave reopens the meter")
		game.immune = 0
		game.shield = game.stats[4]
		game.damage(14)
		game.special.active = 3
		fx.tick(game,.5)
		check(not fx.lost and fx.caught==2,"Vortex collects distant fragments")
		game.finish(false)
		check(game.recorder.session.fragments==[2,3,fx.recovered],"Recovery and loss in the log")
	game.options.values.difficulty = 1
	game.gauntlet.pending = true
	game.launch()
	check(not fx.active,"Do not stack new pressure with gauntlet rules")
	game.finish(false)
	game.launch()
	game.stats[7] = 120
	var low = fx.reach(game)
	game.stats[7] = 400
	check(low<fx.reach(game),"Pickup equipment expands the catch radius")
	game.shield = 12.5
	game.immune = 0
	game.damage(44)
	check(fx.lost==12 and fx.pieces.front().value==12,"A partially depleted shield only ejects the energy it actually had")
	game.finish(false)

func test_batteries(path):
	var inv = Gear.new()
	game.gear = inv
	inv.initial()
	game.front.hide()
	game.sector = 0
	var field = game.field
	var fx = field.battery
	for level in 4:
		game.options.values.difficulty = level
		game.launch()
		game.elapsed = 25.15
		for i in 69:
			game.elapsed += 1.0/60
			field.tick(game,1.0/60)
		if not level:
			check(fx.shells.is_empty(),"Regular Cadet batteries keep the old fan")
			game.finish(false)
			continue
		check(fx.shells.size()==(2 if level==3 else 1),"Artillery locks after entering the world")
		if not fx.shells:
			return
		var first = fx.shells[0]
		var gun = first.gun
		check(gun in field.targets and first.age<0 and first.pos==game.pilot,"Warning before launch")
		var score = game.score
		field.strike(game,gun,1000)
		check(fx.shells.is_empty() and fx.broken==1 and game.score==score+1250,"Destroy the charging battery for bonus points")
		game.finish(false)
	for level in range(1,4):
		game.options.values.difficulty = level
		game.launch()
		game.elapsed = 25.15
		for i in 129:
			game.elapsed += 1.0/60
			field.tick(game,1.0/60)
		var gun = field.targets.filter(func(site): return site.kind=="gun")[0]
		var count = 2 if level==3 else 1
		check(fx.launched==count and fx.shells.size()==count and fx.shells[0].gun==null,"Detached shells after launch")
		var s = fx.shells[0]
		check(fx.point_at(s,.5).y<s.from.lerp(s.pos,.5).y and fx.point_at(s,1).is_equal_approx(s.pos),"Parabolic ascent and precise landing")
		field.strike(game,gun,1000)
		check(fx.shells.size()==count and not fx.broken,"A live round survives destruction of the barrel")
		game.pulse()
		check(fx.caught==count and fx.shells.is_empty(),"Pulse intercepts airborne shells")
		fx.tick(game,.95)
		check(not fx.hits,"Intercepted volley cannot detonate later")
		game.finish(false)
	game.options.values.difficulty = 1
	for mode in 3:
		game.launch()
		var gun = {"pos":Vector2(188,202),"hp":141,"aim":.1,"kind":"gun"}
		fx.acquire(game,gun)
		var spot = fx.shells.front().pos
		if mode==0:
			game.pilot.x += 223
		elif mode==1:
			game.immune = 3
		else:
			game.immune = 0
		var hp = game.shield
		fx.tick(game,fx.WARN+fx.AIR+.01)
		check(fx.shells.is_empty() and game.shots.size()==6 and game.shots.all(func(b): return b.bad and b.fx=="flak" and b.pos==spot),"Six fragments on Pilot")
		check(fx.hits==int(mode==2) and is_equal_approx(game.shield,hp-(34 if mode==2 else 0)),"Move, dash or take a direct hit")
		game.finish(false)
	game.command.pending = 5
	game.launch()
	var target = {"pos":Vector2(240,180),"hp":140,"aim":.5,"kind":"gun"}
	fx.acquire(game,target)
	check(fx.shells.size()==3,"Overrun V covers three lanes")
	game.start_wave(2)
	check(fx.shells.is_empty(),"No carryover between waves")
	game.finish(false)
	game.launch()
	var gun = {"pos":Vector2(220,205),"hp":170,"aim":0.0,"kind":"gun"}
	var zone = game.pilot
	fx.acquire(game,gun)
	fx.tick(game,1.0)
	game.pilot.x += 221
	var other = {"pos":zone,"hp":90,"aim":0.0,"kind":"gun","radius":41,"objective":false,"flash":0.0}
	var dart = game.spawn_enemy("dart",zone.x)
	dart.pos = zone
	var boss = game.spawn_enemy("ace",zone.x)
	boss.pos = zone
	field.targets.append(other)
	fx.acquire(game,other)
	fx.tick(game,.8)
	check(other.hp<=0 and dart.hp<=0 and boss.hp==boss.max and fx.lured==1,"Bait shells into turrets and squadrons while preserving elites")
	check(fx.shells.is_empty() and fx.broken==1 and game.shield==game.stats[4],"Friendly fire can cancel a neighboring salvo")
	game.finish(false)
	game.pending_secret = true
	inv.maps[0] = true
	game.launch()
	check(not game.standard_sector() and field.battery.launched==0,"Secret mission rules remain separate")
	game.finish(false)

func test_sets(path):
	var inv = Gear.new()
	game.gear = inv
	inv.initial()
	game.front.hide()
	game.flying = false
	game.dock = true
	game.selected = 32
	game.persist()
	var before = FileAccess.get_file_as_bytes(path)
	var yard = game.yard
	var power = game.set_power
	var w = game.Hardware.Wings
	press(KEY_O)
	for n in 4:
		press(KEY_1+n)
		check(yard.visible and yard.full and yard.demo==n and power.full(yard.candidate)==n,"Preview full set %d"%n)
		var parts = yard.candidate.duplicate(true)
		var cut = 2 if n<3 else 5
		for i in range(cut):
			if n==3:
				parts[i].level = 6
		parts[cut].level = 6
		check(power.full(parts)==-1 and power.tally(parts)[n]==5,"Each set needs six trained parts")
		for id in 4:
			var socket = game.Hardware.SOCKETS[id][0]
			var mesh = w.build(yard.candidate,socket)
			check(mesh and mesh.get_aabb().size.x>.35 and mesh.get_aabb().size.z>0,"Fins fit airframe %d set %d"%[id,n])
			check(w.build(parts,socket)==null,"Breaking a set retracts the fins")
		press(KEY_R)
		check(game.drill.active and power.kind==n and game.charged.reserve==3,"A free Shipyard trial starts primed")
		for e in game.enemies:
			e.hp = 8000
			e.max = 8000
		game.hull -= 40
		game.charged.requested = true
		game.step(1.0/60)
		check(power.calls==1 and power.running and game.charged.reserve<1,"Full cell discharge triggers one set power")
		if n==0:
			game.shoot(game.pilot+Vector2(0,-150),Vector2.DOWN*12,12,true)
		for tick in 90:
			game.step(1.0/60)
		match n:
			0: check(power.stops==1,"A moving wall blocks a hostile shot")
			1: check(power.fired==3,"Three bombs reach their targets")
			2: check(power.wings.size()==2 and power.wings[0].x<power.wings[1].x and power.fired>3,"Two wingmen fly and fire")
			3: check(power.healed>0 and power.healed<=24,"Bloodroot repairs hull only from actual damage")
		game.charged.reserve = 2
		game.charged.requested = true
		game.step(1.0/60)
		check(power.calls==1,"Two cells do not retrigger the power")
		power.fit(parts)
		check(power.kind<0 and not power.running and power.wings.is_empty() and power.targets.is_empty(),"Broken set stops effects")
		press(KEY_ESCAPE)
		check(yard.visible and game.gear==inv and FileAccess.get_file_as_bytes(path)==before,"Set trial never edits the real ship")
	press(KEY_TAB)
	check(not yard.full and inv.equipped[0].level==1,"Restore the original choices")
	press(KEY_ESCAPE)

func test_meteor(path):
	game.front.hide()
	var belt = game.meteor
	for zone in 3:
		game.gear = Gear.new()
		var inv = game.gear
		inv.initial()
		game.sector = zone
		game.options.values.difficulty = [0,2,3][zone]
		inv.priority_slot = zone+4
		game.launch()
		game.start_wave(5)
		belt.tick(game,.01)
		check(not belt.live,"No mining during rival encounters")
		game.start_wave(6)
		belt.tick(game,.01)
		check(belt.live and belt.slot==zone+4 and not belt.sent,"Loot priority chooses which mount to mine")
		game.leg_time = belt.TIME
		belt.tick(game,.01)
		check(belt.bodies.size()==3 and belt.sent==1,"Three tumbling rocks in each cluster")
		var core = belt.bodies[0]
		core.pos = Vector2(541,485)
		game.shoot(core.pos,Vector2.DOWN,14,true)
		game.update_shots(.01)
		check(game.shots.is_empty() and belt.cover==1 and core.hp==core.max,"Solid cover stops enemy fire")
		game.shoot(core.pos,Vector2.UP,18)
		game.update_shots(.01)
		check(game.shots.is_empty() and core.hp<core.max and core.flash>0,"Direct fire cracks ore")
		game.shoot(core.pos,Vector2.UP,9999)
		game.update_shots(.01)
		check(belt.ore==1 and core not in belt.bodies and game.charged.reserve==1,"Harvested ore adds a cell")
		var old = game.shield
		game.immune = 0
		belt.bodies[0].pos = game.pilot
		belt.tick(game,.01)
		check(game.shield<old and belt.bodies.size()==1,"An unprotected collision costs shield")
		belt.bodies[0].pos = Vector2(200,260)
		game.arsenal.rail(game,Vector2(200,660),500)
		check(belt.bodies.is_empty() and belt.ore==1,"Sunrail drills through rocks")
		for cluster in range(1,7):
			game.leg_time = belt.TIME+cluster*belt.GAP
			belt.tick(game,.01)
			belt.bodies[0].pos = game.pilot
			game.burst_time = .09
			belt.tick(game,.01)
			check(belt.rammed==cluster and belt.ore==cluster+1,"Dash mines ore in cluster %d"%cluster)
			if cluster<3:
				check(belt.prize==null,"Need four cores to claim equipment")
			belt.bodies.clear()
		var p = belt.prize
		check(game.loot_count==1 and p.slot==zone+4 and p.level==7 and p.locked and p.tier==(3 if zone==2 else 2),"One fitted-level reward per sector")
		check(game.Gear.Bio.family(p)==zone and game.charged.reserve==3,"Reward contributes to the local set")
		var reloaded = Gear.new()
		reloaded.restore(path)
		check(p in reloaded.cargo,"Mining prize persists with all modifiers")
		game.start_wave(7)
		belt.tick(game,.01)
		check(not belt.live and belt.bodies.is_empty(),"Clear the sky for the flagship")
		game.finish(false)
	game.dock = true
	game.debrief = ""
	var plain = Gear.new()
	plain.initial()
	game.gear = plain
	game.sector = 0
	for i in range(2,8):
		check(belt.select_slot(game)==i,"Mine the first missing or undertrained socket")
		plain.equipped[i] = plain.roll(i,2,0)
		plain.equipped[i].level = 7
	check(belt.select_slot(game)==2,"Start rotating rewards after completing the set")

func test_planner(path):
	game.gear = Gear.new()
	var inv = game.gear
	inv.initial()
	game.front.hide()
	game.flying = false
	game.dock = true
	game.selected = 32
	game.refresh()
	game.persist()
	var before = FileAccess.get_file_as_bytes(path)
	var menu = game.loadout
	var p = menu.planner
	press(KEY_Q)
	check(menu.visible and p.shown and p.family==0,"Set planner shortcut")
	press(KEY_2)
	check(p.family==1 and p.swaps==6 and p.parts[0]==inv.equipped[0],"Fresh profile has a six-piece Kiln option")
	var kiln = p.parts[2]
	var sensor = inv.equipped[2]
	mouse(p.row(2).get_center(),true)
	check(2 in p.fixed and is_same(p.parts[2],sensor) and p.swaps==5,"Hold a fitted item in place")
	press(KEY_3)
	check(is_same(p.parts[2],sensor) and p.family==2,"Kept part persists across set changes")
	press(KEY_2)
	press(KEY_SPACE)
	check(is_same(kiln,p.parts[2]) and p.fixed.is_empty(),"Release a kept part")
	press(KEY_ENTER)
	check(p.confirm and FileAccess.get_file_as_bytes(path)==before,"Confirm before moving a set")
	press(KEY_ESCAPE)
	check(p.shown and not p.confirm,"Cancel fitting")
	press(KEY_R)
	check(game.drill.active and game.drill.planning and game.gear.stats()==p.after,"Trial uses exact parts")
	press(KEY_ESCAPE)
	check(game.gear==inv and p.shown and menu.visible and FileAccess.get_file_as_bytes(path)==before,"Trial restores proposal and profile")
	press(KEY_Q)
	check(menu.visible and not p.shown,"Planner returns to Loadouts")
	for i in 11:
		var part = inv.graft(inv.mount_type(inv.builds.MOUNTS[i]))
		part.level = 7
		inv.reserve[i] = part
	var strong = inv.graft(4)
	strong.level = 6
	strong.base = 100
	inv.cargo[19] = strong
	for address in inv.END:
		if not inv.at(address):
			inv.put(address,inv.roll(3,1,0))
	var old = inv.equipped+inv.supports
	inv.builds.assign(inv,1)
	var references = []
	for address in inv.END:
		references.append(inv.at(address))
	mouse(p.TAB.get_center(),true)
	mouse(p.card(3).get_center(),true)
	check(p.shown and p.swaps==11 and game.Sets.full(p.parts)==3,"Build from the entire reserve")
	check(not is_same(strong,p.parts[4]) and p.parts[4].level==7,"A trained part takes priority")
	check(not is_same(p.parts[8],p.parts[9]),"Left and right wings do not share an item")
	mouse(p.APPLY.get_center(),true)
	check(p.confirm and is_same(inv.equipped[0],old[0]),"Mouse confirmation")
	mouse(p.APPLY.get_center(),true)
	check(not p.confirm and p.swaps==0 and game.set_power.kind==3,"Fitted eleven parts even with full storage")
	for part in references:
		check(inv.locate(part)>=0,"Every original item accounted for after a bulk swap")
	for i in 11:
		check(is_same(inv.builds.slots[1][i],old[i]),"Loadout keeps actual saved parts")
	var save = Gear.new()
	check(save.restore(path) and game.Sets.full(save.equipped+save.supports)==3,"Fitted set survives reload")
	check(save.builds.recall(save,1) and save.equipped+save.supports==old,"Saved ship remains recoverable")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	game.launch()
	game.dock = true
	press(KEY_K)
	axis(JOY_AXIS_TRIGGER_LEFT,1.0)
	axis(JOY_AXIS_TRIGGER_LEFT,0.0)
	check(p.shown and menu.visible,"Controller access in flight")
	pad_button(JOY_BUTTON_Y)
	check(p.index in p.fixed,"Controller keeps one part")
	pad_button(JOY_BUTTON_X)
	check(not game.drill.active and p.shown and game.flying,"Cannot enter a trial while flying")
	pad_button(JOY_BUTTON_B)
	press(KEY_ESCAPE)
	game.dock = false
	game.finish(false)

func test_terrain(_path):
	var air = game.flyover
	var old = game.options.values.reduced_motion
	game.options.values.reduced_motion = true
	check(not air.moving(game,{}),"Reduce scenery motion")
	game.options.values.reduced_motion = false
	check(air.moving(game,{}) and not air.moving(game,{"planet":0}) and not air.moving(game,{"campaign":true}),"Animate matching terrain tiles only")
	game.options.values.reduced_motion = old
	for zone in 3:
		var key = air.SOUND[zone]
		check(key in game.sounds and game.sounds[key].stream.get_length()>1.9,"Flyby sound for sector %d"%zone)
		check(game.volume(key)<game.volume("blast"),"Keep terrain quieter than live attacks")
		for mark in air.AUDIO_MARKS[zone]:
			var plane = {"flip":false,"y":373.1-mark.y*air.UNIT}
			var x = air.crossing(plane,zone,1./60)
			check(x>0 and x<1440,"Trigger at the mapped position")
			plane.flip = true
			check(is_equal_approx(x+air.crossing(plane,zone,1./60),1440.),"Mirror the stereo position on the second pass")
			plane.y += 112./60
			check(air.crossing(plane,zone,1./60)<0,"Only play once per crossing")
			plane.y -= 112./60
			plane.planet = 0
			check(air.crossing(plane,zone,1./60)<0,"No river audio on a Frontier map")
			plane.erase("planet")
			plane.campaign = true
			check(air.crossing(plane,zone,1./60)<0,"Respect the different layout of a story landmark")
	for path in air.roads:
		check(path.get_baked_length()>1440 and path.get_point_position(0).x==0 and path.get_point_position(path.point_count-1).x==1440,"The rail follows the curved bridge across the whole screen")
		for n in 6:
			var pose = path.sample_baked_with_rotation(n*226.,true)
			check(is_equal_approx(pose.x.length(),1.) and pose.x.x>.66,"Cars travel along a smooth horizontal route")

func test_claws(path):
	seed(1189)
	game.gear = Gear.new()
	var inv = game.gear
	inv.initial()
	game.front.hide()
	game.hive.pending = true
	game.hive.sample = 4
	game.options.values.difficulty = 2
	game.launch()
	var h = game.hive
	h.enter(game,4)
	var claws = h.pincers
	check(claws.arms.size()==2 and h.eyes.size()==2 and h.heart.hp>0,"Additional targets on the Empress")
	var e = claws.arms[0]
	h.heart.pos = Vector2(720,253)
	game.pilot = Vector2(621,687)
	e.t = -.01
	h.move(game,e,1.0/60)
	var before = e.hp
	game.strike(e,100)
	var ordinary = before-e.hp
	check(e.target==game.pilot and ordinary>0,"Telegraph aimed at the pilot")
	game.pilot.x += 240
	h.move(game,e,.9)
	check(e.target.x==621 and not claws.vulnerable(e),"Dodge after lock")
	game.pulse()
	check(claws.interruptions==1 and e.stunned and claws.vulnerable(e),"Pulse interrupts and exposes a pincer")
	before = e.hp
	game.strike(e,100)
	check(before-e.hp>=ordinary*2,"Double damage at the exposed gland")
	game.shots.clear()
	h.move(game,e,.45)
	check(game.shots.is_empty(),"Interrupted attack fires no spines")
	game.strike(e,900000)
	check(claws.severed==1 and h.pot==1 and e not in game.enemies and e not in claws.arms,"Severed arm is removed")
	e = claws.arms[0]
	e.t = -.01
	h.move(game,e,.02)
	e.t = claws.WARN+claws.STRIKE-.001
	h.move(game,e,.01)
	check(game.shots.size()==11 and e.pos==game.pilot,"Uninterrupted claw scatters spines")
	game.strike(e,900000)
	check(claws.severed==2 and not claws.arms and h.pot==2,"Both arms severed")
	for eye in h.eyes.duplicate():
		game.strike(eye,900000)
	game.strike(h.heart,900000)
	for i in 140:
		if game.flying:
			game.step(1.0/60)
	var prize = game.prize
	check(game.victory and prize.get("razor",false) and prize.slot==4 and prize.level==9 and prize.locked,"Win chosen Razor graft")
	var copy = Gear.new()
	check(copy.restore(path) and prize in copy.cargo,"Save Razor graft")
	for key in ["crown","vault","affix","signature","relic"]:
		var invalid = prize.duplicate()
		invalid[key] = 0
		check(not Gear.Bio.valid(invalid),"No incompatible Razor stack "+key)
	check(inv.move_item(inv.locate(prize),36),"Equip the new reward")
	game.launch()
	var fx = game.razor
	check(not h.active and not claws.arms and claws.severed==0 and fx.quota==3,"Razor starts at three on the next sortie")
	for i in 6:
		game.shoot(game.pilot+Vector2(10*i,-43),Vector2.DOWN*111,12,true)
	game.shoot(game.pilot+Vector2(241,-43),Vector2.DOWN*111,12,true)
	game.steer(1.0/60,Vector2.RIGHT,true)
	fx.tick(game,.01)
	check(fx.caught==3 and fx.remaining==0 and game.shots.filter(func(b):return b.bad).size()==4,"Dash converts three nearby rounds")
	var thorns = game.shots.filter(func(b):return b.has("razor"))
	check(thorns.size()==3 and thorns.all(func(b):return b.channel==game.Logbook.LIVING and b.guided and not b.bad),"Returned thorns use guided living fire")
	game.refresh()
	fx.tick(game,.01)
	check(fx.caught==3,"Refitting does not refill the dash")
	fx.fit([prize,prize,prize,prize,prize,prize,prize])
	check(fx.quota==8,"Stack up to eight conversions")
	fx.dash()
	game.burst_time = 0
	fx.tick(game,.01)
	check(fx.remaining==0 and fx.caught==3,"No conversions outside dash")
	game.finish(false)
	game.front.open(game.Frontend.Page.HIVE)
	var before_trial = FileAccess.get_file_as_bytes(path)
	for choice in 10:
		game.front.selection = choice
		press(KEY_R)
		check(game.drill.razor_trial==choice and game.drill.active and game.razor.quota>=3,"Try Razor on living reward %d"%choice)
		for i in 42:
			game.step(1.0/60)
		check(game.shots.any(func(b):return b.bad and b.fx=="shard"),"Trial has incoming practice rounds")
		press(KEY_ESCAPE)
		check(game.front.visible and game.front.page==game.Frontend.Page.HIVE and game.front.selection==choice and game.gear==inv,"Restore selected Hive sample")
	check(before_trial==FileAccess.get_file_as_bytes(path),"Razor test never modifies pilot save")

func test_manual(path):
	game.gear = Gear.new()
	var inv = game.gear
	inv.initial()
	game.front.hide()
	game.dock = true
	game.flying = false
	game.hive.pending = false
	game.selected = 0
	game.auto_fire = true
	game.refresh()
	game.persist()
	var before = FileAccess.get_file_as_bytes(path)
	var original = (inv.equipped+inv.supports).duplicate(true)
	var menu = game.loadout
	var lab = menu.synergies
	mouse(lab.ENTRY.get_center(),true)
	check(menu.visible and lab.shown and lab.index==0 and lab.totals==[6,0,0,0],"Fitted Glacier on outfitting entry")
	check(lab.trained==[0,0,0,0] and lab.member(2) and not lab.member(0),"Starting six are fitted but not trained")
	for mode in 3:
		mouse(lab.tab(mode).get_center(),true)
		check(lab.section==mode,"Switch synergy tab by mouse")
		for index in lab.TITLES[mode].size():
			mouse(lab.row(index).get_center(),true)
			check(lab.index==index and lab.section==mode,"Select trial by mouse")
			mouse(lab.TRY.get_center(),true)
			check(game.drill.lab==lab and game.drill.active and not menu.visible and game.gear!=inv,"Trial isolates ship")
			match mode:
				lab.SET:
					check(game.set_power.kind==index and game.charged.reserve==3,"Full set charge")
					press(KEY_SPACE)
				lab.CHIP:
					check(game.special.kind==index,"Loaned matching chips")
					mouse(lab.SKILL.get_center(),true)
					check(game.special.active==index and game.special.cooldown>0,"Special button overrides hidden wing command")
				lab.LINK:
					check(game.reactions.enabled and lab.Links.matches(game.reactions.socket,index),"Loaned link ready")
			for i in 180:
				game.step(1.0/60)
			if mode==lab.SET:
				check(game.set_power.calls==1,"Loaned set activates")
				if index==lab.Powers.ROOT:
					check(game.set_power.healed>0,"Bloodroot can show healing on the damaged test ship")
				if index==lab.Powers.ICE:
					check(game.set_power.stops>0,"Ice wall catches practice rounds")
			elif mode==lab.CHIP:
				check(game.special.cooldown<26,"Trial advances special")
				if index==3:
					check(game.drops.is_empty() and game.hull==game.stats[5],"Recover hull and pull in practice items")
			else:
				check(game.reactions.counts[index]>0,"Trigger weapon link %d in practice"%index)
			press(KEY_ESCAPE)
			check(not game.drill.lab and menu.visible and lab.shown and lab.index==index and lab.section==mode,"Same synergy selected on return")
			check(game.gear==inv and (inv.equipped+inv.supports)==original and inv.builds.stock==[1,1,1,1],"Keep items and stock")
	press(KEY_ESCAPE)
	check(not menu.visible,"Esc returns directly to outfitting")
	check(before==FileAccess.get_file_as_bytes(path),"All synergy trials leave save unchanged")
	press(KEY_S)
	press(KEY_DOWN)
	press(KEY_ENTER)
	check(menu.planner.shown and menu.planner.family==1 and menu.planner.swaps==6,"Plan an owned Kiln build")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	press(KEY_S)
	press(KEY_2)
	press(KEY_UP)
	press(KEY_ENTER)
	check(not lab.shown and menu.page==0 and menu.chip==3,"Select desired chips without spending")
	press(KEY_ESCAPE)
	inv.equipped[0].level = 4
	inv.equipped[1].level = 4
	inv.equipped[0].chip = 0
	inv.equipped[3].chip = 1
	game.refresh()
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	axis(JOY_AXIS_TRIGGER_RIGHT,1)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	check(menu.visible and lab.shown and not lab.direct,"Builds to Synergies by trigger")
	tap(JOY_BUTTON_LEFT_SHOULDER)
	check(lab.section==lab.LINK and lab.index==0 and lab.count(0)==1 and not lab.member(3),"Only weapon sockets count for links")
	tap(JOY_BUTTON_A)
	check(not lab.shown and menu.mount==1 and menu.chip==1,"Suggest open weapon and missing color")
	check(inv.builds.stock==[1,1,1,1] and not inv.equipped[1].has("chip"),"Suggestion makes no purchase")
	press(KEY_ENTER)
	press(KEY_INSERT)
	press(KEY_3)
	check(lab.count(0)==2,"Two distinct weapon colors")
	press(KEY_ENTER)
	check(menu.links.shown and menu.links.index==0,"Inspect active link")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	game.launch()
	press(KEY_I)
	press(KEY_K)
	press(KEY_SPACE)
	check(game.flying and game.dock and game.ship_ui.page=="chips" and not game.drill.active,"Disable loans during flight")
	press(KEY_ESCAPE)
	game.finish(false)

func approach_wyrm(level,zone=0,rank=0):
	game.gear = Gear.new()
	game.gear.initial()
	game.front.hide()
	game.options.values.difficulty = level
	game.sector = zone
	game.command.pending = rank
	game.launch()
	game.start_wave(5)
	game.beat = 8
	game.leg_time = game.duration()
	game.enemies.clear()
	game.step(1./60)
	return game.wyrm

func test_wyrm(path):
	for level in [0,1]:
		var w = approach_wyrm(level)
		check(not w.active and game.wave==6,"Ordinary Pilot and Cadet still go straight to mining")
		game.finish(false)
	var serpent = approach_wyrm(0,0,1)
	check(serpent.active and serpent.organs.size()==4,"All Overrun ranks include the serpent")
	var core = serpent.organs[0]
	serpent.timer = 2
	serpent.tick(game,.01)
	var hp = core.hp
	game.strike(core,100)
	check(serpent.armor()==63 and is_equal_approx(float(core.hp),float(hp)-37),"Every heart removes 21 percent of head damage")
	game.strike(core,999999)
	check(serpent.defeated and not serpent.active and not serpent.prize and game.gear.spores==1,"Head rush earns a spore alone")
	check(game.enemies.is_empty() and not serpent.eligible(game),"All segments leave when the head dies")
	game.step(1./60)
	check(game.wave==6,"No extra Glasswyrm after a kill")
	game.finish(false)
	for zone in 3:
		var w = approach_wyrm(2,zone)
		check(w.active and not w.defeated and w.broken==0 and w.timer==0,"Fresh wyrm for each flight")
		for k in 8:
			w.timer = 3.+2.3*k
			w.pose(game,.02)
			for n in 4:
				check(w.organs[n].pos==w.skeleton[w.NODES[n]],"Contact follows eye on path")
			for n in range(1,w.LENGTH):
				var d = w.skeleton[n].distance_to(w.skeleton[n-1])
				check(d>41 and d<51,"Joined body spacing on turns")
		w.timer = 3.
		w.pose(game,.01)
		for n in [2,3,1]:
			var heart = w.organs[n]
			var was = w.armor()
			game.strike(heart,999999)
			check(heart.hp<=0 and w.armor()==was-21 and not w.prize,"Heart destroyed, no early reward")
		check(w.broken==3 and w.armor()==0,"Exposed head")
		if zone==2:
			while game.gear.free_slot()>=0:
				game.gear.collect(game.gear.roll(0,1,0))
		game.strike(w.organs[0],999999)
		var prize = w.prize
		check(prize and prize.level==7 and prize.locked and prize.strain==(1 if zone==1 else 2),"Pinned evolved living relic")
		check(prize and game.gear.title(prize)==Gear.Bio.HYBRIDS[zone],"Sector-specific hybrid identity")
		check(game.gear.spores==1 and (game.gear.locate(prize)>=0 if zone!=2 else prize in game.gear.pending_rewards),"Full cargo keeps the living relic in delivery")
		game.finish(false)
		var loadback = Gear.new()
		check(loadback.restore(path) and (prize in loadback.cargo or prize in loadback.reserve or prize in loadback.pending_rewards),"Evolved relic loads after defeat")
	var w = approach_wyrm(3,0,5)
	w.timer = w.next-.6
	w.tick(game,.01)
	check(w.organs[0].aim==game.pilot and not w.breath,"Breath warning tracks the marked point")
	game.pulse()
	check(not w.organs[0].aim and w.next>w.timer+2,"Pulse cancels a warning")
	w.timer = w.next-.41
	w.tick(game,.01)
	game.immune = 0
	var total = game.shield+game.hull
	w.tick(game,.42)
	check(w.breath>0 and w.blast>0 and game.shield+game.hull<total,"Staying in the beam takes damage")
	game.pulse_charge = game.pulse_cost
	game.pulse()
	check(w.breath==0 and w.blast==0,"Pulse cancels breath and delayed blast")
	game.hull = game.stats[5]
	game.shield = game.stats[4]
	w.timer = w.next-.4
	w.tick(game,.01)
	var aim = w.organs[0].aim
	game.pilot = aim+Vector2(180,0)
	game.immune = 0
	total = game.hull+game.shield
	w.tick(game,.42)
	check(game.hull+game.shield==total and w.blast>0,"Sidestep a beam")
	game.pilot = aim
	w.tick(game,w.DELAY+.02)
	check(game.hull+game.shield<total and w.blast<=0,"Returning too soon risks the blast")
	w.timer = w.TIME
	w.tick(game,.01)
	check(not w.active and not w.defeated and not w.prize and game.enemies.is_empty(),"Timed escape retires the complete body")
	game.step(.01)
	check(game.wave==6,"Escape continues into the meteor belt")
	game.finish(false)

func test_defense(path):
	game.front.hide()
	game.gear = Gear.new()
	game.gear.initial()
	var inv = game.gear
	game.options.values.difficulty = 2
	game.sector = 1
	game.launch()
	game.persist()
	var save = FileAccess.get_file_as_bytes(path)
	var initial = game.defense
	var book = game.recorder
	check(book.session.defense==initial and initial.sources.is_empty(),"Each sortie starts clean")
	press(KEY_I)
	press(KEY_F4)
	var log = game.flight_log
	var report = log.guards
	mouse(log.DEFENSE.get_center(),true)
	check(log.visible and report.shown and report.names.is_empty(),"Read empty report before combat")
	tap(JOY_BUTTON_Y)
	check(report.rates,"Defense controller rates")
	tap(JOY_BUTTON_B)
	check(log.visible and not report.shown,"Return to damage details")
	axis(JOY_AXIS_TRIGGER_LEFT,1)
	axis(JOY_AXIS_TRIGGER_LEFT,0)
	check(report.shown and not report.rates,"Access defense by trigger")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	press(KEY_I)
	check(game.flying and not game.dock and save==FileAccess.get_file_as_bytes(path),"Inspecting the report never spends items")
	game.take_drop({"power":"repair","pos":game.pilot})
	check(initial.sources.is_empty(),"No recovery counted while full")
	game.shield -= 17.5
	game.hull -= 4
	game.fractures.lost = 12
	game.take_drop({"power":"repair","pos":game.pilot})
	check(initial.hull==4 and initial.shield==5.5 and initial.sources["Repair pickup"].shield==5.5,"Actual recovery after shield loss cap")
	game.fractures.rebuild()
	game.support.charge[1] = 1.
	game.support.command(game,1)
	check(initial.sources["Wing transfer"].shield==12 and initial.shield==17.5,"Wing transfer only counts restored points")
	game.shield = 0
	game.mastery.branch[5] = 0
	game.immune = 0
	game.damage(20)
	check(is_equal_approx(initial.plating,20*game.Challenge.DAMAGE[2]*.2),"Mastery credits real prevented hull damage")
	var plated = initial.plating
	game.damage(900)
	check(initial.plating==plated,"Immune hit cannot earn prevention")
	game.mastery.branch[5] = -1
	game.immune = 0
	game.gear.equipped[4] = game.gear.relic(9)
	game.refresh()
	game.shield = 1
	game.shots.clear()
	game.shoot(game.pilot,Vector2.DOWN,5,true)
	for i in 4:
		game.shoot(game.pilot+Vector2(i+45,0),Vector2.DOWN,99,true)
	game.update_shots(.01)
	check(game.shots.is_empty() and initial.rounds==4 and initial.sources["Night Veil"].rounds==4,"Veil clears follow-up bullets, excluding the impact")
	game.shoot(game.pilot,Vector2.UP,3)
	for i in 6:
		game.shoot(game.pilot,Vector2.DOWN,3,true)
	game.pulse()
	check(initial.rounds==10 and initial.sources.Pulse.rounds==6 and game.shots.size()==1,"Count only hostile shots removed by pulse")
	game.shots.clear()
	game.special.active = 1
	game.shoot(game.pilot,Vector2.DOWN,3,true)
	game.update_shots(.01)
	check(initial.sources.Mirror.rounds==1 and not game.shots[0].bad,"Reflected projectile counts once")
	game.special.active = -1
	game.shots.clear()
	game.mastery.branch[4] = 1
	game.immune = 0
	game.shield = 1
	game.shoot(game.pilot,Vector2.DOWN,4,true)
	for i in 2:
		game.shoot(game.pilot+Vector2(142+i,12),Vector2.DOWN,5,true)
	game.update_shots(.01)
	check(initial.sources.Shockwave.rounds==2 and initial.rounds==13,"Shockwave intercepts count once")
	game.hull = 10
	game.restore_hull("Small",10.25)
	check(initial.sources.Small.hull==.25,"Track fractional healing before rounding")
	game.elapsed = 40
	game.finish(false)
	press(KEY_D)
	press(KEY_V)
	check(report.shown and report.names.size()==7,"Separate protection sources")
	mouse(log.COMPARE.get_center(),true)
	check(report.rates and report.value(32,40)==48,"Per-minute normalizing")
	check(report.value(1,0)==60,"No divide by zero for fresh flights")
	press(KEY_D)
	check(not log.visible,"D closes defense and log")
	press(KEY_ENTER)
	game.launch()
	check(book.last.defense==initial and game.defense!=initial and game.defense.sources.is_empty(),"New flight preserves an independent previous snapshot")
	game.defense.clear_rounds("New",27)
	check(book.last.defense.rounds==13,"New values cannot leak into history")
	for i in 30:
		game.defense.charge("Test %d"%i,1+i)
	press(KEY_I)
	press(KEY_F4)
	press(KEY_V)
	check(report.pages==2 and report.names.front()=="Test 29","Rank by restored values and paginate all sources")
	mouse(report.NEXT.get_center(),true)
	check(report.page==1,"Second page of defense")
	press(KEY_PAGEUP)
	check(report.page==0,"Return with Page Up")
	press(KEY_D)
	press(KEY_I)
	game.finish(false)
	var previous = book.session.defense
	game.dock = true
	game.drill.begin(game,0,0,0)
	game.defense.clear_rounds("Pulse",40)
	game.drill.stop(game)
	game.loadout.hide()
	check(book.session.defense==previous and previous.rounds==27,"Practice shots cannot rewrite a report")

func test_damage(path):
	game.gear = Gear.new()
	var inv = game.gear
	inv.initial()
	game.front.hide()
	game.gear.core = -1
	game.options.values.reduced_motion = false
	game.options.values.low_flash = false
	game.sector = 0
	game.options.values.difficulty = 1
	for model in 4:
		inv.airframe = model
		game.launch()
		var wear = game.wear
		var d = wear.courier
		var equipment = (inv.equipped+inv.supports).duplicate(true)
		check(not d.sent and not wear.scars and not wear.smoke,"Fresh airframe")
		game.immune = 0
		game.damage(1)
		check(wear.scars.is_empty(),"Shield hit leaves paint intact")
		game.shield = 0
		game.immune = 0
		game.damage(game.stats[5]*.17,Vector2.LEFT)
		check(wear.scars.size()==1 and wear.scars[0].side==-1,"Hit the matching wing")
		game.bank = -.89
		var one = wear.port(game,wear.scars[0])
		game.bank = .89
		check(absf(one.x-wear.port(game,wear.scars[0]).x)>1,"Scorch follows rolling hardpoint")
		game.immune = 0
		game.damage(game.stats[5]*.64,Vector2.RIGHT)
		check(wear.scars.size()==4 and wear.warning and wear.alert>1.5,"Four stages to critical warning")
		var occupied = []
		for mark in wear.scars:
			var id = mark.mount*mark.side
			check(not id in occupied,"Distinct scar anchors")
			occupied.append(id)
		for i in 36:
			wear.tick(game,1./60)
		check(not d.active and wear.smoke.size() in range(10,wear.MAX_SMOKE+1),"Bounded smoke follows sustained damage")
		for i in 90:
			wear.tick(game,1./60)
		check(d.active and d.sent and not d.caught,"Emergency drone debounces low health")
		game.pilot = d.p
		var hull = game.hull
		wear.tick(game,.01)
		check(not d.caught and game.hull==hull,"Automatic flight cannot claim a repair")
		game.steer(.016,Vector2.RIGHT,true)
		wear.tick(game,.016)
		check(d.caught and not d.active and game.hull==hull+d.AMOUNT[1],"Dash through drone for exactly one repair")
		check(game.defense.sources["Repair drone"].hull==d.AMOUNT[1],"Credit the precise repair")
		game.restore_hull("Test",game.stats[5])
		check(wear.welding.size()==4 and not wear.scars and not wear.warning and not wear.alert,"Restoring hull closes each burn")
		check(equipment==inv.equipped+inv.supports,"Hull damage never alters actual equipment")
		game.hull = 12
		game.options.values.reduced_motion = true
		wear.add_hit(game,Vector2.RIGHT)
		wear.tick(game,1.)
		check(not d.active and not wear.smoke and not wear.welding and wear.scars.size()==4,"No respawn after repairs, no smoke under reduced motion")
		game.options.values.reduced_motion = false
		game.start_wave(7)
		var pod = game.fleet.stations[model%2]
		var hull_sites = wear.breaches(game,pod.host)
		check(not hull_sites,"New flagship arrives unscarred")
		pod.hp = 0
		hull_sites = wear.breaches(game,pod.host)
		check(hull_sites.size()==1 and signf(hull_sites[0].x)==pod.side,"Lost weapon burns matching anchor")
		pod.host.hp *= .2
		check(wear.breaches(game,pod.host).size()==3,"Two more burns mark exposed armor")
		game.finish(false)
	game.command.pending = 1
	game.launch()
	var d = game.wear.courier
	game.hull = 5
	d.tick(game,2)
	check(not d.sent,"Overrun stays dangerous")
	game.finish(false)
	game.launch()
	game.hull = 5
	d.tick(game,2)
	d.tick(game,d.LIFE)
	d.tick(game,2)
	check(not d.active and not d.caught and d.sent and game.hull==5,"Missing the pass consumes the opportunity")
	game.finish(false)
	var before = FileAccess.get_file_as_bytes(path)
	game.dock = true
	game.drill.begin(game,0,0,0)
	game.hull = 5
	d.tick(game,2)
	check(not d.sent,"No emergency in practice")
	game.drill.stop(game)
	game.loadout.hide()
	check(before==FileAccess.get_file_as_bytes(path),"No saved damage flags")
	for rank in 4:
		game.options.values.difficulty = rank
		game.launch()
		game.pilot = Vector2(319 if rank%2 else 1010,729)
		game.hull = 23
		d.tick(game,.53)
		game.hull = game.stats[5]
		d.tick(game,.24)
		check(not d.sent and d.delay==0,"Quick repair cancels emergency dispatch")
		game.hull = 23
		d.tick(game,.72)
		check(d.side==(1 if rank%2 else -1),"Drone enters from the far side")
		for tick in 140:
			d.tick(game,1./60)
		check(d.active and d.p.y>406,"Stay below the flagship and its guns")
		game.pilot = d.p+Vector2(0,159)
		game.dash = .1
		game.steer(1./60,Vector2.UP,true)
		d.tick(game,1./60)
		check(not d.caught,"Dash on cooldown cannot trigger a transfer")
		game.dash = 0
		for i in 7:
			game.steer(1./60,Vector2.UP,i==0)
			d.tick(game,1./60)
			game.burst_time -= 1./60
		check(d.caught and game.hull==23+[46,39,32,25][rank],"Fast crossing restores the right amount for this rank")
		game.finish(false)

func test_install(_path):
	var inv = Gear.new()
	game.gear = inv
	inv.initial()
	var fx = game.refit
	game.dock = true
	for frame_id in 4:
		inv.airframe = frame_id
		fx.begin(game)
		for port in 11:
			var address = inv.builds.MOUNTS[port]
			var type = inv.mount_type(address)
			var a = inv.at(address).duplicate(true)
			var item = inv.graft(type)
			inv.put(address,item)
			check(fx.commit(game)=="graft","A living component gives a unique cue")
			check(fx.departed[port]==a and fx.transfers==[port] and fx.before==[port],"Retire exactly the previous component")
			var rolled = inv.stats()
			for side in [-1,1] if fx.Hardware.paired(port) else [1]:
				var dock = fx.anchor(game,Vector2(427,317),port,side)
				fx.timer = fx.DURATION
				var start = fx.position(dock,port,side)
				check(start.distance_to(dock)>12,"Module travels to the selected port")
				fx.tick(game,.245)
				var midway = fx.position(dock,port,side)
				check(midway.distance_to(dock)>1 and midway!=start,"Intermediate assembly pose")
				fx.tick(game,.177)
				check(fx.position(dock,port,side).distance_to(dock)<.01,"Mechanical lock and audio align")
			check(rolled==inv.stats() and is_same(inv.at(address),item),"Cosmetic state keeps exact inventory")
			item.locked = false
			check(fx.commit(game)=="equip" and not fx.transfers,"Pinning does not install a part")
			inv.put(address,null)
			check(fx.commit(game)=="install" and fx.before==[port] and not fx.transfers,"Removal never displays spurious new part")
			inv.put(address,inv.roll(type,2))
			check(fx.commit(game)=="install" and fx.transfers==[port] and not fx.before,"New module in an empty socket")
	for family in 4:
		var parts = []
		var empty = []
		for i in 11:
			var type = inv.mount_type(inv.builds.MOUNTS[i])
			var item = inv.graft(type) if family==3 else inv.roll(type,2,family)
			item.level = 7
			parts.append(item)
			empty.append(null)
		var gain = fx.set_changes(empty,parts)
		var loss = fx.set_changes(parts,empty)
		check(gain.size()==3 and loss.size()==3,"Two bonuses and a full power")
		check(gain[0]==[family,true,fx.Powers.NAMES[family]] and loss[0]==[family,false,fx.Powers.NAMES[family]],"Prioritize power gains and losses in outfitting")
		check(fx.set_changes(parts,parts).is_empty(),"Idle preview stays quiet")
	game.refresh()

func test_vanguard(_path):
	var g = game
	var fx = g.cutters
	var art = load(fx.DRONE)
	check(art!=null and art.get_width()==art.get_height() and art.get_width()>=384,"Detailed cutter sprite")
	check(g.sounds.ignition.stream.get_length()<fx.FINAL_WARNING,"Countdown completes before the laser fires")
	g.front.hide()
	g.gear = Gear.new()
	g.gear.initial()
	g.sector = 0
	for rank in 4:
		g.options.values.difficulty = rank
		g.launch()
		var unit = g.spawn_enemy("heavy",700)
		g.pilot = Vector2(689,515)
		check(not fx.active and fx.bursts==0,"Fresh cutter formation")
		for tick in 170:
			fx.tick(g,.1)
			if fx.active:
				break
		if rank==0:
			check(not fx.permitted(g) and not fx.active,"Cadet flight without cutters")
			g.finish(false)
			continue
		check(fx.active,"Remaining on station draws a cutter")
		fx.reset()
		fx.target(g)
		check(fx.warning>=1.5 and fx.level==rank,"Full warning on every difficulty")
		var center = g.pilot
		var side = fx.axis.orthogonal()
		for sign_x in [-1,1]:
			check(fx.distance(center+fx.SPAN*sign_x*fx.axis)<1,"Both cutters sit on the marked line")
			check(fx.distance(center+sign_x*fx.axis*(fx.SPAN+47))>fx.WIDTH,"No damage beyond the ends")
			check(fx.distance(center+sign_x*side*(fx.WIDTH+2))>fx.WIDTH,"Striped boundary is accurate")
		fx.tick(g,fx.warning-.01)
		check(not fx.hits and not fx.friendly,"No damage while aiming")
		var hp = g.hull+g.shield
		unit.pos = center+fx.axis*179
		var score = unit.hp
		var edge = {"pos":center-side*(fx.WIDTH+10.0),"hp":250,"radius":20.0,"flash":0.0}
		var blocked = edge.duplicate()
		blocked.pos -= side*.2
		check(fx.exposed(g,unit,false) and fx.exposed(g,edge,true) and not fx.exposed(g,blocked,true),"Aircraft and buildings use the same predicted beam footprint as damage")
		g.field.targets.append(edge)
		g.field.targets.append(blocked)
		fx.tick(g,.02)
		check(fx.hits==1 and is_equal_approx(hp-g.shield-g.hull,fx.POWER[0]*g.Challenge.DAMAGE[rank]),"First pulse does base damage")
		check(unit.hp<score and fx.friendly>0,"Lure a hostile into its own beam")
		check(edge.hp==173 and blocked.hp==250 and edge.pos in fx.contacts and unit.pos in fx.contacts,"Crossfire marks actual damage on the deck and in the air")
		check(fx.volley_hits==fx.contacts.size() and fx.friendly==fx.volley_hits,"Report individual hits, excluding pilot damage")
		g.field.targets.erase(edge)
		g.field.targets.erase(blocked)
		g.immune = 0
		fx.tick(g,.77)
		check(fx.hits==1,"Briefly overlapping the lane does not stack ticks")
		fx.tick(g,.065)
		check(fx.hits==2,"Continued exposure is dangerous")
		fx.clear(g)
		fx.target(g)
		check(fx.lock_level==1,"Second accurate lock gains energy")
		check(not fx.contacts and not fx.volley_hits and fx.friendly>=2,"No markers from the prior beam")
		g.immune = 0
		g.hull = 600
		fx.tick(g,fx.warning+.01)
		fx.clear(g)
		fx.target(g)
		check(fx.lock_level==2,"Third lock reaches maximum power")
		g.pulse()
		check(not fx.active and fx.broken==1 and fx.lock_level==0,"Pilot can spend a pulse to disable the cutters")
		g.immune = 0
		fx.target(g)
		var hurt = fx.hits
		for i in 7:
			g.steer(1./60,fx.axis.orthogonal(),i==0)
			fx.tick(g,1./60)
		fx.tick(g,fx.warning)
		check(fx.hits==hurt and fx.origin==center,"Dash clears the locked lane")
		fx.clear(g)
		g.pilot = center
		fx.target(g)
		g.immune = 0
		fx.tick(g,fx.warning+.01)
		fx.clear(g)
		g.pilot = center+Vector2(132,0)
		fx.tick(g,.1)
		g.pilot = center
		fx.target(g)
		check(fx.lock_level==0,"Leaving the targeted area breaks successive locks")
		g.pilot = center+fx.axis.orthogonal()*145
		hurt = fx.hits
		fx.tick(g,fx.warning+.11)
		fx.tick(g,fx.LIVE)
		check(not fx.active and fx.departure>0 and fx.hits==hurt,"Emitter turns away after its final burst")
		g.pilot = center
		fx.tick(g,.14)
		check(fx.hits==hurt,"No lingering invisible damage during departure")
		fx.target(g)
		check(fx.departure==0,"Subsequent lock clears departing art")
		g.wave = 7
		fx.tick(g,.1)
		check(not fx.active and not fx.permitted(g),"No crossfire during the flagship fight")
		g.finish(false)
	g.options.values.difficulty = 0
	g.command.pending = 2
	g.launch()
	check(fx.permitted(g),"Overrun enables cutters on Cadet")
	g.frontier.active = 1
	check(not fx.permitted(g),"Planet weather takes priority")
	g.frontier.active = -1
	g.wyrm.active = true
	check(not fx.permitted(g),"Glasswyrm has its own beam")
	g.wyrm.active = false
	g.finish(false)

func test_cutter_clocks():
	var fx = game.cutters
	for x in [42,118,235,512,720,928,1205,1322,1398]:
		for y in [98,163,244,448,612,737,824]:
			for a in [.67,-.84,.94,-.62]:
				fx.origin = Vector2(x,y)
				fx.axis = Vector2.from_angle(absf(a)*(1 if (x-720)*(y-450)>0 else -1) if x<240 or x>1200 else a)
				var point = fx.readout()
				check(point.x>=103 and point.x<=1337 and point.y>=164 and point.y<=774,"Cutter clock within field")
				check(fx.distance(point)>=144,"Cutter clock clears beam at %d,%d / %.2f"%[x,y,a])
	fx.reset()

func test_centered_turns(path):
	game.gear = Gear.new()
	game.gear.initial()
	game.front.hide()
	game.sector = 0
	game.options.values.difficulty = 1
	game.refresh()
	var tide = game.tide
	for run in 4:
		game.launch()
		var start = game.gear.spores
		var before = game.score
		var exact = 0
		var count = 0
		for wave in [1,4,5]:
			game.wave = wave
			tide.begin(game,wave==1)
			var walls = tide.walls
			var first = walls.turn_time(1)
			game.pilot.x = walls.center(first-.2)
			tide.tick(game,tide.warn+first-.2)
			check(tide.pending_turn()==1 and tide.centered==exact,"No early turn reward")
			for i in range(1,walls.PATHS[walls.route].size()-1):
				var at = walls.turn_time(i)
				var offset = (tide.BAND+.1 if (run==0 or (run==1 and wave>1)) else tide.BAND)
				game.pilot.x = walls.center(at)+offset
				tide.tick(game,at-tide.t+.002)
				if offset<=tide.BAND:
					exact += 1
				count += 1
				var points = game.score
				tide.tick(game,.004)
				check(tide.turns==count and tide.centered==exact and game.score==points,"One grade per turn on either side of the accuracy threshold")
			game.pilot.x = walls.focus.x
			tide.tick(game,walls.duration()-tide.t+.01)
			check(tide.evaded==tide.sent,"Clean passes always grant Overdrive")
			check(game.overdrive==4. and game.gear.spores==start,"No materials until the flagship falls")
		check(tide.perfect==[0,1,3,3][run] and game.score-before==tide.POINTS*exact,"Independent points for centered turns")
		game.finish(run!=2)
		var bonus = run==3
		check(tide.earned==bonus and game.gear.spores==start+int(game.victory)+int(bonus),"Spore reward needs victory and two full routes")
		var paid = game.gear.spores
		tide.award(game)
		check(game.gear.spores==paid,"Award once per flight")
		var record = game.recorder.session
		check(record.tides==[3,3,exact,count,tide.perfect] and record.spore==bonus,"Defense log stores achieved turns and bonus")
		var saved = Gear.new()
		check(saved.restore(path) and saved.spores==paid,"Save and restore the exact reward")
	game.launch()
	check(tide.centered==0 and tide.turns==0 and not tide.earned and not tide.perfect,"Fresh flight resets accuracy")
	game.finish(false)

func test_switchbacks():
	var tide = game.tide
	var dt = 1./60
	game.front.hide()
	game.gear = Gear.new()
	game.gear.initial()
	game.gear.airframe = 2
	for i in range(4,8):
		game.gear.equipped[i] = game.gear.roll(i,0,2 if i==6 else 1)
	for part in game.gear.equipped+game.gear.supports:
		if part:
			part.mods.clear()
	game.refresh()
	check(game.stats[6]==150,"Heaviest Bastille fixture reaches the minimum speed")
	for level in [1,3]:
		game.options.values.difficulty = level
		game.launch()
		for speed in [150,205,235,380]:
			game.stats[6] = speed
			for route in 3:
				game.wave = [1,4,5][route]
				for x in [45,720,1395]:
					game.pilot = Vector2(x,660)
					game.velocity = Vector2.ZERO
					game.following = false
					game.immune = 0
					tide.reset()
					tide.begin(game,route==0)
					var w = tide.walls
					check(w.route==route and w.PATHS[route].size()==4+route,"Increasing number of turns")
					check((w.pace<1)==(speed<235),"Heavy ships receive time, not wider gaps")
					var turns = []
					var safe = true
					var shifts = 0
					for tick in 715:
						var segment = w.segment(tide.t)
						var cue = tide.pending_turn()
						if cue>0 and cue not in turns:
							turns.append(cue)
							check(w.turn_time(cue)-tide.t>tide.PING,"A visible cue precedes the ping")
							check(tide.guidance().begins_with("Right in" if w.heading(cue)>0 else "Left in"),"Show the upcoming direction")
						# Steer with the keyboard, reacting 120ms after the lane moves.
						var delta = w.center(tide.t-.12)-game.pilot.x
						game.steer(dt,Vector2(signf(delta) if absf(delta)>8 else 0.,0),false)
						tide.tick(game,dt)
						if w.segment(tide.t)!=segment:
							shifts += 1
						if w.danger(3,tide.t,game.pilot):
							safe = false
						if not tide.active:
							break
					check(turns.size()==2+route and shifts==turns.size(),"Every reversal gets one cue")
					check(safe and tide.evaded==1 and not tide.hits,"Keyboard clearance speed %d difficulty %d route %d start %d"%[speed,level,route,x])
		game.finish(false)
	var walls = tide.walls
	walls.prepare_shelter(Vector2(700,500),2,true)
	check(walls.route==0 and walls.pace==1 and walls.duration()==walls.LENGTH and is_equal_approx(walls.center(walls.LENGTH*.25),897.0),"The Sundown battle keeps its original sine")
	game.options.values.difficulty = 1

func test_tides():
	var g = game
	g.gear = Gear.new()
	g.gear.initial()
	g.front.hide()
	var tide = g.tide
	check(g.sounds.rudder.stream.get_length()<.4 and g.sounds.tide.stream.get_length()<1.56,"Both tide cues finish before the next action")
	var dt = 1./60
	for level in 4:
		g.options.values.difficulty = level
		g.sector = level%3
		g.launch()
		check(not tide.active and not tide.sent and not tide.hits,"New flight resets tide state")
		var start = g.Routes.INTERVALS[g.sector]*5-6.2
		for wave in range(1,8):
			g.wave = wave
			g.leg_time = start-.05
			check(not tide.ready(g),"No early walls")
			g.leg_time = start+.05
			check(tide.ready(g)==(wave in [1,4] or (wave==5 and level>=2)),"Tide schedule by wave and difficulty")
		g.wave = 1
		g.frontier.active = 3
		check(not tide.ready(g),"The original Sundown is independent")
		g.frontier.active = -1
		g.secret = true
		check(not tide.ready(g),"No tides in secret missions")
		g.secret = false
		g.cutters.active = true
		check(not tide.ready(g),"Wait for a live cutter")
		g.cutters.active = false
		g.pilot = g.MIN_POS if level%2 else g.MAX_POS
		tide.tick(g,dt)
		check(tide.active and tide.t< -1.9 and tide.sent==1,"Warn before closing the first gap")
		var gap = tide.walls.shelter(1)
		check(gap>140-level*13 and gap<197,"Opening lesson is wider but parking is unsafe")
		g.warning_beam({},716)
		var gun = {"cd":.85}
		g.field.battery.track(g,gun,.06)
		check(not g.beams and not gun.has("mark"),"No new rail or artillery locks while following arrows")
		g.cutters.wake = 0
		g.cutters.dwell = 100
		var before = g.hull+g.shield
		for tick in 380:
			var offset = tide.walls.center(tide.t)-g.pilot.x
			g.steer(dt,Vector2(signf(offset) if absf(offset)>11 else 0.,0),false)
			tide.tick(g,dt)
			g.cutters.tick(g,dt)
			if not tide.active:
				break
		check(not g.cutters.active and tide.evaded==1 and tide.sent==1,"Keyboard flight from each edge can clear a tide")
		check(not tide.hits and g.hull+g.shield==before and g.overdrive==4,"Clean dodge grants Overdrive")
		check(not tide.ready(g),"Do not repeat a pass in one wave")
		g.wave = 4
		g.overdrive = 0
		g.pilot = Vector2(720,628)
		g.immune = 0
		tide.tick(g,dt)
		check(tide.sent==2 and tide.walls.shelter(1)==140-level*13,"Second pass matches the Sundown opening")
		var x = tide.walls.center(1)+tide.walls.shelter(1)
		check(tide.walls.danger(3,1,Vector2(x+.1,300)) and not tide.walls.danger(3,1,Vector2(x-.1,745)),"Wall edge uses the ship center across all heights")
		g.pilot = g.MIN_POS
		tide.tick(g,tide.warn-.03)
		check(not tide.hits and g.hull+g.shield==before,"No wall damage during warning")
		g.pulse_charge = g.pulse_cost
		g.pulse()
		tide.tick(g,.48)
		check(tide.active and not tide.hits,"Pulse provides brief protection without clearing walls")
		g.immune = 0
		tide.tick(g,.3)
		check(tide.hits==1 and not tide.clean and g.hull+g.shield<before,"Leaving the shelter costs health")
		g.immune = 0
		tide.tick(g,.67)
		check(tide.hits==1,"No double hit through damage immunity")
		tide.tick(g,tide.walls.duration())
		check(not tide.active and tide.evaded==1 and not g.overdrive,"No Overdrive on a failed pass")
		g.finish(false)
	g.options.values.difficulty = 1

func test_guide(path):
	game.gear = Gear.new()
	game.gear.initial()
	game.refresh()
	game.persist()
	var snapshot = FileAccess.get_file_as_bytes(path)
	var gear_before = game.gear
	var last = game.recorder.session
	game.front.open(game.Frontend.Page.TITLE)
	game.dock = true
	game.flying = false
	game.options.values.mouse = true
	press(KEY_F2)
	var page = game.front
	check(page.page==page.Page.GUIDEBOOK and page.selection==7,"F2 opens practice")
	var ship = page.exercise
	if not ship:
		return
	press(KEY_UP)
	check(page.exercise_index==ship.TIDE,"Wrap practice list")
	check(ship.TIME[ship.HEART]==ship.wyrm.TIME,"Exercise clock matches the actual escape")
	press(KEY_DOWN)
	for n in ship.TOPICS.size():
		mouse(page.practice_row(n).get_center(),true)
		check(page.exercise_index==n,"Mouse picks exercise")
		press(KEY_ENTER)
		check(page.practicing() and ship.task==n and ship.visible,"Open practice flight")
		check(not is_same(ship.gear,game.gear) and ship.dock==false,"Private loaner pilot")
		var moved = false
		var ticks = 0
		for i in range(60*(ship.TIME[n]+2)):
			if ship.result:
				break
			ticks += 1
			match n:
				0:
					if ship.fractures.pieces:
						ship.point_ship(ship.fractures.pieces.front().landing)
				1:
					var drone = ship.wear.courier
					if drone.active and drone.age>1.12:
						ship.point_ship(drone.p)
						if not moved and ship.pilot.distance_to(drone.p)<175:
							ship.steer(1./60,ship.pilot.direction_to(drone.p),true)
							moved = true
				2:
					if ship.cutters.active:
						ship.point_ship(ship.cutters.origin+ship.cutters.axis.orthogonal()*189)
				3:
					if ship.shots.any(func(b):return b.bad and b.pos.y>ship.pilot.y-122):
						ship.steer(1./60,Vector2.UP,true)
				4:
					for rock in ship.meteor.bodies:
						if rock.core:
							ship.point_ship(Vector2(rock.pos.x,706))
							break
				5:
					for organ in ship.wyrm.organs:
						if organ.node and organ.hp>0:
							ship.point_ship(Vector2(organ.pos.x,739))
							break
				6:
					if ship.hive.pincers.arms:
						var p = ship.hive.pincers.arms[0].pos
						ship.point_ship(Vector2(p.x,715))
				7:
					if ship.tide.active:
						ship.point_ship(Vector2(ship.tide.walls.center(ship.tide.t),614))
			if n>=4 and ship.charged.reserve>=3 and (n!=6 or ship.elapsed>3):
				ship.charged.requested = true
			ship.advance(1./60)
		print("Practice ",n+1," ",ship.result," ",ship.progress()," in ",ticks," ticks")
		check(ship.passed and ship.medals[n],"Exercise can be completed")
		press(KEY_ENTER)
		check(page.practicing() and not ship.result and ship.elapsed<.01,"Retry resets the timer")
		press(KEY_ESCAPE)
		check(not page.practicing() and not ship.visible,"Leave to practice screen")
		check(is_same(gear_before,game.gear) and is_same(last,game.recorder.session),"No inventory or log changes")
		check(FileAccess.get_file_as_bytes(path)==snapshot,"Original file stays intact")
	var normal = game.options.values.difficulty
	for id in ship.TOPICS.size():
		page.exercise_index = id
		press(KEY_H)
		check(ship.ace[id]==(id in [2,4,5,6,7]),"Ace availability by objective")
		if not ship.ace[id]:
			continue
		press(KEY_ENTER)
		check(ship.difficulty==3 and ship.target()==[0,0,3,0,7,4,2,3][id],"Ace objective and actual difficulty")
		check(ship.command.rank==(5 if id==5 else 0),"Ace Glasswyrm in Overrun V")
		if id==2:
			for i in 840:
				if ship.cutters.active:
					ship.point_ship(ship.cutters.origin+ship.cutters.axis.orthogonal()*180)
				ship.advance(1./60)
			check(ship.passed and ship.progress()==3 and ship.trophies.has(2),"Steer out of three Ace lanes")
		elif id==4:
			ship.options.values.auto_fire = false
			for i in 490:
				ship.point_ship(Vector2(80,730))
				ship.advance(1./60)
			check(ship.result.begins_with("A bright core") and not ship.passed,"A missed core ends an Ace attempt")
		elif id==5:
			check(ship.special.kind==0 and ship.wyrm.organs[0].max>14000,"Overrun V armor and Firestorm")
			ship.wyrm.broken = 3
			check(ship.progress()==3,"Do not award an Ace clear before the head falls")
			ship.wyrm.down(ship,ship.wyrm.organs[0])
			ship.advance(1./60)
			check(ship.passed and ship.progress()==4,"All three hearts and head")
		elif id==ship.TIDE:
			for i in ship.TIME[id]*60:
				if ship.tide.active and i%8==0:
					ship.point_ship(Vector2(ship.tide.walls.center(ship.tide.t),640))
				ship.advance(1./60)
			check(ship.passed and ship.progress()==3 and ship.trophies.has(id),"Follow three full speed tides")
			check(ship.tide.perfect==3 and ship.score==0 and not ship.tide.earned and not ship.gear.spores,"Perfect practice turns do not pay points or spores")
		else:
			check(ship.special.kind==1,"Mirror loaner for both claws")
			ship.hive.pincers.severed = 1
			ship.advance(1./60)
			check(not ship.result,"A single severed claw leaves the Ace challenge running")
			ship.hive.pincers.severed = 2
			ship.advance(1./60)
			check(ship.passed,"Both claws required for Ace")
		check(ship.previous.is_empty(),"Standard times stay separate from Ace")
		press(KEY_ESCAPE)
		axis(JOY_AXIS_TRIGGER_LEFT,.95)
		axis(JOY_AXIS_TRIGGER_LEFT,0)
		check(not ship.ace[id],"LT back to standard")
		mouse(page.ACE_GOAL.get_center(),true)
		check(ship.ace[id],"Mouse selects Ace")
		press(KEY_H)
		check(normal==game.options.values.difficulty and FileAccess.get_file_as_bytes(path)==snapshot,"Actual difficulty and file intact")
	# Separate the active and saved ships, with a tuned Razor setup in slot 3.
	var real = game.gear
	real.builds.assign(real,0)
	real.equipped = real.equipped.duplicate(true)
	real.supports = real.supports.duplicate(true)
	real.airframe = 3
	real.core = 4
	real.cores[4] = true
	for index in 6:
		real.equipped[index].level = 8
		real.equipped[index].chip = 0
	real.equipped[6] = real.graft(6)
	real.equipped[6].level = 7
	real.equipped[6].razor = true
	real.builds.assign(real,2)
	real.airframe = 0
	real.core = -1
	real.equipped = real.builds.slots[0].slice(0,8,1,true)
	real.supports = real.builds.slots[0].slice(8,11,1,true)
	var expected = real.builds.slots[2].duplicate(true)
	check(ship.usable(3,4) and not ship.usable(3,1),"Razor class filters out builds without a graft")
	var equipped = real.equipped
	var supports = real.supports
	# Other slots can roll shield bonuses. Eligibility checks total capacity.
	real.equipped = [null,null,null,null,null,null,null,null]
	real.supports = [null,null,null]
	check(not ship.usable(0,1),"Fragment course requires shield capacity")
	real.airframe = 3
	check(ship.usable(0,1),"Oriel supplies enough shield even without a module")
	real.airframe = 0
	real.equipped = equipped
	real.supports = supports
	for id in ship.TOPICS.size():
		game.front.exercise_index = id
		ship.choices[id] = 0
		mouse(page.CHANGE.get_center(),true)
		check(ship.choices[id]==(4 if id==3 else 1),"Cycle eligible ship by mouse")
		if id!=3:
			press(KEY_R)
			check(ship.choices[id]==2,"First saved build")
			tap(JOY_BUTTON_Y)
		check(ship.choices[id]==4,"Skip the empty saved slot")
		press(KEY_ENTER)
		check(ship.gear.core==4 and ship.gear.airframe==3 and ship.source==4,"Use stored frame and core")
		check(ship.gear.equipped+ship.gear.supports==expected,"All stored modules and chips")
		check(ship.stats==real.stats_for(expected,3,4),"Match preview stats on launch")
		ship.gear.equipped[0].xp = 27
		ship.gear.equipped[2].mods["2"] = 9
		ship.gear.supports[0].level = 9
		check(real.builds.slots[2]==expected,"Deep copy the saved weapons, traits and support gear")
		press(KEY_E)
		check(ship.special.cooldown>0,"Practice a chip special")
		ship.judge(false,"No hits")
		check(ship.previous.passed and ship.previous.source==0,"Keep previous result per encounter")
		press(KEY_R)
		check(ship.source==0 and ship.running and not ship.result,"Switch to loaner on results")
		ship.judge(false,"Test")
		check(ship.previous.source==4,"Remember the previous trial")
		tap(JOY_BUTTON_Y)
		check(ship.source==(4 if id==3 else 1),"Gamepad retry with the next eligible ship")
		if id!=3:
			check(not is_same(ship.gear.equipped[0],real.equipped[0]) and ship.gear.equipped==real.equipped,"Equipped copy is private")
		press(KEY_ESCAPE)
		ship.choices[id] = 0
		check(FileAccess.get_file_as_bytes(path)==snapshot,"Original profile unchanged after build trials")
	game.gear = Gear.new()
	game.gear.initial()
	game.refresh()
	game.front.exercise_index = 2
	press(KEY_ENTER)
	for i in 370:
		ship.advance(1./60)
	check(ship.result!="" and not ship.passed,"Falling to a cutter gives a retry")
	press(KEY_ENTER)
	for i in 63:
		ship.advance(1./60)
	press(KEY_Q)
	check(not ship.cutters.active and ship.cutters.broken==1 and ship.progress()==1,"Pulse cancels a practice beam and scores once")
	for i in 700:
		if ship.cutters.active:
			ship.point_ship(ship.cutters.origin+ship.cutters.axis.orthogonal()*189)
		ship.advance(1./60)
	check(ship.passed and ship.progress()==2,"Pulse and steer to finish both lanes")
	press(KEY_TAB)
	check(page.exercise_index==3 and ship.running and not ship.result,"Next exercise")
	game.pause_on_blur()
	check(not page.practicing(),"Blur stops practice")
	press(KEY_ESCAPE)
	check(page.page==page.Page.TITLE,"Manual returns to title")
	mouse(page.TRAIN.get_center(),true)
	check(page.page==page.Page.GUIDEBOOK and page.selection==7,"Practice shortcut on title clickable")
	press(KEY_ESCAPE)
	axis(JOY_AXIS_TRIGGER_RIGHT,.9)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	check(page.page==page.Page.GUIDEBOOK and page.selection==7,"Right trigger selects the drill menu")
	tap(JOY_BUTTON_B)
	page.hide()
	game.sector = 0
	game.options.values.difficulty = 1
	game.launch()
	game.cutters.hits = 2
	game.finish(false)
	var report = game.recorder.session
	var original = FileAccess.get_file_as_bytes(path)
	check(page.Exercise.suggest(game)==[2,"Beam hits    2"],"Suggest a challenge from this flight")
	for controller in 3:
		if controller==0:
			press(KEY_F2)
		elif controller==1:
			mouse(page.Exercise.LESSON.get_center(),true)
		else:
			tap(JOY_BUTTON_X)
		check(page.visible and page.selection==7 and page.exercise_index==2,"Results open the right exercise")
		tap(JOY_BUTTON_A)
		check(ship.running,"A starts a practice attempt")
		tap(JOY_BUTTON_X)
		check(ship.pulse_charge<ship.pulse_cost,"X pulses on the loaner")
		tap(JOY_BUTTON_START)
		tap(JOY_BUTTON_B)
		check(not page.visible and not game.dock and not game.flying,"Back reveals original flight results")
		check(is_same(report,game.recorder.session) and original==FileAccess.get_file_as_bytes(path),"Keep the flight report and rewards")
	game.cutters.hits = 0
	check(page.Exercise.suggest(game).is_empty(),"No hint for an uneventful launch")
	game.fractures.sent = 4
	check(page.Exercise.suggest(game)[0]==0,"Shield loss")
	game.razor.quota = 3
	check(page.Exercise.suggest(game)[0]==3,"Unused Razor")
	game.meteor.sent = 6
	check(page.Exercise.suggest(game)[0]==4,"Meteor belt missed")
	game.wear.courier.sent = true
	check(page.Exercise.suggest(game)[0]==1,"Repair missed")
	game.wyrm.seen = true
	check(page.Exercise.suggest(game)[0]==5,"Glasswyrm missed")
	game.hive.active = true
	game.hive.pincers.arms = [{}]
	check(page.Exercise.suggest(game)[0]==6,"Claw missed")
	game.unlocked_ship = 2
	check(page.Exercise.suggest(game).is_empty(),"New ship preview takes priority")
	game.hive.active = false
	game.hive.pincers.reset()
	game.unlocked_ship = -1
	game.front.open(game.Frontend.Page.TITLE)
	game.dock = true
