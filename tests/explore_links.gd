extends "res://tests/explore_bearing.gd"

const Links = preload("res://world/explore_links.gd")
const Rules = Links.Rules
const PORTS = Gear.Loadouts.MOUNTS
var kit
var links

func equip(pair,channels=[0,1]):
	for part in kit.equipped+kit.supports:
		if part:
			part.erase("chip")
	for i in 2:
		kit.at(PORTS[Rules.MOUNTS[channels[i]]]).chip = Rules.PAIRS[pair][i]
	run.refresh()

func arena(pair,channels=[0,1]):
	for port in PORTS:
		var slot = kit.mount_type(port)
		kit.put(port,{"slot":slot,"model":0,"tier":1,"level":4,"xp":0,"base":Gear.POWER[slot],"mods":{}})
	run.links = Links.new()
	links = run.links
	run.systems = run.Systems.new()
	mode.arrive(Sector.DRIFT,Vector2.ZERO)
	run.enemies.clear()
	run.scenery.clear()
	run.cooldown.fill(0.)
	run.salvos = 0
	run.hull = 90.
	run.shield = 18.
	equip(pair,channels)
	return dummy(Vector2(235,0))

func dummy(p):
	var e = run.spawn("test/%d"%run.enemies.size(),p,3)
	e.hp = 100000
	e.max = e.hp
	return e

func projectile(e,channel):
	var shot = run.fire(e.pos,Vector2.RIGHT,800,40,"needle")
	run.rounds.pop_back()
	shot.power = 40.
	shot.crit = false
	return links.arm(shot,channel)

func contact(e,channel):
	run.impact(game,projectile(e,channel),e)

func combine(e):
	contact(e,0)
	contact(e,1)

func advance(seconds,hz=60):
	for frame in roundi(seconds*hz):
		links.tick(run,game,1./hz)

func contact_rules():
	var e = arena(Rules.BREACH)
	var other = dummy(Vector2(340,140))
	check(links.enabled and links.socket==[0,1,-1,-1,-1] and links.color(5)==-1,"Read chips from the five weapon sockets only")
	contact(e,0)
	contact(other,1)
	contact(e,0)
	check(not links.cue and not links.expired(e) and not links.expired(other),"Marks belong to one target")
	advance(Rules.WINDOW)
	check(links.expired(e),"Contact window ends after 1.65 seconds")
	contact(e,1)
	check(not links.cue and e.link_channel==1,"An expired mark becomes the first hit of a new pair")
	equip(Rules.ARC)
	contact(e,1)
	check(not links.cue and e.link_chip==2,"A new chip on one weapon cannot react with its own earlier hit")
	var shell = projectile(e,0)
	equip(Rules.STASIS)
	check(shell.link_chip==0 and links.color(0)==1,"A projectile remembers its launch socket")
	links.tick(run,game,1.649)
	run.impact(game,shell,e)
	check(links.counts[Rules.ARC]==1 and links.last_kind==Rules.ARC and links.last_pos==e.pos,"In-flight round uses its captured chip before expiry")
	check(links.bursts[0].first==2,"The effect preserves Storm as the first chip when Ember completes the pair")
	check(links.cue==1 and links.expired(e) and links.cooldown==Rules.REARM,"Trigger consumes the mark and arms one shared cooldown")
	run.refresh()
	equip(Rules.BREACH)
	combine(other)
	check(links.cue==1 and links.cooldown==Rules.REARM,"Swapping the whole pair cannot rearm it")
	tap(KEY_I)
	check(game.ship_ui.visible,"Ship open in the field")
	tick(110)
	check(links.cooldown==Rules.REARM and links.arcs.size()==1,"Paused game preserves cooldown and unspent lightning")
	tap(KEY_ESCAPE)
	mode.arrive(Sector.CINDER)
	check(links.arcs.is_empty() and links.bursts.is_empty() and links.cooldown==Rules.REARM,"Travel cancels local effects without rearming")
	advance(1.4,120)
	check(links.cooldown==0 and links.cue==1,"Rearm is exact at frame boundaries and cannot replay audio")

