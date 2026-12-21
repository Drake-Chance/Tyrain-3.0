extends SceneTree

const Battle = preload("res://world/rogue_battle.gd")
const Deck = preload("res://world/rogue_environment.gd")
const Sector = preload("res://world/rogue_map.gd")
const Record = preload("res://world/rogue.gd")
const Lantern = preload("res://world/lantern.gd")
const Gear = preload("res://gear.gd")
const STEP = 1.0/60
var run
var gear
var difficulty = 1
var options = {"values":{"damage_numbers":true}}
var sounds = []
var saves = []
var failures = 0
var checks = 0

func check(ok,label):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func sfx(key,_x=NAN,_pitch=1.0):
	sounds.append(key)

func persist():
	saves.append(run.record.encode())

func setup(area,crew=false,cycle=0):
	seed(727)
	gear = Gear.new()
	gear.initial(false)
	gear.move_item(0,32)
	gear.arcade.enter(gear)
	gear.arcade.cycle = cycle
	if crew:
		gear.arcade.hire(gear,0)
	run = Battle.new()
	run.arrive(self,Sector.PORT)
	run.arrive(self,area)
	run.enemies.clear()
	saves.clear()
	sounds.clear()

func step(n,fire=false,aim=Vector2.ZERO):
	for i in n:
		run.tick(self,STEP,Vector2.ZERO,aim,fire)

func fixture(key):
	for s in run.scenery:
		if s.id.ends_with("/"+key):
			return s
	push_error("Missing deck fixture "+key)
	return null

func survey():
	var rescue = Lantern.new()
	for cycle in [0,1,2,99999]:
		var ids = []
		for area in Sector.NAMES.size():
			setup(area,false,cycle)
			var map = run.map
			if not map.inside():
				check(run.scenery.is_empty(),"No deck hazards in open space or port")
				continue
			var sites = map.sites+run.record.gates.catalog().filter(func(s):return s.area==area)
			for s in run.scenery:
				var clear = s.pos.distance_to(Sector.START[area])>330
				for site in sites:
					var delta = (site.pos-s.pos).abs()
					if delta.x<165 and delta.y<185:
						clear = false
				if area==Sector.CINDER:
					clear = clear and s.pos.distance_to(Lantern.TUG)>Lantern.COVER+s.radius
				if area==Sector.MERCY:
					for i in 61:
						clear = clear and rescue.shuttle(i*.05).distance_to(s.pos)>Lantern.TETHER+s.radius
				check(clear,"Clear of landing lane, sites and rescue routes at "+s.id)
				check(map.passable(s.pos,s.radius) and not map.route(run.pos,s.pos).is_empty(),"Reachable before key on deck layout %d at %s"%[cycle,s.id])
				check(s.id not in ids,"Unique fixture identity "+s.id)
				ids.append(s.id)

func route_remainder():
	# At 432 px/s, x=792.8 leaves less than a float step beyond x=800.
	# It must not be mistaken for a blocked second leg to the bridge.
	setup(Sector.COURT)
	run.record.taken[run.map.officer()] = true
	run.map.layout()
	run.stats[6] = 432
	run.pos = Vector2(792.8,0)
	run.path = [Vector2(800,0),Vector2(1600,0)]
	step(1)
	check(run.path==[Vector2(1600,0)],"A subpixel carry does not discard the route")
	step(120)
	check(run.pos==Vector2(1600,0),"Autopilot makes it through the open hatch")

