extends SceneTree
# Headless deterministic particle seed count from the original bowl.
func _initialize() -> void:call_deferred("_run")
func _run() -> void:
    for quality in 3:
        var fluid=load("res://fluid/fluid.gd").new()
        fluid.quality=quality;root.add_child(fluid)
        print("QUALITY ",quality,": ",fluid.particles," particles, ",fluid.size,"² surface, ",fluid.spacing," m spacing")
        if fluid.particles<=0:quit(1);return
        fluid.queue_free()
        await process_frame
    quit()
