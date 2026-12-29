extends SceneTree
# Requires a real/virtual X11 or Wayland Vulkan rendering device.
# Run: godot --path . --script res://tests/gpu_probe.gd -- --new-game --fluid-balanced
var game
func _initialize() -> void:
    call_deferred("_run")
func _run() -> void:
    game=load("res://main.tscn").instantiate()
    root.add_child(game)
    await process_frame
    if not game.scene_ready: push_error("No room");quit(1);return
    while game.hud.modal_open:game._close()
    game.player.global_position=Vector3(0.13,-1.60,-0.75)
    game.player.face(Vector3(-0.41,-1.12,-1.105))
    var frames:=0
    while not game.fluid.active and frames<100:
        frames+=1;await process_frame
    if not game.fluid.active:
        push_error("GPU INIT FAILED: "+str(game.fluid.notice));quit(1);return
    for i in 2:await process_frame
    print("GPU ACTIVE: ",game.fluid.particles," particles / ", game.fluid.size,"px")
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("user://room_gpu.png")
    game.fluid.request_debug_snapshot()
    var before: Dictionary=await game.fluid.debug_snapshot_ready
    print("BEFORE: ",before)
    game.fluid.flush()
    for i in 6:await process_frame
    game.fluid.request_debug_snapshot()
    var after: Dictionary=await game.fluid.debug_snapshot_ready
    print("AFTER: ",after)
    if int(before["non_finite"])!=0 or int(after["non_finite"])!=0 or float(after["max_speed"])<=0.0:
        push_error("Invalid GPU particle state");quit(1);return
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("user://flush_gpu.png")
    print("GPU PROBE: simulation dispatched, screenshots saved")
    quit()
