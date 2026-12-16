# CODE BREAKER

**THINK. CODE. BREAK THE SYSTEM.**  
First-person 3D educational puzzle adventure for **Android** built with **Godot 4.3 (GDScript)** and **Firebase**.  
Core promise: *Your code visibly changes the game world.*

---

## Current Milestone Status

- **Milestone 0 (Project Foundation):** Implemented in `/godot`, `/firebase`, `/docs`, `/.github/workflows`.
- **Milestone 1 (Vertical Slice — Mission 1: `m01_robot_route`):** Implemented as Godot 4.3 scenes, GDScript controllers, offline Beginner block runner, real `.wav` audio cues, localization tables, and GUT tests.
- **Environment Limitation Notice:** This project was initialized in Google AI Studio Build mode, which provides Node.js, Python 3, Git, and Firebase CLI, **without** a Godot 4 engine binary, Android SDK/NDK, or Android export templates. Runtime 3D playtesting, GUT execution, and APK/AAB packaging must be run locally in Godot 4.3+ on PC/Mac/Linux or via the included GitHub Actions CI workflow.

---

## Project Structure

```text
godot/
  project.godot                 # Godot 4.3 Mobile renderer config, autoloads, inputs
  export_presets.cfg            # Android debug APK / release AAB preset template
  assets/
    icons/app_icon.svg          # Vector app icon
    localization/en.json        # Externalized UI string table (ready for te/hi)
  audio/                        # Real WAV SFX (click, chime, robot step, error, door)
  missions/m01_robot_route.json # Data-driven Mission 1 definition (no hidden tests)
  scenes/
    main/AppRoot.tscn           # Portrait Splash -> Dashboard -> Passport -> Settings
    player/Player.tscn          # CharacterBody3D first-person controller + raycast
    ui/                         # HUD, Briefing, Block Terminal, Result, Pause
    world/FacilityRoom01.tscn   # Bay 01 3D vertical slice room
  scripts/
    autoload/                   # Localization, GameState (save/Passport), AudioManager
    missions/                   # MissionLoader, BlockRunner
    player/                     # FirstPersonController
    ui/                         # VirtualJoystick, TouchLookPad, UI screens
    world/                      # FacilityRoom01, TerminalStation, RobotUnit, DoorController
  shaders/hologram_pulse.gdshader
  tests/test_mission_01_runner.gd
firebase/
  firebase.json
  firestore.rules               # Day-one user isolation & server-only hiddenTests/rewards
  hidden_tests/                 # Server-only test cases (never bundled in APK)
  functions/                    # Cloud Functions for Developer Python runner + NOVA mentor
docs/
  ARCHITECTURE.md
  TASK_CHECKLIST.md
  CHANGELOG.md
tests/
  verify_workspace.py           # Cross-file integrity & schema verification (Python 3)
```

---

## Setup & Running Milestone 1 (Godot 4.3+)

1. Install **Godot 4.3 Standard (GDScript)** on Windows, macOS, or Linux.
2. Open Godot Project Manager -> **Import** -> select `godot/project.godot`.
3. Press **F5** (Run Project) to launch `AppRoot.tscn`:
   - Tap **Play as Guest** -> **Enter Bay 01** (2 taps to gameplay).
   - Move with **WASD** (desktop testing) or the **on-screen Virtual Joystick** (left) + **Touch Look** (right).
   - Walk to the glowing pedestal (`TerminalStation`) and press **E** or tap **Use Terminal**.
   - Skip or read the 3-line briefing, then add:
     `move_forward()`, `move_forward()`, `move_forward()`, `press_switch()`
   - Tap **RUN CODE**. Bot-01 steps 3 tiles onto the Floor Switch, presses it, and Blast Door 01 slides open.
   - Progress and Progress Passport scores persist to `user://code_breaker_save.json` across restarts.

---

## Running Tests

### 1. Workspace Integrity & Schema Checks (runs anywhere with Python 3)
```bash
python3 tests/verify_workspace.py
```

### 2. Godot Unit Tests (requires Godot 4.3+ with GUT addon in `godot/addons/gut/`)
```bash
godot4 --path godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
```

### 3. Python Runner Backend Foundation Tests (Node.js / Express)
```bash
node --test tests/python_runner.test.ts
```
See `/docs/PYTHON_RUNNER_DEPLOYMENT.md` for deploying and connecting an isolated Python sandbox (`PYTHON_RUNNER_URL`, `PYTHON_RUNNER_API_KEY`) to `POST /api/python/execute`.

---

## Exporting an Android Debug APK & Release AAB

### Local Godot Editor
1. In Godot 4.3: **Editor -> Manage Export Templates -> Download and Install**.
2. Install Android Studio / OpenJDK 17 + Android SDK (`min_sdk=24`, `target_sdk=34`) and set paths in **Editor -> Editor Settings -> Export -> Android**.
3. Open **Project -> Export -> Android**:
   - Update `package/unique_name` (e.g. `com.yourname.codebreaker`).
   - For debug testing on phones: **Export Project** -> save `build/code_breaker_debug.apk` -> install via `adb install build/code_breaker_debug.apk`.
   - For Google Play: generate a release keystore outside the repo, set **Export Format = AAB**, sign with your release keystore, and export `.aab`.

### Automated Cloud Build (GitHub Actions)
Push to GitHub and trigger `.github/workflows/godot-android-ci.yml` from your phone or desktop to produce a downloadable debug APK artifact.

---

## Firebase Backend Setup (Optional for Milestone 1, Required for Developer Mode & Cloud Sync)

1. Create a Firebase project and enable **Authentication** (Anonymous + Google), **Firestore**, **Cloud Functions**, and **Analytics/Crashlytics**.
2. Deploy Firestore rules:
   ```bash
   cd firebase && firebase deploy --only firestore:rules
   ```
3. Upload `firebase/hidden_tests/m01_robot_route.server.json` into Firestore collection `hiddenTests/m01_robot_route`.
4. Configure secrets for Cloud Functions (`GEMINI_API_KEY`, `PYTHON_RUNNER_URL`, `PYTHON_RUNNER_API_KEY`, `NOVA_MENTOR_ENABLED`) and deploy functions:
   ```bash
   cd firebase/functions && npm install && npm run build
   firebase deploy --only functions
   ```
   Never commit API keys, runner secrets, or Android keystores to Git.