func links_by_mount():
	for i in Rules.MOUNTS.size():
		for j in range(i+1,Rules.MOUNTS.size()):
			var e = arena(Rules.BREACH,[i,j])
			run.weapons(game,1./60,Vector2.RIGHT,true)
			var seen = []
			for b in run.rounds:
				if b.has("link_channel"):
					seen.append(b.link_channel)
					check(b.link_chip==links.color(b.link_channel),"Launch socket for channel %d"%b.link_channel)
			check(i in seen and j in seen,"Both fitted channels shoot %d/%d"%[i,j])
			for frame in 60:
				links.tick(run,game,1./60)
				run.projectiles(game,1./60)
			check(links.counts[Rules.BREACH]==1,"Live projectiles link from mounts %d and %d"%[i,j])
	var same = arena(Rules.BREACH)
	kit.equipped[1].chip = 0
	kit.equipped[5].chip = 1
	run.refresh()
	combine(same)
	check(not links.enabled and links.cue==0,"Matching chips or a passive socket cannot complete a weapon pair")

func breach():
	var e = arena(Rules.BREACH)
	var before = e.hp
	combine(e)
	check(links.breached(e) and e.hp==before-40-52,"Breach increases the completing shot by 30 percent")
	contact(e,3)
	check(e.hp==before-144,"Unchipped equipped weapons also receive the boost")
	var b = projectile(e,-1)
	check(links.react(run,game,b,e,40.)==40.,"Wingmates and passive effects do not receive a weapon boost")
	advance(3.,120)
	contact(e,3)
	check(not links.breached(e) and e.hp==before-184,"Breach expires at three seconds")

func arc():
	var e = arena(Rules.ARC)
	var a = dummy(e.pos+Vector2(68,0))
	var b = dummy(e.pos+Vector2(172,0))
	var c = dummy(e.pos+Vector2(410,0))
	var d = dummy(e.pos+Vector2(512,0))
	var locked = dummy(e.pos+Vector2(25,0))
	locked.locked = true
	combine(e)
	check(links.arcs.size()==3 and links.bursts[0].count==3 and a.hp==a.max,"Arc queues three distinct jumps outside collision iteration")
	check(links.arcs[0].start==e.pos and links.arcs[0].end==a.pos and links.arcs[2].start==b.pos and links.arcs[2].end==c.pos,"Each arc travels from the preceding target")
	advance(.1)
	var power = roundi(run.stats[0]*2.35)
	check(a.hp==a.max-power and b.hp==b.max-power and c.hp==c.max-power,"Each arc applies its one physical hit")
	check(d.hp==d.max and locked.hp==locked.max and e.hp==e.max-80 and not a.has("link_chip"),"No fourth jump, protected target, bounce to origin or recursive prime")
	advance(1.3)
	check(links.arcs.is_empty() and links.bursts.is_empty() and a.hp==a.max-power,"Arc cannot deal damage twice")
	combine(e)
	a.dormant = true
	b.hp = 0
	run.enemies.erase(c)
	advance(.1)
	check(a.hp==a.max-power and b.hp==0 and c.hp==c.max-power,"Pending jumps recheck target life, membership and dormancy")
	e = arena(Rules.ARC)
	a = dummy(e.pos+Vector2(120,0))
	run.map.walls.append(Rect2(e.pos+Vector2(44,-120),Vector2(6,240)))
	combine(e)
	check(links.arcs.is_empty() and not links.bursts[0].count,"Lightning cannot pick a ship through a wall")
	run.map.walls.clear()
	advance(1.4)
	combine(e)
	run.map.walls.append(Rect2(e.pos+Vector2(44,-120),Vector2(6,240)))
	advance(.1)
	check(a.hp==a.max,"Closing a bulkhead before impact cancels an arc")

