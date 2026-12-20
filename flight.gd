extends "res://art.gd"

const Gear = preload("res://gear.gd")
const SKY = preload("res://sky.png")
var gear = Gear.new()
var flying = false
var dock = true
var pilot = Vector2(720,735)
var velocity = Vector2.ZERO
var hull = 0.0
var shield = 0.0
var stats = []
var enemies = []
var shots = []
var drops = []
var sparks = []
var elapsed = 0.0
var wave = 0
var kills = 0
var spawned = 0
var spawn_timer = 0.0
var reload = 0.0
var missile_timer = 0.0
var dash = 0.0
var burst_time = 0.0
var immune = 0.0
var regen_delay = 0.0
var outcome = ""
var toast = ""
var toast_time = 0.0
var auto_fire = true
var loot_count = 0
var save_path = "user://hangar-v1.json"
var sounds = {}
var muted = false

func sound_bank():
	for key in ["fire","hit","loot","equip","dash","up"]:
		var freq = {"fire":720,"hit":115,"loot":900,"equip":370,"dash":185,"up":550}[key]
		var audio = AudioStreamWAV.new()
		audio.format = AudioStreamWAV.FORMAT_16_BITS
		audio.mix_rate = 22050
		var pcm = PackedByteArray()
		var samples = 1900 if key in ["fire","equip"] else 5500
		pcm.resize(samples*2)
		for i in samples:
			var t = float(i)/samples
			var tone = sin(TAU*i/22050.0*freq*(1.0+t*(.55 if key in ["up","loot","equip"] else -.47)))
			if key == "hit":
				tone += randf_range(-.6,.6)
			pcm.encode_s16(i*2,int(7400*tone*(1-t)*(1-t)))
		audio.data = pcm
		var player = AudioStreamPlayer.new()
		player.stream = audio
		player.volume_db = -12 if key=="fire" else -6
		add_child(player)
		sounds[key] = player

func sfx(key):
	if not muted:
		sounds[key].play()

func message(value):
	toast = value
	toast_time = 2.3

func persist():
	if not gear.save_game(save_path):
		message("Save failed  /  Check storage")

func refresh():
	stats = gear.stats()
	shield = minf(shield,stats[4])
	hull = minf(hull,stats[5])

func launch():
	refresh()
	hull = stats[5]
	shield = stats[4]
	flying = true
	dock = false
	outcome = ""
	kills = 0
	loot_count = 0
	elapsed = 0
	wave = 1
	spawned = 0
	spawn_timer = 0.2
	immune = 0
	reload = 0
	dash = 0
	burst_time = 0
	missile_timer = 1
	regen_delay = 0
	pilot = Vector2(720,735)
	velocity = Vector2.ZERO
	for group in [enemies,shots,sparks,drops]:
		group.clear()
	message("Wave 1   /   Sweep the perimeter")
	sfx("dash")

func finish(success):
	flying = false
	for drop in drops:
		take_drop(drop)
	drops.clear()
	gear.record = maxi(gear.record,kills)
	toast_time = 0
	outcome = "Sector cleared" if success else "Ship disabled"
	persist()

func spawn_enemy():
	var boss = wave == 4
	var heavy = not boss and spawned%4 == 3
	var hp = 900 if boss else (68 if heavy else 21)+wave*6
	var x = 720 if boss else randf_range(155,1285)
	enemies.append({"pos":Vector2(x,-60),"x":x,"hp":hp,"max":hp,"age":0.0,
		"boss":boss,"heavy":heavy,"radius":82 if boss else 34 if heavy else 23,
		"cd":1.5 if boss else randf_range(.8,1.6),"flash":0.0})
	spawned += 1

func shoot(p,v,damage,hostile=false,missile=false):
	var multiplier = 3 if gear.legendary(2) else 2
	var crit = not hostile and randf()*100 < stats[2]
	shots.append({"pos":p,"v":v,"damage":damage*(multiplier if crit else 1),"bad":hostile,"guided":missile,"crit":crit})

