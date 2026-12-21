extends RefCounted

const Fits = preload("res://world/loadouts.gd")
const ACTION = Rect2(1210,10,82,60)
const INVENTORY = Rect2(1301,17,108,46)
const SOUNDS = ["firestorm","mirror","thunder","recover"]
const LENGTH = [3.0,5.0,2.0,8.0]
const COOLDOWN = 28.0
const SHIELD = 134.0
var kind = -1
var active = -1
var left = 0.0
var cooldown = 0.0
var volley = 0

func reset():
	cooldown = 0
	left = 0
	active = -1

func fit(gear):
	kind = Fits.special(gear.equipped+gear.supports)
	# Changing the active set ends the effect but preserves its cooldown.
	if active!=kind:
		left = 0
		active = -1

func activate(game):
	if (game.drill.active and game.drill.duel<0 and not game.drill.lab and not game.ship_ui.previewing) or game.dock or not game.flying or game.fleet.ending:
		return
	if kind<0:
		game.message("Fit 6 matching chips to unlock a special    /    Ship    ·    Chips")
		return
	if cooldown>0:
		game.message("%s    /    Ready in %ds"%[Fits.SPECIALS[kind],ceili(cooldown)])
		return
	cooldown = COOLDOWN
	active = kind
	left = LENGTH[active]
	volley = 0
	game.sfx(SOUNDS[active])
	game.popup(game.pilot+Vector2.UP*70,Fits.SPECIALS[kind].to_upper(),Fits.COLOR[active])
	game.burst(game.pilot,Fits.COLOR[active],23)
	if active==3:
		game.restore_hull("Recovery",minf(game.stats[5],game.hull+40))

func tick(game,dt):
	cooldown = maxf(0,cooldown-dt)
	if active<0:
		return
	left -= dt
	var elapsed = LENGTH[active]-left
	if active==0 and volley<5 and elapsed>=volley*.6:
		volley += 1
		for i in [-2,-1,0,1,2]:
			var origin = game.muzzle(13*i,-21,2)
			game.shoot(origin,Vector2.UP.rotated(.37*i)*720,game.stats[1]*.78,false,true,"rocket",game.Logbook.POWERS)
		game.sfx("rocket")
	elif active==2 and volley<3 and elapsed>=volley*.7:
		volley += 1
		game.sfx("arc")
		var start = game.pilot
		for e in game.enemies.duplicate():
			if e.hp>0 and e.pos.y>=80 and e.pos.y<854:
				game.arsenal.trace(start,e.pos,false)
				game.strike(e,game.stats[0]*2.9,game.Logbook.POWERS)
				start = e.pos
				if game.fleet.ending:
					break
	if left<=0:
		active = -1

func reflect(game,shot):
	if active!=1 or game.pilot.distance_squared_to(shot.pos)>SHIELD*SHIELD:
		return false
	var target = game.nearest(shot.pos)
	var ray = shot.pos.direction_to(target.pos) if target else -shot.v.normalized()
	if ray.is_zero_approx():
		ray = Vector2.UP
	shot.v = ray*960
	shot.bad = false
	game.defense.clear_rounds("Mirror")
	shot.channel = game.Logbook.POWERS
	shot.age = 0
	shot.fx = "needle"
	shot.damage = game.stats[0]*1.75
	shot.tail.clear()
	game.burst(shot.pos,Fits.COLOR[1],5)
	return true

func draw(game):
	if active<0:
		return
	var p = game.pilot
	var tint = Fits.COLOR[active]
	var phase = LENGTH[active]-left
	if active==1:
		game.ring(p.x,p.y,SHIELD,Color(tint,.32),7)
		game.ring(p.x,p.y,SHIELD,Color(game.ICE,.8),2)
		if not game.options.values.reduced_motion:
			for i in 6:
				var angle = TAU*i/6+phase
				game.draw_arc(p,SHIELD,angle,angle+.57,21,tint,4,true)
	elif active==3 and not game.options.values.reduced_motion:
		for i in 2:
			game.ring(p.x,p.y,54+96*fposmod(1.0-phase+i*.5,1),Color(tint,.44),2)
		for d in game.drops:
			game.draw_line(d.pos,p,Color(tint,.33),1.8,true)
	game.draw_arc(p,52,-PI*.5,TAU*left/LENGTH[active]-PI*.5,48,tint,3,true)

func hud(game):
	var p = ACTION.get_center()
	var tint = Fits.COLOR[kind]
	var ready = cooldown<=0
	game.frame(ACTION,game.PANEL,tint if ready else game.STEEL)
	Fits.icon(game,kind,p-Vector2(17,1),51)
	game.middle(p.x+20,p.y+5,("Y" if game.controls.pad else game.keys.name(10)) if ready else str(ceili(cooldown)),12 if ready and game.keys.name(10).length()>2 else 17,game.ICE if ready else game.DIM,true)
	game.meter(ACTION.position.x,ACTION.end.y-4,ACTION.size.x,1.0-cooldown/COOLDOWN,tint,4)
	game.button(INVENTORY,"Start" if game.controls.pad else "Ship   [I]")
