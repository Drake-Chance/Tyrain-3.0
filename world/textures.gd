extends RefCounted

# All accesses occur on the main thread. Only ResourceLoader runs on a worker.
# Request near-term art without instantiating every world at the title screen.
const LIMIT = 20
const PARALLEL = 2
static var cache = {}
static var touched = {}
static var pending = {}
static var queue = []

static func request(paths):
	if DisplayServer.get_name()=="headless":
		return
	for key in paths:
		if not cache.has(key) and not pending.has(key) and not queue.has(key):
			queue.append(key)

static func fetch(path):
	if not cache.has(path):
		queue.erase(path)
		if pending.has(path):
			pending.erase(path)
			cache[path] = ResourceLoader.load_threaded_get(path)
		else:
			cache[path] = load(path)
	touched[path] = Engine.get_process_frames()
	return cache[path]

static func update():
	for path in pending.keys():
		var status = ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			fetch(path)
		elif status!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			pending.erase(path)
	while pending.size()<PARALLEL and not queue.is_empty():
		var path = queue.pop_front()
		if ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
			pending[path] = true
	while cache.size()>LIMIT:
		var before = Engine.get_process_frames()-3
		var oldest = ""
		for key in touched:
			if touched[key]<before:
				before = touched[key]
				oldest = key
		if oldest=="":
			break
		cache.erase(oldest)
		touched.erase(oldest)

static func finish():
	queue.clear()
	for path in pending:
		ResourceLoader.load_threaded_get(path)
	pending.clear()
	touched.clear()
	cache.clear()
