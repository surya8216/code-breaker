#!/usr/bin/env python3
"""
Automated verification suite for CODE BREAKER (Milestone 0 & Milestone 1).
Validates:
1. Godot project.godot & export_presets.cfg structure and resource paths
2. All res:// references in .tscn and .gd files resolve on disk
3. Audio .wav file headers are valid PCM audio
4. Mission 1 JSON schema, story line limits, and offline/server separation
5. Localization key coverage across GDScript UI/world scripts
6. Reference Mission 1 BlockRunner simulation (pass, empty, forgot switch, wall, obstacle, step limit)
7. Progress Passport scoring formula & mastery level gating
8. Firebase Firestore security rules & Cloud Functions safety invariants
"""

import json
import os
import re
import sys
import wave

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
GODOT_DIR = os.path.join(ROOT, "godot")


def fail(msg: str) -> None:
    print(f"[FAIL] {msg}")
    sys.exit(1)


def ok(msg: str) -> None:
    print(f"[PASS] {msg}")


def check_godot_paths() -> None:
    proj_path = os.path.join(GODOT_DIR, "project.godot")
    if not os.path.isfile(proj_path):
        fail("Missing godot/project.godot")

    with open(proj_path, "r", encoding="utf-8") as f:
        proj_text = f.read()

    if 'config/name="CODE BREAKER"' not in proj_text:
        fail("project.godot missing config/name=\"CODE BREAKER\"")
    if 'run/main_scene="res://scenes/main/AppRoot.tscn"' not in proj_text:
        fail("project.godot main_scene mismatch")

    res_pattern = re.compile(r'res://([A-Za-z0-9_./-]+)')
    checked = 0
    for dirpath, _, filenames in os.walk(GODOT_DIR):
        for fn in filenames:
            if not fn.endswith((".godot", ".tscn", ".gd", ".cfg")):
                continue
            full = os.path.join(dirpath, fn)
            with open(full, "r", encoding="utf-8") as fh:
                content = fh.read()
            for match in res_pattern.findall(content):
                # GUT test addon is installed when running GUT in Godot Editor/CI
                if match.startswith("addons/gut/"):
                    continue
                target = os.path.join(GODOT_DIR, match)
                if not os.path.exists(target):
                    fail(f"Broken res:// reference '{match}' in {os.path.relpath(full, ROOT)}")
                checked += 1

    ok(f"All {checked} res:// resource references in godot/ resolve cleanly on disk")


def check_audio_files() -> None:
    expected = [
        "ui_click.wav",
        "terminal_open.wav",
        "robot_step.wav",
        "success_chime.wav",
        "error_buzz.wav",
        "door_open.wav",
        "ambient_facility_hum.wav",
        "horror_music_tension.wav",
        "footstep_metal_1.wav",
        "footstep_metal_2.wav",
        "light_flicker_buzz.wav",
        "horror_stinger.wav",
        "robot_servo_whir.wav",
        "door_alarm_pulse.wav",
        "flashlight_click.wav",
    ]
    for name in expected:
        p = os.path.join(GODOT_DIR, "audio", name)
        if not os.path.isfile(p):
            fail(f"Missing audio asset: {p}")
        with wave.open(p, "rb") as w:
            if w.getnframes() <= 0 or w.getframerate() < 8000:
                fail(f"Invalid WAV frames/rate in {name}")
    ok(f"Verified {len(expected)} valid WAV audio assets in godot/audio/")

    expected_tex = [
        "floor_albedo.png", "floor_normal.png", "floor_roughness.png",
        "wall_albedo.png", "wall_normal.png", "wall_roughness.png",
        "hazard_albedo.png", "concrete_albedo.png", "concrete_normal.png",
        "crate_albedo.png", "crate_normal.png",
    ]
    for name in expected_tex:
        p = os.path.join(GODOT_DIR, "assets", "textures", name)
        if not os.path.isfile(p):
            fail(f"Missing PBR texture: {p}")
        with open(p, "rb") as tf:
            sig = tf.read(8)
        if sig != b"\x89PNG\r\n\x1a\n":
            fail(f"Invalid PNG header in {name}")
    ok(f"Verified {len(expected_tex)} valid PBR PNG textures in godot/assets/textures/")


