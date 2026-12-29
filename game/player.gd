extends CharacterBody3D

var camera: Camera3D
var pitch := -0.25
var enabled := true
var seated := false
var forced_crouch := false
var magnified := false
var sensitivity := 0.0024
var stand_height := 1.48
var speed := 1.55
var _head := 1.48

func _ready() -> void:
    collision_layer=2
    collision_mask=1
    floor_snap_length=0.15
    var capsule := CapsuleShape3D.new()
    capsule.radius=0.13
    capsule.height=1.48
    var collider := CollisionShape3D.new()
    collider.shape=capsule
    collider.position.y=0.74
    add_child(collider)
    camera=Camera3D.new()
    camera.position.y=stand_height
    camera.fov=75.0
    camera.near=0.035
    camera.far=180.0
    add_child(camera)
    camera.current=true

func face(target: Vector3) -> void:
    var d := target-camera.global_position
    rotation.y=atan2(-d.x,-d.z)
    pitch=atan2(d.y,Vector2(d.x,d.z).length())
    camera.rotation.x=pitch

func _unhandled_input(event: InputEvent) -> void:
    if enabled and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and event is InputEventMouseMotion:
        rotation.y-=event.relative.x*sensitivity
        pitch=clampf(pitch-event.relative.y*sensitivity,-1.48,1.48)
        camera.rotation.x=pitch

func _physics_process(delta: float) -> void:
    if not enabled:
        velocity=Vector3.ZERO
        return
    var crouch := Input.is_physical_key_pressed(KEY_C)
    var target_height := 0.28 if forced_crouch else (0.76 if crouch or seated else stand_height)
    _head=lerpf(_head,target_height,minf(1.0,delta*12.0))
    camera.position.y=_head
    camera.fov=lerpf(camera.fov,(25.0 if magnified else 43.0) if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else 75.0,minf(1.0,delta*9.0))
    var v := Vector2.ZERO
    if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): v.y-=1
    if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): v.y+=1
    if Input.is_physical_key_pressed(KEY_A): v.x-=1
    if Input.is_physical_key_pressed(KEY_D): v.x+=1
    if Input.is_physical_key_pressed(KEY_LEFT): rotation.y+=delta*1.6
    if Input.is_physical_key_pressed(KEY_RIGHT): rotation.y-=delta*1.6
    if seated or forced_crouch: v=Vector2.ZERO
    var direction := basis*Vector3(v.normalized().x,0.0,v.normalized().y)
    var move_speed := speed*(0.6 if crouch else 1.0)
    velocity.x=direction.x*move_speed
    velocity.z=direction.z*move_speed
    velocity.y=0.0 if is_on_floor() else velocity.y-delta*9.81
    move_and_slide()
