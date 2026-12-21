extends RefCounted

# Explore uses the same installed branches, damage thresholds and cell costs as
# a gate flight. The gun releases a full bank automatically. Pulse also commands
# the wings, so the pilot never has to leave the movement controls.
const Mastery = preload("res://world/mastery.gd")
const Charged = preload("res://world/charged.gd")
const Logbook = preload("res://world/recorder.gd")
const Support = preload("res://world/support.gd")
const Links = preload("res://world/reactions.gd")
var choices = Mastery.new()
var charged = Charged.new()
var traits = preload("res://world/explore_mastery_traits.gd").new()
var sets = preload("res://world/explore_mastery_sets.gd").new()
var branch:
	get: return choices.branch
var has_cells = false
var charged_gun = false
var relay = [false, false]
var elapsed = 0.0
var feedback = {}
var quiet_until = 0.0

func fit(parts):
	choices.fit(parts)
	traits.fit(parts)
	sets.fit(parts)
	# A newly socketed Storm / Vortex pair needs a working cell bank
	# before the pilot has a mastery or a complete set.
	var surge = Links.matches(Links.read(parts), Links.SURGE)
	charged_gun = surge or branch[0] == 1 or branch[3] >= 0 or branch[4] == 0 or branch[7] == 1 or traits.tidal()
	has_cells = parts[0] != null and (charged_gun or sets.kind >= 0)
	for i in 2:
		if not parts[8+i] or branch[9-i] != 1:
			relay[i] = false

# Refit and travel between areas preserve timers. Docking starts a new sortie.
func tick(run, dt, g = null):
	if run.map.area == 0:
		return
	sets.advance(run, dt, g)
	traits.tick(run, dt)
	elapsed += dt
	choices.guard -= dt
	choices.safe += dt
	if branch[5] == 1 and choices.safe >= 5 and run.hull > 0 and run.hull < run.stats[5]:
		run.hull = minf(run.stats[5], run.hull + dt*4)
		announce(run, 5)
	if has_cells and charged.reserve < Charged.MAXIMUM:
		var speed = 1.4 if branch[3] == 0 else 1.0
		var period = 2.6 - .23*run.gear.rank(run.gear.equipped[0])
		bank(dt*speed/period)

func bank(amount):
	charged.reserve = minf(Charged.MAXIMUM, charged.reserve + amount)
	if absf(roundf(charged.reserve) - charged.reserve) < 1e-9:
		charged.reserve = roundf(charged.reserve)

# A volley can trigger several powers. Keep their labels out of one another's way.
func announce(run, index, extra = ""):
	if quiet_until > elapsed:
		return
	var slot = 9 if index == 10 else mini(index, 8)
	var id = branch[index]
	var name = Mastery.NAMES[slot][id]
	if feedback.get(name, 0.0) > elapsed:
		return
	feedback[name] = elapsed + 5.0
	quiet_until = elapsed + .65
	run.burst(run.pos - Vector2(0,56), 17, Mastery.TINT[id], .64, name + extra)

func dash(run):
	traits.dash(run)
	if branch[6] == 0:
		run.systems.overdrive = maxf(run.systems.overdrive, .8)
	elif branch[6] == 1:
		run.invincible = maxf(run.invincible, .65)
	else:
		return
	announce(run, 6)

func absorb(run, amount):
	choices.safe = 0.0
	charged.lose()
	if branch[5] == 0 and amount > run.shield:
		amount = run.shield + (amount - run.shield)*.8
		announce(run, 5)
	return amount

func fracture(run):
	if branch[4] == 1:
		# The collision pass owns the rounds array. Expire each hostile
		# shot in place, including shots still due to move this frame.
		for shot in run.rounds:
			if shot.bad and shot.pos.distance_squared_to(run.pos) < 240*240:
				shot.age = 10
		run.burst(run.pos, 240, Mastery.TINT[1], .42, "", null, "pulse")
		announce(run, 4)

func intercept(run, g, b):
	if traits.intercept(run, g, b):
		return true
	if branch[10] != 1 or choices.guard > 0 or run.blink > 0:
		return false
	var offset = b.pos - run.pos
	if offset.length_squared() > 112*112 or offset.dot(run.heading) > 0 or b.v.dot(run.heading) <= 0:
		return false
	if not run.map.clear_ray(run.pos, b.pos):
		return false
	choices.guard = 2.0
	run.burst(b.pos, 29, Mastery.TINT[1], .32, "", null, "shield")
	announce(run, 10)
	g.sfx("ping")
	return true

func collect(run):
	if branch[7] == 0:
		run.gear.scrap += 20
		announce(run, 7, " +20")
	elif branch[7] == 1 and has_cells and charged.reserve < Charged.MAXIMUM:
		bank(1)
		announce(run, 7)

