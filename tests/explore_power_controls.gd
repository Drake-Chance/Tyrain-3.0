extends "res://tests/explore_outfit.gd"

# Fit real parts, test the controls through _input and follow the same
# installation across a gate. Only the earned levels and loose chips are seeded.
func load_pilot():
	game.free()
	boot()
	kit = game.gear
	bay = game.ship_ui
	tap(KEY_ENTER)
	check(mode.visible and panel.panel=="" and run.map.area==0,"Continue at the port")
	check(run.special.kind==1 and run.links.enabled,"The loaded ship arms both a power and a link")
	check(kit.builds.stock==[0,0,1,1],"The saved loose chip count exactly matches the refit")

func install_on(i,color):
	choose(bay.model.tile(i))
	tap(KEY_1+color)
	tap(KEY_ENTER)
	check(bay.visible and bay.page=="chips" and not other_editors(),"One editor remains on Chips")
	check(kit.at(bay.PORTS[i]).get("chip",-1)==color and bay.port==bay.PORTS[i],"Fit actual socket "+str(i))

func fit_mirror():
	for part in kit.equipped:
		part.level = 4
	kit.builds.stock[1] = 6
	tap(KEY_I)
	choose(bay.tab(2))
	install_on(0,0)
	for i in range(1,7):
		install_on(i,1)
		check(run.special.kind==(1 if i==6 else -1),"Six Bastions required after fitting mount "+str(i))
	check(run.links.enabled and run.links.color(0)==0 and run.links.color(1)==1,"Breach wired from installed main and missiles")
	tap(KEY_ESCAPE)
	tap(KEY_R)
	check(run.special.active==-1 and run.special.cooldown==0,"The harbor never spends a charge")
	game.persist()

func drift():
	tap(KEY_5)
	tap(KEY_ENTER)
	check(run.map.area==1 and run.safe_entry,"Quiet arrival at Picket Drift")
	tap(KEY_R)
	check(run.special.active==-1 and run.special.cooldown==0,"Read the gate prompt without spending a charge")
	run.safe_entry = false
	mode.g.options.values.auto_fire = false
	run.enemies.clear()
	run.rounds.clear()
	run.beams.clear()
	tick(4)

func controls_special():
	var ability = run.special
	tap(KEY_TAB)
	tap(KEY_R)
	axis(JOY_AXIS_TRIGGER_LEFT,.8)
	pad(JOY_BUTTON_B)
	axis(JOY_AXIS_TRIGGER_LEFT,.91)
	check(ability.active==-1,"Leaving a map with a held trigger cannot spend a charge")
	axis(JOY_AXIS_TRIGGER_LEFT,0)
	tap(KEY_I)
	choose(bay.tab(2))
	axis(JOY_AXIS_TRIGGER_LEFT,.95)
	check(bay.page=="upgrade","Left trigger changes tools inside Ship")
	pad(JOY_BUTTON_B)
	axis(JOY_AXIS_TRIGGER_LEFT,.92)
	check(not bay.visible and ability.cooldown==0,"Held tool trigger stays disarmed until released")
	axis(JOY_AXIS_TRIGGER_LEFT,0)
	axis(JOY_AXIS_TRIGGER_LEFT,.92)
	check(ability.active==1 and ability.cooldown==28,"New trigger press activates Mirror")
	var incoming = run.fire(run.pos+Vector2(48,0),Vector2.LEFT,315,81,"bolt",true)
	tick(1)
	check(not incoming.bad and incoming.v.x>0,"Mirror turns a live enemy shot")
	axis(JOY_AXIS_TRIGGER_LEFT,0)
	var remaining = ability.cooldown
	tap(KEY_I)
	tick(120)
	check(ability.cooldown==remaining and ability.active==1,"Ship stops both effect and cooldown clocks")
	choose(bay.tab(2))
	choose(bay.model.tile(4))
	tap(KEY_R)
	check(ability.active==-1 and ability.kind==-1,"Removing one Bastion ends Mirror")
	install_on(4,1)
	tap(KEY_ESCAPE)
	tap(KEY_R)
	check(ability.cooldown==remaining and ability.active==-1,"Refitting the sixth chip cannot reset cooldown")
	mode.arrive(run.Sector.CINDER)
	check(ability.cooldown==remaining,"Entering a freighter preserves remaining time")
	drift_again()
	choose(panel.PowerBar.ACTION)
	check(ability.active==1 and run.path.is_empty() and not mode.helm.pressed,"HUD click spends a charge without steering")
	tick(1710)
	tap(KEY_R)
	check(ability.active==1 and ability.cooldown==28,"R activates the equipped power")
	tick(305)
	check(ability.active==-1 and ability.cooldown>22,"Mirror lasts five seconds")