func flare():
	var e = arena(Rules.FLARE)
	var other = dummy(e.pos+Vector2(178,0))
	combine(e)
	check(run.rounds.size()==10 and links.counts[Rules.FLARE]==1,"Flare emits ten outward fragments")
	var momentum = Vector2.ZERO
	for b in run.rounds:
		momentum += b.v
		check(b.link_flare and not b.has("link_channel") and e.id in b.struck and is_equal_approx(b.v.length(),625.),"Secondary fire cannot reprime or revisit its origin")
	check(momentum.length()<.001,"Balanced fragment ring")
	for i in 75:
		run.projectiles(game,1./60)
	check(other.hp<other.max and not other.has("link_chip") and e.hp==e.max-80,"Only surrounding targets absorb the fragments")
	check(links.cue==1 and run.rounds.is_empty(),"No recursive fire, orphan rounds or repeated audio")
	e = arena(Rules.FLARE)
	other = dummy(e.pos+Vector2(135,0))
	run.map.walls.append(Rect2(e.pos+Vector2(18,-100),Vector2(3,200)))
	combine(e)
	check(run.rounds[0].pos==e.pos,"A wall cannot be skipped by the hull offset")
	for i in 40:
		run.projectiles(game,1./30)
	check(other.hp==other.max,"A thin wall stops outward fragments")

func stasis():
	var e = arena(Rules.STASIS)
	combine(e)
	var start = e.pos+Vector2(0,86)
	var enemy = run.fire(start,Vector2.RIGHT,300,1,"shard",true)
	var friendly = run.fire(start,Vector2.RIGHT,300,1,"bolt")
	run.projectiles(game,.1)
	check(is_equal_approx(enemy.pos.x-start.x,10.5) and friendly.pos.x-start.x==30 and enemy.v.x==300,"Only hostile travel slows, preserving original velocity")
	check(links.speed(run,e.pos+Vector2(210,0))==.35 and links.speed(run,e.pos+Vector2(211,0))==1.,"Stasis boundary is 211 pixels")
	run.map.walls.append(Rect2(e.pos+Vector2(20,-64),Vector2(4,128)))
	check(links.speed(run,e.pos+Vector2(50,0))==1.,"No slowing through a bulkhead")
	run.map.walls.clear()
	advance(1.4)
	combine(e)
	check(links.zones.size()==2 and links.speed(run,start)==.35,"Overlapping fields do not multiply")
	advance(.6)
	check(links.zones.size()==1,"First field expires after two seconds")
	advance(1.4)
	check(not links.zones and links.speed(run,start)==1.,"Second field expires independently")

func recharge():
	var e = arena(Rules.TRANSFER)
	run.recovery = 6.
	combine(e)
	check(run.shield==28 and links.bursts[0].amount==10 and run.recovery==6,"Induction bypasses regen delay without erasing it")
	advance(1.4)
	run.shield = run.stats[4]-2.25
	combine(e)
	check(run.shield==run.stats[4] and links.bursts[0].amount==2.25,"Shield gain caps and reports the actual amount")
	e = arena(Rules.SURGE)
	var m = run.systems.mastery
	check(m.has_cells and m.charged_gun and m.branch.count(-1)==11,"Two basic chipped weapons enable a charge without mastery")
	combine(e)
	check(m.charged.reserve==.5 and links.bursts[0].amount==.5,"Surge banks half a cell")
	advance(1.4)
	m.charged.reserve = 2.75
	combine(e)
	check(m.charged.reserve==3 and links.bursts[0].amount==.25,"Surge respects the three-cell cap")
	run.target = e
	m.salvo(run)
	check(not m.charged.reserve and run.rounds.size()>0 and run.rounds[0].has("charged"),"The next ordinary salvo can spend a full bank")
	e = arena(Rules.SURGE,[1,2])
	kit.equipped[0] = null
	run.refresh()
	contact(e,1)
	contact(e,2)
	check(links.bursts[0].offline and not run.systems.mastery.charged.reserve,"A ship without a main gun cannot accrue phantom cells")

func mixed_loadout():
	var e = arena(Rules.BREACH)
	kit.supports[0].chip = 2
	kit.supports[1].chip = 3
	run.refresh()
	contact(e,0)
	contact(e,1)
	contact(e,2)
	contact(e,3)
	check(links.counts==[1,0,0,0,0,0] and links.expired(e),"Four colors hitting at once complete only the first eligible pair")
	advance(Rules.REARM)
	contact(e,3)
	contact(e,2)
	check(links.counts==[1,0,0,0,0,1] and links.breached(e),"A different pair can trigger while Breach is still open")

