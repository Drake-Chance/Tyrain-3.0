extends "res://art.gd"

# Rotate the complete assembled airframe, including attachment layers and jets.
var options
var gear
var power = 0.0

func _ready():
	init_art()

func _draw():
	if gear:
		ship(Vector2.ZERO,.263,0,power,gear.airframe,gear.equipped+gear.supports)
