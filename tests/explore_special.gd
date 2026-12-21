extends "res://tests/explore_formation.gd"

const Special = preload("res://world/explore_special.gd")
const RATES = [30,60,120]

func socket_set(kind,count=6):
	var slots = gear.equipped+gear.supports
	for i in slots.size():
		if i<count and kind>=0:
			slots[i].chip = kind
		else:
			slots[i].erase("chip")
	run.refresh()

func setup_power(kind,pilot=-1,area=Sector.DRIFT,level=4):
	setup(pilot,0,area)
	for part in gear.equipped+gear.supports:
		part.level = level
	socket_set(kind)
	run.shield = run.stats[4]
	run.hull = run.stats[5]

func gating():
	setup_power(-1)
	var power = run.special
	gear.cargo[0].chip = 0
	gear.cargo[0].level = 4
	socket_set(0,5)
	check(power.kind<0 and not power.activate(run,self),"A spare cannot complete a set")
	socket_set(0)
	check(power.kind==0 and power.ready(run),"Six fitted chips arm Firestorm")
	run.arrive(self,Sector.PORT)
	check(not power.activate(run,self),"No special in port")
	run.arrive(self,Sector.DRIFT)
	tick(60)
	check(run.safe_entry and not power.activate(run,self),"Safe approach remains quiet")
	run.safe_entry = false
	run.briefing = 1
	check(not power.ready(run),"Case screens are outside combat")
	run.briefing = -1
	check(power.activate(run,self) and not power.activate(run,self) and power.trigger==1,"Repeated activation is ignored")
	check(power.left==3 and run.rounds.size()==5 and power.volley==1,"Launch begins immediately")
	power.tick(run,self,.3)
	var remaining = power.cooldown
	run.refresh()
	check(power.active==0 and power.cooldown==remaining,"An unchanged fitting refresh preserves the effect")
	var departed = run.rounds.front()
	socket_set(2)
	socket_set(0)
	var foe = dummy("switch",run.pos+Vector2.RIGHT*125)
	check(power.active<0 and power.cooldown==remaining and not power.activate(run,self),"Changing back keeps the full cooldown")
	check(power.impact(run,self,departed,foe) and foe.hp==foe.max,"A refit disarms airborne ordnance")
	power.tick(run,self,.1)
	check(run.rounds.is_empty() and power.arcs.is_empty(),"No stale volleys after refit")
	socket_set(3)
	power.tick(run,self,power.cooldown)
	run.hull -= 60
	check(power.activate(run,self) and power.repaired==40,"A new set can fire after the original cooldown")
	run.arrive(self,Sector.PORT)
	tick(30)
	check(power.active<0 and power.left==0 and power.cooldown==28,"Arrival cancels an effect, docking gives no free recharge")
	run.arrive(self,Sector.DRIFT)
	tick(30)
	check(power.cooldown==28 and not power.ready(run),"Safety does not recharge an equipped power")
	socket_set(-1)
	run.safe_entry = false
	power.tick(run,self,8)
	socket_set(2)
	check(power.cooldown==20 and not power.ready(run),"A chip swap neither resets nor freezes cooldown in combat")

func rockets(rate):
	setup_power(0)
	var power = run.special
	var e = dummy("fan",Vector2(431,30))
	power.activate(run,self)
	var fired = run.rounds.size()
	for b in run.rounds:
		check(b.special==0 and not b.bad and b.guided and is_same(b.seek,e) and not b.has("link_chip"),"Guided rockets have no ordinary weapon link")
	for frame in range(1,4*rate+1):
		var before = run.rounds.size()
		power.tick(run,self,1./rate)
		fired += run.rounds.size()-before
		if frame in [rate*3/5,rate*6/5,rate*9/5,rate*12/5]:
			check(run.rounds.size()==before+5,"Five missiles arrive on each beat at %d Hz"%rate)
		run.projectiles(self,1./rate)
	check(power.active<0 and power.volley==5 and fired==25,"Exactly five five-rocket waves")
	check(e.hp<e.max-gear.stats()[1]*15 and run.rounds.is_empty(),"A focused volley lands on its target at %d Hz"%rate)
	check(is_equal_approx(power.cooldown,24.),"Cooldown includes active time")

