extends SceneTree

const Battle = preload("res://world/rogue_battle.gd")
const Sector = preload("res://world/rogue_map.gd")
const Formation = preload("res://world/wing_formation.gd")
const Gear = preload("res://gear.gd")
const Lens = preload("res://ui/flight_camera.gd")
const DT = 1.0/60

class Motors:
	var events = []
	func play(_game,event):
		events.append(event)

var gear
var run
var crew
var squad
var logbook
var checks = 0
var failures = 0
var saves = []
var difficulty = 1
var options = {"values":{"damage_numbers":true}}

func sfx(_key,_x=NAN,_pitch=1.0):
	pass

func persist():
	saves.append(run.record.encode())

func check(result,label):
	checks += 1
	if not result:
		failures += 1
		push_error(label)

func setup(pilot,grade=0,area=Sector.DRIFT):
	seed(727)
	gear = Gear.new()
	gear.initial(false)
	crew = gear.arcade
	crew.enter(gear)
	logbook = crew.service
	if pilot>=0:
		crew.hire(gear,pilot)
		logbook.xp[pilot] = logbook.NEED[grade]
	run = Battle.new()
	run.arrive(self,Sector.PORT)
	run.arrive(self,area)
	run.enemies.clear()
	run.scenery.clear()
	run.safe_entry = false
	run.pos = Vector2.ZERO
	run.wing = Vector2.ZERO
	run.wing_cd = 60
	run.heading = Vector2.RIGHT
	run.face = Vector2.RIGHT
	run.invincible = 0
	run.wing_guard = 0
	squad = run.formation
	saves.clear()

func tick(n=1):
	for i in n:
		run.tick(self,DT,Vector2.ZERO,Vector2.ZERO,false)

func dummy(id,p):
	var e = run.spawn(id,p,0)
	e.hp = 3000
	e.max = e.hp
	e.cd = 30
	return e

func dodge():
	# Exercise the actual collision pass. Multiple rounds cross one dash.
	run.dash = 0
	run.boost(self,Vector2.RIGHT)
	for x in [28,33,55]:
		run.fire(run.pos+Vector2.RIGHT*x,Vector2.ZERO,0,20,"tracer",true)
	tick(2)

func activation():
	setup(-1)
	dodge()
	check(run.perfect_dash and squad.count==0,"Solo still gets a perfect dodge")
	setup(0)
	crew.hire(gear,0)
	dodge()
	check(crew.berthed and squad.count==0,"Berthed pilots do not deploy")
	for i in 3:
		setup(i)
		run.boost(self,Vector2.RIGHT)
		tick(14)
		check(squad.count==0,"An empty dash cannot trigger the assist")
		run.toggle_guard(self)
		dodge()
		check(run.perfect_dash and not squad.count,"No support in cover")
		run.toggle_guard(self)
		dodge()
		check(squad.count==1 and squad.clock>0 and squad.pilot==i,"One answer to a real dodge")
		check(squad.cooldown>9 and squad.cooldown<=squad.period,"A separate clock limits the assist")
		dodge()
		check(squad.count==1,"Multihit volleys and early dashes cannot repeat it")
		tick(610)
		check(not squad.cooldown and not squad.clock,"The assist becomes ready")
		dodge()
		check(squad.count==2,"Ready again without an extra command")
		run.arrive(self,Sector.CINDER)
		check(not squad.count and not squad.cooldown and not squad.trace and not squad.hits,"An arrival cancels all transient effects")

func rook():
	for grade in 3:
		setup(0,grade)
		var e = dummy("target",Vector2(450,0))
		run.wing = Vector2(-67,-54)
		squad.begin(run)
		var side = squad.axis.orthogonal()
		check(squad.origin.dot(side)*squad.goal.dot(side)<0,"Rook crosses the target line")
		check(squad.grade==grade and squad.period==Formation.PERIOD[grade],"Rook uses the current grade")
		for n in 26:
			run.escort(self,DT)
		check(run.wing.distance_to(squad.goal)<4 and squad.trace.size()==10,"A visible cross instead of a teleport")
		check(run.wing_guard>0,"Rook is protected during the forced pass")
		for n in 29:
			run.escort(self,DT)
		var bolts = run.rounds.filter(func(b):return b.has("crossfire"))
		check(bolts.size()==Formation.BOLTS*Formation.VOLLEYS[grade],"Exactly the announced number of salvos")
		check(not squad.trace and run.wing.distance_to(run.pos)<92,"Rook returns to formation")
		for n in 38:
			run.projectiles(self,DT)
		check(e.hp<=e.max-Formation.STRIKE[grade]*5,"Real crossing shots land at grade %d"%grade)
	setup(0,2)
	squad.begin(run)
	run.toggle_guard(self)
	tick(48)
	check(squad.volleys==1 and not squad.clock and run.guard,"Cover immediately recalls Rook and cancels pending salvos")

