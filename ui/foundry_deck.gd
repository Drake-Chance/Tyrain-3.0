extends RefCounted

const Ash = preload("res://world/ash.gd")
const Span = preload("res://ui/forge_span.gd")
const Arrival = preload("res://ui/forge_arrival.gd")
const Gates = preload("res://ui/forge_gates.gd")
const Casting = preload("res://ui/forge_casting.gd")
const Galleries = preload("res://ui/forge_galleries.gd")
const Heat = preload("res://ui/forge_heat.gd")
const ART = Heat.ART

static func paint(c,d,t):
	var layer = c.get_node_or_null(c.View.Space.NAME)
	if layer:
		layer.heat.update(layer,c,d,t)

	Galleries.paint(c,d,t)
	Span.paint(c,d,t)
	Arrival.paint(c,d,t)
	Casting.paint(c,d,t)

static func walls(c,d,t):
	Gates.paint(c,d,t)