func mirror():
	# A hostile round slows until it crosses the Mirror boundary. The
	# return is friendly fire but never counts as a socketed weapon.
	var e = arena(Rules.STASIS)
	for slot in range(2,7):
		kit.equipped[slot].chip = 1
	run.refresh()
	combine(e)
	advance(Rules.REARM)
	contact(e,0)
	check(run.special.kind==1 and run.special.activate(run,game),"A Stasis pair and a six-chip Mirror can be equipped together")
	var b = run.fire(Vector2(135,0),Vector2.LEFT,300,10,"tracer",true)
	var before = e.hp
	run.projectiles(game,1./60)
	check(not b.bad and b.special==1 and is_equal_approx(b.pos.x,133.25),"Mirror catches a slowed hostile round")
	run.projectiles(game,1./60)
	check(is_equal_approx(b.pos.x,149.25),"Reflected fire returns at full speed through Stasis")
	for i in 10:
		run.projectiles(game,1./60)
	check(e.hp==before-roundf(b.power) and links.cue==1 and not links.expired(e),"Mirror deals one hit without completing or refreshing the mark")
	contact(e,1)
	check(links.cue==2 and links.zones.size()==2,"The launcher still completes the original pair")

func restrictions():
	var e = arena(Rules.BREACH)
	for property in ["locked","dormant"]:
		e[property] = true
		links.react(run,game,projectile(e,0),e,40)
		e[property] = false
		check(not e.has("link_until"),"No marks on "+property+" targets")
	run.bridge.active = true
	links.react(run,game,projectile(e,0),e,40)
	check(not e.has("link_until"),"Distant patrols on reserve are protected")
	run.bridge.active = false
	run.safe_entry = true
	links.react(run,game,projectile(e,0),e,40)
	check(not e.has("link_until"),"The initial Drift approach remains quiet")
	run.safe_entry = false
	e.hp = 0
	links.react(run,game,projectile(e,0),e,40)
	check(not e.has("link_until"),"Dead targets are never primed")
	mode.arrive(Sector.CINDER)
	run.pos = run.bridge.boss.pos-Vector2(165,0)
	check(not links.legal(run,run.bridge.boss),"Inactive bridge is immune")
	run.bridge.active = true
	check(links.legal(run,run.bridge.boss),"The same position allows contact during the bridge fight")
	mode.arrive(Sector.SALT)
	run.pos = run.tide.sites[3].pos-Vector2(165,0)
	check(not links.legal(run,run.tide.sites[3]),"Sealed Dredge is immune")
	mode.arrive(Sector.ASH)
	run.pos = run.forge.twins[0].pos-Vector2(165,0)
	check(not links.legal(run,run.forge.twins[0]),"Sleeping presses are immune")
	run.forge.engage(run)
	check(links.legal(run,run.forge.twins[0]),"An engaged press can be primed")
	mode.arrive(Sector.REACH)
	var convoy = run.convoy
	var ship = convoy.hauler
	run.pos = ship.pos-ship.aim*160
	convoy.active = true
	convoy.stage = convoy.CHASE
	ship.dormant = false
	convoy.exposed = false
	combine(ship)
	check(not links.cue and not ship.has("link_until"),"Hull plating does not pay weapon bonuses")
	convoy.exposed = true
	combine(ship)
	check(links.cue==1 and ship.hp<ship.max,"Only exposed drives can set off a pair")

func visibility():
	var e = arena(Rules.ARC)
	e.pos = Vector2(650,50)
	var hidden = dummy(Vector2(800,50))
	combine(e)
	check(not links.arcs and not links.legal(run,hidden),"A contact cannot arc to an unseen patrol")
	hidden.pos.x = 721
	check(links.legal(run,hidden),"A partially visible hull can be struck")