func kit():
	for grade in 3:
		setup(1,grade)
		run.hull -= 40
		run.shield -= 50
		var a = run.hull
		var b = run.shield
		var near = run.fire(Vector2(0,Formation.PULSE[grade]-1),Vector2.ZERO,0,33,"tracer",true)
		var far = run.fire(Vector2(0,Formation.PULSE[grade]+1),Vector2.ZERO,0,33,"tracer",true)
		var own = run.fire(Vector2(0,105),Vector2.ZERO,0,17,"bolt")
		squad.begin(run)
		run.projectiles(self,DT)
		check(run.hull-a==Formation.PATCH[grade] and run.shield-b==Formation.SHIELD[grade],"Kit patches two systems")
		check(near not in run.rounds and run.rounds==[far,own] and squad.hits==[near.pos],"Only the nearest hostile shells dissipate")
		check(run.sparks.any(func(s):return s.kind=="patch"),"An actual recovery is visible")
	setup(1)
	dummy("target",Vector2(200,0))
	run.wing_heal = 0
	run.escort(self,DT)
	check(not run.sparks,"No healing numbers at full health")
	run.hull -= 2
	run.wing_heal = 0
	run.escort(self,DT)
	check(run.hull==run.stats[5] and run.sparks.back().words=="+2","Passive repair shows only actual recovery")
	run.hull -= 1
	run.shield -= 2
	squad.begin(run)
	check(run.sparks.back().words=="+3" and run.hull==run.stats[5] and run.shield==run.stats[4],"Patch never overfills pools")
	setup(1,2)
	run.hull -= 20
	dodge()
	tick(2)
	check(run.rounds.is_empty() and run.hull==run.stats[5]-6,"An in-loop patch can disperse its triggering volley safely")

func nox():
	for grade in 3:
		setup(2,grade)
		var decoy = dummy("closer",Vector2(0,155))
		var line = []
		for i in 3:
			line.append(dummy("line%d"%i,Vector2(210+155*i,0)))
		var last = dummy("outer",Vector2(Formation.REACH[grade]+60,0))
		var hidden = dummy("optional",Vector2(310,0))
		hidden.dormant = true
		squad.begin(run)
		check(squad.goal==Vector2(Formation.REACH[grade],0) and squad.radius==Formation.WIDTH[grade],"Rail locks the densest lane")
		check(squad.hits.size()==3 and line.all(func(e):return e.max-e.hp==Formation.RAIL[grade]),"One hit on every exposed hull")
		check(decoy.hp==decoy.max and last.hp==last.max and hidden.hp==hidden.max,"No damage outside the strike or to dormant contacts")
	setup(2)
	for i in 2:
		dummy("wreck%d"%i,Vector2(100+100*i,0)).hp = 70
	var heavy = dummy("threat",Vector2(0,220))
	squad.begin(run)
	check(squad.hits==[heavy.pos],"Nox prioritizes effective damage over two shallow hulls")

func bulkheads():
	for i in 3:
		setup(i,2,Sector.CINDER)
		run.pos = Vector2(1090,0)
		run.wing = run.pos-Vector2(43,0)
		var behind = dummy("behind",Vector2(1250,0))
		var shot = run.fire(Vector2(1250,0),Vector2.ZERO,0,33,"tracer",true)
		squad.begin(run)
		var valid = true
		for n in 48:
			var previous = run.wing
			run.escort(self,DT)
			run.projectiles(self,DT)
			valid = valid and run.map.passable(run.wing,14) and run.map.clear_ray(previous,run.wing,14)
		check(valid,"No formation movement through the sealed door")
		check(behind.hp==behind.max and shot in run.rounds,"No ability passes through a seal")
		if i==2:
			check(squad.goal.x<1176 and squad.goal.x>1173,"Nox's beam ends on this side of the seal")

