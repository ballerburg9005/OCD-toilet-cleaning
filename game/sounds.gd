extends Node
## Original procedural Foley; no recordings or music assets.
var effects: Dictionary={}
var rng:=RandomNumberGenerator.new()
var scrub_player: AudioStreamPlayer
var flush_player: AudioStreamPlayer3D
var effect_player: AudioStreamPlayer
var last_scrub:=0.0

func _ready() -> void:
    if DisplayServer.get_name()=="headless":return
    rng.seed=88231
    scrub_player=AudioStreamPlayer.new();scrub_player.volume_db=-17.0;add_child(scrub_player)
    flush_player=AudioStreamPlayer3D.new();flush_player.position=Vector3(-0.41,-1.10,-1.10);flush_player.volume_db=-8.0;flush_player.max_distance=5.0;add_child(flush_player)
    effect_player=AudioStreamPlayer.new();effect_player.volume_db=-14.0;add_child(effect_player)
    effects["flush"]=_make("flush",4.8)
    effects["cloth"]=_make("cloth",0.26)
    effects["brush"]=_make("brush",0.23)
    effects["spell"]=_make("spell",0.22)
    effects["click"]=_make("click",0.08)
    effects["odd"]=_make("odd",0.9)

func _make(kind: String,length: float) -> AudioStreamWAV:
    var rate:=22050
    var samples:=roundi(length*rate)
    var data:=PackedByteArray();data.resize(samples*2)
    var low:=0.0;var slow:=0.0
    for i in samples:
        var t:=float(i)/rate
        var n:=rng.randf_range(-1,1)
        low=lerpf(low,n,0.10)
        slow=lerpf(slow,n,0.012)
        var x:=0.0
        match kind:
            "flush":
                var envelope:=minf(t*5,1.0)*maxf(0,1.0-t/length)
                var gurgle:=(sin(t*t*21.0)+sin(t*47.0))*slow
                x=(low*1.1+(n-low)*0.20+gurgle*0.52)*envelope
            "cloth":x=(n-low)*sin(PI*t/length)*0.20+low*0.2*sin(PI*t/length)
            "brush":x=(n-low)*(0.35+0.65*absf(sin(t*TAU*26.0)))*sin(PI*t/length)*0.34
            "spell":x=(sin(TAU*(370*t-500*t*t))*0.3+low*0.5)*pow(maxf(0,1-t/length),2.2)
            "click":x=(n*0.65+sin(t*TAU*210)*0.35)*exp(-t*70.0)
            "odd":x=(sin(TAU*(44*t+18*t*t))*0.24+slow*0.8)*sin(PI*t/length)
        data.encode_s16(i*2,roundi(clampf(x,-1,1)*32760))
    var stream:=AudioStreamWAV.new();stream.format=AudioStreamWAV.FORMAT_16_BITS;stream.mix_rate=rate;stream.stereo=false;stream.data=data
    return stream

func flush(long: bool) -> void:
    if flush_player==null:return
    flush_player.stream=effects["flush"];flush_player.pitch_scale=0.82 if long else 1.08;flush_player.play()

func scrub(tool: String) -> void:
    if scrub_player==null:return
    var now:=Time.get_ticks_msec()*0.001
    if now-last_scrub<0.20:return
    last_scrub=now;scrub_player.stream=effects["brush" if tool in ["brush","precision"] else "cloth"]
    scrub_player.pitch_scale=rng.randf_range(0.9,1.1);scrub_player.play()

func play_effect(key: String) -> void:
    if effect_player!=null and effects.has(key):
        effect_player.stream=effects[key];effect_player.play()

func _exit_tree() -> void:
    for node in [scrub_player,flush_player,effect_player]:
        if node!=null:node.stop();node.stream=null
    effects.clear()