func drift_again():
	mode.arrive(1)
	run.safe_entry = false
	run.enemies.clear()
	tick(1710)
	check(run.special.cooldown==0 and run.special.kind==1,"Recharge during free flight")

func direct_volley():
	var target = run.spawn("breach-check",run.pos+Vector2(180,0),3)
	target.hp = 50000
	target.max = target.hp
	target.cd = 30
	game.options.values.auto_fire = true
	for i in 60:
		tick(1)
		if run.links.counts[0]:
			break
	check(run.links.counts[0]==1 and run.links.cooldown>0,"Paired main gun and rack prime and trigger Breach in ordinary combat")
	check(target.hp<50000 and target.hp>0,"The linked volley damages an actual ship")
	game.options.values.auto_fire = false

func cross_gate():
	var remaining = run.special.cooldown
	var rearm = run.links.cooldown
	run.pos = run.record.gates.get_site("0").pos
	tap(KEY_E)
	tap(KEY_ENTER)
	tick(4)
	check(game.flying and game.special.kind==1 and game.reactions.socket==run.links.socket,"Same sockets and Mirror across The Rift")
	tap(KEY_E)
	check(game.special.active==1,"Gate E uses the gate flight charge")
	tap(KEY_I)
	check(bay.visible and bay.field() and not other_editors(),"One Ship for the gate flight")
	choose(bay.tab(2))
	choose(bay.model.tile(1))
	tap(KEY_R)
	install_on(1,2)
	check(game.special.kind==-1 and game.special.active==-1,"A mid-flight refit ends Mirror")
	check(game.reactions.color(1)==2,"The next salvo uses a Storm rocket")
	tap(KEY_END)
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	check(mode.visible and not game.trip.active(),"Return to original area")
	check(run.special.kind==-1 and run.links.color(1)==2,"Explore now carries the same Storm rocket")
	check(run.links.cooldown==rearm and run.special.cooldown==remaining,"Free-flight charges paused during the gate")
	check(run.links.enabled and run.links.color(0)==0,"Arc flash available immediately with the original gun")

func first_link():
	path = "user://first-link-%d.json"%Time.get_ticks_usec()
	boot()
	kit = game.gear
	bay = game.ship_ui
	for key in [KEY_ENTER,KEY_ENTER,KEY_5,KEY_ENTER]:
		tap(key)
	var before = kit.scrap
	kit.reward(240)
	run.refresh()
	var gun = kit.equipped[0]
	check(panel.loot.socket_opened() and is_same(panel.loot.growth,gun),"New pattern points to the gun's first socket")
	tap(KEY_I)
	check(bay.visible and bay.page=="chips" and bay.port==32 and not other_editors(),"The normal Ship key shows the newly opened socket")
	tap(KEY_1)
	tap(KEY_ENTER)
	tap(KEY_L)
	check(bay.port==33 and bay.chips.chip==1,"Next weapon offers a complementary chip without spending it")
	check(kit.builds.stock==[0,1,1,1] and not kit.equipped[1].has("chip"),"The second weapon still has no chip")
	tap(KEY_ENTER)
	tap(KEY_ESCAPE)
	check(run.links.enabled and run.links.color(0)==0 and run.links.color(1)==1,"Breach is ready before another shot")
	check(kit.scrap==before and kit.builds.stock==[0,0,1,1],"Start with a free pair")
	game.free()
	for name in [path,path+".bak"]:
		if FileAccess.file_exists(name):
			DirAccess.remove_absolute(name)

func test():
	seed(1207)
	path = "user://chip-controls-%d.json"%Time.get_ticks_usec()
	boot()
	kit = game.gear
	bay = game.ship_ui
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	fit_mirror()
	load_pilot()
	drift()
	controls_special()
	direct_volley()
	cross_gate()
	game.free()
	for file in [path,path+".bak"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	first_link()
	print("%d of %d Explore power input checks passed"%[checks-failures,checks])
	quit(int(failures>0))
