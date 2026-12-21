extends "res://tests/explore_bridge.gd"

const HUD = preload("res://ui/bridge_hud.gd")
const Intel = preload("res://ui/bridge_intel.gd")
var mine
var warnings = []

func sfx(key,_x=NAN,_pitch=1.0):
	warnings.append(key)

func duel(zone=Sector.CINDER):
	setup(zone)
	tick()
	mine = fight.mine
	warnings.clear()

func circle(sign_x,step):
	var p = CENTER+Vector2.LEFT*178
	for i in 100:
		var prior = p
		p = CENTER+(p-CENTER).rotated(sign_x*.043)
		run.pos = p
		mine.tick(run,self,step,prior,0)
		if mine.active():
			check(i>=72,"A half turn is needed before deploying")
			break

func tracking():
	for grade in 4:
		difficulty = grade
		for side in [-1,1]:
			duel()
			circle(side,DT)
			check(mine.active()==(grade>0),"Both orbits are safe on Cadet only")
			if grade==0:
				continue
			check(mine.pos==run.pos and warnings==["lock"],"A single warning marks the last point")
			var fixed = mine.pos
			run.pos = CENTER+Vector2(15,10)
			for i in 71:
				mine.tick(run,self,DT,run.pos,0)
			check(not mine.live() and mine.pos==fixed and warnings.size()==1,"The warning never tracks")
			check(HUD.instruction(fight,2)==mine.instruction() and Intel.objective(run).contains("yellow"),"Map and HUD agree while arming")
			mine.tick(run,self,DT,run.pos,0)
			check(mine.live() and warnings==["lock","charge"],"The charge has its own cue")
			check(HUD.instruction(fight,2)==mine.instruction() and Intel.objective(run).contains("live"),"Map and HUD agree when live")
			for i in 230:
				mine.tick(run,self,DT,run.pos,0)
			check(not mine.active() and mine.delay>0 and not mine.hits,"A mine clears itself and cannot immediately return")
	difficulty = 1
	duel()
	var prev = run.pos
	for i in 500:
		run.pos = CENTER+Vector2.LEFT.rotated(sin(i*.08)*1.3)*180
		mine.tick(run,self,DT,prev,0)
		prev = run.pos
	check(not mine.laid,"Weaving back and forth never completes a half turn")
	for i in 500:
		boss.pos = run.pos+Vector2.RIGHT.rotated(i*.04)*130
		mine.tick(run,self,DT,run.pos,0)
	check(not mine.laid,"A moving commander cannot mark a stationary pilot")

func passage(hz,zone):
	duel(zone)
	mine.pos = run.pos+Vector2.RIGHT*111
	mine.age = mine.WARNING
	fight.arm(run,self,{2:"Press",3:"Scalpel",5:"Echo"}[zone])
	var shield = run.shield
	run.boost(self,Vector2.RIGHT)
	for i in ceili(Battle.DASH_TIME*hz):
		run.tick(self,1.0/hz,Vector2.ZERO,Vector2.ZERO,false)
	check(mine.broken==1 and not mine.active() and not mine.hits,"Dash cuts one mine at %d Hz"%hz)
	check(fight.counters==1 and fight.exposed>.85 and fight.fields.is_empty(),"A counter interrupts the attack")
	check(run.perfect_dash and run.shield==shield,"Successful counter awards the dodge without damage")
	check(run.hit(boss,40)==60,"Exposed hull takes fifty percent extra")

func contact():
	duel()
	mine.age = mine.WARNING-.025
	mine.pos = run.pos
	var shield = run.shield
	tick()
	check(mine.active() and not mine.live() and run.shield==shield,"No early contact")
	tick(9)
	check(not mine.active() and mine.hits==1 and run.shield==shield-mine.POWER,"One hit and no repeat tick")
	duel()
	mine.pos = run.pos+Vector2.RIGHT*110
	mine.age = mine.WARNING
	var begin = run.pos
	run.pos += Vector2.RIGHT*220
	mine.tick(run,self,.2,begin,.165)
	check(mine.broken==1 and fight.counters==1,"Dash entirely between two frames still counts")
	duel()
	mine.pos = run.pos+Vector2.RIGHT*110
	mine.age = mine.WARNING-.1
	begin = run.pos
	run.pos += Vector2.RIGHT*220
	mine.tick(run,self,.2,begin,.06)
	check(not mine.broken and mine.active(),"Mine arming after a dash does not catch its old path")
	duel()
	mine.pos = run.pos+Vector2.RIGHT*200
	mine.age = mine.LIFETIME-.01
	begin = run.pos
	run.pos += Vector2.RIGHT*220
	mine.tick(run,self,.2,begin,.165)
	check(not mine.broken and not mine.active(),"Expiry before contact beats the dash")
	for zone in [2,3,5]:
		duel(zone)
		mine.pos = run.pos
		mine.age = .23
		run.pos = Vector2(690,0)
		tick()
		check(not mine.active() and not fight.active,"Leaving the room removes the mine")
		duel(zone)
		mine.age = 1.
		run.hit(boss,boss.max*2)
		tick()
		check(fight.won and not mine.active(),"Victory clears the mine")

func walls():
	duel()
	var origin = run.pos
	mine.age = mine.WARNING
	mine.pos = origin+Vector2.RIGHT*53
	var wall = Rect2(origin+Vector2(24,-86),Vector2(5,172))
	run.map.walls.append(wall)
	mine.tick(run,self,DT,origin,0)
	check(mine.active() and mine.hits==0,"The blast stops at a bulkhead inside its radius")
	mine.pos = origin
	var age = mine.age
	mine.tick(run,self,0.,origin,0)
	check(mine.active() and mine.age==age,"A paused frame cannot consume or advance a mine")
	mine.tick(run,self,DT,origin,DT)
	check(mine.broken==1 and fight.counters==0 and not fight.exposed,"The pilot can dodge but cannot expose a commander through a wall")
	duel()
	fight.counter(run,.52)
	mine.age = mine.WARNING
	mine.pos = run.pos
	mine.tick(run,self,DT,run.pos,DT)
	check(fight.counters==1 and is_equal_approx(fight.exposed,.52),"Another counter cannot extend an existing opening")
	check(mine.broken==1 and run.perfect_dash,"The second counter still clears the mine")

func _initialize():
	tracking()
	for zone in [2,3,5]:
		for hz in [30,60,120]:
			passage(hz,zone)
	contact()
	walls()
	print("%d of %d trail mine checks passed"%[checks-failures,checks])
	quit(int(failures>0))