func pulse(run):
	traits.pulse(run)
	if branch[3] == 1 and has_cells and charged.reserve < Charged.MAXIMUM:
		bank(2)
		announce(run, 3)
	for i in 2:
		if branch[8+i] == 0:
			var target = run.nearest(run.pos, 625)
			var origin = run.pos + run.face.orthogonal()*(i*2-1)*24
			if not run.map.clear_ray(run.pos, origin):
				origin = run.pos
			var power = run.gear.power(run.gear.supports[i])
			for n in 4:
				var ray = run.face.rotated((n-1.5)*.73)
				run.fire(origin, ray, 784, power*.8, "rocket", false, target).support = true
			announce(run, 8+i)
		elif branch[8+i] == 1 and run.gear.supports[1-i]:
			# If the partner is ready, carry the credit onto its next reload.
			var other = 3-i
			if run.cooldown[other] > 0:
				run.cooldown[other] = maxf(0, run.cooldown[other] - wing_period(run, 1-i)*.4)
			else:
				relay[1-i] = true
			announce(run, 8+i)

func wing_period(run, i):
	var part = run.gear.supports[i]
	return Support.INTERVAL[part.model] * (.8 if part.tier == 3 else 1.0) / (1.55 if run.gear.core == 3 else 1.0)

func recharge(run, fraction):
	var gained = false
	for i in 2:
		if run.gear.supports[i] and run.cooldown[2+i] > 0:
			run.cooldown[2+i] = maxf(0, run.cooldown[2+i] - wing_period(run, i)*fraction)
			gained = true
	return gained

func support(run, i, origin, ray):
	var part = run.gear.supports[i]
	if i < 2:
		# Free-flight wings always fire automatically. Legendary charge
		# speed shortens that cycle, with a smaller bonus than a manual burst.
		run.cooldown[2+i] = wing_period(run, i) * (.6 if relay[i] else 1.0)
		relay[i] = false
		return
	if part.tier == 3:
		run.cooldown[4] *= .71
	if branch[10] == 0:
		var fx = ["needle", "buck", "spore"][part.model]
		var count = [2, 3, 1][part.model]
		var power = run.gear.power(part) * (.66 if count > 1 else 1)
		var first = run.rounds.size()
		run.volley(origin, -ray, count, .08, 800, power*.6, fx)
		for j in range(first, run.rounds.size()):
			run.rounds[j].support = true
		announce(run, 10)

func rack(run):
	if branch[1] == 0:
		for i in range(-1, 2):
			var ray = run.face.rotated(i*.67)
			run.fire(run.pos, ray, 716, run.stats[1]*.48, "rocket", false, run.target).missile = true
		announce(run, 1)

func damage(run, b, target, amount):
	var missile = b.has("missile")
	if branch[2] < 0 and not (missile and branch[1] == 1):
		return amount
	if not missile and not b.has("primary") and not b.has("support"):
		return amount
	var channel = Logbook.MISSILES if missile else Logbook.GUN
	# A sentry is a stationary weapon. Fuel tanks and medicine are scenery.
	if missile and branch[1] == 1 and not target.has("elite"):
		target = {"hp":target.hp, "max":target.max, "kind":target.kind, "elite":target.kind == "sentry"}
	var changed = choices.damage(self, target, amount, channel)
	if changed > amount:
		announce(run, 1 if missile and branch[1] == 1 and target.elite else 2)
	return changed

func salvo(run):
	traits.salvo(run)
	if branch[0] == 0:
		run.cooldown[0] *= .8
		announce(run, 0)
	if not has_cells or charged.reserve < Charged.MAXIMUM or not run.target:
		return
	charged.reserve = 0.0
	sets.release(run)
	# The starter ship can complete Glacier after its first stargate.
	# A full suit earns its power without adding a second gun for free.
	if not charged_gun:
		return
	traits.charge(run)
	var model = run.gear.equipped[0].model
	var power = run.stats[0]*Charged.SCALE[Charged.MAXIMUM]
	if branch[0] == 1:
		power *= 1.5
	if branch[4] == 0:
		run.shield = minf(run.stats[4], run.shield + 8*Charged.MAXIMUM)
		announce(run, 4)
	var muzzle = run.pos + run.face*32
	if not run.map.clear_ray(run.pos, muzzle):
		muzzle = run.pos
	run.burst(muzzle, 43, Charged.COLORS[model], .25, "", null, "pulse")
	if branch[0] == 1:
		announce(run, 0)
	elif branch[3] == 0:
		announce(run, 3)
	var first = run.rounds.size()
	match model:
		0:
			run.fire(muzzle, run.face, 1460, power*1.14, "slug")
		1:
			for side in [-1, 1]:
				rail(run, muzzle, side*13, power*.78)
		2:
			run.volley(muzzle, run.face, 17, 1.1/16, 1170, power*2.8/17, "slug")
		3:
			run.fire(muzzle, run.face, 1100, power, "arc").jumps = 6
		4:
			for i in range(-3, 4):
				rail(run, muzzle, i*74, power*(.92 if i == 0 else .48))
		5:
			for side in [-1, 1]:
				for n in 4:
					var ray = run.face.rotated((.34 + n*.42)*side)
					run.fire(muzzle, ray, 812, power*.46/4, "rocket", false, run.target)
	for i in range(first, run.rounds.size()):
		run.rounds[i].primary = true
		run.rounds[i].charged = model

func rail(run, muzzle, offset, power):
	var p = muzzle + run.face.orthogonal()*offset
	if run.map.clear_ray(muzzle, p):
		run.fire(p, run.face, 1400, power, "slug")
