extends SceneTree
# Run with: godot --headless --path . --script res://tests/progression.gd -- --new-game
var failures:=0
var checks:=0
var game
func _initialize() -> void:
    call_deferred("_run")
func check(condition: bool, label: String) -> void:
    checks+=1
    if not condition: failures+=1;push_error("FAIL: "+label)
    else: print("PASS: "+label)
func dismiss() -> void:
    var guard:=0
    while game.hud.modal_open and guard<20:
        game._close();guard+=1

func _run() -> void:
    game=load("res://main.tscn").instantiate()
    root.add_child(game)
    await process_frame
    check(game.scene_ready,"original room instantiated")
    check(game.model.get_child_count()==8 and game.lid_pivot!=null,"eight original room mesh objects and hinged original lid")
    check(game.fluid.particles>1000,"fluid particles seeded from ceramic bake")
    check(game.state.stains.size()>=12,"first-day contamination")
    dismiss()
    for stain in game.state.stains:
        game._scrub(stain["id"],10.0)
    check(is_equal_approx(game.state.score(),100.0),"clean all visible stains")
    game._inspect()
    check(game.last_report["pay"]>0,"household inspection pays allowance")
    game._action("next_day")
    dismiss()
    check(game.state.day==2,"day advances")
    game._shop()
    game._action("buy:agent")
    check(game.state.has("agent"),"buy fictional agent")
    dismiss()
    game._select("agent")
    game._scrub(0,0.2)
    check(game.state.flagged("gnomes_seen"),"agent reveals gnome event")
    check(game.gnome_hole.visible,"mouse hole revealed")
    game._end_haunt();dismiss()
    game._event("hole")
    check(game.modal_kind=="puzzle","hole opens abstract rune puzzle")
    game._action("rune:HALF");game._action("rune:NONE");game._action("rune:ALL")
    await process_frame
    check(game.realm!=null and game.realm.kind=="gnome","puzzle transports to gnome level")
    if game.realm!=null:
        check(game.realm.remaining()==3,"gnome bailiffs spawned")
        game._event("realm_conversation",{"realm":"gnome"})
        game._action("dialogue_next")
        check(game.modal_kind=="choice","scripted philosophical choice")
        game._action("choice:0")
        check(game.state.flagged("gnome_art"),"choice changes persistent story flag")
        dismiss()
        var enemy: Node3D=game.realm.enemies[0]["node"]
        game.player.global_position=enemy.global_position+Vector3(0,0,-1.7)
        game.player.face(enemy.global_position+Vector3.UP*0.65)
        await physics_frame
        await physics_frame
        for i in 3:
            game.realm.cooldown=0.0
            game.realm.fire(game.player.camera)
        check(game.realm.remaining()<3,"actual raycast spell hits and defeats gnome")
        game._realm_won("gnome");game._action("return_realm")
    await process_frame
    check(game.state.has("uv"),"gnome relic awarded")
    check(game.state.decimals()==4,"UV improves audit precision")
    check(game.state.remaining_count()>0,"UV traces added to original room")
    dismiss()
    game._set_uv(true)
    check(game.uv_on,"UV mode toggles")
    game.state.day=3
    game.state.wallet=100
    game._shop();game._action("buy:microscope");dismiss()
    check(game.state.has("microscope"),"microscope purchasable after relic")
    check(game.state.micro_count>0,"microbial contamination added")
    game._enter_realm("micro")
    await process_frame
    check(game.realm!=null and game.realm.remaining()==4,"micro realm spawned")
    if game.realm!=null: game._realm_won("micro");game._action("return_realm")
    dismiss()
    check(game.state.micro_count==0 and game.state.flagged("stellar_code"),"micro victory exposes stellar rhythm")
    check(game.state.decimals()==6,"six-digit audit precision")
    game._sit()
    game._flush(false);game._flush(true);game._flush(false)
    await process_frame
    check(game.realm!=null and game.realm.kind=="stellar","seated flush rhythm enters stellar realm")
    if game.realm!=null:game._realm_won("stellar");game._action("return_realm")
    dismiss()
    check(game.state.has("cosmic_polish"),"stellar reward grants celestial polish")
    game._event("morning")
    dismiss()
    game._enter_realm("gnome")
    await process_frame
    game._realm_died("gnome");game._action("wake")
    await process_frame
    check(game.realm==null and game.room.visible,"death returns to checkpoint")
    print("PROGRESSION: ",checks-failures,"/",checks," checks passed")
    await create_timer(0.15).timeout
    game.queue_free()
    await process_frame
    await process_frame
    quit(1 if failures else 0)
