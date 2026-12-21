extends SceneTree

const Battle = preload("res://world/rogue_battle.gd")
const Pursuit = preload("res://world/pursuit.gd")
const Rewards = preload("res://world/wanted_rewards.gd")
const Sector = preload("res://world/rogue_map.gd")
const Record = preload("res://world/rogue.gd")
const Gear = preload("res://gear.gd")
const DT = 1.0/60
const ORBIT = [Vector2(-155,116),Vector2(155,116),Vector2(155,-116),Vector2(-155,-116)]
var gear
var run
var squad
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

func setup(area,cycle=0,crew=false,launch=false):
	seed(727)
	gear = Gear.new()
	gear.initial(false)
	gear.move_item(0,32)
	gear.arcade.enter(gear)
	gear.arcade.cycle = cycle
	if crew:
		gear.arcade.hire(gear,0)
		gear.reward([0,0,96,248,390,600][area]+cycle*720)
	if area==Sector.COURT and not launch:
		gear.arcade.taken["5/officer"] = true
	run = Battle.new()
	run.arrive(self,Sector.PORT)
	run.arrive(self,area,null if launch else Pursuit.POINTS[area]+Vector2.LEFT*133)
	squad = run.pursuit
	saves.clear()
	# Test only the opted-in fight, without a roaming patrol or sentry.
	run.enemies = run.enemies.filter(func(e):return e.ace>=0 or e.escort>=0)
	run.scenery.clear()

func tick(frames=1,shoot=false,aim=Vector2.ZERO):
	for i in frames:
		run.tick(self,DT,Vector2.ZERO,aim,shoot)

func survey():
	setup(Sector.PORT,0,false,true)
	check(not squad.leader and not squad.active,"Breakwater is safe")
	for cycle in [0,1,2,99999]:
		for area in range(1,6):
			setup(area,cycle,false,true)
			var e = squad.leader
			var map = run.map
			var context = " / %s, warrant %d"%[e.title,cycle+1]
			check(e.id==Pursuit.id(area) and e.ace==area-1 and e.elite and not e.boss,"Distinct captain identity"+context)
			check(squad.escorts.size()==(3 if cycle>0 or area==5 else 2),"Guard complement"+context)
			if area==Sector.COURT:
				check(map.route(run.pos,e.home).is_empty(),"Bridge key needed for Tern"+context)
				run.record.taken[map.officer()] = true
				map.layout()
			check(not map.route(run.pos,e.home).is_empty(),"Route into the hold"+context)
			for gate in run.record.gates.catalog():
				if gate.area==area:
					check(not e.home.distance_to(gate.pos)<(Pursuit.HOLD_RANGE if map.inside() else Pursuit.RANGE),"Optional at gate "+gate.id+context)
			var previous = e.pos
			if area==Sector.DRIFT:
				run.pos += Vector2.LEFT*256 # Leave the protected launch lane.
			tick(50,true)
			check(not squad.active and run.rounds.is_empty() and run.target==null,"No arrival aggro"+context)
			check(previous.distance_to(e.pos)>1,"Patrol moves"+context)
			check(run.enemies.all(func(a):return map.passable(a.pos,a.radius) and a.dormant),"Idle flight clearance"+context)

func opt_in():
	setup(Sector.DRIFT)
	var e = squad.leader
	run.pos = e.home+Vector2.LEFT*395
	tick(40,true)
	check(not squad.active and run.target==null,"Auto-fire cannot pick up an optional wing")
	run.pulse(self)
	tick(40)
	check(not squad.active and run.enemies.all(func(a):return a.hp==a.max),"No passive pulse damage while neutral")
	tick(1,true,e.pos-run.pos)
	check(squad.active and not e.dormant and run.target!=null,"A deliberate shot can start the hunt outside aggro range")
	setup(Sector.CINDER)
	e = squad.leader
	run.pos = e.home+Vector2.RIGHT*256
	check(run.map.passable(run.pos,20) and not run.map.clear_ray(run.pos,e.pos),"Occluded test position")
	tick(1,true,e.pos-run.pos)
	check(not squad.active,"An obscured pointer cannot start a hunt through a bulkhead")
	run.pos = e.home+Vector2.LEFT*133
	tick(49)
	check(squad.active and squad.hazards.size()>0,"Closing the distance arms the first mines")
	var guard = squad.escorts.front()
	run.hit(guard,guard.max)
	tick()
	check(run.record.taken.has(guard.id) and not run.record.taken.has(e.id),"A guard kill never pays the bounty")
	run.fire(e.pos,Vector2.ZERO,0,10,"shard",true).hunter = true
	run.fire(e.pos,Vector2.ZERO,0,10,"tracer",true)
	run.lock_on(self,e,Vector2.LEFT,10)
	run.pos = e.home+Vector2.RIGHT*256
	tick(76)
	check(not squad.active and e.dormant and squad.hazards.is_empty() and run.beams.is_empty(),"Breaking sight for 1.2 seconds ends the hunt and cancels live orders")
	check(not run.rounds.any(func(b):return b.has("hunter")) and run.rounds.any(func(b):return b.fx=="tracer"),"Withdrawal only removes the hunting party's shots")
	gear.arcade = Record.decode(saves.back())
	run.arrive(self,Sector.CINDER)
	check(run.pursuit.escorts.size()==1 and run.pursuit.leader,"Only surviving guards return after reload")
	run.pos = e.home
	tick()
	check(run.pursuit.active,"The surviving captain can be challenged again")
	run.pos = Sector.START[Sector.CINDER]
	tick()
	check(not run.pursuit.active,"Flying out of range ends combat immediately")

