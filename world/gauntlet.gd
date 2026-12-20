extends RefCounted

# A run shares one equipment inventory, loot queue, ability cooldowns and
# mission record. Advancing replaces only the stage and hostile objects.
const ORDER = [-1,0,-2,1,2,-3,3]
const LIMIT = 75
const REPAIR = .35
var active = false
var pending = false
var sample = 0
var stage = 0
var cleared = 0
var risks = 0
var choice = false
var selection = 0
var timed_out = false

func begin(g):
	active = pending and not g.drill.active and not g.school.active
	choice = false
	if not g.drill.active:
		pending = false
	if not active:
		return
	g.vault.pending = -1
	g.siege.pending = -1
	g.frontier.pending = -1
	g.hive.pending = false
	g.pending_secret = false
	g.pending_story = false
	g.command.pending = 0
	g.sector = 0
	timed_out = false
	stage = 0
	cleared = 0
	risks = 0

static func name_at(g,i):
	var n = ORDER[i]
	return g.Frontier.BOSSES[n] if n>=0 else g.Routes.BOSSES[-n-1]

static func art(g,i):
	var n = ORDER[i]
	return g.Frontier.ARMADA[n] if n>=0 else g.CARRIERS[-n-1]

func damage():
	return 1.0+.16*risks

func armor():
	return 1.35+.125*stage+.18*risks

func start(g):
	choice = false
	g.release_controls()
	g.fleet.reset()
	g.impacts.reset()
	g.flight_fx.reset()
	g.arsenal.traces.clear()
	g.bank = 0
	g.burst_time = 0
	g.enemies.clear()
	g.beams.clear()
	g.shots.clear()
	g.banners.clear()
	g.fragments.clear()
	g.sparks.clear()
	g.pilot = Vector2(720,735)
	g.immune = 0
	var n = ORDER[stage]
	g.frontier.active = n if n>=0 else -1
	g.frontier.score = 0
	g.frontier.earned = false
	g.sector = g.Frontier.BASE[n] if n>=0 else -n-1
	g.field.begin(g.sector,false)
	g.field.dread.deploy(g)
	if n>=0:
		g.frontier.setup(g)
		g.Textures.request([g.Frontier.MAPS[n],g.Frontier.FLEET,g.Frontier.OBJECTS])
	else:
		g.Textures.request([g.TERRAIN[g.sector]])
	for plane in g.field.planes:
		plane.sites.clear()
	g.field.targets.clear()
	g.field.alert = 0
	g.start_wave(g.Routes.BOSS_WAVE)
	for e in g.enemies:
		e.hp = roundi(e.max*armor())
		e.max = e.hp
	g.set_music()
	g.field.radio("Gauntlet   /   %d of 7     •     %s     •     75 seconds"%[stage+1,name_at(g,stage)])

func tick(g):
	if g.leg_time>=LIMIT:
		timed_out = true
		g.finish(false)

func down(g):
	cleared = stage+1
	g.score += roundi(maxf(0,LIMIT-g.leg_time)*125*(1+risks))
	if cleared==ORDER.size():
		g.finish(true)
		return
	for drop in g.drops:
		if drop.has("item"):
			g.take_drop(drop)
	g.drops.clear()
	choice = true
	selection = 0
	g.release_controls()
	g.set_music()
	g.persist()

func accept(g):
	if not choice or not g.flying:
		return
	if selection:
		risks += 1
	else:
		g.restore_shield("Repair and rearm",g.stats[4])
		g.restore_hull("Repair and rearm",minf(g.stats[5],g.hull+ceilf(g.stats[5]*REPAIR)))
		g.pulse_charge = g.pulse_cost
	stage += 1
	g.sfx("equip")
	start(g)

func prize(g):
	var part = g.gear.graft(sample)
	part.level = 4+risks
	part.crown = risks
	part.affix = g.Gear.Affix.CROWN[sample]
	if risks>=3:
		part.chip = sample%4
	return part

func settle(g,win):
	if win:
		g.recover_spores(2+risks)
		g.gear.scrap += 350+125*risks
		g.debrief = "Crowned %s    /    %s    /    %d risks"%[g.gear.title(g.prize),g.Gear.Affix.NAMES[g.prize.affix],risks]
	else:
		g.debrief = "%d / 7 down    •    %s    •    %d risks"%[cleared,name_at(g,stage),risks]
	g.outcome = "Gauntlet cleared" if win else "Time expired" if timed_out else "Ship disabled"
