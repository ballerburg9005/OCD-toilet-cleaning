extends RefCounted
## JSON event interpreter. Add events in content/events.json, with no scene code.
var events: Array = []

func _init() -> void:
    var parsed=JSON.parse_string(FileAccess.get_file_as_string("res://content/events.json"))
    if parsed is Array: events=parsed

func matches(condition: Dictionary,state,context: Dictionary) -> bool:
    if state.day<int(condition.get("day_gte",1)): return false
    if state.score()<float(condition.get("min_score",0.0)): return false
    if state.day>int(condition.get("day_lte",999999)):return false
    if state.wallet<int(condition.get("min_money",0)):return false
    if state.morale<float(condition.get("min_morale",0)):return false
    for flag in condition.get("all_flags",[]):
        if not state.flagged(flag):return false
    if condition.has("any_flags"):
        var matched:=false
        for flag in condition["any_flags"]:
            if state.flagged(flag):matched=true
        if not matched:return false
    if condition.has("flag") and not state.flagged(condition["flag"]): return false
    if condition.has("not_flag") and state.flagged(condition["not_flag"]): return false
    if condition.has("item") and not state.has(condition["item"]): return false
    for key in condition.get("match",{}):
        if context.get(key)!=condition["match"][key]: return false
    return true

func actions(event: String,state,context: Dictionary={}) -> Array:
    var result: Array=[]
    for rule in events:
        if rule.get("on")!=event: continue
        if bool(rule.get("once",false)) and state.fired.get(rule["id"],false): continue
        if not matches(rule.get("when",{}),state,context): continue
        if bool(rule.get("once",false)): state.fired[rule["id"]]=true
        result.append_array(rule.get("actions",[]))
    return result