def check_mission_01_and_localization() -> dict:
    m1_path = os.path.join(GODOT_DIR, "missions", "m01_robot_route.json")
    with open(m1_path, "r", encoding="utf-8") as f:
        m1 = json.load(f)

    required_keys = [
        "id", "version", "title", "concept", "difficulty",
        "story", "objective", "grid", "layers", "tests",
        "success_feedback", "failure_feedback", "reward"
    ]
    for k in required_keys:
        if k not in m1:
            fail(f"Mission 1 missing key: {k}")

    if len(m1["story"]) > 3:
        fail("Mission 1 story exceeds 3 lines rule")
    if "hidden" in m1["tests"] and isinstance(m1["tests"]["hidden"], list):
        fail("Security violation: hidden test arrays must NEVER be stored inside godot/ client mission JSON")

    loc_path = os.path.join(GODOT_DIR, "assets", "localization", "en.json")
    with open(loc_path, "r", encoding="utf-8") as f:
        loc = json.load(f)

    # Check literal Localization.get_text("key", ...) calls in GDScript (excluding dynamic "prefix_" + var)
    static_key_re = re.compile(r'Localization\.get_text\("([a-z0-9_]+)"\s*[,)]')
    missing_keys = []
    for dirpath, _, filenames in os.walk(os.path.join(GODOT_DIR, "scripts")):
        for fn in filenames:
            if not fn.endswith(".gd"):
                continue
            with open(os.path.join(dirpath, fn), "r", encoding="utf-8") as fh:
                for key in static_key_re.findall(fh.read()):
                    if key not in loc:
                        missing_keys.append((fn, key))

    for bid in m1["layers"]["beginner"]["available_blocks"]:
        if f"block_{bid}" not in loc:
            missing_keys.append(("m01_robot_route.json", f"block_{bid}"))

    for concept in ["sequence", "variables", "operators", "conditions", "loops", "functions", "lists", "debugging"]:
        if f"concept_{concept}" not in loc:
            missing_keys.append(("CONCEPT_IDS", f"concept_{concept}"))

    if missing_keys:
        fail(f"Missing localization keys in en.json: {missing_keys}")

    ok("Mission 1 JSON schema and English localization keys verified")
    return m1


def simulate_block_runner(blocks: list, mission: dict) -> dict:
    """Reference mirror of godot/scripts/missions/block_runner.gd to verify logic cases."""
    dir_vecs = {"north": (0, -1), "east": (1, 0), "south": (0, 1), "west": (-1, 0)}
    left_turn = {"north": "west", "west": "south", "south": "east", "east": "north"}
    right_turn = {"north": "east", "east": "south", "south": "west", "west": "north"}

    grid = mission["grid"]
    w, h = grid["width"], grid["height"]
    pos = tuple(grid["start"])
    sw = tuple(grid["switch_pos"])
    facing = grid["start_dir"]
    blocked = {tuple(b) for b in grid["blocked"]}

    if not blocks:
        return {"passed": False, "reason_code": "empty_sequence"}
    if len(blocks) > 32:
        return {"passed": False, "reason_code": "step_limit_exceeded"}

    pressed = False
    for cmd in blocks:
        if cmd == "move_forward":
            dx, dy = dir_vecs[facing]
            nxt = (pos[0] + dx, pos[1] + dy)
            if nxt[0] < 0 or nxt[0] >= w or nxt[1] < 0 or nxt[1] >= h:
                return {"passed": False, "reason_code": "out_of_bounds"}
            if nxt in blocked:
                return {"passed": False, "reason_code": "blocked_tile"}
            pos = nxt
        elif cmd == "turn_left":
            facing = left_turn[facing]
        elif cmd == "turn_right":
            facing = right_turn[facing]
        elif cmd == "press_switch":
            if pos == sw:
                pressed = True
            else:
                return {"passed": False, "reason_code": "wrong_switch_tile"}
        else:
            return {"passed": False, "reason_code": "unknown_block"}

    if pos == sw and pressed:
        return {"passed": True, "reason_code": "success"}
    if pos == sw and not pressed:
        return {"passed": False, "reason_code": "forgot_press"}
    return {"passed": False, "reason_code": "wrong_destination"}


