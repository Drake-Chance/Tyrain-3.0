extends SceneTree

const Battle = preload("res://world/rogue_battle.gd")
const Route = preload("res://world/orbital_convoy.gd")
const Freight = preload("res://world/freight.gd")
const Sector = preload("res://world/rogue_map.gd")
const Gear = preload("res://gear.gd")
const DT = 1.0/60
var gear
var run
var train
var ship
var difficulty = 1
var options = {"values":{"damage_numbers":true}}
var saves = []
var checks = 0
var failures = 0

func check(result,label):
	checks += 1
	if not result:
		failures += 1
		push_error(label)

func persist():
	saves.append(run.record.encode())

func sfx(_key,_x=NAN,_pitch=1.0):
	pass

func setup(area,available=true,cycle=0):
	seed(727)
	gear = Gear.new()
	gear.initial(false)
	gear.arcade.enter(gear)
	gear.arcade.cycle = cycle
	if available:
		gear.arcade.lantern.open(Sector.DRIFT)
	run = Battle.new()
	run.arrive(self,Sector.PORT)
	run.arrive(self,area)
	train = run.convoy
	ship = train.hauler
	saves.clear()

func tick(n=1,fire=false,aim=Vector2.ZERO):
	for i in n:
		run.tick(self,DT,Vector2.ZERO,aim,fire)

func isolate():
	run.enemies = run.enemies.filter(func(e):return e.freight or e.guard_ship)
	run.invincible = 0
	run.safe_entry = false

func behind(dist=150):
	run.pos = ship.pos-ship.aim*dist

func boarding():
	setup(Sector.DRIFT)
	isolate()
	behind()
	tick()
	for i in 2:
		run.hit(ship,ship.max*2)
	check(train.stage==Route.BOARD and ship.dormant and ship.hp>0,"Cargo survives both drive failures")

func availability():
	for area in [0,2,3,5]:
		setup(area)
		check(not ship,"No orbital patrol in "+Sector.NAMES[area])
	setup(Sector.DRIFT,false)
	check(not ship and not Freight.available(run.record,1),"No convoy on a new pilot's first launch")
	run.record.lantern.open(Sector.DRIFT)
	train.deploy(run)
	var original = train.hauler
	train.deploy(run)
	check(original and is_same(original,train.hauler) and train.escorts.size()==2,"Returning from a gate can deploy exactly once")
	var p = original.pos
	tick(90,true)
	check(run.safe_entry and not train.active and p.distance_to(original.pos)>100,"Ships patrol beyond the protected launch lane")
	for area in [2,3]:
		setup(Sector.DRIFT,false)
		run.record.taken["%d/boss"%area] = true
		train.deploy(run)
		check(train.hauler and not train.hard,"Either log can trigger the Drift patrol")
	setup(Sector.REACH,false)
	check(ship and train.hard,"Reach always has its own patrol")

func charts():
	for area in [1,4]:
		setup(area)
		var sites = [Sector.START[area],Sector.LOCKS[area],Battle.Pursuit.POINTS[area]]
		for site in run.map.sites:
			sites.append(site.pos)
		for gate in run.record.gates.catalog():
			if gate.area==area:
				sites.append(gate.pos)
		if area==1:
			sites.append_array([Vector2(-405,230),Vector2(-700,480),Vector2(-1020,285)])
		var previous = train.sample(-train.lap/720)
		var path_ok = true
		var overlap = false
		var smooth = true
		for i in 720:
			var sample = train.sample(train.lap*i/720)
			var p = sample[0]
			var u = sample[1]
			path_ok = path_ok and run.map.passable(p,62) and run.map.passable(p-u*150,21)
			for side in [-1,1]:
				path_ok = path_ok and run.map.passable(p+u*28+u.orthogonal()*89*side,24)
			for site in sites:
				overlap = overlap or p.distance_to(site)<train.range
			smooth = smooth and absf(u.angle_to(previous[1]))<.03 and absf(previous[0].distance_to(p)-train.lap/720)<.001
			previous = sample
		check(path_ok,"Hauler, escort and tailing lanes fit a whole lap in "+Sector.NAMES[area])
		check(not overlap,"No gate, pod, cache or mission center activates a convoy in "+Sector.NAMES[area])
		check(smooth,"Continuous tangent and speed including loop closure in "+Sector.NAMES[area])

