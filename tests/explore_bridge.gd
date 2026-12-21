extends SceneTree

const Battle = preload("res://world/rogue_battle.gd")
const Sector = preload("res://world/rogue_map.gd")
const Bridge = preload("res://world/bridge.gd")
const Fields = preload("res://world/bridge_fields.gd")
const Record = preload("res://world/rogue.gd")
const Gear = preload("res://gear.gd")
const DT = 1.0/60
const CENTER = Vector2(1600,0)
const ORBIT = [Vector2(-157,128),Vector2(157,128),Vector2(157,-128),Vector2(-157,-128)]
var gear
var run
var fight
var boss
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

func setup(area,crew=false,cycle=0):
	seed(727)
	gear = Gear.new()
	gear.initial(false)
	gear.arcade.enter(gear)
	gear.move_item(0,32)
	gear.arcade.cycle = cycle
	if crew:
		gear.arcade.hire(gear,0)
	gear.reward({2:125,3:248,5:580}[area]+cycle*625)
	gear.arcade.taken["%d/officer"%area] = true
	run = Battle.new()
	run.arrive(self,0)
	run.arrive(self,area,CENTER+Vector2.LEFT*220)
	run.enemies = run.enemies.filter(func(e):return e.boss)
	run.scenery.clear()
	run.invincible = 0
	saves.clear()
	fight = run.bridge
	boss = fight.boss

func tick(n=1,motion=Vector2.ZERO,fire=false):
	for i in n:
		run.tick(self,DT,motion,Vector2.ZERO,fire)

# Set up one exact order. Resolution goes through the regular battle loop.
func arm(area,action,stage=1,here=Vector2(-220,0)):
	setup(area)
	run.pos = CENTER+here
	tick()
	if stage==2:
		boss.hp = boss.max*.45
		boss.enraged = true
		fight.stage = 2
	boss.phase = Bridge.ORDERS[area][stage-1].find(action)
	fight.arm(run,self,action)
	check(boss.windup>.5 and fight.cue==1 and fight.tip!="","Readable cue for "+action)

func wait_warning():
	tick(floori(boss.duration/DT)-1)
	check(run.shield==run.stats[4] and fight.impacts==0,"No damage before "+fight.order)

func press():
	arm(Sector.CINDER,"Press")
	var h = fight.fields.front()
	check(h.kind=="press" and Fields.touches(run,h),"Locked press covers the original position")
	check(not Bridge.vulnerable(boss.pos-boss.aim*39,boss),"Flying directly over the hull is not a free flank")
	for side in [-1,1]:
		var inside = boss.pos-boss.aim.rotated((Bridge.VENT-.01)*side)*184
		var outside = boss.pos-boss.aim.rotated((Bridge.VENT+.01)*side)*184
		check(Bridge.vulnerable(inside,boss) and not Bridge.vulnerable(outside,boss),"Rear vent boundary agrees with the marked arc")
	check(fight.armor and run.hit(boss,100)==48,"The braced bow reduces frontal damage")
	wait_warning()
	tick(3)
	check(h.live and h.hit and fight.last_impact=="press" and run.shield<run.stats[4],"Ignoring the stamp is costly")
	var before = run.shield
	tick(7)
	check(run.shield==before,"A single stamp only hurts once")
	arm(Sector.CINDER,"Press")
	var start = boss.pos
	tick(45,Vector2.RIGHT)
	check((run.pos-start).dot(boss.aim)<0 and Bridge.vulnerable(run.pos,boss),"Ordinary flight reaches the vent")
	check(run.hit(boss,100)==150 and fight.counters==1 and fight.exposed>1,"A stern shot interrupts and opens the hull")
	check(fight.fields.is_empty() and boss.windup<=0 and not fight.armor,"A breach cancels the stroke")
	tick(80)
	check(fight.exposed<=0 and boss.stun<=0 and run.shield==run.stats[4],"Vulnerability expires cleanly")
	arm(Sector.CINDER,"Press",2)
	check(fight.fields.size()==2 and fight.fields[1].delay>fight.fields[0].delay,"Phase two marks its return stroke in advance")
	var retreat = -fight.fields[1].axis.orthogonal()
	if retreat.dot(fight.fields[1].axis-boss.aim)>0:
		retreat = -retreat
	tick(32,retreat)
	tick(63)
	check(run.shield==run.stats[4],"The opposite flank stays open at ordinary speed")
	arm(Sector.CINDER,"Rush",2)
	tick(ceili(boss.duration/DT))
	run.pos = boss.pos+boss.aim*118
	run.boost(self,-boss.aim)
	tick(3)
	check(run.perfect_dash and fight.counters==1 and boss.rush<=0,"A head-on perfect dash vents the ram")

