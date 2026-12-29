extends SceneTree
# Original procedural excursion preview without loading the bathroom.
func _initialize() -> void:call_deferred("_run")
func _run() -> void:
    var scene:=Node3D.new();root.add_child(scene)
    var world:=WorldEnvironment.new();var env:=Environment.new()
    env.background_mode=Environment.BG_COLOR;env.background_color=Color("#10101c")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_energy=0.48
    world.environment=env;scene.add_child(world)
    var player=load("res://game/player.gd").new();scene.add_child(player);player.enabled=false
    var hud=load("res://game/hud.gd").new();scene.add_child(hud)
    for kind in ["gnome","micro","stellar"]:
        var realm=load("res://game/realm.gd").new();scene.add_child(realm);realm.build(kind,player);realm.set_process(false)
        var foe:Node3D=realm.enemies[0]["node"]
        player.global_position=foe.global_position+Vector3(0,0,-1.9)
        player.face(foe.global_position+Vector3.UP*0.68)
        env.ambient_light_color=realm.glow
        hud.update_realm(realm.title,100,realm.remaining(),realm.instruction)
        hud.tool.text="CLEANSING SPELL";hud.hint.text="LMB cast  ·  E talk  ·  WASD move"
        hud.set_realm_filter(realm.enemy_type)
        for i in 3:await process_frame
        await RenderingServer.frame_post_draw
        var image:=root.get_texture().get_image()
        if image==null or image.is_empty():push_error("No realm rendered");quit(1);return
        image.save_png("user://realm_"+kind+".png")
        print("Rendered ",kind)
        realm.queue_free();await process_frame
    scene.queue_free();await process_frame
    quit()
