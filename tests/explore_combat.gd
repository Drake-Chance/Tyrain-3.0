extends SceneTree

# Isolate the flight model from menus, disk saves and the audio backend.
const Battle = preload("res://world/rogue_battle.gd")
const Sector = preload("res://world/rogue_map.gd")
const Gear = preload("res://gear.gd")
const STEP = 1.0/60
var gear
var run
var difficulty = 1
var options = {"values":{"damage_numbers":true}}
var checks = 0
var failures = 0
var saved = 0
var attacks = 0

func check(ok,label):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func persist():
	saved += 1

func sfx(key,_x=NAN,_ratio=1.0):
	if key=="turret":
		attacks += 1

func setup(crew=false):
	seed(727)
	gear = Gear.new()
	gear.initial(false)
	gear.arcade.enter(gear)
	gear.move_item(0,32)
	if crew:
		gear.arcade.hire(gear,0)
	saved = 0
	attacks = 0
	run = Battle.new()
	run.arrive(self,Sector.PORT)
	run.arrive(self,Sector.DRIFT)

func advance(n,motion=Vector2.ZERO,aim=Vector2.ZERO,fire=false):
	for i in n:
		run.tick(self,STEP,motion,aim,fire)

func navigation():
	setup(true)
	var origin = run.pos
	var first_gate = Vector2(0,383)
	run.path = run.map.route(origin,first_gate)
	advance(420,Vector2.ZERO,Vector2.ZERO,true)
	check(run.pos==first_gate and run.path.is_empty(),"Click-to-fly stops at destination")
	check(run.safe_entry and run.rounds.is_empty() and attacks==0 and saved==0,"No idle combat at the first gate")
	advance(15,Vector2.LEFT)
	advance(4,Vector2.RIGHT)
	check(not is_zero_approx(run.bank),"The ship banks into a turn")
	advance(11,Vector2.RIGHT)
	check(run.pos.distance_to(first_gate)<.01,"Immediate reversal without overshoot")
	advance(1,Vector2.RIGHT,Vector2.LEFT,true)
	check(run.recoil>0 and run.face==Vector2.LEFT and not run.safe_entry,"Manual aim overrides travel and commits to battle")
	check(absf(run.heading.angle_to(run.face))>1,"The hull turns separately from weapon aim")
	check(run.invincible>=3.0 and run.wing_guard>=3.0,"Approach grants time to read enemy signals")
	run.enemies.clear()
	for hz in [30,60,120]:
		run.arrive(self,Sector.PORT)
		run.boost(self,Vector2.RIGHT)
		for i in ceili(hz*Battle.DASH_TIME):
			run.tick(self,1.0/hz,Vector2.ZERO,Vector2.ZERO,false)
		check(absf(run.pos.x-Battle.DASH_RANGE)<.01 and run.dash_trace.size()<=8,"Fixed dash distance at %d Hz"%hz)
	advance(15)
	check(run.dash_trace.is_empty() and run.speed==Vector2.ZERO,"Trail clears as the ship stops")
	run.arrive(self,Sector.PORT)
	run.path = [Vector2(50,0),Vector2(50,-35)]
	run.boost(self,Vector2.ZERO)
	advance(12)
	check(run.pos==Vector2(50,-35) and run.path.is_empty(),"Dash follows a click route without overshooting")
	run.arrive(self,Sector.CINDER,Vector2(1154,0))
	run.dash = 0
	run.boost(self,Vector2.RIGHT)
	advance(12)
	check(run.pos.x<1156 and run.map.passable(run.pos,20),"Dash cannot cross the sealed bulkhead")

