extends "res://tests/explore_bearing.gd"

func prepare(i,rank=0,berthed=false):
	path = "user://relay-%d-%d.json"%[i,Time.get_ticks_usec()]
	boot()
	game.options.values.mouse = true
	game.options.values.difficulty = 1
	var state = game.gear.arcade
	state.enter(game.gear)
	if i>=0:
		check(state.hire(game.gear,i),"Hire available pilot")
		state.service.xp[i] = state.service.NEED[rank]
		if berthed:
			check(state.hire(game.gear,i),"Berth pilot")
	mode.start()
	mode.arrive(Sector.DRIFT,state.gates.get_site("0").pos)
	mode.interact(run.map.closest(run.pos))
	check(panel.panel=="gate","Reached the Rift in Explore")

func launch():
	tap(KEY_ENTER)
	check(game.flying and not mode.visible and game.trip.active(),"An actual gate launched")
	game.options.values.auto_fire = false
	game.missile_timer = 60

func close():
	game.free()
	DirAccess.remove_absolute(path)

func enemy(x,y,kind="heavy"):
	var e = game.spawn_enemy(kind,x)
	e.pos = Vector2(x,y)
	e.hp = 1000
	e.max = e.hp
	return e

func dash(hit=true):
	game.point_ship(game.pilot+Vector2.RIGHT*150)
	game.controls.dash_requested = true
	if hit:
		game.shoot(game.pilot+Vector2(29,-3),Vector2.DOWN*180,12,true)
	tick(1)

func absence():
	for i in [-1,0]:
		prepare(i,0,i>=0)
		launch()
		enemy(610,380)
		dash()
		check(game.relay.pilot==-1 and game.relay.calls==0,"No signal for solo or berthed pilot")
		game.finish(true)
		check(not game.relay.credited and run.record.service.flights==[0,0,0],"No absent crew credit")
		close()

func school_and_cover():
	prepare(0)
	var state = run.record
	tap(KEY_F2)
	check(game.school.active and game.relay.pilot<0,"Gate training gets no crew")
	game.relay.begin(game,run)
	game.relay.complete(game,true)
	check(not game.relay.credited and state.service.xp[0]==0,"Training cannot credit the actual pilot")
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	check(mode.visible and panel.panel=="gate","Back at the gate after Practice")
	run.toggle_guard(game)
	var hp = run.wing_hp
	launch()
	enemy(428,505)
	dash()
	check(game.relay.pilot==0 and not game.relay.attack and game.relay.calls==0,"Cover prevents attack")
	game.finish(true)
	check(game.relay.credited and game.relay.promoted and game.relay.rank==0,"First victory promotes a recruit in cover")
	game.finish(true)
	game.relay.complete(game,true)
	check(state.service.flights[0]==1 and state.service.xp[0]==state.service.GATE_XP,"Gate reward settles just once")
	var restored = Gear.new()
	check(restored.restore(path) and restored.arcade.service.flights[0]==1,"Flight recorded in the first victory save before returning")
	game.trip.resume()
	check(game.relay.pilot<0 and game.relay.calls==0 and mode.crew.grade==1,"Rank reported before relay reset")
	check(run.guard and run.wing_hp==hp,"No crew healing or damage across a gate")
	run.toggle_guard(game)
	mode.interact(run.map.closest(run.pos))
	launch()
	check(game.relay.attack and game.relay.rank==1 and not game.relay.credited,"New sortie uses new grade")
	tap(KEY_ESCAPE)
	tap(KEY_END)
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	check(not game.flying and game.outcome=="Flight ended" and state.service.flights[0]==1,"No credit for withdrawing")
	game.trip.resume()
	check(state.enlisted() and not state.lost(0),"Crew survives withdrawal")
	game.trip.outfit()
	game.drill.begin(game,0,1)
	game.relay.begin(game,run)
	check(game.drill.active and game.relay.pilot<0,"Practice ship cannot pick up a gate signal")
	game.relay.complete(game,true)
	game.drill.stop(game)
	check(not game.relay.credited and state.service.flights[0]==1,"No crew credit for a trial")
	close()