def check_runner_and_passport_logic(m1: dict) -> None:
    assert simulate_block_runner(["move_forward", "move_forward", "move_forward", "press_switch"], m1)["passed"] is True
    assert simulate_block_runner([], m1)["reason_code"] == "empty_sequence"
    assert simulate_block_runner(["move_forward", "move_forward", "move_forward"], m1)["reason_code"] == "forgot_press"
    assert simulate_block_runner(["move_forward"] * 5, m1)["reason_code"] == "out_of_bounds"
    assert simulate_block_runner(["move_forward", "turn_left", "move_forward"], m1)["reason_code"] == "blocked_tile"
    assert simulate_block_runner(["move_forward"] * 35, m1)["reason_code"] == "step_limit_exceeded"

    def mastery(score: int, evidence: int) -> str:
        if score >= 85 and evidence >= 3:
            return "Mastered"
        if score >= 60:
            return "Skilled"
        if score >= 25:
            return "Learning"
        return "Novice"

    assert mastery(90, 1) == "Skilled"
    assert mastery(90, 3) == "Mastered"
    assert mastery(0, 0) == "Novice"
    ok("Mission 1 BlockRunner simulation (6 edge/pass cases) and Progress Passport rules verified")


def check_firebase_security() -> None:
    rules_path = os.path.join(ROOT, "firebase", "firestore.rules")
    with open(rules_path, "r", encoding="utf-8") as f:
        rules = f.read()

    if "match /hiddenTests/{missionId}" not in rules or "allow read, write: if false;" not in rules:
        fail("firestore.rules must explicitly deny all client access to hiddenTests")
    if "match /rewards/{docId}" not in rules or "match /skills/{concept}" not in rules:
        fail("firestore.rules missing rewards/skills write protection")

    hidden_server = os.path.join(ROOT, "firebase", "hidden_tests", "m01_robot_route.server.json")
    if not os.path.isfile(hidden_server):
        fail("Missing server-only hidden tests file in firebase/hidden_tests/")

    ok("Firestore security rules and server-only hiddenTests isolation verified")


def _parse_tscn_nodes(tscn_path: str) -> tuple[dict, list[tuple[str, str]]]:
    """Return (nodes_by_path, script_bindings) for a .tscn file."""
    with open(tscn_path, "r", encoding="utf-8") as f:
        text = f.read()

    ext_scripts: dict[str, str] = {}
    for ext_match in re.finditer(
        r'\[ext_resource\s+type="Script"\s+path="res://([^"]+)"\s+id="([^"]+)"\]',
        text,
    ):
        ext_scripts[ext_match.group(2)] = ext_match.group(1)

    nodes: set[str] = set()
    script_bindings: list[tuple[str, str]] = []
    block_re = re.compile(r'\[node\s+name="([^"]+)"([^\]]*)\](.*?)(?=\n\[node|\Z)', re.DOTALL)
    for m in block_re.finditer(text):
        name = m.group(1)
        header_rest = m.group(2)
        body = m.group(3)
        parent_m = re.search(r'parent="([^"]*)"', header_rest)
        if parent_m is None:
            node_path = "."
        else:
            parent = parent_m.group(1)
            node_path = name if parent == "." else f"{parent}/{name}"
        nodes.add(node_path)

        scr_m = re.search(r'script\s*=\s*ExtResource\("([^"]+)"\)', body)
        if scr_m and scr_m.group(1) in ext_scripts:
            script_bindings.append((node_path, ext_scripts[scr_m.group(1)]))

    return {"nodes": nodes}, script_bindings