func mirror(rate):
	setup_power(1)
	var power = run.special
	var e = dummy("shooter",Vector2(426,0))
	check(power.activate(run,self),"Mirror activated")
	var incoming = run.fire(Vector2(135,0),Vector2.LEFT,180,50,"flak",true)
	incoming.crossed = true
	check(not power.reflect(run,self,incoming),"A hostile bullet beyond the ring continues")
	run.projectiles(self,1./rate)
	check(not incoming.bad and incoming.v.x>950 and not incoming.has("crossed") and not incoming.tail,"A reflected projectile changes direction and clears its hostile trail")
	check(power.rebounds==1 and power.flashes.size()==1 and power.last_reflect==incoming.pos and not power.reflect(run,self,incoming),"One event per projectile")
	for i in rate:
		power.tick(run,self,1./rate)
		run.projectiles(self,1./rate)
	check(e.hp<e.max and run.shield==run.stats[4] and not power.flashes,"Mirror returns a real shot without damage to the pilot")
	run.lock_on(self,e,Vector2.LEFT,17)
	run.beams.front().time = 0
	run.projectiles(self,1./rate)
	check(run.shield==run.stats[4]-17 and power.rebounds==1,"Lances bypass Mirror")
	for i in 4*rate:
		power.tick(run,self,1./rate)
	var late = run.fire(run.pos,Vector2.UP,360,1,"tracer",true)
	check(power.active<0 and not power.reflect(run,self,late) and late.bad,"Exactly five seconds of protection")

func chain(rate):
	setup_power(2)
	var group = []
	for x in [105,185,270,355,445,595,660]:
		group.append(dummy(str(x),Vector2(x,0)))
	var power = run.special
	power.activate(run,self)
	check(power.arcs.size()==6 and power.arcs.front().a==run.pos,"A wave starts on the pilot and reaches up to six contacts")
	for i in 6:
		var arc = power.arcs[i]
		check(arc.order==i and arc.b==group[i].pos and (not i or arc.a==group[i-1].pos),"Each arc joins the previous hit and a different ship")
	for frame in range(1,rate*2+1):
		power.tick(run,self,1./rate)
		if frame in [rate*7/10,rate*14/10]:
			check(power.arcs.size()==6 and power.volley==1+frame*10/(rate*7),"Chained waves arrive on time at %d Hz"%rate)
	for i in 6:
		check(group[i].max-group[i].hp==3*roundi(run.stats[0]*2.9),"Every reachable ship struck once per wave")
	check(not power.arcs and power.active<0 and power.volley==3 and group.back().hp==group.back().max,"Thunderhead ends after three distinct waves")

func recovery_power(rate):
	setup_power(3,0)
	var power = run.special
	var max_wing = crew.ROSTER[0][3]
	run.shield = 0
	run.recovery = 30
	run.wing_hp = max_wing-40
	run.hull -= 12.5
	check(power.activate(run,self) and power.repaired==12.5 and run.hull==run.stats[5],"Recovery reports the actual hull restored")
	for i in 8*rate:
		run.tick(self,1./rate,Vector2.ZERO,Vector2.ZERO,false)
	check(is_equal_approx(run.shield,24.) and is_equal_approx(run.wing_hp,max_wing-24.),"Shield and escort repair continue during shield delay at %d Hz"%rate)
	check(power.active<0 and power.left==0 and is_equal_approx(power.cooldown,20.),"Eight seconds of repair")
	for i in 20*rate:
		power.tick(run,self,1./rate)
	check(power.ready(run) and power.activate(run,self) and power.repaired==0,"Ready at exactly 28 seconds with no excess hull")
	run.shield = run.stats[4]-1
	run.wing_hp = max_wing-1
	power.tick(run,self,1)
	check(run.shield==run.stats[4] and run.wing_hp==max_wing,"Repair never overshoots")
	run.wing_guard = 0
	run.hurt_escort(self,1000)
	power.tick(run,self,7.5)
	check(not crew.enlisted() and run.wing_hp==0,"Recovery cannot revive a lost wingmate")