func doorway():
	# The left turn in this deck route used to leave a crossing wingmate
	# behind the jamb, followed by an instant jump through the wall.
	for hz in [30,60,120]:
		setup(0,1,Sector.CINDER)
		run.pos = Vector2(463,572)
		run.wing = run.pos
		run.face = Vector2(.96,.28)
		run.heading = run.face
		run.path = run.map.route(run.pos,Vector2(347,114))
		run.boost(self,Vector2.ZERO)
		run.slip(self)
		var valid = true
		for i in ceili(hz*1.75):
			var start = run.wing
			run.steer(Vector2.ZERO,1./hz)
			run.escort(self,1./hz)
			valid = valid and run.map.clear_ray(start,run.wing,14) and start.distance_to(run.wing)<=1570./hz+.01
		check(valid and run.wing.distance_to(run.pos)<140,"A crossing pilot returns through the hatch at %d Hz"%hz)

func sweep():
	setup(-1)
	for frame in 4:
		gear.airframe = frame
		for hz in [30,60,120]:
			var ok = true
			var grazing = false
			for width in [0.0,.92,1.02]:
				var y = 19*Battle.Hull.COMBAT[frame].x*width
				for x in [37,64,93,176,234]:
					run.pos = Vector2.ZERO
					run.dash = 0
					run.rounds.clear()
					run.fire(Vector2(x,y),Vector2.LEFT,340,10,"tracer",true)
					run.boost(self,Vector2.RIGHT)
					for n in ceili(hz*Battle.DASH_TIME):
						run.tick(self,1.0/hz,Vector2.ZERO,Vector2.ZERO,false)
					if width<1:
						ok = ok and run.perfect_dash
					else:
						grazing = grazing or run.perfect_dash
			check(ok and not grazing,"Dash crosses only the live hitbox at %d Hz on hull %d"%[hz,frame])
	setup(-1,0,Sector.CINDER)
	run.pos = Vector2(1070,0)
	run.fire(Vector2(1270,0),Vector2.LEFT,9000,10,"tracer",true)
	run.boost(self,Vector2.RIGHT)
	run.tick(self,1./30,Vector2.ZERO,Vector2.ZERO,false)
	check(not run.perfect_dash,"A sweep cannot earn a dodge through the sealed door")

func graft():
	var fang = gear.graft(2)
	fang.level = 7
	fang.razor = true
	gear.equipped[2] = fang
	run.refresh()

func razor():
	for hz in [30,60,120]:
		for pilot in 3:
			setup(pilot)
			graft()
			run.charge = 6
			for d in [56,121,224]:
				run.fire(Vector2(d,5),Vector2.LEFT,430,10,"bolt",true)
			run.boost(self,Vector2.RIGHT)
			var wait = run.dash
			var steps = ceili(hz*Battle.DASH_TIME)
			for i in steps:
				run.tick(self,1./hz,Vector2.ZERO,Vector2.ZERO,false)
			check(squad.count==1 and run.rounds.any(func(b):return b.get("razor",false)),"Razor and wing answer together at %d Hz"%hz)
			check(not run.perfect_dash and is_equal_approx(run.dash,wait-steps/float(hz)) and is_equal_approx(run.charge,6-steps/float(hz)),"The thorn earns no dash or Pulse refund")
	# A flat projection of the decelerating dash misreads both of these.
	for probe in [[Vector2(110,28),20,false],[Vector2(50,7),-80,true]]:
		setup(2)
		graft()
		run.fire(probe[0],Vector2.LEFT.rotated(deg_to_rad(probe[1])),450,10,"bolt",true)
		run.boost(self,Vector2.RIGHT)
		tick(11)
		check((squad.count==1)==probe[2],"An oblique thorn follows the actual boost curve")
	for probe in [[Vector2(120,42),Vector2.LEFT*330],[Vector2(70,0),Vector2.RIGHT*210],
			[Vector2(87,-65),Vector2.DOWN*330],[Vector2(69,0),Vector2.ZERO],[Vector2(290,0),Vector2.LEFT*175]]:
		setup(0)
		graft()
		run.fire(probe[0],probe[1].normalized(),probe[1].length(),10,"bolt",true)
		run.boost(self,Vector2.RIGHT)
		tick(11)
		check(run.rounds.any(func(b):return b.get("razor",false)) and not squad.count,"A passive catch outside the dash path never calls a wing")
	setup(0)
	run.systems.mastery.traits.strains.shells.append(3.)
	run.fire(Vector2(85,0),Vector2.LEFT,350,10,"bolt",true)
	run.boost(self,Vector2.RIGHT)
	tick(11)
	check(not run.rounds and not squad.count,"A Tidal shell cannot impersonate a Razor catch")

