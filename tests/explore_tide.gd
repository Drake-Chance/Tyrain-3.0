extends SceneTree

const Battle = preload("res://world/rogue_battle.gd")
const Gear = preload("res://gear.gd")
const Tide = preload("res://world/tide.gd")
const Fight = preload("res://world/tide_fight.gd")
const Fields = preload("res://world/tide_fields.gd")
const DT = 1.0/60
var gear
var run
var fight
var difficulty = 1
var options = {"values":{"damage_numbers":true}}
var saves = []
var checks = 0
var failures = 0

func sfx(_key,_x=NAN,_pitch=1.0):
	pass

func persist():
	saves.append(run.record.encode())

func check(result,label):
	checks += 1
	if not result:
		failures += 1
		push_error(label)

func setup(taken=[],warrant=0):
	seed(727)
	gear = Gear.new()
	gear.initial(false)
	gear.arcade.enter(gear)
	gear.arcade.cycle = warrant
	gear.arcade.taken["1/convoy"] = true
	for i in taken:
		gear.arcade.taken[Tide.id(i)] = true
	gear.move_item(0,32)
	gear.reward(178)
	run = Battle.new()
	arrive()
	saves.clear()

func arrive():
	run.arrive(self,0)
	run.arrive(self,Tide.ZONE)
	fight = run.tide

func tick(n=1,v=Vector2.ZERO,fire=false):
	for i in n:
		run.tick(self,DT,v,Vector2.ZERO,fire)

func approach():
	setup()
	tick(360,Vector2.ZERO,true)
	check(not fight.active and fight.index==-1 and not fight.target,"The approach is clear")
	check(not run.pursuit.leader and not run.convoy.hauler and not run.bridge.boss,"No borrowed encounter slots")
	check(not run.target and run.shield==run.stats[4] and not run.record.taken.has(Tide.id(0)),"Safe to inspect the coast")
	for i in 4:
		var e = fight.sites[i]
		check(e and e.id==Tide.id(i) and e.pos==Tide.position(i) and e.title==Tide.name_of(i),"Authored site %d"%i)
		check(e.elite and not e.boss and e.radius==(102 if i==3 else 74),"Chart and combat share a target")
	var ship = fight.sites[3]
	run.pos = Tide.DREDGE
	tick(20,Vector2.ZERO,true)
	var before = ship.hp
	run.pulse(self)
	check(not fight.active and ship.locked and ship.dormant and ship.hp==before,"A sealed dredge ignores stray fire")
	check(not run.target and not run.nearest(run.pos,555),"Sealed escorts stay under cover")
	check(fight.escorts.size()==2 and fight.escorts.all(func(e):return e.dormant),"Two guards waiting for a breach")
	for i in 3:
		for j in 2:
			var guns = run.enemies.filter(func(e):return e.id==Fight.battery_id(i,j))
			check(guns.size()==1 and guns[0].pos==Fight.battery_pos(i,j) and guns[0].tide==4,"Gun emplacement %d.%d"%[i,j])

func defenses():
	setup()
	var guns = run.enemies.filter(func(e):return e.tide==4 and e.plant==0)
	run.pos = Tide.SITES[0]+Vector2.LEFT*92
	tick(55)
	var p = Fight.battery_pos(0,0)
	check(guns[0].windup>0 and guns[0].pos==p and guns[0].rays.size()==3,"Anchored battery warns before firing")
	run.hit(guns[0],1000)
	tick()
	check(run.record.taken.has(Fight.battery_id(0,0)) and saves.size()==1,"A destroyed gun is persisted")
	check(run.sparks.any(func(s):return s.kind=="battery"),"Battery destruction has a distinct signal")
	var before = gear.scrap
	run.hit(fight.sites[0],10000)
	tick()
	check(not fight.active and not fight.fields and not fight.sites[0],"Station collapse cancels pending attacks")
	check(guns[1].dormant and not guns[1].engaged and run.hit(guns[1],100)==0,"A surviving battery loses power")
	check(gear.scrap==before+45 and gear.recent.front().tier==2,"One pump pays only the authored scrap and epic reward")
	check(not Tide.open(run.record) and fight.sites[3].locked,"A single pump cannot break the seal")
	check(run.sparks.any(func(s):return s.kind=="tide" and s.ace==0),"Station breakup preserves its identity")
	arrive()
	check(not fight.sites[0] and not run.enemies.any(func(e):return e.id==Fight.battery_id(0,0)),"Destroyed station and gun never return")
	check(run.enemies.any(func(e):return e.id==Fight.battery_id(0,1) and e.dormant),"Unbroken guns remain unpowered after travel")
	run.hit(fight.sites[2],10000)
	tick()
	check(Tide.open(run.record) and fight.power==1 and not fight.sites[3].locked,"Either southern site unlocks the dredge")
	check(fight.escorts.all(func(e):return not e.dormant),"Both escorts join when power fails")
	check(saves.size()==3 and not run.record.evidence(0) and not run.record.evidence(2),"No case logic on the coast")