func focus_and_chain():
	setup(Sector.CINDER)
	var a = fixture("intake-a")
	var b = fixture("intake-b")
	var start = gear.scrap
	step(30,true)
	check(run.rounds.is_empty() and run.target==null,"Auto fire does not seek passive scenery")
	var aim = a.pos-run.pos+Vector2(22,0)
	step(1,true,aim)
	check(a.focused and is_same(run.target,a) and run.face.is_equal_approx(run.pos.direction_to(a.pos)),"Focus aims at the tank under the cursor")
	check(run.rounds.any(func(shot):return shot.guided and is_same(shot.seek,a)),"A focused missile can track a tank")
	for i in 90:
		if a.state=="primed":
			break
		step(1,true,aim)
	check(a.state=="primed" and a.timer>.8 and not a.focused,"Breaking an amber cell starts a visible warning")
	run.rounds.clear()
	step(41)
	check(a.state=="primed" and b.state=="idle" and gear.scrap==start,"The warning is not a live blast")
	step(12)
	check(a.state=="spent" and b.state=="primed" and b.timer>.75,"Each adjacent cell gets its own warning before it bursts")
	step(54)
	check(gear.scrap==start+12 and b.state=="spent" and saves.size()==2,"A resolved pair yields two payouts")
	Deck.hit(run,self,a,999)
	step(65)
	check(gear.scrap==start+12 and saves.size()==2,"A spent tank cannot pay twice")
	gear.arcade = Record.decode(saves.back())
	run.arrive(self,Sector.CINDER)
	check(fixture("intake-a").state=="spent" and fixture("intake-b").hp==0,"Destroyed scenery survives reload and reentry as wreckage")
	gear.arcade.taken["5/boss"] = true
	gear.arcade.next_case()
	run.arrive(self,Sector.CINDER)
	check(fixture("intake-a").state=="idle","A later warrant repopulates scenery")

func splash():
	setup(Sector.CINDER,true)
	var a = fixture("crusher-a")
	var b = fixture("crusher-b")
	run.hull = 20
	run.shield = 2
	run.invincible = 0
	run.wing_hp = 5
	run.wing = a.pos
	run.pos = a.pos+Vector2(45,0)
	var sheltered = Vector2(-445,-784)
	run.spawn("exposed",a.pos+Vector2(80,0),3)
	run.spawn("covered",sheltered,3)
	check(a.pos.distance_to(sheltered)<a.reach and not run.map.clear_ray(a.pos,sheltered),"Sheltered test target really is behind a wall")
	var tracer = run.fire(a.pos,Vector2.ZERO,0,40,"tracer",true)
	check(run.collide(self,tracer) and a.state=="primed","Hostile crossfire can ignite fuel")
	Deck.tick(run,self,a.duration)
	check(run.enemies[0].hp<=0 and run.enemies[1].hp==run.enemies[1].max,"A tank kills exposed patrols but cannot hit through a bulkhead")
	check(run.hull==4 and run.shield==0 and run.wing_hp==5,"The pilot risks damage and the mercenary is protected")
	run.invincible = 0
	run.pos = b.pos
	Deck.tick(run,self,b.duration)
	check(run.hull==1 and gear.arcade.enlisted(),"A bad chain cannot finish a pilot or kill a hired wing")

func simultaneous_hits():
	setup(Sector.CINDER)
	var a = fixture("intake-a")
	var b = fixture("intake-b")
	run.spawn("probe",a.pos+Vector2.RIGHT*50,0)
	Deck.hit(run,self,a,60)
	Deck.hit(run,self,b,60)
	step(54)
	check(saves.size()==1 and saves[0].taken.size()==3,"Two fuel blasts and a patrol kill on one frame share one atomic write")
	check(saves[0].taken.has("probe") and saves[0].taken.has(a.id) and saves[0].taken.has(b.id),"The combined checkpoint has all three IDs")