func sustained(pair,hz,active):
	# Use the real weapon, charge and hit paths against a stationary target.
	# Park the same chips on non-weapon mounts for each matched control.
	# Suppress random crits to isolate the difference made by each link.
	var enemy = arena(pair)
	if not active:
		for i in 2:
			kit.equipped[i].erase("chip")
			kit.equipped[i+2].chip = Rules.PAIRS[pair][i]
		run.refresh()
	check(links.enabled==active,"Pair availability in the damage control")
	run.stats[2] = 0
	var dt = 1./hz
	var duration = 12
	var prior = -1000
	var serial = 0
	var interval = 1000
	for frame in duration*hz:
		run.systems.tick(run,dt,game)
		links.tick(run,game,dt)
		run.weapons(game,dt,Vector2.RIGHT,true)
		run.projectiles(game,dt)
		run.age_sparks(dt)
		if serial!=links.cue:
			interval = mini(interval,frame-prior)
			prior = frame
			serial = links.cue
	var damage = (enemy.max-enemy.hp)/float(duration)
	if active:
		check(serial>=5 and links.counts[pair]==serial and interval*dt>=Rules.REARM-1e-8,"Repeated contact respects the shared rearm at %d Hz"%hz)
	else:
		check(not serial,"Matched passive chips never trigger")
	return damage

func balance():
	for hz in [30,60,120]:
		for pair in Rules.PAIRS.size():
			var baseline = sustained(pair,hz,false)
			var linked = sustained(pair,hz,true)
			print("%3d Hz    %-10s    %5.1f → %5.1f DPS    %d links"%[hz,Rules.NAMES[pair],baseline,linked,links.cue])
			if pair==Rules.BREACH:
				check(linked>baseline*1.18 and linked<baseline*1.34,"Breach rewards sustained fire within rounding limits")
			elif pair==Rules.SURGE:
				check(linked>baseline and linked<baseline*1.35,"A basic gun discharges several times without runaway damage")
			else:
				check(linked==baseline,"Area or defensive effects cannot multiply single-target damage")

func prepare_sweep(life,razor,x):
	var e = arena(Rules.STASIS)
	e.pos = Vector2(130,0)
	combine(e)
	run.enemies.clear()
	links.tick(run,game,2.-life)
	run.dock_crew()
	run.wing_cd = 60
	run.face = Vector2.RIGHT
	run.heading = run.face
	if razor:
		var fangs = kit.graft(2)
		fangs.level = 7
		fangs.razor = true
		kit.equipped[2] = fangs
		run.refresh()
	var shot = run.fire(Vector2(x,0),Vector2.LEFT,420,10,"tracer",true)
	run.dash = 0
	run.boost(game,Vector2.RIGHT)
	return shot

func dash_contacts():
	check(kit.arcade.hire(kit,0),"Hire a pilot for Stasis and Razor sweeps")
	for hz in [30,60,120]:
		var dt = 1./hz
		for life in [2.,.04]:
			var shot = prepare_sweep(life,true,270)
			run.speed = Vector2.RIGHT*1300
			check(run.razor_crossing(shot,dt)==(life<1),"A shot 270px ahead can catch the dash when the field expires at %d Hz"%hz)
		for life in [2.,.12]:
			for razor in [false,true]:
				# At the time of the catch, both fields still slow this round.
				# Only the short field ends in time for a collision before landing.
				prepare_sweep(life,razor,257)
				for step in ceili(hz*run.DASH_TIME):
					run.tick(game,dt,Vector2.ZERO,Vector2.ZERO,false)
				var expected = life<1.
				check(run.perfect_dash==(expected and not razor),"Only an actual crossing refunds the dash at %d Hz"%hz)
				check(run.formation.count==int(expected),"Razor support and physical contact agree at %d Hz"%hz)
				if razor:
					check(run.rounds.any(func(b):return b.get("razor",false)),"Razor still produces a thorn")

func test():
	seed(7804)
	path = "user://links-%d.json"%Time.get_ticks_usec()
	boot()
	kit = game.gear
	kit.arcade.enter(kit)
	mode.start()
	contact_rules()
	links_by_mount()
	breach()
	arc()
	flare()
	stasis()
	recharge()
	mixed_loadout()
	mirror()
	restrictions()
	visibility()
	balance()
	dash_contacts()
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d Explore weapon link checks passed"%[checks-failures,checks])
	quit(int(failures>0))
