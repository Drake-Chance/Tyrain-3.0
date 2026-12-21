extends SceneTree

const Battle = preload("res://world/rogue_battle.gd")
const Ash = preload("res://world/ash.gd")
const Loot = preload("res://world/foundry_loot.gd")
const Gear = preload("res://gear.gd")
const DT = 1.0/60
var difficulty = 1
var options = {"values":{"damage_numbers":true}}
var gear
var run
var forge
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

func enter():
	run.arrive(self,0)
	run.arrive(self,Ash.ZONE)
	forge = run.forge

func setup(escort=-1,warrant=0):
	seed(727)
	gear = Gear.new()
	gear.initial(false)
	gear.arcade.enter(gear)
	gear.arcade.cycle = warrant
	gear.arcade.taken[Ash.WITNESS] = true
	gear.move_item(0,32)
	gear.reward(240)
	if escort>=0:
		gear.arcade.hire(gear,escort)
	run = Battle.new()
	enter()
	saves.clear()

func tick(n=1,shoot=false):
	for i in n:
		run.tick(self,DT,Vector2.ZERO,Vector2.ZERO,shoot)

func approach():
	for warrant in [0,1,2]:
		setup(-1,warrant)
		check(run.pos==Ash.START and not forge.active and not forge.won,"Start at the west lift")
		check(not run.pursuit.leader and not run.convoy.hauler and not run.bridge.boss and not run.tide.active,"No other encounters descend")
		check(run.enemies.size()==18 and forge.plumes.size()==3,"Three crossings and two patrol galleries")
		for e in run.enemies:
			check(run.map.passable(e.pos,e.radius) and e.dormant,"Clear initial berth "+e.id)
		for i in 2:
			var e = forge.twins[i]
			check(e.elite and not e.boss and e.press==i and e.id==Ash.id(i) and e.title==Ash.PAIR[i],"Authored contact "+Ash.PAIR[i])
			check(run.hit(e,500)==0,"Manual fire cannot pick off an idle twin")
		tick(250,true)
		check(not run.target and not run.rounds and not saves and run.shield==run.stats[4],"Crew cannot earn rewards at the lift")
		run.pos = Vector2(380,0)
		run.pulse(self)
		tick(50,true)
		check(not forge.active and not forge.cue and not run.target,"No accidental approach shots")
		run.pos = Vector2(460,0)
		tick()
		check(forge.active and not forge.link and forge.warm>0,"Give warning at the chamber threshold")
		check(forge.twins.all(func(e):return e.engaged and not e.dormant),"Both bodies can be hit immediately")
	setup()
	# A frame's travel can exceed the full width of the gallery wall.
	var start = Vector2(-710,212)
	var end = start+Vector2.DOWN*218
	check(not run.map.clear_ray(start,end) and run.map.passable(end),"The bulkhead separates the samples")
	for hostile in [true,false]:
		var b = run.fire(start,Vector2.DOWN,218*30,30,"slug",hostile)
		run.projectiles(self,1./30)
		check(not b in run.rounds,"No shots travel through a wall on a slow frame")

func vents():
	for i in 3:
		setup()
		var h = forge.plumes[i]
		h.live = false
		h.timer = .4
		run.pos = h.pos+Vector2(0,240)
		run.invincible = 0
		var full = run.shield
		tick(20)
		check(not h.live and not h.hit and run.shield==full,"Vent warning is safe")
		tick(6)
		check(h.live and h.hit and run.shield<full,"An eruption reaches the outer row")
		var after = run.shield
		tick(60)
		check(h.live and run.shield==after,"No repeated hits during one eruption")
		tick(35)
		check(not h.live and not h.hit,"A real opening before reheating")
		h.live = true
		h.timer = 1.5
		run.pos = h.pos+Vector2.LEFT*(h.radius+1)
		tick(2)
		check(not h.hit and run.shield==after,"Outside the marked width")
		run.pos = h.pos+Vector2.LEFT*99
		run.boost(self,Vector2.RIGHT)
		tick(12)
		check(h.hit and run.perfect_dash and run.pos.x>h.pos.x+h.radius and run.shield==after,"Boost through a lit vent")
		run.pos = h.pos+Vector2(0,500)
		h.hit = false
		tick(1)
		check(not h.hit,"The upper bulkhead stops the heat")

func engage(escort=-1):
	setup(escort)
	run.pos = Ash.CENTER+Vector2.LEFT*260
	run.wing = run.pos
	run.invincible = 0
	forge.engage(run)
	forge.cooldown = 5

