@tool
extends RefCounted


static func run(work: Callable) -> Variant:
	var result: Array = [null]
	var task := WorkerThreadPool.add_task(func() -> void: result[0] = work.call())
	var tree := Engine.get_main_loop() as SceneTree
	while not WorkerThreadPool.is_task_completed(task):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return result[0]
