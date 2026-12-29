extends RefCounted
## Pure game state. No dependency on scene nodes.
const SAVE_PATH := "user://cleaning_state.json"
var day := 1
var wallet := 18
var husband := 50.0
var marriage := 60.0
var neighbour := 0.0
var morale := 65.0
var flags: Dictionary = {}
var fired: Dictionary = {}
var inventory: Dictionary = {"cloth":true,"brush":true}
var stains: Array = []
var micro_count := 0
var micro_total := 0
var inspector_score := 0.0
var catalog: Array = []

func _init() -> void:
    var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/catalog.json"))
    if parsed is Array: catalog = parsed

func has(item: String) -> bool:
    return bool(inventory.get(item,false))

func flagged(key: String) -> bool:
    return bool(flags.get(key,false))

func item(id: String) -> Dictionary:
    for entry in catalog:
        if entry.get("id") == id: return entry
    return {}

func can_buy(id: String) -> bool:
    var i := item(id)
    return not i.is_empty() and day >= int(i.get("day",1)) and (not i.has("flag") or flagged(i["flag"])) and i.get("type")!="relic" and (not has(id) or i.get("type")=="consumable") and wallet>=int(i["price"])

func purchase(id: String) -> bool:
    if not can_buy(id): return false
    var i := item(id)
    wallet -= int(i["price"])
    if i["type"]=="consumable":
        morale=minf(100.0,morale+float(i.get("morale",18.0)))
        neighbour=minf(100.0,neighbour+float(i.get("neighbour",0.0)))
    else:
        inventory[id]=true
    return true

func begin_day() -> void:
    stains.clear()
    micro_count=0
    micro_total=0

func add_stain(kind: String,position: Vector3,normal: Vector3,radius: float,weight: float) -> Dictionary:
    var s := {"id":stains.size(),"kind":kind,"position":position,"normal":normal,"radius":radius,"weight":weight,"remaining":1.0}
    stains.append(s)
    return s

func clean(id: int,amount: float) -> bool:
    if id<0 or id>=stains.size(): return false
    var s = stains[id]
    if float(s["remaining"])<=0.0: return false
    s["remaining"]=maxf(0.0,float(s["remaining"])-maxf(0.0,amount))
    if s["remaining"]<0.015: s["remaining"]=0.0
    return true

func add_micro(count: int) -> void:
    micro_count+=count
    micro_total+=count

func score() -> float:
    var total := float(micro_total)*0.0000025
    var rem := float(micro_count)*0.0000025
    for s in stains:
        total+=float(s["weight"])
        rem+=float(s["weight"])*float(s["remaining"])
    return 100.0 if total<=0.0 else clampf(100.0*(1.0-rem/total),0.0,100.0)

func decimals() -> int:
    if has("microscope"): return 6
    if has("uv"): return 4
    return mini(day-1,2)

func score_text() -> String:
    var precision := decimals()
    var factor := pow(10.0,precision)
    var s := score()
    if s<100.0: s=floor(s*factor)/factor
    return ("%."+str(precision)+"f%%") % s

func remaining_count() -> int:
    var n := 0
    for s in stains:
        if s["remaining"]>0.0: n+=1
    return n

func inspect() -> Dictionary:
    inspector_score=score()
    husband=clampf(husband+(inspector_score-72.0)*0.37,0.0,100.0)
    marriage=clampf(marriage+(inspector_score-85.0)*0.20,0.0,100.0)
    neighbour=clampf(neighbour+maxf(0.0,inspector_score-80.0)*0.42,0.0,100.0)
    morale=clampf(morale-6.0,0.0,100.0)
    var reward := 17+roundi(inspector_score*0.19)+roundi(neighbour*0.035)
    wallet+=reward
    return {"score":score_text(),"pay":reward,"husband":husband,"marriage":marriage,"neighbour":neighbour}

func save() -> void:
    var file := FileAccess.open(SAVE_PATH,FileAccess.WRITE)
    if file==null: return
    file.store_string(JSON.stringify({"day":day,"wallet":wallet,"husband":husband,"marriage":marriage,"neighbour":neighbour,"morale":morale,"inventory":inventory,"flags":flags,"fired":fired}))

func load_save() -> bool:
    if not FileAccess.file_exists(SAVE_PATH): return false
    var data=JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
    if not data is Dictionary: return false
    day=maxi(1,int(data.get("day",1)))
    wallet=maxi(0,int(data.get("wallet",18)))
    husband=float(data.get("husband",50.0))
    marriage=float(data.get("marriage",60.0))
    neighbour=float(data.get("neighbour",0.0))
    morale=float(data.get("morale",65.0))
    inventory=data.get("inventory",{"cloth":true,"brush":true})
    flags=data.get("flags",{})
    fired=data.get("fired",{})
    return true