func approach():
	setup(Sector.DRIFT)
	isolate()
	behind(340)
	var hp = ship.hp
	tick(2,true)
	check(not train.active and not run.target and run.rounds.is_empty(),"Auto fire ignores a passing freighter")
	var bolt = run.fire(ship.pos,ship.aim,700,400,"bolt")
	check(not run.collide(self,bolt),"Incidental shots pass through a neutral convoy")
	run.pulse(self)
	check(ship.hp==hp and train.escorts.all(func(e):return e.hp==e.max),"Pulse cannot accidentally damage an unselected convoy")
	tick(1,true,ship.pos-run.pos)
	check(train.active and train.exposed and train.order=="Intercept","A direct aim starts a chase beyond proximity range")
	check(run.target==ship and run.rounds.any(func(b):return b.guided and is_same(b.seek,ship)),"Assisted missiles target exposed engines")
	setup(Sector.DRIFT)
	isolate()
	behind(340)
	train.tracked = true
	tick(1,true)
	check(train.active and train.exposed and ship.engaged,"An explicitly plotted course can engage early")
	setup(Sector.DRIFT)
	isolate()
	behind(185)
	tick()
	check(train.active and train.cue==1 and train.stage==Route.CHASE,"A close approach works without a click or map")
	for sign_x in [-1,1]:
		var inside = ship.pos-ship.aim.rotated(sign_x*(Route.REAR-.01))*160
		var outside = ship.pos-ship.aim.rotated(sign_x*(Route.REAR+.01))*160
		check(Route.in_cone(inside,ship) and not Route.in_cone(outside,ship),"Visible rear cone boundary")
	check(not Route.in_cone(ship.pos,ship) and not Route.in_cone(ship.pos-ship.aim*430,ship),"Ramming and long-range sniping do not disable cargo")
	run.pos = ship.pos+ship.aim*134
	tick()
	check(not train.exposed and run.hit(ship,500)==0 and ship.hp==ship.max,"Forward plating blocks a drive shot")
	behind()
	tick()
	check(run.hit(ship,100)==100 and ship.drives[0]<1 and ship.drives[1]==1,"Only the first drive takes the initial hit")
	run.hit(ship,ship.max*5)
	check(train.disabled==1 and ship.drives==[0.0,1.0] and ship.hp==train.drive_hp,"Overkill cannot pass through one drive into the other")
	check(run.sparks.any(func(s):return s.kind=="drive") and train.order=="Drive" and train.speed()<60,"The first engine visibly stalls")
	var captain = train.escorts.front()
	var scrap = gear.scrap
	var xp = gear.equipped[0].xp
	run.hit(captain,captain.hp)
	tick()
	check(train.escorts.size()==1 and gear.scrap==scrap and gear.equipped[0].xp==xp and not saves,"Returning escorts cannot be farmed for XP or money")
	run.fire(ship.pos,Vector2.LEFT,100,1,"tracer",true).convoy = true
	run.fire(ship.pos,Vector2.LEFT,100,1,"shard",true)
	run.pos = Vector2.ZERO
	tick()
	check(not train.active and train.stage==Route.PATROL and train.order=="Break","An escape resets combat without starting a failure timer")
	check(not run.rounds.any(func(b):return b.has("convoy")) and run.rounds.any(func(b):return b.fx=="shard"),"Escape only dismisses escort fire")
	behind()
	tick()
	check(train.active and ship.drives==[0.0,1.0],"Reacquisition preserves an earlier drive failure")
	run.arrive(self,Sector.PORT)
	run.arrive(self,Sector.DRIFT)
	check(run.convoy.hauler.drives==[1.0,1.0] and run.convoy.escorts.size()==2,"A new visit restores an unfinished patrol")

