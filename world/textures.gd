extends RefCounted

# The four original WebP paintings are already compressed. Storing the
# source bytes in the PCK avoids both a second lossy encode and a larger
# lossless encode. Only image decoding happens on a worker. Make the
# texture and update the cache on the main thread, like imported art.
class WebP:
	var task = -1
	var image = Image.new()
	var path

	func _init(key):
		path = key

	func decode():
		var err = image.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))
		if err!=OK:
			push_error("Cannot decode "+path)

	func start():
		task = WorkerThreadPool.add_task(decode)

	func join():
		if task!=-1:
			WorkerThreadPool.wait_for_task_completion(task)
			task = -1

	func texture():
		if task==-1:
			decode()
		else:
			join()
		return ImageTexture.create_from_image(image)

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
		if path.ends_with(".webp"):
			var job = pending.get(path)
			pending.erase(path)
			cache[path] = (job if job else WebP.new(path)).texture()
		elif pending.has(path):
			pending.erase(path)
			cache[path] = ResourceLoader.load_threaded_get(path)
		else:
			cache[path] = load(path)
	touched[path] = Engine.get_process_frames()
	return cache[path]

static func update():
	for path in pending.keys():
		var job = pending[path]
		if job!=null:
			if WorkerThreadPool.is_task_completed(job.task):
				fetch(path)
			continue
		var status = ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			fetch(path)
		elif status!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			pending.erase(path)
	while pending.size()<PARALLEL and not queue.is_empty():
		var path = queue.pop_front()
		if path.ends_with(".webp"):
			var job = WebP.new(path)
			pending[path] = job
			job.start()
		elif ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
			pending[path] = null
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
		var job = pending[path]
		if job:
			job.join()
		else:
			ResourceLoader.load_threaded_get(path)
	pending.clear()
	touched.clear()
	cache.clear()