func cable():
	for hz in [30,60,120]:
		engage(0)
		var e = forge.twins[0]
		check(run.hit(e,100)==100,"Opening volley against exposed hull")
		tick(58)
		check(not forge.link and forge.warm>0,"The wire does not hurt during the warning")
		tick(8)
		check(forge.link and run.hit(e,100)==55,"Both presses divert power to plating")
		var midpoint = e.pos.lerp(forge.twins[1].pos,.5)
		var normal = e.pos.direction_to(forge.twins[1].pos).orthogonal()
		run.pos = midpoint-normal*83
		run.wing = run.pos
		var shield = run.shield
		run.boost(self,normal)
		for i in ceili(hz*.2):
			run.tick(self,1./hz,Vector2.ZERO,Vector2.ZERO,false)
		check(run.perfect_dash and run.formation.count==1 and run.shield==shield,"A live crossing earns one wing response at %d Hz"%hz)
		check(not forge.link and forge.shorts==1 and forge.stun>0,"The crossing cuts the actual segment")
		check(run.hit(e,100)==150 and forge.twins[1].stun>0,"Both presses exposed")
		tick(100)
		check(not forge.stun and not forge.link and forge.warm>0 and run.hit(e,100)==100,"Reconnection has a visible delay")
		tick(66)
		check(forge.link and forge.shorts==1,"The wire returns")
	engage()
	forge.link = true
	run.pos = Ash.CENTER
	var shield = run.shield
	tick()
	check(run.shield<shield and not forge.shorts and forge.link,"A stationary ship takes a live shock")
	var after = run.shield
	tick(25)
	check(run.shield==after,"A brief shock grace period protects the cockpit")
	var e = forge.twins[0]
	var remaining = e.hp
	forge.arm(run,"Shatter")
	run.pos = Vector2(370,0)
	tick()
	check(not forge.active and not forge.link and not forge.order and not e.rays,"Withdraw through the open throat")
	check(e.dormant and run.hit(e,500)==0,"No damage from the adjoining gallery")
	run.pos = Vector2(510,0)
	tick()
	check(forge.active and e.hp==remaining and forge.warm>0,"Retreat retains progress and warns again")

func attacks():
	for action in ["Stamp","Shatter","Volley","Crosscut"]:
		engage()
		forge.warm = 10
		var e = forge.twins[0 if action in ["Stamp","Shatter"] else 1]
		run.pos = e.pos+Vector2.LEFT*276
		forge.arm(run,action)
		var start = e.pos
		var aim = e.aim
		var shield = run.shield
		check(forge.cue==1 and e.hint==action and e.windup>.7 and e.rays,"A clear warning for "+action)
		run.pos.y -= 96
		tick(floori(60*e.duration)-2)
		check(e.pos==start and e.aim==aim and not forge.impact and not run.rounds,"Marked shots stay committed")
		run.pos = start+Vector2.LEFT*276
		tick(4)
		if action=="Stamp":
			check(e.rush>0 and e.touch<=0 and run.map.passable(e.tip,e.radius),"Stamp has a real endpoint inside the chamber")
			for frame in 22:
				if e.rush<=0:
					break
				tick()
			check(e.pos==e.tip and run.shield<shield,"Hammer reaches the end and connects on its marked lane")
		else:
			var count = {"Volley":5,"Shatter":9,"Crosscut":12}[action]
			check(run.rounds.size()==count and run.rounds.all(func(b):return b.bad and b.press==e.press),"Exactly the indicated lanes on "+action)
		check(forge.impact==1 and forge.last_impact==action and not forge.order,"One release for each warning")
		var own = run.fire(run.pos,Vector2.LEFT,250,4,"bolt")
		run.pos = Vector2(369,0)
		tick()
		check(run.rounds==[own],"Retreat clears only the departing threat")
	engage()
	var hammer = forge.twins[0]
	hammer.pos = Vector2(705,0)
	run.pos = Vector2(460,0)
	forge.arm(run,"Stamp")
	check(hammer.tip.x>=424+hammer.radius and run.map.passable(hammer.tip,hammer.radius),"Hammer cannot charge back into the gallery")

func survivor(i):
	engage()
	var lost = forge.twins[1-i]
	run.hit(lost,50000)
	tick()
	var e = forge.twins[i]
	check(forge.solo==i and e.enraged and not forge.link and forge.transfer>0,"The survivor reclaims the cable")
	check(forge.wreck[1-i]==lost.pos and not forge.twins[1-i] and not forge.salvage,"No premature recorder")
	check(forge.coil==forge.capacity and run.hit(e,100)==100 and e.hp==e.max,"The coil absorbs real shots")
	tick(40)
	var h = forge.reel
	check(h and forge.source==i and forge.order=="Reel" and h.timer>.97,"Reel begins after the transfer")
	check(h.turn>0 if i==0 else h.turn<0,"Each model sweeps in a different direction")
	run.pos = h.pos+h.start.rotated(signf(h.turn)*.47)*248
	tick(61)
	check(not h.live and run.shield==run.stats[4],"No early cable hit")
	tick(6)
	check(h.live and forge.last_impact=="Reel" and h.a.distance_to(h.pos)>=114.9,"The reel has a safe hub")
	return e