func cue():
	prepare(0)
	game.gear.records["school"] = {"wins":1,"score":100}
	game.gear.airframe = 1
	launch()
	var r = game.relay
	game.shoot(game.pilot+Vector2(120,0),Vector2.RIGHT*300,7,true)
	game.shoot(game.pilot+Vector2(130,32),Vector2.LEFT*350,7,true)
	game.shoot(game.pilot+Vector2(175,0),Vector2.LEFT*390,7)
	check(not r.incoming(game),"No cue on friendly, departing or off-axis shots")
	# This angle and speed exchange sides between ticks 3 and 4. Neither
	# endpoint falls inside the Shrike's narrow horizontal hit radius.
	game.shoot(game.pilot+Vector2(113,0),Vector2.LEFT*225,7,true)
	var target = game.shots.back()
	check(not r.incoming(game),"Skip attack cue without a valid target")
	enemy(634,402)
	game.shoot(game.pilot+Vector2(0,-188),Vector2.DOWN*265,7,true)
	check(is_same(r.incoming(game),target),"Find the first real intercept")
	game.velocity = Vector2.LEFT*500
	check(not is_same(r.incoming(game),target),"Skip rounds the pilot is outrunning")
	game.velocity = Vector2.ZERO
	game.special.active = 1
	check(not r.incoming(game),"Mirror defense takes priority")
	game.special.active = -1
	game.dash = .5
	check(not r.incoming(game),"Only show targets when dash is ready")
	game.dash = 0
	game.point_ship(target.pos)
	game.controls.dash_requested = true
	tick(3)
	check(r.calls==0 and target.pos.x>game.pilot.x,"No award before intercept")
	tick(1)
	check(r.calls==1 and target.pos.x<game.pilot.x and not r.incoming(game),"Dash through a marked shot between frames")
	game.finish(false)
	close()

func razor():
	prepare(0)
	var graft = game.gear.graft(2)
	graft.level = 7
	graft.razor = true
	game.gear.equipped[2] = graft
	launch()
	enemy(580,350)
	var r = game.relay
	game.shoot(game.pilot+Vector2(92,48),Vector2.LEFT*265,10,true)
	game.shoot(game.pilot+Vector2(87,0),Vector2.RIGHT*265,10,true)
	dash(false)
	check(game.razor.caught==2 and r.calls==0,"Side and departing rounds become thorns without calling for help")
	game.shoot(game.pilot+Vector2(90,0),Vector2.LEFT*265,10,true)
	tick(1)
	check(r.calls==1 and game.razor.caught==3 and game.razor.remaining==0,"Razor hands a head-on catch to the gate relay")
	check(game.shots.filter(func(b):return b.get("razor",false) and b.guided).size()==3,"All three thorns still launch")
	check(game.defense.sources.Razor.rounds==3,"Count the original catches only once")
	game.finish(false)
	game.trip.resume()
	mode.interact(run.map.closest(run.pos))
	launch()
	enemy(580,350)
	game.shoot(game.pilot+Vector2(90,0),Vector2.LEFT*265,10,true)
	game.point_ship(game.pilot+Vector2.RIGHT*12)
	game.controls.dash_requested = true
	tick(1)
	check(game.razor.caught==1 and not r.calls,"Stopping at the cursor short of a crossing gives no assist")
	tick(155)
	game.pilot = Vector2(1355,620)
	game.shoot(game.pilot+Vector2(46,-46),Vector2(-180,180),10,true)
	game.steer(1.0/60,Vector2(1,-1),true)
	game.razor.tick(game,1.0/60)
	r.tick(game,1.0/60)
	check(game.razor.caught==2 and r.calls==1,"A diagonal crossing still counts if the rest of the dash hits the edge")
	game.finish(false)
	game.launch()
	enemy(580,350)
	game.shoot(game.pilot+Vector2(90,0),Vector2.LEFT*265,10,true)
	dash(false)
	check(game.razor.caught==1 and r.calls==0,"Razor works independently on a flight without a relay")
	game.finish(false)
	close()

func rook():
	prepare(0)
	launch()
	var hp = run.wing_hp
	var target = enemy(530,405)
	dash(false)
	check(game.burst_time>0 and game.relay.calls==0,"An empty dash earns nothing")
	game.shoot(game.pilot+Vector2(29,-3),Vector2.DOWN*180,8,true)
	tick(1)
	var r = game.relay
	check(r.calls==1 and r.volleys==1 and r.flanks.size()==2,"Dash intercept opens twin firing gates")
	check(game.shots.filter(func(b): return b.channel==game.Logbook.POWERS and not b.bad).size()==2,"First salvo consists of real friendly rounds")
	var cooldown = r.cooldown
	game.change_view()
	tick(15)
	check(game.dock and r.cooldown==cooldown and r.volleys==1,"Refitting freezes the volley and timer")
	game.change_view()
	tick(26)
	check(r.calls==1 and r.volleys==3 and target.hp<target.max,"Three physical volleys land on a moving enemy")
	check(game.recorder.session.damage[game.Logbook.POWERS]>0,"Offense enters the combat log")
	game.damage(10000)
	tick(1)
	check(not game.flying and not r.credited and run.record.service.flights[0]==0,"Defeat gives no crossing")
	game.trip.resume()
	check(run.wing_hp==hp and run.record.enlisted() and not run.record.lost(0),"Losing the ship never loses the gate crew")
	close()