# Isolate one order to check telegraph geometry, damage and counter timing.
func arm(i,action,offset=Vector2(-220,0),stage=1):
	setup([0,1] if i==3 else [])
	run.pos = Tide.position(i)+offset
	run.invincible = 0
	var e = fight.sites[i]
	run.enemies = [e]
	fight.engage(run,e)
	if stage==2:
		e.enraged = true
		fight.stage = 2
		e.hp = e.max*.46
	fight.arm(run,action)
	check(fight.cue==1 and e.windup>.95 and fight.tip!="" and fight.fields,"Visible warning for "+action)
	return e

func pumps():
	for i in 3:
		var action = Fight.SIGNATURE[i]
		var e = arm(i,action)
		var h = fight.fields[0]
		check(Fields.touches(run.pos,h) and not h.live,"The first footprint covers the original position")
		tick(floori(e.duration/DT)-2)
		check(run.shield==run.stats[4] and not h.hit and not fight.impacts,"No early hit on "+action)
		tick(4)
		check(h.live and h.hit and run.shield<run.stats[4] and fight.last_impact==h.kind,"A stationary pilot takes "+action)
		e = arm(i,action)
		run.pulse(self)
		check(fight.exposed>1 and fight.counters==1 and not fight.fields and not e.windup,"Pulse interrupts "+action)
		check(run.hit(e,100)==150 and e.stun>1,"Exposure improves weapon damage")
		tick(84)
		check(fight.exposed<=0 and e.stun<=0 and run.hit(e,100)==100,"Power returns after a brief opening")
		e = arm(i,action,Vector2.LEFT*370)
		run.pulse(self)
		check(not fight.exposed and e.windup>0,"A distant Pulse cannot interrupt")
	arm(0,"Geyser")
	check(fight.fields.size()==3 and fight.fields[2].delay>fight.fields[1].delay,"Geysers follow one another")
	tick(22,Vector2.RIGHT)
	tick(73)
	check(run.shield==run.stats[4] and fight.impacts==3,"A small ordinary turn clears the row")
	arm(1,"Shear")
	var side = fight.fields[1]
	var from = run.pos
	tick(14,Vector2.UP)
	tick(69)
	run.path = [from]
	tick(35)
	check(side.live and side.pos!=side.start and side.pos!=side.finish,"The side beams close after the first shot")
	tick(30)
	check(run.pos==from and run.shield==run.stats[4],"Dodge and slip back between the cuts without a dash")
	arm(2,"Bloom")
	var fan = fight.fields[0]
	check(not Fields.touches(fan.pos+fan.axis*107,fan) and Fields.touches(fan.pos+fan.axis*110,fan),"Bloom leaves a safe inner eye")
	tick(25,Vector2.RIGHT)
	tick(106)
	check(run.shield==run.stats[4],"Normal flight reaches the eye")
	arm(2,"Bloom",Vector2.LEFT*560)
	tick(32,Vector2.UP)
	tick(98)
	check(run.shield==run.stats[4],"Normal flight also escapes on the outer flank")