func fire():
	var gun = gear.equipped[0]
	var mode = gun.model if gun else 0
	var num = [1,2,5][mode]
	for i in num:
		var x = (i-(num-1)*0.5)
		shoot(pilot+Vector2(x*17,-32),Vector2.UP.rotated(x*(.125 if mode==2 else 0.0))*890,
			stats[0]*[1.0,.64,.45][mode])
	if gear.legendary(0):
		for d in [-1,1]:
			shoot(pilot+Vector2(25*d,-10),Vector2.UP.rotated(.26*d)*890,stats[0]*.55)
	reload = [.155,.18,.265][mode]/(1.0+stats[3]*.01)
	sfx("fire")

func burst(p,tint,count=14):
	for i in count:
		sparks.append({"pos":p,"v":Vector2.from_angle(randf()*TAU)*randf_range(60,345),"life":randf_range(.15,.52),"c":tint})

func damage(amount):
	if immune > 0:
		return
	regen_delay = 3
	immune = .55
	hull -= maxf(0,amount-shield)
	shield = maxf(0,shield-amount)
	burst(pilot,RED)
	sfx("hit")

func take_drop(drop):
	var item = drop.item
	loot_count += 1
	if gear.collect(item):
		message("+  " + gear.RARITY[item.tier] + " " + gear.title(item))
	else:
		message("Cargo full    +%d scrap" % gear.price(item))
	sfx("loot")

func destroy(e):
	enemies.erase(e)
	kills += 1
	burst(e.pos,ORANGE,60 if e.boss else 20)
	gear.scrap += (20 if e.boss else 3) * (2 if gear.legendary(7) else 1)
	if gear.legendary(3):
		shield = minf(shield+5,stats[4])
	if gear.legendary(5):
		hull = minf(hull+2,stats[5])
	var leveled = gear.reward(60 if e.boss else 10)
	if leveled > 0:
		message("%d parts leveled up" % leveled)
		sfx("up")
		refresh()
	else:
		sfx("hit")
	if e.boss or kills == 1 or randf()<.32:
		drops.append({"pos":e.pos,"item":gear.roll(-1,3 if e.boss else -1)})
	persist()

func nearest(p):
	var target = null
	var best = INF
	for e in enemies:
		var d = e.pos.distance_squared_to(p)
		if d < best:
			best = d
			target = e
	return target