func winding():
	for i in 2:
		var e = survivor(i)
		var h = forge.reel
		var shield = run.shield
		tick(32)
		check(h.hit and run.shield<shield,"The trailing cable sweeps the indicated lane")
		# Isolate the inside edge of the same footprint.
		forge.clear_order()
		forge.arm(run,"Reel")
		h = forge.reel
		run.pos = h.pos+h.start*91
		shield = run.shield
		tick(176)
		check(not h.hit and not forge.reel and run.shield==shield,"A pilot can shelter beneath the sweep")
		e = survivor(i)
		h = forge.reel
		var normal = h.axis.rotated(signf(h.turn)*PI*.5)
		run.pos = h.pos+h.axis*277+normal*117
		var before = forge.coil
		run.boost(self,-normal)
		tick(9)
		check(not forge.reel and forge.shorts==1 and e.stun>0 and run.perfect_dash,"A dash tears the spinning cable free")
		check(forge.coil==before-roundi(forge.capacity*.1),"Countering the wire burns a share of its charge")
		run.pos = Vector2(380,0)
		tick()
		var remaining = forge.coil
		run.pos = Ash.CENTER
		tick()
		check(forge.active and forge.coil==remaining and not forge.stun,"No shield refill by retreat")
		var bolt = run.fire(run.pos,Vector2.LEFT,210,10,"shard",true)
		bolt.press = i
		run.stats[2] = 0
		var own = run.fire(run.pos,Vector2.LEFT,210,10,"bolt")
		run.fire(e.pos,Vector2.DOWN,30,remaining+11,"bolt")
		tick(2)
		check(forge.crack>0 and not forge.coil and e.stun>0 and e.hp==e.max-11,"Excess damage carries through the coil")
		check(run.rounds==[own],"Shield break cancels hostile fire inside the collision loop")
		tick(160)
		check(not forge.coil and not forge.reel and not forge.stun,"A broken spool cannot rewind")


func smooth_turns():
	for hz in [30,60,120]:
		engage()
		run.hit(forge.twins[1],50000)
		tick()
		var e = forge.twins[0]
		run.pos = Vector2(840,-300)
		e.pos = Vector2(650,-300)
		e.facing = Vector2.LEFT
		forge.arm(run,"Reel")
		var h = forge.reel
		var max_turn = 0.0
		var aligned = true
		var arc_clear = true
		for i in 120:
			var end = forge.reel_tip(Vector2.from_angle(TAU*i/120))
			arc_clear = arc_clear and run.map.clear_ray(e.pos,end) and run.map.passable(end)
		for n in ceili(hz*3.3):
			var before = e.facing
			run.tick(self,1./hz,Vector2.ZERO,Vector2.ZERO,false)
			max_turn = maxf(max_turn,absf(before.angle_to(e.facing))*hz)
			if forge.reel and h.live:
				aligned = aligned and e.facing.is_equal_approx(h.axis)
		check(arc_clear,"The entire sweep stops short of the gallery at %d Hz"%hz)
		check(h.live and max_turn<=6.51 and aligned,"The housing follows every live sweep without snapping at %d Hz"%hz)

func reward():
	for survivor_id in 2:
		engage(1)
		var before = gear.scrap
		var other = forge.twins[1-survivor_id]
		run.hit(other,50000)
		tick()
		check(gear.scrap==before and gear.recent.is_empty(),"No standard officer pay for one press")
		check(saves.size()==1 and run.record.service.xp[1]==6 and other.id in saves.front().taken,"One service credit and one atomic checkpoint")
		enter()
		check(forge.solo==survivor_id and forge.coil==forge.capacity and not forge.active,"Only the actual survivor returns")
		check(not forge.wreck[1-survivor_id] and not forge.transfer,"No repeat transfer or death effect")
		while gear.free_slot()>=0:
			gear.collect(gear.roll(1,0))
		run.pos = Ash.CENTER
		tick()
		var e = forge.twins[survivor_id]
		run.hit(e,50000)
		tick()
		check(Ash.won(run.record) and forge.won and not forge.active and not forge.reel,"Both targets down")
		check(gear.scrap==before+180 and gear.pending_rewards==[forge.salvage],"One payout even with both holds full")
		check(Loot.fitted(forge.salvage) and forge.salvage.locked and forge.salvage.level>=6,"A locked Bellwire reaches storage")
		check(run.record.service.xp[1]==12 and run.record.service.kills[1]==2,"Both presses award full service")
		check(saves.size()==2 and Ash.RECORDING in saves.back().taken and not run.record.evidence(0) and run.briefing==-1,"Recovered evidence does not bypass Warden Krail")
		run.defeat(self,e)
		check(saves.size()==2 and gear.scrap==before+180 and gear.pending_rewards.size()==1,"No duplicate grant or service")
		if survivor_id==1:
			run.wing_guard = 0
			run.hurt_escort(self,1000)
			check(gear.arcade.service.loss[1]==Ash.ZONE,"Lost pilot recorded below decks")
		var path = "user://foundry-%d.json"%OS.get_process_id()
		check(gear.save_game(path),"Save the recorder and the part")
		gear = Gear.new()
		check(gear.restore(path),"Restore a completed operation")
		DirAccess.remove_absolute(path)
		enter()
		check(forge.won and forge.twins==[null,null] and gear.pending_rewards.size()==1,"Presses do not return after loading")
		run.record.taken["5/boss"] = true
		run.record.next_case()
		enter()
		check(not forge.won and not Ash.RECORDING in run.record.taken and not forge.twins.has(null),"A new warrant resets the operation")
	engage()
	var before = gear.scrap
	for e in forge.twins:
		run.hit(e,50000)
	tick()
	check(forge.won and not forge.coil and not forge.transfer and not forge.order,"Simultaneous destruction skips the survivor phase")
	check(gear.scrap==before+180 and saves.size()==1 and gear.recent.size()==1,"One grant, one save, even on a double kill")