func transfer():
	boarding()
	var credits = gear.scrap
	var p = ship.pos
	behind(120)
	tick(48,true)
	check(is_equal_approx(train.progress,.5) and not train.claimed and p==ship.pos,"Halfway through a motionless tether transfer")
	behind(195)
	tick(20)
	check(is_equal_approx(train.progress,.5),"A short evasive sidestep keeps transfer progress")
	tick(18)
	check(train.progress>0 and train.progress<.49 and saves.is_empty(),"Outside the tether, transfer fades instead of paying early")
	behind(110)
	tick(95,true)
	check(train.claimed and not train.active and train.order=="Claim" and train.stage==Route.CLAIMED,"Holding alongside completes the transfer")
	check(train.hauler not in run.enemies and not train.escorts and not run.rounds.any(func(b):return b.has("convoy")),"Ship, escorts and their live attacks leave together")
	check(gear.scrap==credits+Freight.credits(1) and train.salvage.locked and Freight.valid(train.salvage),"Advertised credits and a protected legendary drive")
	check(saves.size()==1 and saves.front().taken==[ship.id] and Freight.recovered(gear,1),"One write binds the recovery to the warrant")
	train.claim(run,self)
	train.deploy(run)
	tick(120)
	check(saves.size()==1 and gear.scrap==credits+Freight.credits(1),"Repeated contact cannot pay twice")
	boarding()
	run.hull = 0
	behind(90)
	tick(100)
	check(not train.claimed and not saves,"A lost pilot cannot claim cargo")
	boarding()
	behind(90)
	tick(37)
	run.pos = Vector2.ZERO
	tick(85)
	check(not train.active and train.progress==0 and not saves,"A full withdrawal abandons transfer progress")
	behind(90)
	tick()
	check(train.stage==Route.BOARD and train.progress>0 and train.disabled==2,"An abandoned boarding can resume on return")

func persistence():
	boarding()
	while gear.free_slot()>=0:
		gear.collect(gear.roll(1,0))
	var credits = gear.scrap
	behind(91)
	tick(100)
	check(train.claimed and gear.pending_rewards.size()==1 and gear.scrap==credits+Freight.credits(1),"Full storage queues the reward without selling it")
	var path = "user://convoy-test-%d.json"%OS.get_process_id()
	check(gear.save_game(path),"Save the completed transfer")
	gear = Gear.new()
	check(gear.restore(path),"Restore queued freight and the warrant")
	DirAccess.remove_absolute(path)
	run.arrive(self,Sector.DRIFT)
	check(run.convoy.claimed and not run.convoy.hauler and Freight.recovered(gear,1),"No duplicate ship on reload")
	gear.put(0,null)
	gear.deliver_rewards()
	check(gear.cargo[0].freight==1 and gear.cargo[0].locked,"First cargo delivered intact")
	gear.arcade.taken["5/boss"] = true
	gear.arcade.next_case()
	run.arrive(self,Sector.DRIFT)
	check(run.convoy.hauler and not run.convoy.claimed and run.convoy.hauler.max>ship.max,"The next warrant gives the returning pilot a stronger convoy")

func escalation():
	for level in 4:
		difficulty = level
		for cycle in [0,1]:
			for area in [1,4]:
				setup(area,true,cycle)
				isolate()
				var armed = area==4 or level>=2 or cycle>0
				var info = "%s, difficulty %d, warrant %d"%[ship.title,level,cycle+1]
				check(train.armed==armed,"Patrol intel matches threat at "+info)
				for i in 134:
					behind()
					tick()
				check((train.wake!=null)==armed,"Wake warning policy at "+info)
				if armed:
					check(train.order=="Wake" and train.wake.delay==.9 and not train.wake.live,"Both patrols give pilots the full warning at "+info)
	difficulty = 1

func lock():
	setup(Sector.REACH)
	isolate()
	train.travel = 10
	train.navigate(DT)
	behind()
	tick()
	train.prime(run)
	return train.wake

