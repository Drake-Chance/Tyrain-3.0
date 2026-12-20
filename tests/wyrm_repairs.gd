extends "res://tests/wyrm_flights.gd"

# Keep shots, rolls and base stats the same. Compare the same fight with and
# without hull restoration from the fitted Hunt eye, Carapace and Brood set.
class Probe extends "res://world/biology.gd":
	var healing = true
	var total = 0.0
	func measure(g,start):
		total += g.hull-start
		if not healing:
			g.hull = start
	func critical(g):
		var start = g.hull
		super.critical(g)
		measure(g,start)
	func on_kill(g):
		var start = g.hull
		super.on_kill(g)
		measure(g,start)

func run():
	var g = Pilot.new()
	g.save_path = "user://wyrm-control-%d.json"%Time.get_ticks_usec()
	root.add_child(g)
	g.set_physics_process(false)
	g.front.hide()
	g.muted = true
	for zone in 3:
		for healing in [true,false]:
			g.biology = Probe.new()
			g.biology.healing = healing
			fly(g,2,0,zone,0)
			print("Enabled ",healing,", repair potential ",g.biology.total)
	g.stop_audio()
	DirAccess.remove_absolute(g.options.path)
	quit()