func dredge():
	for i in 3:
		setup([(i+1)%3,(i+2)%3])
		var ship = fight.sites[3]
		run.pos = ship.pos+Vector2.LEFT*230
		fight.engage(run,ship)
		ship.phase = Fight.DREDGE[0].find("Lift")
		fight.arm(run)
		check(fight.power==i and fight.order==Fight.SIGNATURE[i],"The remaining pump powers "+Fight.SIGNATURE[i])
		check(fight.screen and run.hit(ship,100)==58,"A charging screen reduces incoming fire")
		run.pulse(self)
		check(fight.exposed>1 and not fight.screen and run.hit(ship,100)==150,"A close interruption opens the hull")
	setup([0,1,2])
	var boss = fight.sites[3]
	run.pos = boss.pos+Vector2.LEFT*230
	fight.engage(run,boss)
	boss.phase = Fight.DREDGE[0].find("Lift")
	fight.arm(run)
	check(fight.unpowered and fight.power==-1 and fight.exposed>2 and not fight.fields and run.hit(boss,100)==150,"Three failed pumps leave the dredge exposed")
	tick(131)
	check(not fight.unpowered,"The cooling cycle ends before the next warning")
	boss = arm(3,"Breaker")
	var h = fight.fields.front()
	var opening = h.axis.orthogonal()*h.slot
	check(not Fields.touches(h.pos+opening,h) and Fields.touches(h.pos,h),"The wave has a real gap")
	tick(66)
	check(not h.live and fight.screen and fight.counters==0,"Screen and wave telegraph align")
	tick(6)
	check(h.live and not fight.screen and run.shield==run.stats[4],"The moving crest starts far enough to react")
	tick(60)
	var loss = run.stats[4]-run.shield
	check(h.hit and loss==h.power,"The initial path is dangerous")
	tick(34)
	check(run.stats[4]-run.shield==loss,"A wave cannot repeatedly hit the pilot")
	boss = arm(3,"Breaker",Vector2.LEFT*220,2)
	h = fight.fields.front()
	run.path = [run.pos+h.axis.orthogonal()*h.slot]
	tick(123)
	check(not fight.fields and fight.exposed>1 and fight.counters==1,"Ordinary flight through a lane opens the dredge")
	check(run.hit(boss,100)==150 and run.shield==run.stats[4],"Threading the lane avoids damage and gives an opening")
	tick(120)
	check(fight.order!="Backwash","Countering the first wave cancels the return")
	arm(3,"Breaker",Vector2.LEFT*220,2)
	h = fight.fields.front()
	tick(188)
	check(not fight.fields and fight.counters==0,"The first warning has completely cleared")
	tick(45)
	var flank = fight.fields.front()
	check(fight.order=="Backwash" and flank.flank and not flank.live,"A missed counter earns a fresh flank warning")
	check(absf(fight.target.aim.dot(flank.axis))<.001 and flank.timer>.5,"The second lane crosses the pilot's strafe line")
	run.path = [run.pos+flank.axis.orthogonal()*flank.slot]
	tick(111)
	check(fight.counters==1 and fight.exposed>0,"The return wave also rewards an ordinary sidestep")
	arm(3,"Breaker")
	h = fight.fields.front()
	for i in 130:
		if h.live and (run.pos-h.pos).dot(h.axis)<114:
			run.boost(self,-h.axis)
			break
		tick()
	tick(6)
	check(fight.counters==1 and fight.exposed>1 and run.perfect_dash,"A sharp boost can cut through the solid crest")
	boss = arm(3,"Breaker")
	boss.hp = boss.max*.48
	tick()
	check(fight.stage==2 and not fight.fields and not fight.screen,"Overdrive cancels prior threats")
	tick(49)
	check(fight.order=="Breaker" and fight.cue==2,"Overdrive begins with a readable lock")
	run.pos = Tide.DREDGE+Vector2.LEFT*890
	tick()
	check(not fight.active and not fight.screen and not fight.fields and not boss.engaged,"Flight out of range cleanly breaks contact")
	run.pos = Tide.DREDGE+Vector2.LEFT*300
	tick()
	check(fight.stage==2 and fight.active and boss.hp<boss.max*.5,"Retreat within the same visit keeps progress")