func medicine():
	arm(Sector.MERCY,"Serum")
	var h = fight.fields.front()
	check(h.kind=="serum" and run.map.clear_ray(h.start,h.end,18),"Serum line remains on its side of the hatch")
	check(fight.screen and run.hit(boss,100)==50,"A guarded doctor takes real damage during the transfer")
	run.shield -= 30
	for i in 75:
		tick(1,run.pos.direction_to(h.pos))
		if fight.counters:
			break
	check(fight.counters==1 and fight.exposed>1 and run.shield>=run.stats[4]-6,"Intercept with normal flight for a shield refill")
	check(not fight.screen and run.hit(boss,100)==150,"Interception strips the screen and exposes the doctor")
	check(run.sparks.any(func(s):return s.kind=="serum"),"Interception is visible")
	tick(106)
	check(fight.order!="Scalpel" and boss.phase>=3,"An intercepted charge cannot fire")
	arm(Sector.MERCY,"Serum")
	tick(104)
	check(fight.order=="Scalpel" and fight.fields.size()==3,"An intact capsule powers three marked cuts")
	check(fight.fields[0].delay<fight.fields[1].delay,"Centerline precedes the flanks")
	tick(10,Vector2.DOWN)
	tick(81)
	check(run.shield==run.stats[4],"A small sidestep finds the marked seam without a dash")
	arm(Sector.MERCY,"Scalpel")
	wait_warning()
	tick(4)
	check(run.shield<run.stats[4] and fight.last_impact=="scalpel","A pilot cannot simply hold the center")
	arm(Sector.MERCY,"Quarantine",2)
	var p = run.pos
	tick(30,Vector2.UP)
	tick(11)
	check(fight.fields.size()==2 and fight.fields[0].pos==p and fight.fields[1].pos==run.pos,"Quarantine remembers two distinct stops")
	tick(39,Vector2.RIGHT)
	tick(78)
	check(run.shield==run.stats[4],"The doctor leaves space to escape the pools")

func transmitter():
	arm(Sector.COURT,"Echo")
	wait_warning()
	tick(63)
	check(fight.impacts==3 and run.shield<=0 and fight.counters==0,"A stationary target is vulnerable to each recorded mark")
	arm(Sector.COURT,"Echo",1,Vector2(-68,0))
	tick(36,Vector2.DOWN)
	tick(31)
	check(fight.exposed>1 and fight.counters==1 and fight.fields.is_empty(),"A pilot can lure a strike onto Voss without dashing")
	check(run.shield==run.stats[4] and run.hit(boss,100)==150,"The counter spares the pilot and opens the transmitter")
	arm(Sector.COURT,"Sweep")
	var first = fight.fields.front()
	var side = signf(first.turn)
	wait_warning()
	tick(40)
	check(first.live and first.hit and run.shield<run.stats[4],"The live sweep passes through its original bearing")
	check(run.map.clear_ray(first.pos,first.end),"The sweep stops at a bulkhead")
	arm(Sector.COURT,"Sweep",2)
	var h = fight.fields.front()
	check(fight.screen and run.hit(boss,100)==50,"The transmitter screen is active outside the eye")
	check(fight.fields.size()==2 and h.axis.is_equal_approx(-fight.fields.back().axis),"The return sweep covers the opposing bearing")
	check(signf(h.turn)!=side,"The second phase reverses the sweep")
	tick(28,Vector2.RIGHT)
	check(run.pos.distance_to(h.pos)<h.hole,"A normal approach reaches the inner eye")
	check(not fight.screen and run.hit(boss,100)==100,"Fire inside the eye bypasses the screen")
	tick(104)
	check(run.shield==run.stats[4],"The eye stays safe over the entire sweep")
	arm(Sector.COURT,"Sweep")
	tick(34,Vector2.UP)
	tick(100)
	check(run.shield==run.stats[4],"The outside flank is an alternative to the inner eye")

func edge_cases():
	# At the edge of a room both lateral supply routes may be blocked.
	for location in [Vector2(1945,-251),Vector2(1943,212),Vector2(1268,-273)]:
		arm(Sector.MERCY,"Serum",1,location-CENTER)
		var h = fight.fields.front()
		check(run.map.clear_ray(h.start,h.end,18) and run.map.clear_ray(h.start,run.pos,20),"Both pilot and courier can reach the handoff")
		check(h.start.distance_to(run.pos)>h.radius,"A blocked supply route cannot accidentally give away the counter")
	arm(Sector.COURT,"Echo")
	run.pos = Vector2(1296,-425)
	check(not run.map.clear_ray(run.pos,boss.pos),"Out-of-sight echo setup")
	tick(31)
	check(fight.remaining==0 and fight.fields.size()==1,"No new marks through a bulkhead")
	tick(35)
	check(not fight.active and not fight.fields and run.shield==run.stats[4],"Breaking line of sight cancels unanswered orders")
	arm(Sector.COURT,"Echo")
	run.hit(boss,boss.max*1.12)
	tick()
	check(fight.stage==2 and not fight.fields and fight.remaining==0 and not fight.screen,"Changing phase cancels pending artillery")
	check(run.hit(boss,10)==10,"A phase change never blocks incoming fire")