func first_lock(area):
	setup(area)
	if area!=Sector.MERCY:
		run.enemies = [squad.leader]
		squad.escorts.clear()
	run.invincible = 0
	for i in 100:
		tick()
		if squad.cue:
			break
	var e = squad.leader
	check(e.hint==Pursuit.ORDERS[area-1][0] and e.windup>=.4,"A readable first order from "+e.title)
	return e

func dash_counter(e,p,direction):
	var shield = run.shield
	run.pos = p
	run.boost(self,direction)
	tick(2)
	check(e.stun>.96 and not e.ward and not e.hint,"Dash opens a damage window on "+e.title)
	check(run.perfect_dash and run.shield==shield,"Dash is safe and earns the dodge refund on "+e.title)
	check(run.hit(e,100)==150,"Exposed hull takes increased damage on "+e.title)

func counters():
	var e = first_lock(Sector.DRIFT)
	tick(ceili(e.duration/DT))
	check(e.rush>0,"Pike commits to the indicated line")
	dash_counter(e,e.pos+e.aim*104,-e.aim)
	e = first_lock(Sector.CINDER)
	check(squad.hazards.size()>=2 and squad.hazards.all(func(h):return not h.live and h.kind=="mine"),"Armed mines remain harmless while marked")
	run.pulse(self)
	check(squad.hazards.is_empty() and e.stun>1 and run.charge>0,"Pulse consumes its cooldown and disarms the battery")
	e = first_lock(Sector.MERCY)
	check(e.ward and squad.escorts.all(func(a):return a.linked and a.pos.distance_to(e.pos)>96),"Both medical links can be read and severed")
	check(run.hit(e,100)==35,"The ward reduces incoming fire")
	dash_counter(e,e.pos-Vector2.RIGHT*31,Vector2.RIGHT)
	check(squad.escorts.all(func(a):return a.cut and not a.linked),"Crossing the hub severs both connections")
	tick(99)
	check(not e.ward and e.stun<=0,"Severed links do not reconnect")
	e = first_lock(Sector.REACH)
	var ring = squad.hazards.front()
	tick(57)
	check(ring.live and ring.radius>90,"The rim expands from the lock point")
	dash_counter(e,ring.pos-ring.axis*(ring.radius+34),ring.axis)
	check(squad.hazards.is_empty(),"A perfect crossing clears the rest of the wave")
	e = first_lock(Sector.COURT)
	var line = squad.hazards.front()
	check(squad.hazards.size()==2 and line.delay<squad.hazards.back().delay,"Staggered lock in the court")
	check(run.map.clear_ray(line.pos,line.a) and run.map.clear_ray(line.pos,line.b),"Lines obey the bulkheads")
	run.pos = line.pos+Vector2.DOWN*34
	tick(ceili(line.delay/DT)+1)
	check(line.live and not squad.hazards.back().live,"Only the first firing line is live")
	dash_counter(e,line.pos+Vector2.DOWN*34,Vector2.UP)
	check(squad.hazards.is_empty(),"A parry cancels the follow-up")