func horizon():
	setup()
	var pump = fight.sites[0]
	run.pos = pump.pos+Vector2.LEFT*1130
	for i in 120:
		run.tick(self,DT,Vector2.ZERO,Vector2.RIGHT,true)
	check(pump.hp==pump.max and not fight.cue,"Offscreen manual fire cannot silently sink a station")
	check(run.sparks.any(func(s):return s.kind=="spray"),"Salt spray shows the range of ordinary fire")
	run.pos = pump.pos+Vector2.LEFT*690
	for i in 110:
		run.tick(self,DT,Vector2.ZERO,Vector2.RIGHT,true)
	check(pump.hp<pump.max and fight.cue and fight.active,"Shots at the edge of range draw return fire")
	run.pos = Tide.START
	tick()
	check(not run.rounds.any(func(b):return b.get("coast","")==pump.id),"A retreat clears station fire")
	var rocket = run.fire(run.pos,Vector2.RIGHT,640,40,"rocket",false,pump)
	tick(62)
	check(rocket in run.rounds,"Guided ordnance keeps its full range")

func turning():
	setup([0,1])
	var ship = fight.sites[3]
	run.enemies = [ship]
	run.pos = ship.pos+Vector2.RIGHT*298
	# Approach from astern and then cross back during a full warning.
	# The ship turns only between orders, with no flips or added delays.
	for n in 2:
		var peak = 0.0
		var aim = ship.aim
		for i in 245:
			tick()
			peak = maxf(peak,absf(aim.angle_to(ship.aim)))
			aim = ship.aim
			if fight.cue>n:
				break
		check(peak>0 and peak<.3,"A reversing ship turns gradually")
		check(ship.windup>0 and aim.is_equal_approx(ship.pos.direction_to(run.pos)),"The final lock reaches the pilot")
		run.pos = ship.pos-aim*290
		tick(20)
		check(ship.aim==aim,"Crossing a warning cannot steer its shot")

func cancellation():
	# Losing a station must end its own orders and shells without
	# deleting the player's salvo or the next formation's projectiles.
	for i in 4:
		var e = arm(i,Fight.SIGNATURE[i] if i<3 else "Breaker")
		tick(ceili((e.duration+.05)/DT))
		check(fight.fields[0].live,"A live field is present before destruction")
		run.fire(run.pos-Vector2(100,0),Vector2.LEFT,200,4,"flak",true).coast = e.id
		var friendly = run.fire(run.pos,Vector2.LEFT,200,5,"bolt")
		var stray = run.fire(run.pos+Vector2(0,100),Vector2.DOWN,200,4,"tracer",true)
		run.hit(e,50000)
		tick()
		check(not fight.fields and not fight.active and not fight.screen and not e.rays,"No ghost attack remains")
		check(run.rounds==[friendly,stray],"Only the vanquished site's shots are cleared")
	setup()
	var pump = fight.sites[1]
	var guns = run.enemies.filter(func(e):return e.tide==4 and e.plant==1)
	run.pos = pump.pos+Vector2.LEFT*163
	tick(130)
	for gun in guns:
		run.hit(gun,1000)
	run.hit(pump,10000)
	tick()
	check(saves.size()==1 and Tide.id(1) in saves.front().taken,"Simultaneous deaths persist together")
	check(not run.rounds.any(func(b):return b.has("coast")),"No battery fire survives a destroyed plant")
	for gun in guns:
		check(gun.id in saves.front().taken,"The same save includes the destroyed battery")

