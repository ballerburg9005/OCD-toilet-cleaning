# Content scripting

No Godot scene editing is required for most narrative expansions. All positions are in room-model world metres. JSON is parsed at project launch; edit, run `python3 tools/validate_content.py` to check references and reachable maps, and restart the game.

## Files

| File | Defines |
|---|---|
| content/events.json | Event rules, conditions, one-time flags, dialogue and effects |
| content/catalog.json | Store prices, day/flag gates, items and descriptions |
| content/interactions.json | World positions, object labels and triggered events |
| content/realms.json | Excursion titles, palette, enemies, ceiling and tile maps |
| content/puzzles.json | Fictional symbol sequences and target realm |
| content/rituals.json | Flush codes, unlock flags, seating requirements and triggered events |

### Event rule example

```json
{
  "id": "hostile_toothbrush",
  "on": "morning",
  "once": true,
  "when": {"day_gte": 6, "flag": "gnome_relic"},
  "actions": [
    {"op": "prop_move", "node": "faucet_toothbrush", "delta": [0, 0, 0.025], "yaw": 0.1},
    {"op": "embody", "target": "toothbrush"},
    {"op": "dialogue", "speaker": "TOOTHBRUSH", "text": "Freedom is the ability to lie diagonally."},
    {"op": "contamination", "kind": "trace", "count": 3},
    {"op": "set_flag", "key": "toothbrush_awakens"}
  ]
}
```

Events exposed by the engine: `start`, `morning`, `inspection`, `purchase` (context item), `agent_used`, `hole`, `object` (context target), `realm_conversation` (context realm), `realm_won` (context realm), `stellar_code`. Other event names can be invoked via flush recipes or interactions. Rule conditions are ANDed: `day_gte`, `day_lte`, `min_score`, `min_money`, `min_morale`, `flag`, `not_flag`, `all_flags`, `any_flags`, `item`, and `match` (dictionary of context key/value pairs). `once` stores the rule's id in checkpoint data.

### Actions

- `dialogue`: speaker, text. Queued and presented in order.
- `choice`: speaker, text, options array. Each option includes text and its own actions array.
- `set_flag`: key, optional value (defaults to true).
- `grant`: item (catalog ID).
- `funds`: amount (positive or negative).
- `contamination`: kind = ordinary, rust, trace, micro; count.
- `clear_micro`: clear microbial remainder.
- `toast`: text.
- `haunt`: duration (seconds of fictional vapour).
- `spawn_gnome`: show the tiny gnome and mouse hole.
- `shift_objects`: overnight rearrangement.
- `prop_move`: original imported node name, delta XYZ, yaw in radians.
- `embody`: target mirror, toothbrush or wall; animate an object-face.
- `puzzle`: ID of a symbolic portal in puzzles.json.
- `realm`: ID of a realm defined in realms.json.

### Dialogues with choices

```json
{
  "op": "choice",
  "speaker": "GNOME PHILOSOPHER",
  "text": "Is perfection an object or an absence?",
  "options": [
    {"text": "An object", "actions": [{"op": "set_flag", "key": "believes_object"}]},
    {"text": "An absence", "actions": [{"op": "set_flag", "key": "believes_absence"}]}
  ]
}
```

Write follow-up rules whose conditions reference those flags.

### Realm maps

Tile strings have equal lengths. `#` = wall, `.` = walkable passage, `P` = single player spawn, `B` = foe. The enemy theme is gnome, micro, or stellar. Duplicate a realm definition with a new identifier; then invoke it from an event action. The existing generic combat and pathfinding code handles the rest. New enemy behaviours require extending realm.gd.

### New interaction

Add an object in interactions.json with id, position [x,y,z], label, action "event", event (e.g. "object"), and optional requires flag. The engine triggers context target = object id. Add a matching event rule. Existing lid and flush have special actions.

### New code

In rituals.json add a sequence of S (short) and L (long) flush tokens, optional seated constraint, requires flag, and event name. New events can transport to a new realm, give rewards, or turn the bathroom into an entirely different social system.

### Design rule

Every escalation should initially look like a new cleaning tool or quality criterion. The player notices something impossible before the script labels it impossible.