# No aim override, direct damage, item edits or forced movement during
# either flight. The center crossing waits out the heat without a dash.
func flight(lane):
	setup(0 if lane else -1)
	var path = [Vector2(-874,634*lane),Ash.CACHE[int(lane>0)],Vector2(660,640*lane)] if lane else [Ash.CENTER]
	var arc = [Vector2(-248,-190),Vector2(248,-190),Vector2(248,190),Vector2(-248,190)]
	var dt = DT*2
	var stop = 0.0
	var turn = 0
	var time = 0.0
	var first = 0.0
	var crossing = false
	var valid = true
	while time<66 and run.hull>0 and not forge.won:
		time += dt
		if not forge.active:
			if not path:
				break
			if lane and run.pos.distance_to(path.front())<5:
				if run.target and stop<5:
					stop += dt
				else:
					var site = run.map.closest(run.pos)
					if site and site.kind=="cache":
						run.supply(self,site)
					stop = 0
					path.pop_front()
			if not run.path and path:
				run.path = run.map.route(run.pos,path.front())
			if not lane:
				for h in forge.plumes:
					var distance = h.pos.x-run.pos.x
					if distance>72 and distance<137 and (h.live or h.timer<(distance+47)/run.stats[6]+.13):
						run.path.clear()
		else:
			if first==0:
				first = time
				run.path.clear()
				check(run.shield==run.stats[4] or lane!=0,"The center route has an unassisted opening")
			if lane and forge.link and not run.dash:
				var a = forge.twins[0].pos
				var b = forge.twins[1].pos
				var near = Geometry2D.get_closest_point_to_segment(run.pos,a,b)
				if run.pos.distance_to(near)<156:
					run.boost(self,run.pos.direction_to(near))
				else:
					run.path = run.map.route(run.pos,a.lerp(b,.5))
			if not run.path and run.blink<=0:
				run.path = run.map.route(run.pos,Ash.CENTER+arc[turn%4])
				turn += 1
			if lane and run.target and run.target.pos.distance_to(run.pos)<370 and run.charge<=0:
				run.pulse(self)
			for e in forge.twins:
				if e:
					valid = valid and run.map.passable(e.pos,e.radius) and run.map.clear_ray(run.pos,e.pos)
			if forge.shorts>0:
				crossing = true
		run.tick(self,dt,Vector2.ZERO,Vector2.ZERO,true)
	print("Gallery %d    %.1f s    %.1f s engaged    %d cuts    %d hull"%[lane,time,time-first,forge.shorts,run.hull])
	check(forge.won and run.hull>0 and valid,"An ordinary flight through gallery %d"%lane)
	check(crossing==(lane!=0),"A dash helps but remains optional")
	if lane:
		var id = Ash.NORTH if lane<0 else Ash.SOUTH
		check(id in run.record.taken and run.record.enlisted(),"Pass the patrols and secure the locker")
		check(run.record.service.kills[0]>2 and gear.recent.any(func(part):return Loot.fitted(part)),"The side route and the paired boss both pay out")
	else:
		check(run.enemies.size()==16 and not run.record.taken.has(Ash.NORTH) and not run.record.taken.has(Ash.SOUTH),"Every gallery remains available after a direct crossing")

func _initialize():
	approach()
	vents()
	cable()
	attacks()
	winding()
	smooth_turns()
	reward()
	for lane in [0,-1,1]:
		flight(lane)
	print("%d of %d forge checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