func defense():
	setup(true)
	run.enemies.clear()
	run.safe_entry = false
	run.invincible = 0
	run.wing_guard = 0
	run.charge = 5
	run.boost(self,Vector2.RIGHT)
	var full = run.dash
	for x in [30,60]:
		run.fire(run.pos+Vector2(x,0),Vector2.ZERO,0,30,"tracer",true)
	advance(2)
	check(run.perfect_dash and run.shield==run.stats[4],"Passing through a shot rewards a dodge")
	check(is_equal_approx(run.dash,full-.6-2*STEP) and is_equal_approx(run.charge,4-2*STEP),"One refund per dash")
	advance(40)
	run.wing_hp = 70
	run.hurt_escort(self,12)
	check("danger" in run.noticed and run.wing_hp==58,"Mercenary calls for cover before lethal damage")
	run.toggle_guard(self)
	advance(35)
	var before = run.shield
	run.hurt_escort(self,12)
	check(run.wing_hp==58 and is_equal_approx(run.shield,before-6.6),"Mercenary in formation shares pilot shield")
	run.charge = 0
	run.pulse(self)
	check(run.wing_hp==74,"A commanded pulse repairs the covered escort")
	run.toggle_guard(self)
	advance(40)
	run.hurt_escort(self,80)
	run.charge = 0
	run.pulse(self)
	run.arrive(self,Sector.PORT)
	check(saved==1 and gear.arcade.lost(0) and not gear.arcade.enlisted(),"A dead mercenary cannot be revived")

func telegraphs():
	setup()
	run.arrive(self,Sector.CINDER,Vector2(1090,0))
	run.enemies = run.enemies.filter(func(e):return e.boss)
	var boss = run.enemies.front()
	advance(120)
	check(attacks==0 and not boss.engaged,"No cross-bulkhead aggro")
	run.record.taken[run.map.officer()] = true
	run.map.layout()
	advance(44)
	check(boss.hint=="Flak ring" and boss.windup>0 and boss.rays.size()==14,"Warden warns before firing a ring")
	var rays = boss.rays.duplicate()
	var p = boss.pos
	run.pos.y += 80
	advance(ceili(boss.windup/STEP)+1)
	var exact = run.rounds.size()==rays.size() and boss.pos.distance_to(p)<4
	for i in run.rounds.size():
		exact = exact and run.rounds[i].v.normalized().is_equal_approx(rays[i])
	check(exact,"Live fire follows the signal even if pilot moves during windup")
	run.hit(boss,boss.max*.55)
	advance(45)
	check(boss.enraged and boss.phase==0,"Damaging the Warden activates a second attack sequence")
	run.pos = boss.pos+Vector2.LEFT*215
	advance(3)
	check(boss.hint=="Rush" and boss.rays.size()==1,"Ramming attack announces its vector")
	var start = boss.pos
	advance(ceili(boss.windup/STEP)+ceili(Battle.Tactics.RUSH_TIME/STEP)+1)
	check(absf(start.distance_to(boss.pos)-Battle.Tactics.RUSH_RANGE)<4,"Rush stops at its marked range")
	run.arrive(self,Sector.MERCY,Vector2(1280,0))
	run.enemies = run.enemies.filter(func(e):return e.boss)
	advance(65)
	check(run.beams.size()==1 and not run.beams[0].live,"Director paints the beam before damage")
	run.hit(run.enemies.front(),run.enemies.front().max)
	advance(1)
	check(run.beams.is_empty(),"Destroying the source cancels a charged lance")