func discharge():
	var h = lock()
	check(train.hard and train.order=="Wake" and h and h.delay>=.88,"Crown Mint telegraphs a wake lock")
	var axis = h.axis
	var point = h.pos
	var end = h.end
	run.pos = point+axis*154
	tick(53)
	check(run.shield==run.stats[4] and not h.live and not h.hit,"The wake waits out its warning")
	tick(3)
	check(h.live and h.hit and run.shield<run.stats[4] and run.impact_axis.is_equal_approx(axis),"A held line takes the announced hit")
	check(point==h.pos and end==h.end and ship.pos.distance_to(h.pos)<10,"The predicted line stays fixed until the hauler reaches it")
	var rest = run.shield
	tick(9)
	check(run.shield==rest,"One pulse cannot damage the pilot twice")
	h = lock()
	run.pos = h.pos+h.axis*145
	tick(12)
	for i in 15:
		run.tick(self,DT,Vector2.DOWN,Vector2.ZERO,false)
	tick(41)
	check(not h.hit and run.shield==run.stats[4],"Ordinary lateral flight avoids the wake")
	h = lock()
	var across = h.axis.orthogonal()
	run.pos = h.pos+h.axis*150-across*56
	tick(53)
	run.boost(self,across)
	tick(3)
	check(h.hit and run.perfect_dash and run.shield==run.stats[4],"A precise dash earns the dodge refund")
	h = lock()
	run.hit(ship,ship.max)
	check(not train.wake and train.disabled==1 and train.order=="Drive","Breaking a drive interrupts the purge")
	var safe = true
	for i in 360:
		train.travel = train.lap*i/360
		train.prime(run)
		for point_on_axis in [train.wake.pos,train.wake.end]:
			for side in [-1,1]:
				var corner = point_on_axis+train.wake.axis.orthogonal()*train.wake.radius*side
				safe = safe and run.map.bounds.grow(.01).has_point(corner)
	check(safe,"The entire warning strip fits on the flight deck around both bends")

# Stock flight uses only eight digital directions sampled every 200 ms.
# The trained pilot relies on point-to-fly, automatic guns and the same Pulse.
func flight(area,trained):
	setup(area,true,int(trained))
	if trained:
		gear.move_item(0,32)
		var branches = [0,1,0,1,0,0,0,1,0,1,0]
		var parts = gear.equipped+gear.supports
		for i in parts.size():
			gear.add_xp(parts[i],5000)
			parts[i].mastery = branches[i]
		gear.arcade.hire(gear,0)
	elif area==4:
		gear.reward(440)
	run.arrive(self,Sector.PORT)
	run.arrive(self,area)
	train = run.convoy
	ship = train.hauler
	var steer = Vector2.ZERO
	var frames = 0
	var assisted = false
	var companion = false
	for i in 40*60:
		if run.hull<=0 or train.claimed:
			break
		if run.charge<=0 and run.nearest(run.pos,300):
			run.pulse(self)
		var p = ship.pos-ship.aim*(64 if train.disabled==2 else 150)
		if trained and i%15==0:
			run.path = run.map.route(run.pos,p)
		elif not trained and i%12==0:
			var delta = p-run.pos
			steer = Vector2(signf(delta.x) if absf(delta.x)>45 else 0,signf(delta.y) if absf(delta.y)>45 else 0)
		run.tick(self,DT,steer,Vector2.ZERO,true)
		if train.exposed and is_same(run.target,ship):
			assisted = true
			companion = companion or run.rounds.any(func(b):return b.fx=="drone")
		frames += 1
	print("%s   %s   %.2fs   %d hull"%[ship.title,"level 10 and Rook" if trained else "stock",frames*DT,roundi(run.hull)])
	check(assisted and train.claimed and run.hull>0,"Assisted fire and normal controls can claim "+ship.title)
	check(Freight.recovered(gear,area) and Freight.valid(train.salvage),"The right legendary is in the bay for "+ship.title)
	if trained:
		check(companion and gear.arcade.enlisted(),"Rook participates and survives at "+ship.title)

func _initialize():
	availability()
	charts()
	approach()
	transfer()
	persistence()
	escalation()
	discharge()
	for area in [1,4]:
		for trained in [false,true]:
			flight(area,trained)
	print("%d of %d convoy checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