func interception():
	setup(2,0,Sector.REACH)
	var train = run.convoy
	var ship = train.hauler
	run.enemies = [ship]
	train.engage(run)
	train.exposed = true
	ship.drives[0] = .01
	train.prime(run)
	run.pos = train.wake.pos+train.wake.axis*140
	run.wing = run.pos
	run.boost(self,ship.aim)
	train.discharge(run,self,1.0)
	check(run.perfect_dash and train.wake==null and train.disabled==1,"The answering rail can break the drive releasing the wake")
	check(ship.hp>0 and not logbook.kills[2],"A disabled drive is not a kill")

func feedback():
	# Drive the same before/after camera hook as a real flight. Three
	# shots and a moving escort should give just one signal to the pad.
	for hz in [30,60,120]:
		for i in 8:
			setup(0)
			var camera = Lens.new()
			var pad = Motors.new()
			var scene = {"run":run,"g":{"feedback":pad},"Sector":Sector,
				"options":{"values":{"reduced_motion":false}}}
			var axis = Vector2.from_angle(.32+i*PI/4)
			run.heading = axis
			run.face = axis
			for offset in [39,80,135]:
				run.fire(axis*offset,-axis,420,10,"tracer",true)
			run.boost(self,axis)
			for frame in ceili(.25*hz):
				var before = run.perfect_dash
				run.tick(self,1.0/hz,Vector2.ZERO,Vector2.ZERO,false)
				camera.advance(scene,1.0/hz,run.stats[4],0,before,false)
			check(pad.events==["slip"] and squad.count==1 and not camera.left,"One response per crossing at angle %d and %d Hz"%[i,hz])

func service():
	setup(0)
	var mark = logbook.NEED[1]
	logbook.xp[0] = mark-1
	var e = dummy("permanent",Vector2(240,0))
	run.toggle_guard(self)
	run.hit(e,e.max)
	tick()
	check(logbook.kills[0]==1 and logbook.rank(0)==1 and logbook.xp[0]==mark,"A pilot in cover still earns service")
	check(saves.size()==1 and saves.back().service.xp[0]==mark,"The kill and promotion are saved together")
	check(run.sparks.any(func(s):return s.kind=="service" and s.wingmate==0 and s.grade==1),"Promotion belongs to the right craft")
	run.defeat(self,e)
	check(logbook.kills[0]==1 and saves.size()==1,"Repeated defeat cannot duplicate service")
	run.arrive(self,Sector.REACH)
	run.defeat(self,run.convoy.escorts.front())
	check(logbook.kills[0]==1,"Respawning cargo guards earn no service")
	run.arrive(self,Sector.CINDER)
	run.defeat(self,run.enemies.filter(func(unit):return unit.elite and not unit.boss).front())
	run.defeat(self,run.bridge.boss)
	check(logbook.kills[0]==3 and logbook.xp[0]==mark+9,"An officer earns three XP and a bridge boss six")
	run.arrive(self,Sector.SALT)
	for i in [2,1,3]:
		run.defeat(self,run.tide.sites[i])
	check(logbook.kills[0]==6 and logbook.xp[0]==mark+21,"Stations and Dredge Nine carry the correct awards")
	run.toggle_guard(self)
	run.wing_guard = 0
	run.hurt_escort(self,500)
	check(crew.lost(0) and logbook.loss[0]==Sector.SALT and not crew.enlisted(),"A fatal hit records the actual sector")
	check(run.sparks.back().wingmate==0 and run.sparks.back().axis==run.wing_face,"Loss effects identify the last heading")
	var path = "user://formation-%d.json"%OS.get_process_id()
	check(gear.save_game(path),"Save a fallen pilot")
	gear = Gear.new()
	check(gear.restore(path),"Restore a fallen pilot")
	DirAccess.remove_absolute(path)
	crew = gear.arcade
	crew.taken["5/boss"] = true
	crew.next_case()
	check(crew.service.encode()==logbook.encode() and not crew.hire(gear,0),"No resurrection or service reset on a new warrant")

func _initialize():
	activation()
	rook()
	kit()
	nox()
	bulkheads()
	doorway()
	sweep()
	razor()
	interception()
	feedback()
	service()
	print("%d of %d formation checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