func step(dt):
	elapsed += dt
	dash -= dt
	burst_time -= dt
	immune -= dt
	regen_delay -= dt
	reload -= dt
	missile_timer -= dt
	spawn_timer -= dt
	if regen_delay < 0:
		shield = minf(stats[4],shield+dt*(22 if gear.legendary(4) else 10))
	var direction = Vector2(
		int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))).normalized()
	if dash <= 0 and Input.is_key_pressed(KEY_SHIFT) and direction != Vector2.ZERO:
		dash = 1.2 if gear.legendary(6) else 2.4
		burst_time = .12
		immune = .35
		velocity = direction*1450
		burst(pilot,AQUA)
		sfx("dash")
	if burst_time <= 0:
		velocity = velocity.lerp(direction*stats[6],1-exp(-dt*14))
	pilot = (pilot+velocity*dt).clamp(Vector2(45,110),Vector2(1395,818))
	if reload <= 0 and (auto_fire or Input.is_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		fire()
	if missile_timer <= 0 and gear.equipped[1] and not enemies.is_empty():
		shoot(pilot,Vector2.UP*620,stats[1],false,true)
		if gear.legendary(1):
			shoot(pilot+Vector2(30,0),Vector2.UP*620,stats[1],false,true)
		missile_timer = .86
	var quota = 1 if wave==4 else 5+wave*3
	if spawned < quota and spawn_timer <= 0:
		spawn_enemy()
		spawn_timer = .95-.1*wave
	for e in enemies.duplicate():
		e.age += dt
		e.cd -= dt
		e.flash -= dt
		e.pos.x = e.x+sin(e.age*(.88 if e.boss else 1.7))*(435 if e.boss else 115)
		e.pos.y = minf(190,e.pos.y+dt*110) if e.boss else e.pos.y+dt*(87 if e.heavy else 105+wave*14)
		if e.cd <= 0 and e.pos.y > 50:
			var count = 7 if e.boss else 3 if e.heavy else 1
			for j in count:
				var aim = e.pos.direction_to(pilot).rotated((j-(count-1)*.5)*.22)
				shoot(e.pos,aim*(270+wave*18),16 if e.boss else 12,true)
			e.cd = .67 if e.boss else 1.85
		if e.pos.distance_to(pilot)<e.radius+18:
			damage(24)
		if e.pos.y>955:
			enemies.erase(e)
			damage(8)
	for b in shots.duplicate():
		if b.guided and not enemies.is_empty():
			b.v = b.pos.direction_to(nearest(b.pos).pos)*680
		b.pos += b.v*dt
		if not Rect2(-40,-90,1520,1040).has_point(b.pos):
			shots.erase(b)
		elif b.bad:
			if b.pos.distance_to(pilot)<19:
				damage(b.damage)
				shots.erase(b)
		else:
			for e in enemies:
				if b.pos.distance_to(e.pos)<e.radius+5:
					e.hp -= b.damage
					e.flash = .08
					burst(b.pos,AQUA,4)
					shots.erase(b)
					if e.hp <= 0:
						destroy(e)
					break
	for d in drops.duplicate():
		d.pos.y += dt*127
		if d.pos.distance_to(pilot)<stats[7]:
			d.pos = d.pos.move_toward(pilot,dt*760)
		if d.pos.distance_to(pilot)<38:
			take_drop(d)
			drops.erase(d)
			persist()
		elif d.pos.y > 930:
			drops.erase(d)
	for s in sparks.duplicate():
		s.pos += s.v*dt
		s.life -= dt
		if s.life < 0:
			sparks.erase(s)
	if hull <= 0:
		finish(false)
	elif spawned==quota and enemies.is_empty():
		if wave==4:
			finish(true)
		else:
			wave += 1
			spawned = 0
			spawn_timer = 1.5
			message("Wave %d   /   Hostiles inbound" % wave if wave<4 else "Warden   /   Flagship inbound")

func enemy_art(e):
	var tint = ORANGE if e.heavy else RED
	var k = e.radius/25.0
	halo(e.pos,e.radius*2,Color(tint,.32))
	for side in [-1,1]:
		draw_set_transform(e.pos,0,Vector2(k*side,k))
		poly([0,-21,17,-13,27,-19,23,7,14,22,10,7,0,15],Color("461f3a"))
		poly([4,-17,16,-9,26,-18,19,5,12,11],ICE if e.flash>0 else tint)
		poly([0,-25,12,-7,0,16],Color("8c4264"))
		poly([0,-15,6,-3,0,8],Color("260e29"))
		box(0,-5,5,5,Color("fff7ac"))
		if e.boss or e.heavy:
			poly([17,-8,34,-16,26,14,18,26,21,3],Color("bba3cd"))
			box(19,8,4,10,tint)
	draw_set_transform(Vector2.ZERO)
	if e.hp<e.max or e.boss:
		box(e.pos.x-e.radius,e.pos.y-e.radius-10,e.radius*2,4,INK)
		box(e.pos.x-e.radius,e.pos.y-e.radius-10,e.radius*2*e.hp/e.max,4,tint)

func battlefield():
	draw_texture_rect(SKY,Rect2(0,0,1440,900),false,Color(.63,.69,.84))
	for i in 170:
		var x = (i*283)%1440
		var y = fmod(i*157+elapsed*(80+i%7*30),900)
		line(x,y,x,y+3+i%5,Color("8fceff62"))
	for d in drops:
		var c = Color(gear.COLORS[d.item.tier])
		halo(d.pos,44,c)
		draw_circle(d.pos,21,INK)
		ring(d.pos.x,d.pos.y,21,c,2)
		icon(d.item,d.pos,30,c)
	for e in enemies:
		enemy_art(e)
	for b in shots:
		var c = RED if b.bad else ORANGE if b.guided else GREEN if b.crit else AQUA
		halo(b.pos,20,c)
		if b.bad:
			draw_circle(b.pos,7,RED)
			draw_circle(b.pos,3,ICE)
		else:
			draw_line(b.pos,b.pos-b.v.normalized()*21,c,6,true)
			draw_line(b.pos,b.pos-b.v.normalized()*16,ICE,2,true)
	for s in sparks:
		draw_line(s.pos,s.pos-s.v*.045,Color(s.c,minf(1,s.life*4)),3)
	ship(pilot,.235,clampf(velocity.x*.0004,-.2,.2),2.8 if burst_time>0 else 1.2)
	if shield>0 or immune>0:
		ring(pilot.x,pilot.y,42,AQUA if immune>0 else Color("58caff66"),2)
