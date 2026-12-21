extends RefCounted

# A bridge commander can mark a pilot's own flight path. One stationary
# mine at most. Normal turns, reversing course or flying straight are safe.
const Challenge = preload("res://world/difficulty.gd")
const WARNING = 1.2
const LIFETIME = 5.0
const RADIUS = 55.0
const REARM = 6.0
const POWER = 31.0
const INNER = 76.
var pos = Vector2.ZERO
var age = -1.0
var turn = 0.
var delay = 0.
var laid = 0
var hits = 0
var broken = 0

func active():
	return age>=0

func live():
	return age>=WARNING

func instruction():
	return "Dash through the live mine" if live() else "Leave the yellow circle"

func reset():
	age = -1.
	turn = 0.
	delay = 0.

func track(run,g,origin):
	var boss = run.bridge.boss
	var r = run.pos-boss.pos
	var was = origin-boss.pos
	if delay>0 or r.length()<INNER or was.length()<INNER or run.bridge.lost>0:
		turn = 0.
		return
	# Measure only the pilot's movement. Boss motion cannot trigger a drop.
	var arc = was.angle_to(r)
	if turn*arc<0:
		turn = 0.
	turn += arc
	if absf(turn)<PI:
		return
	turn = 0.
	pos = run.pos
	age = 0.
	delay = REARM
	laid += 1
	g.sfx("lock",720,.78)

func tick(run,g,dt,origin,dash_time):
	var scene = run.bridge
	if dt<=0 or not scene.active or run.level==0 or scene.boss.hp<=0:
		return
	delay = maxf(delay-dt,0)
	if not active():
		track(run,g,origin)
		return
	var before = age
	age += dt
	if age<WARNING:
		return
	if before<WARNING:
		g.sfx("charge",720+pos.x-run.pos.x,1.32)
	var moving = dash_time if dash_time>0 else dt
	var start = clampf((WARNING-before)/moving,0,1)
	var stop = clampf((LIFETIME-before)/moving,0,1)
	# A dash can finish during this frame. Intersect only the portion of
	# the actual path flown while the mine was live.
	var delta = run.pos-origin
	var portion = clampf((pos-origin).dot(delta)/maxf(.000001,delta.length_squared()),start,stop)
	var near = origin+delta*portion
	if near.distance_squared_to(pos)<=RADIUS*RADIUS and run.map.clear_ray(pos,near):
		age = -1.
		if dash_time>0 and before+dash_time>=WARNING:
			broken += 1
			run.slip(g,true)
			run.burst(pos,RADIUS,"77ffda",.36,"",null,"breach")
			if run.map.clear_ray(pos,scene.boss.pos):
				scene.counter(run,1.1)
			return
		hits += 1
		run.burst(pos,RADIUS,"ff5f38",.3,"",null,"blast")
		run.hurt(g,POWER*Challenge.DAMAGE[run.level],pos-near)
	elif age>=LIFETIME:
		age = -1.