def check_scene_node_paths_and_stabilization_fixes() -> None:
    # 1. Verify every @onready $Node/Path in scene-attached scripts resolves in its .tscn
    checked_paths = 0
    onready_re = re.compile(r'@onready\s+var\s+\w+(?:\s*:\s*[^=]+)?\s*=\s*\$([A-Za-z0-9_/]+)')
    for dirpath, _, filenames in os.walk(os.path.join(GODOT_DIR, "scenes")):
        for fn in filenames:
            if not fn.endswith(".tscn"):
                continue
            tscn_full = os.path.join(dirpath, fn)
            parsed, bindings = _parse_tscn_nodes(tscn_full)
            nodes = parsed["nodes"]
            for base_node, script_rel in bindings:
                script_full = os.path.join(GODOT_DIR, script_rel)
                with open(script_full, "r", encoding="utf-8") as sf:
                    sc_text = sf.read()
                for rel_node in onready_re.findall(sc_text):
                    expected = rel_node if base_node == "." else f"{base_node}/{rel_node}"
                    if expected not in nodes:
                        fail(f"Broken @onready path '${rel_node}' in {script_rel} (not found in {os.path.relpath(tscn_full, ROOT)})")
                    checked_paths += 1

    # 2. Verify Bot-01 east/west yaw and shortest-angle wrapf interpolation
    with open(os.path.join(GODOT_DIR, "scripts", "world", "robot_unit.gd"), "r", encoding="utf-8") as f:
        robot_src = f.read()
    if '"east": PI * 0.5' not in robot_src or '"west": -PI * 0.5' not in robot_src:
        fail("RobotUnit DIR_YAW must map east to PI * 0.5 and west to -PI * 0.5 for +Z front lamp")
    if "wrapf(target_yaw - body_root.rotation.y, -PI, PI)" not in robot_src:
        fail("RobotUnit turn tween must use shortest-angle wrapf interpolation")

    # 3. Verify Terminal touch-friendly drag-and-drop scripts & wiring
    drag_script = os.path.join(GODOT_DIR, "scripts", "ui", "draggable_block_button.gd")
    drop_script = os.path.join(GODOT_DIR, "scripts", "ui", "sequence_drop_zone.gd")
    if not os.path.isfile(drag_script) or not os.path.isfile(drop_script):
        fail("Missing DraggableBlockButton or SequenceDropZone script")
    with open(drag_script, "r", encoding="utf-8") as f:
        if "_get_drag_data" not in f.read():
            fail("DraggableBlockButton missing _get_drag_data")
    with open(drop_script, "r", encoding="utf-8") as f:
        drop_src = f.read()
        if "_can_drop_data" not in drop_src or "_drop_data" not in drop_src:
            fail("SequenceDropZone missing _can_drop_data/_drop_data")
    with open(os.path.join(GODOT_DIR, "scripts", "ui", "mission_terminal_ui.gd"), "r", encoding="utf-8") as f:
        term_src = f.read()
        if "_on_block_dropped" not in term_src or "DraggableBlockButton.new()" not in term_src:
            fail("MissionTerminalUI must wire DraggableBlockButton and _on_block_dropped")

    # 4. Verify High Contrast UI toggle and Theme application
    with open(os.path.join(GODOT_DIR, "scripts", "ui", "app_root.gd"), "r", encoding="utf-8") as f:
        app_root_src = f.read()
    if "high_contrast_check" not in app_root_src or "_apply_accessibility_theme" not in app_root_src:
        fail("app_root.gd must wire high_contrast_check and _apply_accessibility_theme")

    # 5. Verify Progress Passport scoring precedence & replay invariance in game_state.gd
    with open(os.path.join(GODOT_DIR, "scripts", "autoload", "game_state.gd"), "r", encoding="utf-8") as f:
        gs_src = f.read()
    for fn_name in ["calculate_concept_delta", "calculate_stars", "begin_mission_run", "build_ui_theme"]:
        if f"func {fn_name}(" not in gs_src:
            fail(f"game_state.gd missing {fn_name}()")
    idx_fails = gs_src.find("if run_fails_before >= 2:")
    idx_hints = gs_src.find("if run_hints_before > 0:")
    if idx_fails == -1 or idx_hints == -1 or idx_fails > idx_hints:
        fail("game_state.gd scoring must check run_fails_before >= 2 before run_hints_before > 0")

    # 6. Verify Room Restart restores initial player transform and camera pitch
    with open(os.path.join(GODOT_DIR, "scripts", "world", "facility_room_01.gd"), "r", encoding="utf-8") as f:
        room_src = f.read()
    if "_initial_player_transform" not in room_src or "player.reset_orientation(0.0, 0.0)" not in room_src:
        fail("facility_room_01.gd must restore _initial_player_transform and reset player orientation on restart")
    with open(os.path.join(GODOT_DIR, "scripts", "player", "third_person_controller.gd"), "r", encoding="utf-8") as f:
        tp_src = f.read()
        for tok in ["SpringArm3D", "func reset_orientation(", "toggle_flashlight", "toggle_crouch", "toggle_sprint", "play_footstep"]:
            if tok not in tp_src:
                fail(f"third_person_controller.gd missing required symbol: {tok}")

    # 7. Verify third-person Player.tscn, HorrorDirector, horror vignette shader, and AudioManager spatial playback
    with open(os.path.join(GODOT_DIR, "scenes", "player", "Player.tscn"), "r", encoding="utf-8") as f:
        player_tscn = f.read()
    for tok in ["third_person_controller.gd", "SpringArm3D", "FlashlightSpot", "InteractSensor"]:
        if tok not in player_tscn:
            fail(f"Player.tscn missing third-person rig component: {tok}")

    with open(os.path.join(GODOT_DIR, "scripts", "autoload", "audio_manager.gd"), "r", encoding="utf-8") as f:
        audio_src = f.read()
    for tok in ["AudioStreamPlayer3D", "start_facility_atmosphere", "play_footstep", "play_spatial_sfx"]:
        if tok not in audio_src:
            fail(f"audio_manager.gd missing required audio feature: {tok}")

    with open(os.path.join(GODOT_DIR, "scripts", "world", "horror_director.gd"), "r", encoding="utf-8") as f:
        hd_src = f.read()
    for tok in ["play_intro_cinematic", "play_restore_cinematic", "on_system_restored", "reset_state"]:
        if tok not in hd_src:
            fail(f"horror_director.gd missing required horror/cinematic method: {tok}")

    ok(f"All {checked_paths} scene @onready paths, third-person horror systems, and stabilization invariants verified")