func equipment():
	setup()
	run.enemies.clear()
	run.spawn("target",run.pos+Vector2.UP*300,3)
	gear.equipped[6] = gear.relic(0)
	gear.core = 1
	run.refresh()
	run.boost(self,Vector2.RIGHT)
	var rockets = run.rounds.filter(func(b):return b.guided and b.fx=="rocket")
	check(not run.safe_entry and run.invincible>=3,"An armed dash can launch from a gate under arrival protection")
	check(rockets.size()==3 and run.rounds.size()==5,"Crosswind rockets and Redline rails fire together")
	check(is_equal_approx(run.dash,.9),"Core and legendary jet cooldowns stack")
	gear.equipped[4] = gear.relic(9)
	gear.equipped[5] = gear.relic(3)
	run.refresh()
	advance(12)
	run.invincible = 0
	run.rounds.clear()
	run.fire(run.pos,Vector2.ZERO,0,20,"tracer",true)
	run.fire(run.pos,Vector2.ZERO,0,999,"tracer",true)
	advance(1)
	check(run.hull>0 and run.invincible>1.9 and run.rounds.is_empty(),"White Keel rescue and Night Veil clear survive on the same frame")
	run.invincible = 0
	run.hurt(self,999)
	check(run.hull==0,"A second lethal hit ends the same sortie")
	setup()
	for slot in 8:
		gear.equipped[slot] = gear.graft(slot)
	gear.supports = [gear.graft(8),gear.graft(8),gear.graft(9)]
	gear.core = 0
	run.refresh()
	run.enemies.clear()
	run.spawn("target",run.pos+Vector2.UP*300,3)
	run.shield = 0
	run.pulse(self)
	check(run.shield==minf(40,run.stats[4]),"Rebound core repairs the shield")
	check(run.rounds.filter(func(b):return b.fx=="larva").size()==8,"Living wing parts hatch a swarm on command")
	check(run.rounds.any(func(b):return b.fx=="spore"),"Living rear gun ejects a mine")
	run.boost(self,Vector2.LEFT)
	check(run.rounds.filter(func(b):return b.fx=="spore").size()==4,"Living jets spread three extra spores")
	run.rounds.clear()
	var target = run.enemies.front()
	var bomb = run.fire(target.pos,Vector2.ZERO,0,10,"bomb")
	run.collide(self,bomb)
	var pieces = run.rounds.filter(func(b):return b.fx=="spine")
	check(pieces.size()==6 and pieces.all(func(b):return target.id in b.struck),"Bomb spines spread to the pack without re-hitting the first victim")
	setup()
	run.safe_entry = false
	run.enemies.clear()
	run.spawn("target",run.pos+Vector2.UP*300,3)
	gear.airframe = 2
	gear.core = 2
	run.refresh()
	for i in 3:
		run.cooldown[1] = 0
		run.weapons(self,STEP,Vector2.ZERO,true)
	check(run.rounds.filter(func(b):return b.fx=="rocket").size()==5,"Bastille fires extra rockets on every third salvo")
	check(is_equal_approx(run.cooldown[1],.86/1.6),"Battery core accelerates missile reload")

func gate_traits():
	setup()
	run.enemies.clear()
	gear.equipped[2] = gear.specimen(0,1)
	gear.equipped[1] = gear.specimen(1,1)
	gear.equipped[6] = gear.specimen(2,1)
	run.refresh()
	run.spawn("target",run.pos+Vector2.UP*300,3)
	run.boost(self,Vector2.LEFT)
	check(run.rounds.filter(func(b):return b.fx=="bomb" and b.guided).size()==3,"Vault rack launches guided bombs on dash")
	run.rounds.clear()
	run.invincible = 0
	for i in 4:
		var flyby = run.fire(run.pos+Vector2(31,14),Vector2.RIGHT,310,10,"tracer",true)
		run.collide(self,flyby)
		run.collide(self,flyby)
		if i==2:
			check(run.systems.overdrive==0,"A close pass counts just once")
	check(run.systems.overdrive>0,"Four close passes trigger Tideglass overdrive")
	run.rounds.clear()
	run.hurt(self,run.hull+run.shield)
	check(run.hull==52 and run.rounds.size()==8,"Afterimage repairs the ship and ejects spores")
	run.invincible = 0
	run.hurt(self,999)
	check(run.hull==0,"Reprieve is limited to one use per sortie")

func encounter():
	setup(true)
	gear.reward(125)
	gear.arcade.taken["2/officer"] = true
	run.arrive(self,Sector.CINDER,Vector2(1280,0))
	run.enemies = run.enemies.filter(func(e):return e.boss)
	var boss = run.enemies.front()
	var seconds = 0.0
	var lap = 0
	var center = Vector2(1600,0)
	for i in 45*60:
		if run.hull<=0 or run.enemies.is_empty():
			break
		if run.path.is_empty():
			var corner = [Vector2(-157,128),Vector2(157,128),Vector2(157,-128),Vector2(-157,-128)][lap%4]
			run.path = run.map.route(run.pos,center+corner)
			lap += 1
		if run.charge<=0 and run.nearest(run.pos,300):
			run.pulse(self)
		advance(1,Vector2.ZERO,Vector2.ZERO,true)
		seconds += STEP
	check(run.hull>0 and gear.arcade.evidence(0),"Click movement and standard weapons beat the Warden")
	check(boss.enraged and attacks>=5 and seconds>10 and seconds<40,"Warden has time to use both attack sequences")
	print("Warden • %.2f s • %d attacks • %d hull"%[seconds,attacks,run.hull])

func _initialize():
	navigation()
	defense()
	telegraphs()
	equipment()
	gate_traits()
	encounter()
	print("%d of %d Explore combat checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
