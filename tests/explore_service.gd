extends "res://tests/expedition.gd"

const Service = preload("res://world/service_record.gd")
const Crew = preload("res://ui/crew_link.gd")
const Cards = preload("res://ui/crew_roster.gd")

func profile():
	var state = Record.new()
	var legacy = state.encode()
	legacy.erase("service")
	legacy.fallen = 2
	var restored = Record.decode(legacy)
	check(restored and restored.lost(1) and restored.service.loss==[0,0,0],"An older pilot keeps losses with unknown locations")
	check(restored.service.rank(-1)<0 and not restored.service.win(3),"Cannot credit an invalid contract")
	check(not restored.service.award(-1,12) and not restored.service.award(1,-1) and restored.service.xp==[0,0,0],"No negative service or invalid indexes")
	for table in ["xp","kills","flights","loss"]:
		for invalid in [null,false,{},[1],[0,0,0,0],["7",0,0],[1.5,0,0],[1,-1,0],[0,0,Service.MAX_TOTAL+1]]:
			var bad = state.encode()
			bad.service[table] = invalid
			check(not Record.decode(bad),"Reject malformed service "+table)
	var impossible = state.encode()
	impossible.service.loss[0] = 6
	check(not Record.decode(impossible),"Cannot report a living pilot as lost")
	impossible.fallen = 1
	check(Record.decode(impossible)!=null,"Allow a loss on the coast")
	impossible.service.loss[0] = 7
	check(Record.decode(impossible)!=null,"Allow a loss in the foundry")
	impossible.service.loss[0] = 8
	check(not Record.decode(impossible),"Unknown sectors cannot be recorded")
	for i in 3:
		var logbook = Service.new()
		check(logbook.rank(i)==0 and not logbook.kill(i,0),"New recruit")
		check(logbook.win(i) and logbook.rank(i)==1 and logbook.xp[i]==Service.GATE_XP,"Promote on a real crossing")
		var target = Service.NEED[2]-logbook.xp[i]
		for n in target:
			var promoted = logbook.kill(i,1)
			check(promoted==(n==target-1),"One promotion at the exact threshold")
		check(logbook.rank(i)==2 and not logbook.win(i),"Veterans keep recording victories")
		check(logbook.xp[(i+1)%3]==0 and logbook.kills[i]==target and logbook.flights[i]==2,"No transfer to another pilot")
		var snap = logbook.encode()
		logbook.kill(i,3)
		check(snap.kills[i]==target,"No shared arrays between snapshots")
		logbook.xp[i] = Service.MAX_TOTAL
		logbook.kill(i,6)
		check(logbook.xp[i]==Service.MAX_TOTAL,"Service totals saturate")
		var live = Service.new()
		check(live.decode(JSON.parse_string(JSON.stringify(snap)),0,6) and live.encode()==snap,"All service fields round trip")
		check(Cards.record_text(live,i).contains("gate wins"),"Plural win count")
		live.flights[i] = 1
		check(Cards.record_text(live,i).ends_with("gate win"),"Single win label")

func prepared():
	mode.arrive(Sector.DRIFT,Vector2(720,40))
	run.enemies.clear()
	run.invincible = 0
	run.wing_guard = 0
	run.dash = 0
	run.charge = 0
	run.guard = false
	mode.radio.left = 0

func opportunity():
	prepared()
	var home = run.pos
	run.fire(home+Vector2.RIGHT*168,Vector2.LEFT,390,8,"slug")
	run.fire(home+Vector2.UP*181,Vector2.UP,320,8,"slug",true)
	run.fire(home+Vector2(155,55),Vector2.LEFT,335,8,"slug",true)
	check(Crew.incoming(run)==null,"No marks on friendly, departing or off-axis rounds")
	var slow = run.fire(home+Vector2.UP*204,Vector2.DOWN,280,8,"slug",true)
	var fast = run.fire(home+Vector2.RIGHT*181,Vector2.LEFT,475,8,"slug",true)
	check(is_same(Crew.incoming(run),fast),"Highlight one imminent danger")
	run.rounds.erase(fast)
	check(is_same(Crew.incoming(run),slow),"Follow the remaining danger")
	var traits = run.systems.mastery.traits
	traits.signatures.screens[1] = .2
	check(not Crew.incoming(run),"No false offer when a screen absorbs shots")
	traits.signatures.screens[1] = 0
	traits.strains.shells.append(3)
	check(not Crew.incoming(run),"Tidal shells intercept before a dash")
	traits.strains.shells.clear()
	tap(KEY_C)
	check(run.guard and not Crew.incoming(run),"Cover disables the mark")
	tap(KEY_C)
	run.dash = .5
	check(not Crew.incoming(run),"No cue if dash unavailable")
	run.dash = 0
	run.formation.cooldown = 2
	check(not Crew.incoming(run),"No cue during the wing ability cooldown")
	run.formation.cooldown = 0
	tick(1)
	check(mode.crew.opening and mode.radio.text==Crew.ADVICE[0],"Teach crossing a live projectile")
	press(KEY_W)
	tap(KEY_SHIFT)
	tick(12)
	press(KEY_W,false)
	check(run.perfect_dash and run.formation.count==1 and run.formation.cooldown>0,"A real dodge earns exactly one follow-up")
	check(not mode.crew.opening and mode.crew.ability(run).contains("ACTIVE"),"Follow-up has its own visual state")
	tick(50)
	check(mode.crew.ability(run).ends_with(" s"),"Cooldown remains visible")
	tap(KEY_C)
	run.wing_hp -= 17
	check(mode.crew.ability(run).contains("Pulse"),"Cover offers repair")
	tap(KEY_Q)
	check(run.wing_hp==159,"Pulse heals the hired pilot")
	check(mode.crew.ability(run).begins_with("Repair pulse"),"Show cooldown after healing")
	run.wing_hp = 160
	run.wing = run.pos+Vector2.LEFT*104
	check(mode.crew.ability(run)=="Regrouping","No promise of shield sharing while separated")
	run.wing = run.pos
	run.shield = 0
	check(mode.crew.ability(run)=="Shields down","No shield sharing on empty")
	run.shield = 1
	check(mode.crew.ability(run)=="Shield link","Shield protection in formation")