func rewards():
	setup([0,2])
	while gear.free_slot()>=0:
		gear.collect(gear.roll(1,0))
	var credits = gear.scrap
	var ship = fight.sites[3]
	run.pos = ship.pos+Vector2.LEFT*210
	tick(43)
	var impact = ship.pos
	run.hit(ship,100000)
	tick()
	check(fight.won and fight.wreck==impact and Tide.won(run.record),"Actual wreck and permanent completion are recorded")
	check(not fight.target and not fight.fields and not fight.screen and run.briefing==-1,"Ship loss does not open a case")
	check(fight.salvage and fight.salvage.level>=6 and fight.salvage.slot==8 and fight.salvage.living and fight.salvage.locked,"Dredge Nine drops a protected living wing")
	check(gear.scrap==credits+180 and gear.pending_rewards==[fight.salvage],"One reward even with both bays full")
	check(saves.size()==1 and Tide.id(3) in saves[0].taken,"All rewards reach one save")
	var path = "user://saltglass-combat-%d.json"%OS.get_process_id()
	check(gear.save_game(path),"Save the expedition")
	gear = Gear.new()
	check(gear.restore(path),"Restore the expedition")
	DirAccess.remove_absolute(path)
	arrive()
	check(fight.won and not fight.sites[3] and gear.pending_rewards.size()==1,"No duplicate dredge or wing")
	check(fight.sites[1] and Tide.count(gear.arcade)==2,"The final pump is still available")
	run.hit(fight.sites[1],10000)
	tick()
	check(Tide.count(gear.arcade)==3 and fight.won and gear.pending_rewards.size()==1,"A late pump cannot rearm the dredge")
	gear.arcade.taken["5/boss"] = true
	gear.arcade.next_case()
	arrive()
	check(not fight.won and fight.sites[3].locked and Tide.count(gear.arcade)==0,"A new warrant restores all defenses")

# Two ship builds and different routes. Keep the patrols, batteries and
# escorts live. Use ordinary navigation, no aim overrides or direct hits.
func flight(trained):
	difficulty = 2 if trained else 1
	setup([],int(trained))
	if trained:
		var parts = gear.equipped+gear.supports
		var branches = [0,1,0,1,0,0,0,1,0,1,0]
		for i in parts.size():
			gear.add_xp(parts[i],5000)
			parts[i].mastery = branches[i]
		gear.arcade.hire(gear,0)
		arrive()
	var arc = [Vector2(-157,128),Vector2(157,128),Vector2(157,-128),Vector2(-157,-128)]
	var frames = 0
	var dt = DT if trained else DT*2
	var orders = []
	var legs = [1,2,3] if trained else [0,1,3]
	for i in legs:
		var e = fight.sites[i]
		var point = e.pos+e.pos.direction_to(run.pos)*220
		run.path = run.map.route(run.pos,point)
		var turn = 0
		for n in ceili(75/dt):
			if run.hull<=0 or not fight.sites[i]:
				break
			if run.path.is_empty():
				run.path = run.map.route(run.pos,e.pos+arc[turn%4])
				turn += 1
			if fight.fields and fight.fields.front().kind=="wave":
				var h = fight.fields.front()
				if h.live or h.timer<h.delay-.25:
					run.path = run.map.route(run.pos,h.start+h.axis*390+h.axis.orthogonal()*h.slot)
			elif run.charge<=0 and fight.active and fight.order in Fight.SIGNATURE:
				if fight.target.windup>0 and run.pos.distance_to(fight.target.pos)<348:
					run.pulse(self)
			run.tick(self,dt,Vector2.ZERO,Vector2.ZERO,true)
			if fight.order and fight.order not in orders:
				orders.append(fight.order)
			frames += 1
		check(run.hull>0 and run.record.taken.has(Tide.id(i)),"Pilot clears "+Tide.name_of(i))
		if run.hull<=0:
			break
	check(fight.won and "Breaker" in orders and fight.counters>0,"Counterplay works under real fire")
	if trained:
		check(run.record.enlisted() and run.wing_hp>0,"Rook survives the assault")
	print("Saltglass   %s   %.1f s   %d hull   %d counters"%["Veteran with Rook" if trained else "Pilot solo",frames*dt,run.hull,fight.counters])

func _initialize():
	approach()
	defenses()
	pumps()
	dredge()
	horizon()
	turning()
	cancellation()
	rewards()
	flight(false)
	flight(true)
	print("%d of %d Saltglass combat checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