func medical():
	setup(Sector.MERCY)
	var blocked = fixture("triage")
	run.pos = Vector2(blocked.pos.x,-365)
	step(1,true,blocked.pos-run.pos)
	run.pulse(self)
	check(not blocked.focused and blocked.hp==blocked.max,"Neither focus nor a pulse can target a canister across a wall")
	setup(Sector.MERCY,true)
	var med = fixture("triage")
	run.hull = run.stats[5]-80
	run.wing_hp = 70
	run.pos = med.pos
	run.wing = Vector2(med.pos.x,-365)
	check(run.wing.distance_to(med.pos)<med.reach and not Deck.inside(run,med,run.wing),"A wall obstructs a repair field")
	run.pulse(self)
	check(med.state=="field" and saves.size()==1,"A pulse releases and spends a nearby canister")
	Deck.tick(run,self,1)
	check(run.hull==run.stats[5]-68 and run.wing_hp==70,"Repair requires staying inside the visible field")
	run.wing = med.pos
	Deck.tick(run,self,3.2)
	check(run.hull==run.stats[5]-32 and run.wing_hp==94 and med.state=="spent","Four seconds cap pilot healing, escort receives only its time inside")
	var overflow = fixture("surgery")
	run.pos = overflow.pos
	run.hull = run.stats[5]-5
	run.shield = 0
	Deck.hit(run,self,overflow,40)
	Deck.tick(run,self,1)
	check(run.hull==run.stats[5] and run.shield==7,"Unused hull repair tops up shields without duplicating the repair budget")
	var next = fixture("ward")
	run.wing_hp = 0
	run.hull = 0
	run.pos = next.pos
	run.wing = next.pos
	Deck.hit(run,self,next,40)
	Deck.tick(run,self,5)
	check(run.hull==0 and run.wing_hp==0,"A repair field cannot revive a destroyed ship")

func sentry():
	setup(Sector.CINDER)
	var gun = fixture("cargo-gun")
	run.pos = gun.pos+Vector2(0,-100)
	step(32)
	check(gun.state=="idle","Arrival protection delays sentry lock")
	run.invincible = 0
	step(1)
	check(gun.state=="charging" and absf(gun.end.y-run.map.bounds.position.y)<1,"A sentry warning clips at the deck boundary")
	var guard = run.shield
	run.pos.x += 32
	step(76)
	run.boost(self,Vector2.LEFT)
	step(1)
	check(run.perfect_dash and run.shield==guard,"Dashing through an active sentry earns the same dodge refund as a patrol")
	setup(Sector.CINDER)
	gun = fixture("cargo-gun")
	run.pos = gun.pos+Vector2(-280,0)
	run.invincible = 0
	step(30)
	check(gun.state=="charging" and gun.timer>1.1 and "lock" in sounds,"Sentry warns for over a second before its shot")
	var end = gun.end
	var shield = run.shield
	run.pos.y += 80
	step(76)
	check(gun.state=="live" and gun.end==end and run.shield==shield,"Moving aside dodges the locked, visible beam")
	step(160)
	check(gun.state=="charging" and gun.end!=end,"Sentry recycles and acquires a fresh angle")
	step(85)
	check(run.shield==shield-16 and sounds.count("laser")==2,"Staying on the beam takes one hit per cycle")
	setup(Sector.CINDER)
	gun = fixture("cargo-gun")
	run.pos = gun.pos+Vector2(-234,0)
	run.invincible = 0
	var before = gear.scrap
	step(30)
	step(1,true)
	check(is_same(run.target,gun),"Auto fire can intercept a charging gun")
	step(90,true)
	check(gun.state=="spent" and gear.scrap==before+20 and not "laser" in sounds,"Destroying during charge cancels the shot and earns an interrupt bonus")
	var second = fixture("hold-gun")
	var slug = run.fire(second.pos,Vector2.ZERO,0,7,"slug")
	slug.power = 7
	run.collide(self,slug)
	run.collide(self,slug)
	check(second.hp==second.max-7,"A piercing round contacts a fixture only once")
	Deck.hit(run,self,second,999)
	check(gear.scrap==before+32,"An idle emplacement gives the standard payout")

func rescue_rewards():
	setup(Sector.DRIFT)
	var logbook = run.record.lantern
	logbook.decode({"calls":7,"steps":[7,7,7]})
	run.boost(self,Vector2.UP)
	run.pulse(self)
	check(is_equal_approx(run.dash,2.4*.88) and run.charge==8.5,"The saved civilians shorten both cooldowns at launch")

func _initialize():
	survey()
	route_remainder()
	focus_and_chain()
	splash()
	simultaneous_hits()
	medical()
	sentry()
	rescue_rewards()
	print("%d of %d Explore environment checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