func seals(rate):
	for kind in 3:
		setup_power(kind,-1,Sector.CINDER)
		run.pos = Vector2(1152,0)
		var e = dummy("sealed",Vector2(1250,0))
		var power = run.special
		check(run.map.seal and not run.map.clear_ray(run.pos,e.pos),"Bridge seal is actually closed")
		power.activate(run,self)
		if kind==1:
			var shell = run.fire(e.pos,Vector2.LEFT,150,16,"shard",true)
			check(not power.reflect(run,self,shell) and shell.bad,"Mirror cannot reach through the hatch")
		for frame in 4*rate:
			power.tick(run,self,1./rate)
			run.projectiles(self,1./rate)
		check(e.hp==e.max and power.rebounds==0,"No special crosses a sealed door")
	setup_power(0)
	run.map.walls = [Rect2(8,-100,1,200)]
	var target = dummy("wall",Vector2(120,0))
	run.special.activate(run,self)
	check(run.rounds.all(func(b):return b.pos==run.pos),"Muzzles retract at the wall")
	for i in rate:
		run.tick(self,1./rate,Vector2.ZERO,Vector2.ZERO,false)
	check(target.hp==target.max,"A thin obstruction blocks swept contact at %d Hz"%rate)

func lightning_cover():
	setup_power(2)
	var a = dummy("first",Vector2(100,100))
	var b = dummy("second",Vector2(220,100))
	# Both are visible from the pilot, but no cable can span the obstacle.
	run.map.walls = [Rect2(150,88,9,25)]
	run.special.activate(run,self)
	check(run.map.clear_ray(run.pos,b.pos) and a.hp<a.max and b.hp==b.max and run.special.arcs.size()==1,"Each hop checks its own segment")
	# Now the first ship sees the second but the pilot does not.
	b.pos.y = 0
	run.map.walls = [Rect2(150,-12,9,25)]
	run.special.tick(run,self,.7)
	check(run.map.clear_ray(a.pos,b.pos) and b.hp==b.max and run.special.arcs.size()==1,"A visible relay cannot strike around a corner")
	run.map.walls.clear()
	b.pos = Vector2(391,100)
	run.special.tick(run,self,.7)
	check(b.hp==b.max,"A link cannot bridge a gap greater than 290")
	setup_power(2)
	for p in [Vector2(556,0),Vector2(0,-460),Vector2(0,445)]:
		dummy(str(p),p)
	run.special.activate(run,self)
	check(not run.special.arcs,"No offscreen opening arc or distant acquisition")

func command_budget():
	for flagship in [true,false]:
		setup_power(1)
		var power = run.special
		var e = run.spawn("commander",Vector2(180,0),5)
		e.boss = flagship
		e.stun = 1.0
		e.max = 1000
		e.hp = e.max
		power.activate(run,self)
		for i in 80:
			var shell = run.fire(Vector2(105,0),Vector2.LEFT,420,14,"tracer",true)
			power.reflect(run,self,shell)
			shell.pos = e.pos
			run.collide(self,shell)
		check(power.rebounds==80 and power.flashes.size()<=24,"Reflection remains active after the return damage cap")
		check(e.max-e.hp==floori(e.max*(Special.BOSS_LIMIT if flagship else Special.ELITE_LIMIT)),"Stun multipliers respect the per-commander damage ceiling")