func career():
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	var state = run.record
	click(mode.CENTER+Vector2(205,8))
	check(panel.panel=="crew" and panel.count()==3,"The crew berth opens all three service cards")
	for i in 3:
		for n in Service.NEED:
			state.service.xp[i] = n
			var copy = Cards.field_stats(state,i)
			check(copy.contains("s") and panel.bold.get_string_size(Service.SKILLS[i]+"    /    "+copy,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<422,"Ability totals fit the card")
		state.service.xp[i] = 0
	tap(KEY_ENTER)
	tap(KEY_ESCAPE)
	check(mode.crew.pilot==0 and mode.crew.grade==0 and game.gear.scrap==90,"Start the first contract")
	opportunity()
	prepared()
	for i in 4:
		var e = run.spawn("1/elitefixture%d"%i,run.pos+Vector2.RIGHT*175,1)
		e.elite = true
		e.hp = 0
		tick(1)
	check(state.service.kills[0]==4 and state.service.rank(0)==1,"Four elite kills promote a pilot")
	check(mode.crew.left>0 and mode.crew.ability(run).contains("Wingmate"),"Promotion shown on wing status")
	var saved = Gear.new()
	check(saved.restore(path) and saved.arcade.service.encode()==state.service.encode(),"Reward and service saved together")
	mode.arrive(Sector.PORT)
	tap(KEY_4)
	tap(KEY_ENTER)
	check(state.berthed and mode.crew.pilot==-1,"Berthing preserves the contract")
	tap(KEY_ENTER)
	tap(KEY_ESCAPE)
	check(mode.crew.grade==1 and not mode.crew.left,"Reactivating the contract does not replay a promotion")
	mode.arrive(Sector.SALT)
	run.wing_guard = 0
	run.hurt_escort(game,300)
	check(not state.enlisted() and state.lost(0) and state.service.loss[0]==6,"A loss records the actual sector")
	check(saved.restore(path) and saved.arcade.lost(0) and saved.arcade.service.loss[0]==6,"Loss and pilot history survive reload")
	var before = state.service.encode()
	check(not state.service.win(0) and not state.service.kill(0,1) and state.service.encode()==before,"Lost crew cannot earn XP")
	state.taken["5/boss"] = true
	check(state.next_case() and state.lost(0) and state.service.encode()==before,"Warrants preserve a fallen pilot's service")
	mode.arrive(0)
	check(mode.radio.who==mode.radio.VEGA and mode.radio.text==mode.crew.story.VIGIL[0],"A lost pilot is remembered at the dock")
	tap(KEY_4)
	tap(KEY_ENTER)
	check(state.escort<0,"No second life")
	game.gear.scrap = 200
	pad(JOY_BUTTON_DPAD_RIGHT)
	pad(JOY_BUTTON_A)
	check(state.escort==1 and mode.crew.grade==0,"A new contract gets its own grade")

func homecomings():
	tap(KEY_ESCAPE)
	var state = run.record
	var story = mode.crew.story
	for group in [story.CINDER,story.MERCY,story.SHORE,story.TAPE,story.FIRST_GATE,story.VIGIL,story.TRUTH,mode.crew.ADVICE]:
		for message in group:
			check(mode.radio.wrap_lines(panel,message,338).size()<=3,"Keep personal calls inside the link panel")
	for i in 3:
		state.escort = i
		state.berthed = false
		state.fallen = 0
		state.taken.clear()
		state.service = Service.new()
		story = story.get_script().new()
		mode.crew.story = story
		mode.arrive(0)
		check(mode.radio.left==0,"Quiet load into Breakwater")
		state.service.win(i)
		mode.arrive(0)
		check(mode.radio.text==story.FIRST_GATE[i],"First successful return")
		state.berthed = true
		mode.arrive(0)
		state.berthed = false
		mode.arrive(0)
		check(mode.radio.left==0,"Berthing doesn't repeat a first victory")
		for evidence in ["2/boss","3/boss","6/dredge","7/recorder","5/boss"]:
			state.taken[evidence] = true
			mode.radio.call_in(mode,"Rescue underway")
			story.land(mode)
			check(mode.radio.text=="Rescue underway" and story.pending!="","An active rescue owns the radio")
			mode.radio.left = 0
			story.answer(mode)
			var reply = {"2/boss":story.CINDER,"3/boss":story.MERCY,"6/dredge":story.SHORE,"7/recorder":story.TAPE,"5/boss":story.TRUTH}
			check(mode.radio.text==reply[evidence][i] and mode.radio.who==mode.radio.ROOK+i,"The pilot reacts to "+evidence)
			mode.arrive(0)
			check(mode.radio.left==0 and story.pending=="","No repeated story cue")

func test():
	seed(7501)
	profile()
	path = "user://service-%d.json"%Time.get_ticks_usec()
	boot()
	career()
	homecomings()
	game.stop_audio()
	game.free()
	for p in [path,path+".new",path+".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	print("%d of %d service record checks passed"%[checks-failures,checks])
	quit(int(failures>0))
