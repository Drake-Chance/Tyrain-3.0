extends "res://tests/overrun.gd"

# Treat the initial cargo as the only shop. Each pilot gets the same rolls.
const STYLES = ["Stock","Twin","Kiln","KilnTwin","Legendary","Organic"]
func issue(g,style,s):
	if style>=4:
		prepare(g,style-3)
		return
	seed(s)
	g.gear = g.Gear.new()
	var gear = g.gear
	gear.initial()
	if style in [1,3]:
		gear.move_item(0,32)
	if style in [2,3]:
		for i in [1,2,3,4,6,7]:
			gear.move_item(i,gear.destination(gear.at(i)))

func run():
	var args = OS.get_cmdline_user_args()
	var g = Pilot.new()
	g.save_path = "user://sortie-%d.json"%Time.get_ticks_usec()
	root.add_child(g)
	g.set_physics_process(false)
	g.front.hide()
	g.muted = true
	var zone = int(args[0]) if args else 0
	var s = int(args[1]) if args.size()>1 else 185
	var required = int(args[2]) if args.size()>2 else -1
	var started = Time.get_ticks_msec()
	var finished = true
	for rank in ([required] if required>=0 else [1,2]):
		for active in ([false] if "park" in args else [false,true]):
			for style in STYLES.size():
				issue(g,style,s)
				seed(s)
				g.sector = zone
				g.options.values.difficulty = rank
				g.hits = 0
				g.incoming = 0.0
				hold_for = 0
				g.launch()
				if "baseline" in args:
					g.cutters.wake = 9999
				g.low = g.hull
				var starting = g.hull
				for tick in 60*460:
					if not g.flying:
						break
					if active and not g.fleet.ending:
						counter(g,tick,false)
						if g.charged.reserve>=3 and g.enemies:
							g.charged.requested = true
					g.step(1.0/60)
				var session = g.recorder.session
				print("S%d %d %s %s %-10s %s %d s wave %d hits %d low %d / %d  repairs %d  dps %d   cutters %d/%d/-%d [%d s]"%[zone+1,s,g.Challenge.NAMES[rank],"steer" if active else "auto ",STYLES[style],"win " if g.victory else "loss",g.elapsed,g.wave,g.hits,maxi(0,roundi(g.low)),starting,g.defense.hull,session.total/maxf(1,g.elapsed),g.cutters.bursts,g.cutters.hits,g.cutters.broken,(Time.get_ticks_msec()-started)/1000])
				if g.flying:
					finished = false
					g.finish(false)
	g.stop_audio()
	DirAccess.remove_absolute(g.options.path)
	quit(0 if finished else 1)
