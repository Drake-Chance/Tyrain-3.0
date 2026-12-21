extends "res://tests/explore_bearing.gd"

const Case = preload("res://ui/case_file.gd")
const Radio = preload("res://ui/radio.gd")
const Captains = [2,3,5]
const HUD = preload("res://ui/bridge_hud.gd")

func test():
	seed(727)
	path = "user://command-%d.json"%Time.get_ticks_usec()
	boot()
	game.gear.arcade.enter(game.gear)
	mode.start()
	readability()
	space()
	priority()
	for zone in Captains:
		contact(zone)
		interview(zone)
	continuity()
	tow()
	game.stop_audio()
	game.free()
	for file in [path,path+".new"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d command checks passed"%[checks-failures,checks])
	quit(int(failures>0))

func readability():
	for channel in [Radio.TESTIMONY,Radio.INTRUSION,Radio.LAST_STAND]:
		for zone in channel:
			var line = channel[zone]
			check(Radio.wrap_lines(panel,line,338).size()<=2,"Two-line transmission from "+Sector.NAMES[zone])
			if channel!=Radio.TESTIMONY and zone in Captains:
				check(panel.font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x<=553,"Comms fit inside the health display")
	for mask in 8:
		var state = Record.new()
		for i in 3:
			if mask & (1<<i):
				state.taken["%d/witness"%Captains[i]] = true
		var message = Case.roll_call(state)
		check(panel.bold.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x<=950,"Hearing text clears the right edge")
		for i in 3:
			var name = Record.WITNESSES[Captains[i]][0].get_slice(" ",1)
			check(message.contains(name)==bool(mask & (1<<i)),"Only rescued witnesses named at the hearing")
	for slot in game.gear.SLOTS.size():
		for model in game.gear.NAMES[slot].size():
			var part = game.gear.roll(slot,3,model)
			var name = game.gear.title(part)
			check(panel.bold.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x<=312,"Reward title fits "+name)
			for rank in [1,4,7,10]:
				part.level = rank
				var detail = panel.Fit.feature({"new":part})
				check(panel.font.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x<=317,"Reward detail fits "+detail)

func priority():
	mode.arrive(Sector.REACH,Vector2(510,20))
	mode.radio.left = 0
	tick(3)
	check(mode.radio.who==Radio.PELL and mode.radio.left>0,"Pell answers the challenge in orbit")
	run.record.hire(game.gear,0)
	run.dock_crew()
	mode.radio.keyed = false
	mode.radio.left = 0
	run.wing_hp = 2
	mode.radio.advance(mode,.01,0)
	check(mode.radio.who==Radio.ROOK and mode.radio.text.contains("cover"),"Cover warning preempts the commander")
	run.record.casualty()
	mode.radio.advance(mode,.01,0)
	check(mode.radio.who==Radio.ROOK and mode.radio.lost and mode.radio.text==Radio.LAST[0],"Final words take priority")
	mode.radio.advance(mode,.01,-1)
	check(mode.radio.lost and not mode.radio.keyed,"The last words can be read")

func space():
	var hud = panel.flagship
	hud.position_panels(panel,Vector2(720,146),.01)
	check(hud.below>0 and hud.hide_map==0,"Move the health display clear of the boss at the top edge")
	hud.position_panels(panel,Vector2(1170,179),.21)
	check(hud.below>0 and hud.hide_map>0,"Leave the display in place as the vent passes through radar")
	hud.position_panels(panel,Vector2(145,170),.41)
	check(hud.below==0 and hud.hide_map==0 and hud.lower_wing>0,"Wing status gives up its corner too")
	hud.position_panels(panel,Vector2(1070,410),.5)
	check(hud.below==0 and hud.hide_map==0 and hud.lower_wing==0,"Restore the original layout when the target moves clear")

func contact(zone):
	mode.arrive(zone)
	var radio = mode.radio
	radio.left = 0
	radio.intercept(mode)
	check(not radio.keyed and radio.left==0,"No bridge leak before the key")
	run.record.taken[run.map.officer()] = true
	run.map.layout()
	radio.advance(mode,.01,-1)
	check(radio.who==Radio.LEADERS[zone] and radio.text==Radio.INTRUSION[zone],"First contact at "+Sector.NAMES[zone])
	radio.left = 0
	radio.advance(mode,.01,-1)
	check(radio.left==0,"No repeat")
	run.record.taken["%d/witness"%zone] = true
	mode.arrive(zone,Vector2(1340,65))
	var b = run.bridge
	run.enemies = [b.boss]
	run.scenery.clear()
	radio.left = 0
	tick(1)
	check(radio.who==Radio.WITNESSES[zone] and radio.text==Radio.TESTIMONY[zone],"The rescued witness shares tactics")
	check(b.active and panel.flagship.phase==1 and not HUD.speaking(mode),"Separate witness channel")
	b.arm(run,game,{2:"Press",3:"Serum",5:"Echo"}[zone])
	check(HUD.instruction(b,zone)==b.tip,"Hint matches the active danger")
	var age = panel.flagship.age
	tap(KEY_TAB)
	tick(12)
	check(panel.flagship.age==age,"Chart freezes combat and tactical display")
	tap(KEY_ESCAPE)
	b.boss.hp = b.boss.max*.43
	radio.left = 0
	tick(1)
	check(panel.flagship.phase==2 and panel.flagship.trailing_hp>.8,"Overdrive with a readable trailing health bar")
	check(HUD.speaking(mode) and radio.text==Radio.LAST_STAND[zone],"The commander uses the existing portrait")
	b.counter(run,1.1)
	tick(3)
	check(panel.flagship.exposed_max>1 and HUD.instruction(b,zone).contains("exposed"),"Counter replaces the attack tell")

func interview(zone):
	var b = run.bridge
	var gear = game.gear
	# Cover the cargo, reserve and overflow queue with real commander rolls.
	if zone>2:
		gear.cargo.fill(null)
		for i in gear.CAPACITY:
			gear.put(i,gear.roll())
	if zone==5:
		for i in gear.CAPACITY:
			gear.put(gear.RESERVE+i,gear.roll())
	mode.options.values.low_flash = zone==3
	mode.options.values.reduced_motion = zone==5
	run.hit(b.boss,999999)
	tick(1)
	var salvage = b.salvage
	check(panel.panel=="evidence" and b.won and salvage.tier==3,"Receipt opens with the commander reward")
	check(mode.radio.left==0 and not panel.flagship.phase,"Completed bridge clears stale combat UI")
	check((panel.flagship.finale>0)==(zone==2),"Reduced motion and low flash skip destruction")
	var hp = run.hull
	var shield = run.shield
	var dash = run.dash
	var balance = gear.scrap
	var position = run.pos
	tick(20)
	check(run.pos==position and run.hull==hp and run.shield==shield and run.dash==dash and gear.scrap==balance,"Only visual effects age")
	if zone==2:
		click(Case.SALVAGE.get_center())
		check(panel.panel=="evidence" and panel.flagship.finale==0,"A stray mouse press only advances the reveal")
		gear.collect(salvage.duplicate(true))
		click(Case.SALVAGE.get_center())
	elif zone==3:
		pad(JOY_BUTTON_Y)
	else:
		tap(KEY_I)
	check(panel.panel=="stash" and run.briefing==-1,"Inspect moves directly to equipment")
	if zone==5:
		check(is_same(gear.pending_rewards.back(),salvage) and panel.feedback.contains("queued"),"Full bays preserve and explain the exact reward")
	else:
		check(is_same(gear.at(panel.address(panel.selected)),salvage),"Selection follows the actual roll even with identical parts")
		check((panel.selected>=32)==(zone==3),"Selection opens the correct bay")
	tap(KEY_ESCAPE)
	check(run.invincible>=1 and run.wing_guard>=1,"Safe return from the receipt")
	tick(2)
	check(panel.panel=="","Evidence screen cannot loop")

func continuity():
	mode.arrive(0)
	check(not panel.flagship.phase and not panel.flagship.finale and not panel.bridge_rect.has_area(),"No overlay carries back to port")
	for zone in Captains:
		mode.arrive(zone)
		mode.radio.left = 0
		tick(2)
		check(not run.bridge.boss and not run.bridge.salvage and not mode.radio.left,"No boss rematch or repeated payment")

func tow():
	for action in [KEY_ENTER,KEY_I,KEY_T]:
		run.record.taken.erase("2/boss")
		mode.arrive(2,Vector2(1390,30))
		var boss = run.bridge.boss
		run.enemies = [boss]
		run.scenery.clear()
		mode.anchor = {"area":2,"pos":run.pos}
		run.hull = 0
		run.hit(boss,999999)
		tick(1)
		check(panel.panel=="evidence" and run.record.evidence(0),"A mutual destruction still shows the recovered log")
		tap(action)
		check(run.hull>0 and run.map.area==0 and not mode.anchor,"All receipt actions honor the tow")
		check(panel.panel=={KEY_ENTER:"",KEY_I:"stash",KEY_T:"jumps"}[action],"Return to the requested destination")