func clean_exit():
	for area in [2,3,5]:
		arm(area,{2:"Press",3:"Serum",5:"Echo"}[area])
		var e = boss
		var hp = e.hp
		var old = run.fire(e.pos,Vector2.UP,160,1,"shard",true)
		old.flagship = true
		var other = run.fire(e.pos,Vector2.UP,160,1,"tracer",true)
		run.pos = Vector2(690,0)
		tick()
		check(not fight.active and fight.fields.is_empty() and e.hp==hp,"Leave "+e.title+" with no forced damage or healing")
		check(old not in run.rounds and other in run.rounds,"Retreat clears only flagship rounds")
		run.pos = CENTER+Vector2.LEFT*213
		tick()
		check(fight.active and not fight.fields and not fight.exposed,"Reentry gives a new warning at "+e.title)
		run.hit(e,e.max)
		tick()
		check(fight.won and not fight.active and e.id in run.record.taken,"Victory records the ordinary case id for "+e.title)
		check(fight.salvage and is_same(gear.recent.front(),fight.salvage),"The evidence panel sees the exact recovered part")
		check(run.sparks.any(func(s):return s.kind=="flagship" and s.ace==area),"Flagship breakup at "+e.title)
		var p = other.pos
		run.age_sparks(1.1)
		check(not run.sparks.any(func(s):return s.kind=="flagship") and other.pos==p,"A frozen celebration ages the wreck only")
		gear.arcade = Record.decode(saves.back())
		run.arrive(self,area)
		check(run.bridge.won and not run.bridge.boss,"No restored hazards or duplicate case rewards at "+e.title)

func flight(area):
	setup(area,true)
	run.pos = CENTER+Vector2.LEFT*320
	var lap = 0
	var frames = 0
	var stage_two = false
	var orders = []
	var cue = 0
	for i in 45*60:
		if run.hull<=0 or fight.won:
			break
		if run.path.is_empty():
			run.path = run.map.route(run.pos,CENTER+ORBIT[lap%4])
			lap += 1
		if run.charge<=0 and run.nearest(run.pos,300):
			run.pulse(self)
		tick(1,Vector2.ZERO,true)
		if fight.cue>cue:
			cue = fight.cue
			orders.append(fight.order)
			stage_two = stage_two or fight.stage==2
		frames += 1
	print("%s   %.2fs   %d orders   %d counters   %d hull   %d crew"%[boss.title,frames*DT,fight.cue,fight.counters,roundi(run.hull),roundi(run.wing_hp)])
	check(fight.won and run.hull>0 and run.briefing>=0,"Click-to-fly, Pulse and ordinary weapons recover "+boss.title+"'s evidence")
	check(stage_two and frames>=60*9 and fight.cue>=4,"Both phases have time to play at "+boss.title)
	for action in {2:["Press"],3:["Serum","Quarantine"],5:["Echo","Sweep"]}[area]:
		check(action in orders,"Real encounter features "+action)

# The same max-rank pilot can choose to sit on the trigger or react to
# Voss's telegraphs. Both runs use exactly the same hull and Pulse policy.
func late_flight(react):
	setup(Sector.COURT)
	var branches = [0,1,0,1,0,0,0,1,0,1,0]
	var parts = gear.equipped+gear.supports
	for i in parts.size():
		gear.add_xp(parts[i],5000)
		parts[i].mastery = branches[i]
	run.arrive(self,Sector.PORT)
	run.arrive(self,Sector.COURT,CENTER+Vector2.LEFT*220)
	run.enemies = run.enemies.filter(func(e):return e.boss)
	run.scenery.clear()
	run.invincible = 0
	fight = run.bridge
	var lap = 0
	var frames = 0
	var locked = false
	for i in 30*60:
		if run.hull<=0 or fight.won:
			break
		if react:
			if fight.fields and (fight.order=="Sweep" or (fight.order=="Echo" and fight.fields.size()==1)):
				run.path = run.map.route(run.pos,fight.boss.pos)
				locked = true
			elif run.path.is_empty() or locked:
				run.path = run.map.route(run.pos,CENTER+ORBIT[lap%4])
				lap += 1
				locked = false
		if run.charge<=0 and run.nearest(run.pos,300):
			run.pulse(self)
		tick(1,Vector2.ZERO,true)
		frames += 1
	check(gear.equipped[0].level==10 and fight.stage==2 and fight.cue>=3,"Endgame gear sees real orders in both phases")
	if react:
		check(fight.won and fight.counters>0,"An ordinary turn can interrupt the transmitter at level ten")
	print("Voss level 10   %s   %.2fs   %d hull    %d counters"%["respond" if react else "stationary",frames*DT,roundi(run.hull),fight.counters])
	return run.hull

func _initialize():
	press()
	medicine()
	transmitter()
	edge_cases()
	clean_exit()
	for area in [2,3,5]:
		flight(area)
	var stationary = late_flight(false)
	var reacting = late_flight(true)
	check(reacting>stationary+40,"Responding to Voss saves a meaningful amount of hull")
	print("%d of %d bridge checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
