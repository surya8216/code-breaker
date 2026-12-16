extends RefCounted
class_name BlockRunner
## Deterministic offline Beginner-Mode block interpreter and validator.
## Never exposes raw syntax errors to beginners; always returns plain-language step results.

const MAX_STEPS := 32

const DIR_VECTORS := {
	"north": Vector2i(0, -1),
	"east": Vector2i(1, 0),
	"south": Vector2i(0, 1),
	"west": Vector2i(-1, 0)
}

const LEFT_TURN := {
	"north": "west",
	"west": "south",
	"south": "east",
	"east": "north"
}

const RIGHT_TURN := {
	"north": "east",
	"east": "south",
	"south": "west",
	"west": "north"
}

static func execute_sequence(blocks: Array, mission: Dictionary) -> Dictionary:
	var grid: Dictionary = mission.get("grid", {})
	var width: int = int(grid.get("width", 5))
	var height: int = int(grid.get("height", 3))
	var start_arr: Array = grid.get("start", [0, 1])
	var switch_arr: Array = grid.get("switch_pos", [3, 1])
	var blocked_raw: Array = grid.get("blocked", [])

	var pos := Vector2i(int(start_arr[0]), int(start_arr[1]))
	var switch_pos := Vector2i(int(switch_arr[0]), int(switch_arr[1]))
	var facing: String = str(grid.get("start_dir", "east"))

	var blocked_set := {}
	for b in blocked_raw:
		if typeof(b) == TYPE_ARRAY and b.size() >= 2:
			blocked_set[Vector2i(int(b[0]), int(b[1]))] = true

	if blocks.is_empty():
		return {
			"passed": false,
			"reason_code": "empty_sequence",
			"plain_message": "Your program is empty. Add blocks from the left to move Bot-01.",
			"steps": [],
			"final_pos": pos,
			"final_dir": facing,
			"switch_pressed": false
		}

	if blocks.size() > MAX_STEPS:
		return {
			"passed": false,
			"reason_code": "step_limit_exceeded",
			"plain_message": "Program stopped safely: too many steps (limit %d)." % MAX_STEPS,
			"steps": [],
			"final_pos": pos,
			"final_dir": facing,
			"switch_pressed": false
		}

	var steps: Array = []
	var switch_pressed := false

	for i in range(blocks.size()):
		var cmd: String = str(blocks[i])
		var step_record := {
			"step_index": i,
			"block_id": cmd,
			"pos": pos,
			"dir": facing,
			"event": "ok",
			"message": ""
		}

		match cmd:
			"move_forward":
				var delta: Vector2i = DIR_VECTORS.get(facing, Vector2i(1, 0))
				var next_pos := pos + delta
				if next_pos.x < 0 or next_pos.x >= width or next_pos.y < 0 or next_pos.y >= height:
					step_record["event"] = "wall_hit"
					step_record["message"] = "Bot-01 bumped into the room wall at tile (%d, %d)." % [pos.x, pos.y]
					steps.append(step_record)
					return {
						"passed": false,
						"reason_code": "out_of_bounds",
						"plain_message": step_record["message"],
						"steps": steps,
						"final_pos": pos,
						"final_dir": facing,
						"switch_pressed": false
					}
				if blocked_set.has(next_pos):
					step_record["event"] = "obstacle_hit"
					step_record["message"] = "Bot-01 hit a crate barrier at tile (%d, %d)." % [next_pos.x, next_pos.y]
					steps.append(step_record)
					return {
						"passed": false,
						"reason_code": "blocked_tile",
						"plain_message": step_record["message"],
						"steps": steps,
						"final_pos": pos,
						"final_dir": facing,
						"switch_pressed": false
					}
				pos = next_pos
				step_record["pos"] = pos
				step_record["event"] = "moved"
				step_record["message"] = "Moved forward to tile (%d, %d)." % [pos.x, pos.y]

			"turn_left":
				facing = LEFT_TURN.get(facing, "east")
				step_record["dir"] = facing
				step_record["event"] = "turned"
				step_record["message"] = "Turned left to face %s." % facing

			"turn_right":
				facing = RIGHT_TURN.get(facing, "east")
				step_record["dir"] = facing
				step_record["event"] = "turned"
				step_record["message"] = "Turned right to face %s." % facing

			"press_switch":
				if pos == switch_pos:
					switch_pressed = true
					step_record["event"] = "switch_activated"
					step_record["message"] = "Bot-01 pressed the Floor Switch!"
				else:
					step_record["event"] = "switch_missed"
					step_record["message"] = "Bot-01 tried to press the switch at (%d, %d), but the switch is at (%d, %d)." % [pos.x, pos.y, switch_pos.x, switch_pos.y]
					steps.append(step_record)
					return {
						"passed": false,
						"reason_code": "wrong_switch_tile",
						"plain_message": step_record["message"],
						"steps": steps,
						"final_pos": pos,
						"final_dir": facing,
						"switch_pressed": false
					}

			_:
				step_record["event"] = "unknown_block"
				step_record["message"] = "Unrecognized block '%s' skipped." % cmd
				steps.append(step_record)
				return {
					"passed": false,
					"reason_code": "unknown_block",
					"plain_message": "Unknown command block: " + cmd,
					"steps": steps,
					"final_pos": pos,
					"final_dir": facing,
					"switch_pressed": false
				}

		steps.append(step_record)

	if pos == switch_pos and switch_pressed:
		return {
			"passed": true,
			"reason_code": "success",
			"plain_message": str(mission.get("success_feedback", "Switch activated!")),
			"steps": steps,
			"final_pos": pos,
			"final_dir": facing,
			"switch_pressed": true
		}

	if pos == switch_pos and not switch_pressed:
		return {
			"passed": false,
			"reason_code": "forgot_press",
			"plain_message": "Bot-01 reached the Floor Switch at (%d, %d), but forgot press_switch()!" % [pos.x, pos.y],
			"steps": steps,
			"final_pos": pos,
			"final_dir": facing,
			"switch_pressed": false
		}

	var dist := absi(switch_pos.x - pos.x) + absi(switch_pos.y - pos.y)
	return {
		"passed": false,
		"reason_code": "wrong_destination",
		"plain_message": "Bot-01 stopped at (%d, %d) — %d tile(s) away from the Floor Switch at (%d, %d)." % [pos.x, pos.y, dist, switch_pos.x, switch_pos.y],
		"steps": steps,
		"final_pos": pos,
		"final_dir": facing,
		"switch_pressed": false
	}