func reserved():
	setup_power(2)
	var captain = dummy("bounty",Vector2(80,0))
	captain.dormant = true
	var sealed = dummy("rig",Vector2(170,0))
	sealed.locked = true
	var boss = dummy("bridge",Vector2(-180,0))
	boss.boss = true
	boss.elite = true
	run.bridge.boss = boss
	run.special.activate(run,self)
	check(not run.special.arcs,"Plots, inactive bridge and unclaimed pursuits stay dormant")
	var patrol = dummy("station",Vector2(230,0))
	run.bridge.active = true
	run.special.tick(run,self,.7)
	check(boss.hp<boss.max and patrol.hp==patrol.max and run.on_station(patrol),"Active commander can be hit while a reserved patrol holds")
	setup_power(2)
	run.arrive(self,Sector.REACH)
	var hauler = run.convoy.hauler
	run.enemies = [hauler]
	run.convoy.engage(run)
	run.pos = hauler.pos+hauler.aim*125
	run.special.activate(run,self)
	check(hauler.hp==hauler.max and not run.special.arcs,"No front armor damage")
	run.pos = hauler.pos-hauler.aim*125
	run.convoy.exposed = true
	run.special.tick(run,self,.7)
	check(hauler.hp<hauler.max,"An exposed drive is a valid contact")
	run.convoy.stage = run.convoy.BOARD
	var remaining = hauler.hp
	run.special.tick(run,self,.7)
	check(hauler.hp==remaining and not run.special.arcs,"A boarding vessel is safe even at the instant of a stage change")

func hazards():
	setup_power(0)
	var fixtures = Battle.Deck.build(Sector.CINDER,{})
	var cell = fixtures.front()
	cell.pos = Vector2(90,0)
	run.scenery = [cell]
	var e = dummy("behind",Vector2(230,0))
	run.special.activate(run,self)
	for frame in 60:
		run.special.tick(run,self,DT)
		run.projectiles(self,DT)
	check(cell.hp==cell.max and e.hp<e.max,"A mobile target behind a volatile cell takes the missiles without firing the cell")
	setup_power(1)
	run.special.activate(run,self)
	Battle.Deck.detonate(run,self,cell)
	check(run.shield<run.stats[4] and run.special.rebounds==0,"Mirror does not cancel deck hazards")

func retarget():
	setup_power(0)
	var a = dummy("closer",Vector2(135,0))
	var b = dummy("other",Vector2(300,65))
	run.special.activate(run,self)
	a.hp = 0
	run.special.tick(run,self,DT)
	check(run.rounds.all(func(m):return m.guided and is_same(m.seek,b)),"Lost contacts transfer to another visible target")
	b.dormant = true
	run.special.tick(run,self,DT)
	check(run.rounds.all(func(m):return not m.guided and not m.seek),"Returning to patrol breaks all locks")
	check(not run.impact(self,run.rounds.front(),b) and b.hp==b.max,"No damage to a ship that went dormant mid-flight")
	setup_power(3)
	run.hull = 0
	check(not run.special.activate(run,self) and run.hull==0 and run.special.cooldown==0,"A destroyed ship cannot revive itself")

func coexistence():
	setup_power(0)
	var target = dummy("tandem",Vector2(200,0))
	gear.supports[0].chip = 1
	run.refresh()
	check(run.special.ready(run) and run.links.enabled,"A six-chip set and a link can share the same loadout")
	var wing = run.fire(target.pos,Vector2.RIGHT,700,14,"drone")
	run.links.arm(wing,2)
	run.projectiles(self,DT)
	run.special.activate(run,self)
	for i in 35:
		run.tick(self,DT,Vector2.ZERO,Vector2.ZERO,false)
	check(target.max-target.hp>60 and run.links.cue==0,"Special hits cannot consume a primed link")
	var gun = run.fire(target.pos,Vector2.RIGHT,700,14,"bolt")
	run.links.arm(gun,0)
	run.projectiles(self,DT)
	check(run.links.cue==1 and run.links.breached(target),"The next normal shot still completes the link")

func _initialize():
	gating()
	for rate in RATES:
		rockets(rate)
		mirror(rate)
		chain(rate)
		recovery_power(rate)
		seals(rate)
	lightning_cover()
	command_budget()
	reserved()
	hazards()
	retarget()
	coexistence()
	print("%d of %d Explore special power checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
