extends RefCounted

# Gate trophies and living mutations use the same per-ship counters as Flight.
# In a rotating cockpit, the two shields and the muzzle move with the nose.
const Signature = preload("res://world/trophies.gd")
const Strain = preload("res://world/strains.gd")
const Razor = preload("res://world/razor.gd")
var signatures = Signature.new()
var strains = Strain.new()
var razor = Razor.new()

func fit(parts):
	strains.fit(parts)
	razor.fit(parts)
	for i in 2:
		if not Signature.fitted(parts[8+i], 0):
			signatures.screens[i] = 0

func tick(run, dt):
	if not strains.shells.is_empty():
		strains.tick(dt)
	if signatures.screens[0] > 0 or signatures.screens[1] > 0:
		signatures.tick(run, dt)
	if run.blink <= 0:
		razor.remaining = 0
	razor.flash = maxf(0, razor.flash - dt)

func flank(run, side, width):
	var p = run.pos + run.face.orthogonal()*side*width
	return p if run.map.clear_ray(run.pos, p) else run.pos

func pulse(run):
	for i in 2:
		if Signature.fitted(run.gear.supports[i], 0):
			signatures.screens[i] = 3
			run.burst(flank(run, i*2-1, 24), 122, Signature.TINT[0], .5, Signature.NAMES[0], null, "shield")

func salvo(run):
	var gun = run.gear.equipped[0]
	if Signature.fitted(gun, 2) and run.salvos%3 == 0:
		for side in [-1, 1]:
			var arc = run.fire(flank(run, side, 25), run.face.rotated(side*.29), 959, run.stats[0]*1.4, "arc")
			arc.primary = true
			arc.jumps = 1 + run.gear.rank(gun)

func dash(run):
	razor.dash()
	if strains.feral >= Strain.NEED:
		run.safe_entry = false
		var target = run.nearest(run.pos, 625)
		for i in range(-3, 4):
			var ray = run.dashed.rotated(i*.6)
			run.fire(run.pos, ray, 521, run.stats[0]*.69, "larva", false, target).feral = true
		run.burst(run.pos, 41, Strain.TINT[Strain.FERAL], .41, "Feral", null, "dash", run.dashed)

func tidal():
	return strains.tidal >= Strain.NEED

func charge(run):
	if tidal():
		# Every free-flight discharge spends all three cells.
		strains.shells = [6.0, 6.0, 6.0]
		run.burst(run.pos, 65, Strain.TINT[Strain.TIDAL], .45, "Tidal", null, "shield")

func intercept(run, g, b):
	var near = b.pos.distance_squared_to(run.pos)
	if near > 146*146:
		return false
	if razor.remaining and run.blink > 0 and near <= Razor.RADIUS*Razor.RADIUS and run.map.clear_ray(run.pos,b.pos):
		razor.remaining -= 1
		var target = run.nearest(b.pos, 625)
		var ray = b.pos.direction_to(target.pos) if target else run.face
		run.fire(b.pos, ray, 653, run.stats[0]*1.8, "spine", false, target).razor = true
		run.burst(b.pos, 29, Razor.COLOR, .26, "", null, "shield")
		if razor.flash <= 0:
			g.sfx("fork", 720 + b.pos.x - run.pos.x, 1.5)
		razor.flash = .24
		return true
	for i in 2:
		if signatures.screens[i] > 0 and b.pos.distance_squared_to(flank(run, i*2-1, 24)) < 122*122 and run.map.clear_ray(run.pos,b.pos):
			run.burst(b.pos, 28, Signature.TINT[0], .22, "", null, "shield")
			return true
	if strains.shells and near <= 65*65 and run.map.clear_ray(run.pos,b.pos):
		strains.shells.pop_front()
		run.burst(b.pos, 35, Strain.TINT[Strain.TIDAL], .26, "", null, "shield")
		return true
	return false