func kit():
	prepare(1,2)
	launch()
	game.shoot(game.pilot+Vector2(136,0),Vector2.LEFT*285,7,true)
	check(not game.relay.incoming(game),"No repair cue for a healthy ship")
	game.hull -= 40
	check(game.relay.incoming(game)!=null,"Injured pilot can call the medic")
	game.shots.clear()
	game.shield = 0
	game.regen_delay = 3
	var hull = game.hull
	game.shoot(game.pilot+Vector2(-30,0),Vector2.DOWN*118,8,true)
	tick(1)
	check(game.shots.front().has("passed") and game.relay.calls==0,"A stationary graze does not count")
	game.point_ship(game.pilot+Vector2.RIGHT*8)
	tick(1)
	check(game.relay.calls==0,"Moving after the flyby cannot reuse that round")
	game.shoot(game.pilot+Vector2(-28,0),Vector2.DOWN*118,8,true)
	game.shoot(game.pilot+Vector2(212,0),Vector2.DOWN*118,8,true)
	game.shoot(game.pilot+Vector2(312,0),Vector2.DOWN*118,8,true)
	var distant = game.shots.back()
	game.shoot(game.pilot,Vector2.UP*400,15)
	var friendly = game.shots.back()
	game.point_ship(game.pilot+Vector2.RIGHT*8)
	tick(1)
	var r = game.relay
	check(r.calls==1 and r.rank==2 and r.cooldown==15 and r.contacts.size()==3,"Veteran Kit clears a local zone on a fresh moving graze")
	check(game.hull>hull and game.hull<=game.stats[5] and game.shield>0 and game.shield<=game.stats[4],"Patch restores both defenses up to capacity")
	check(distant in game.shots and friendly in game.shots,"Friendly and distant hostile shots retained")
	var history = game.defense.sources.get(run.record.ROSTER[1][0])
	check(history and history.rounds==3 and history.hull==game.hull-hull and history.shield==game.shield,"Defense log records actual recovery and cleared shots")
	dash()
	check(r.calls==1 and r.cooldown>14.9,"A second good dodge still waits for recharge")
	game.finish(true)
	check(r.credited and not r.promoted and run.record.service.flights[1]==1,"Veteran victory adds one crossing without another promotion")
	game.trip.resume()
	mode.interact(run.map.closest(run.pos))
	launch()
	game.hull = 4.0
	game.shield = 0.0
	game.regen_delay = 5
	game.shoot(game.pilot+Vector2(-28,0),Vector2.DOWN*118,8,true)
	game.shoot(game.pilot+Vector2(8,0),Vector2.DOWN*118,250,true)
	game.point_ship(game.pilot+Vector2.RIGHT*8)
	tick(1)
	check(not game.flying and r.calls==0 and game.hull<=0,"A queued patch cannot revive a lethal hit in the same volley")
	close()

func nox():
	prepare(2,1)
	launch()
	var first = enemy(404,291)
	var second = enemy(511,510)
	var nearer = enemy(711,410)
	var armored = enemy(404,202,"engine")
	var sealed = enemy(420,135)
	game.vault.core = sealed
	game.vault.seals.append(armored)
	dash()
	var r = game.relay
	check(r.calls==1 and r.cooldown==16 and r.contacts.size()==2,"Wingmate Nox finds the overlap between two offset targets")
	check(first.hp<first.max and second.hp<second.max and nearer.hp==nearer.max,"Rail crosses multiple targets without damaging other lanes")
	check(sealed.hp==sealed.max and armored.hp==armored.max,"Rail respects seals and frontal armor")
	game.finish(false)
	game.launch()
	check(r.pilot<0 and not r.attack and r.cooldown==0 and r.calls==0,"Ordinary launch cannot inherit any gate link")
	game.finish(true)
	check(not r.credited and run.record.service.flights[2]==0,"Ordinary launch never pays service")
	close()

func test():
	seed(750)
	absence()
	school_and_cover()
	cue()
	razor()
	rook()
	kit()
	nox()
	print("%d of %d gate relay checks passed"%[checks-failures,checks])
	quit(int(failures>0))