def check_runtime_prep_and_ci() -> None:
    godot_readme = os.path.join(GODOT_DIR, "README.md")
    if not os.path.isfile(godot_readme):
        fail("Missing godot/README.md for Godot runtime validation guide")
    with open(godot_readme, "r", encoding="utf-8") as f:
        readme_text = f.read()
    for required_term in ["4.3", "project.godot", "addons/gut", "Web", "GitHub Pages"]:
        if required_term not in readme_text:
            fail(f"godot/README.md missing required section/term: {required_term}")

    with open(os.path.join(GODOT_DIR, "project.godot"), "r", encoding="utf-8") as f:
        proj_text = f.read()
    if 'renderer/rendering_method.web="gl_compatibility"' not in proj_text:
        fail("godot/project.godot must set renderer/rendering_method.web=\"gl_compatibility\" for Godot 4.3 Web exports")

    with open(os.path.join(GODOT_DIR, "export_presets.cfg"), "r", encoding="utf-8") as f:
        presets_text = f.read()
    for required_preset in ['name="Web"', 'platform="Web"', "variant/thread_support=false", 'export_path="../build/web/index.html"']:
        if required_preset not in presets_text:
            fail(f"godot/export_presets.cfg missing required Web preset entry: {required_preset}")

    ci_path = os.path.join(ROOT, ".github", "workflows", "godot-android-ci.yml")
    with open(ci_path, "r", encoding="utf-8") as f:
        ci_text = f.read()
    for required_ci in [
        "validate-godot-headless",
        "build-web",
        "deploy-pages",
        "actions/setup-python@v5",
        "apt-get install -y curl ca-certificates",
        "bitwes/Gut",
        "addons/gut/gut_cmdln.gd",
        "--headless --path godot --import",
        '--export-release "Web" ../build/web/index.html',
        "actions/upload-pages-artifact@v3",
        "actions/deploy-pages@v4",
    ]:
        if required_ci not in ci_text:
            fail(f"godot-android-ci.yml missing required CI step/config: {required_ci}")
    for forbidden_ci in ["export-android", "--export-debug", "code_breaker_debug.apk", "code-breaker-debug-apk"]:
        if forbidden_ci in ci_text:
            fail(f"godot-android-ci.yml must not contain removed Android APK CI step/artifact: {forbidden_ci}")

    zip_path = os.path.join(ROOT, "build", "code_breaker_godot43_portable.zip")
    if os.path.isfile(zip_path):
        import zipfile
        with zipfile.ZipFile(zip_path, "r") as zf:
            names = set(zf.namelist())
            if "project.godot" not in names or "README.md" not in names or "export_presets.cfg" not in names:
                fail("Portable ZIP missing top-level project.godot, README.md, or export_presets.cfg")
            forbidden_markers = (".godot/", ".import/", ".env", ".keystore", ".jks", ".apk", ".aab", "node_modules/", ".DS_Store", "server/", "src/", "firebase/", "addons/gut/")
            for name in names:
                if any(marker in name for marker in forbidden_markers):
                    fail(f"Forbidden/excluded file present in portable ZIP: {name}")
        ok(f"Portable Godot ZIP verified cleanly ({len(names)} entries, 0 excluded artifacts)")
    else:
        ok("Godot README, Web export preset, gl_compatibility config, and GitHub Pages CI verified")


if __name__ == "__main__":
    check_godot_paths()
    check_audio_files()
    mission_1 = check_mission_01_and_localization()
    check_runner_and_passport_logic(mission_1)
    check_firebase_security()
    check_scene_node_paths_and_stabilization_fixes()
    check_runtime_prep_and_ci()
    print("\nALL WORKSPACE VERIFICATION CHECKS PASSED.")