func hazards():
	var e = first_lock(Sector.CINDER)
	var mine = squad.hazards.front()
	tick(floori(mine.delay/DT)-1)
	check(run.shield==run.stats[4] and not mine.live,"Fuse gives the entire indicated warning")
	tick(3)
	check(mine.hit and run.shield<run.stats[4],"A pilot ignoring a marked mine takes damage")
	e = first_lock(Sector.REACH)
	var h = squad.hazards.front()
	run.pos = h.pos+h.axis*115
	tick(67)
	check(h.live and h.radius>136 and not h.hit and run.shield==run.stats[4],"The marked notch is a safe alternative to dashing")
	e = first_lock(Sector.COURT)
	var line = squad.hazards.front()
	run.pos = line.pos+Vector2(-75,-75)
	tick(90)
	check(run.shield==run.stats[4] and not line.hit,"Moving off both axes beats the lock")
	run.invincible = 0
	run.hurt(self,4,Vector2(8,-6))
	check(run.impact_axis.is_equal_approx(Vector2(.8,-.6)),"The hit direction is normalized")
	run.hurt(self,4,Vector2.LEFT)
	check(run.impact_axis.is_equal_approx(Vector2(.8,-.6)),"Blocked hits cannot steal impact feedback")

func payout():
	setup(Sector.DRIFT)
	var e = squad.leader
	tick()
	gear.auto_salvage = 2
	while gear.free_slot()>=0:
		gear.collect(gear.roll(1,0))
	var scrap = gear.scrap
	run.hit(e,e.max)
	tick()
	check(squad.defeated and not squad.leader and not squad.active,"Captain defeat completes the encounter")
	check(gear.scrap-scrap==Rewards.pay(1) and gear.pending_rewards.size()==1,"A full bay receives exactly one queued item and the advertised bounty")
	check(saves.size()==1 and e.id in saves.front().taken,"Payout and warrant state save together")
	check(run.sparks.any(func(s):return s.kind=="ace" and s.ace==0 and s.life>.8),"Captain breakup is distinct from an escort kill")
	var path = "user://test-pursuit-%d.json"%OS.get_process_id()
	check(gear.save_game(path),"Save a completed pursuit")
	gear = Gear.new()
	check(gear.restore(path),"Reload the captain and gear as one record")
	DirAccess.remove_absolute(path)
	run.arrive(self,Sector.DRIFT,e.home)
	check(not run.pursuit.leader and run.pursuit.escorts.is_empty(),"No duplicate wing on reentry")
	check(gear.pending_rewards.size()==1 and Rewards.valid(gear.pending_rewards.front()),"The protected part remains in delivery")
	gear.put(0,null)
	gear.deliver_rewards()
	check(gear.cargo[0].bounty==1 and gear.cargo[0].locked,"Delivery protects the pilot's first copy")
	run.record.taken["5/boss"] = true
	run.record.next_case()
	run.arrive(self,Sector.DRIFT,e.home)
	check(run.pursuit.leader and run.pursuit.escorts.size()==3 and run.pursuit.leader.max>e.max,"A later warrant sends more support and a tougher captain")
	check(run.pursuit.escorts.front().kind=="weaver","The later patrol also changes composition")

# Real weapons, real crew and a navigable four-point orbit. No HP overrides.
func flight(area):
	setup(area,0,true)
	var e = squad.leader
	var home = e.home
	var center = run.map.paths.get_point_position(run.map.room(home)) if run.map.inside() else home+Vector2.UP*90
	var lap = 0
	var frames = 0
	var locked = run.map.seal
	var officer = run.record.taken.has(run.map.officer())
	for i in 35*60:
		if run.hull<=0 or squad.defeated:
			break
		if i>2:
			if run.path.is_empty():
				run.path = run.map.route(run.pos,center+ORBIT[lap%4])
				lap += 1
			if run.charge<=0 and run.nearest(run.pos,320) and (area!=Sector.CINDER or e.hint=="Mines"):
				run.pulse(self)
		tick(1,true)
		frames += 1
	print("%s    %.2fs    %d tells    hull %d    crew %d"%[e.title,frames*DT,squad.cue,roundi(run.hull),roundi(run.wing_hp)])
	check(squad.defeated and run.hull>0 and gear.arcade.enlisted(),"Engagement beatable with Twin + Rook at "+e.title)
	check(frames>=4*60 and squad.cue>=2,"A window to see and answer signature attacks at "+e.title)
	check(e.id in run.record.taken and run.briefing==-1 and not run.record.taken.has(run.map.boss()),"The bounty does not claim a case boss at "+e.title)
	check(run.map.seal==locked and run.record.taken.has(run.map.officer())==officer,"The pursuit cannot unlock a bridge at "+e.title)
	var bounty = gear.cargo.filter(func(part):return part and part.get("bounty")==area)
	check(bounty.size()==1 and Rewards.valid(bounty[0]) and bounty[0].locked,"Exactly one protected matching mount and trait from "+e.title)

func _initialize():
	survey()
	opt_in()
	counters()
	hazards()
	payout()
	for area in range(1,6):
		flight(area)
	print("%d of %d Explore pursuit checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
