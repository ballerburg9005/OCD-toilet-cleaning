extends SceneTree
# Minimal GPU integration test. No bathroom rendering workload.
# Run under a Vulkan display: godot --path . --script res://tests/fluid_cycle.gd
var fluid
var frames:=0
func _initialize() -> void:call_deferred("_run")
func _run() -> void:
    fluid=load("res://fluid/fluid.gd").new()
    fluid.quality=0;root.add_child(fluid);fluid.set_process(false)
    while not fluid.active and frames<100:
        frames+=1;await process_frame
    if not fluid.active:push_error("Fluid not active: "+fluid.notice);quit(1);return
    print("CYCLE: ",fluid.particles," particles")
    # We dispatch groups of fixed 120Hz steps without rendering the huge room.
    var t:=0.0
    var observed_min: int=fluid.particles
    var initial_dye:=0.0
    for batch in 160:
        fluid.queued=true
        RenderingServer.call_on_render_thread(fluid._step_gpu.bind(4,t,t,Vector4.ZERO,1.4))
        while fluid.queued:await process_frame
        t+=4.0/120.0
        if batch in [0,20,45,75,105,159]:
            fluid.request_debug_snapshot()
            var stats:Dictionary=await fluid.debug_snapshot_ready
            print("FLUSH ",t," s: ",stats)
            if int(stats["non_finite"])!=0:push_error("Non-finite particles");quit(1);return
            if batch==0:initial_dye=float(stats["dye"])
            observed_min=mini(observed_min,int(stats["live"]))
            if batch==159:
                if int(stats["live"])<fluid.particles*0.95:push_error("Refill did not recover particle mass");quit(1);return
                if observed_min>=fluid.particles:push_error("Drain never removed fluid");quit(1);return
                if float(stats["dye"])>=initial_dye:push_error("No clean-water exchange");quit(1);return
    print("PASS: fixed-step drain, refill, dye exchange; minimum live ",observed_min)
    quit()
