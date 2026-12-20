extends RefCounted

const LABELS = ["Steer up","Steer left","Steer down","Steer right","Fire","Dash","Pulse","Left wing","Right wing","Rear aim","Special"]
const DEFAULT = [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_SHIFT,KEY_Q,KEY_Z,KEY_X,KEY_V,KEY_E]
const EDIT = Rect2(1099,784,268,54)
const RESET = Rect2(1099,784,268,54)
var codes = DEFAULT.duplicate()
var selected = 0
var capturing = false
var active = false
var resetting = false
var status = ""

func valid(key):
	if key in [KEY_F,KEY_B,KEY_M,KEY_I]:
		return false
	return key in [KEY_SHIFT,KEY_SPACE,KEY_CTRL,KEY_0] or (key>=KEY_A and key<=KEY_Z) or (key>=KEY_5 and key<=KEY_9)

func restore(value):
	if value is not Array or value.size()!=DEFAULT.size():
		return false
	var checked = []
	for code in value:
		if code is not int or not valid(code) or checked.has(code):
			return false
		checked.append(code)
	codes = checked
	return true

func translate(event):
	var index = codes.find(event.keycode)
	if index<0:
		return null if event.keycode in DEFAULT else event
	var command = event.duplicate()
	command.keycode = DEFAULT[index]
	return command

func pressed(index):
	return Input.is_key_pressed(codes[index])

func name(i):
	return OS.get_keycode_string(codes[i])

func direction():
	return Vector2(int(pressed(3) or Input.is_key_pressed(KEY_RIGHT))-int(pressed(1) or Input.is_key_pressed(KEY_LEFT)),
		int(pressed(2) or Input.is_key_pressed(KEY_DOWN))-int(pressed(0) or Input.is_key_pressed(KEY_UP)))

func movement():
	return name(0)+name(1)+name(2)+name(3) if codes.slice(0,4)==DEFAULT.slice(0,4) else "%s %s %s %s"%[name(0),name(1),name(2),name(3)]

func guide(i):
	return ["Mouse or "+movement(),"Left mouse or "+name(4),name(5),"Right mouse or "+name(6),name(10),name(7)+"  /  "+name(8),"Middle mouse or "+name(9),"I or Esc","Esc"][i]

func manual(i):
	return ["MOUSE",movement(),name(5).to_upper(),"RMB / "+name(6),"LMB / "+name(4),name(7)+" / "+name(8),name(9)+" / MMB","I / ESC","FLY NEAR"][i]

func enter():
	active = true
	selected = 0
	capturing = false
	resetting = false
	status = ""

func cell(i):
	return Rect2(74 if i<6 else 733,169+(i%6)*82,633,72)

func cancel():
	if capturing or resetting:
		capturing = false
		resetting = false
	else:
		active = false
	status = ""

func begin(i):
	selected = i
	capturing = true
	resetting = false
	status = ""

func defaults(game):
	if resetting:
		codes = DEFAULT.duplicate()
		resetting = false
		game.options.save()
		game.sfx("equip")
		status = "Default keys restored."
	else:
		resetting = true
		capturing = false
		status = "Press Delete or click again to restore all default keys."

func bind(game,key):
	if not valid(key):
		status = "That key is reserved. Choose another key or press Esc to cancel."
		game.sfx("alarm")
		return
	var previous = codes.find(key)
	if previous>=0:
		codes[previous] = codes[selected]
	codes[selected] = key
	capturing = false
	status = LABELS[selected]+"    /    "+name(selected)
	if previous>=0 and previous!=selected:
		status += "       "+LABELS[previous]+"    /    "+name(previous)
	game.options.save()
	game.sfx("equip")

func handle(c,event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			cancel()
		elif capturing:
			bind(c.pilot,event.keycode)
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			begin(selected)
		elif event.keycode==KEY_DELETE:
			defaults(c.pilot)
		else:
			resetting = false
			status = ""
			match event.keycode:
				KEY_UP,KEY_W:
					selected = posmod(selected-1,codes.size())
				KEY_DOWN,KEY_S:
					selected = posmod(selected+1,codes.size())
				KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D,KEY_TAB:
					selected = mini(selected+6,10) if selected<6 else selected-6
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if c.BACK.has_point(event.position):
			cancel()
		elif RESET.has_point(event.position):
			defaults(c.pilot)
		else:
			for i in codes.size():
				if cell(i).has_point(event.position):
					begin(i)
					return

func draw(c):
	c.subpage("Flight keys","Keyboard    /    Menu shortcuts stay the same")
	for i in codes.size():
		var r = cell(i)
		var x = r.position.x
		var y = r.position.y
		var hot = selected==i
		var hover = r.has_point(c.get_local_mouse_position())
		c.frame(r,Color("1a3046") if hot or hover else c.PANEL,c.ORANGE if hot else c.STEEL if hover else c.LINE)
		c.label(x+26,y+46,LABELS[i],23,c.ICE,true)
		var ink = c.ORANGE if hot and capturing else c.AQUA if codes[i]!=DEFAULT[i] else c.SILVER
		c.cut_panel(Rect2(x+389,y+11,222,50),ink,6)
		c.middle(x+500,y+43,"Press a key" if hot and capturing else name(i),20,c.INK,true)
	c.label(749,605,"Arrow keys still steer. I and Esc pause.",18,c.SILVER)
	c.label(749,636,"Mouse and controller bindings stay active.",18,c.SILVER)
	c.caption(76,704,"LETTERS EXCEPT B, F, I AND M      /      0, 5–9, SPACE, SHIFT OR CTRL",18,c.AQUA)
	var text = "Click a command or press Enter, then press a key. Using a key twice swaps the commands."
	if status!="":
		text = status
	if c.pilot.options.last_error!=OK:
		text = "Could not save controls. Check storage."
	c.label(75,744,text,20,c.ICE)
	c.button(RESET,"Confirm reset    [Del]" if resetting else "Restore defaults    [Del]",resetting)
