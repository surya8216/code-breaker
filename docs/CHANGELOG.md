# Changelog

## [0.2.1-web-export] - 2026-12-23
### Changed
- **Godot 4.3 Web (HTML5) Export Preset & Renderer (`godot/export_presets.cfg`, `godot/project.godot`):** Added single-threaded `[preset.0]` (`platform="Web"`, `variant/thread_support=false`, `html/canvas_resize_policy=2`, `export_path="../build/web/index.html"`) for header-free GitHub Pages hosting; added `renderer/rendering_method.web="gl_compatibility"` and `textures/vram_compression/import_s3tc_bptc=true` for WebGL 2.0 browser compatibility. Preserved the Android preset as `[preset.1]`.
- **Browser Input & Platform Guards (`godot/scripts/ui/touch_look_pad.gd`, `godot/scripts/ui/virtual_joystick.gd`, `godot/scripts/autoload/game_state.gd`):** Filtered `InputEvent.DEVICE_ID_EMULATION` events to prevent duplicate camera/joystick deltas when `pointing/emulate_touch_from_mouse=true` on desktop browsers, and guarded mobile orientation/vibration calls with `not OS.has_feature("web")`.
- **CI Pipeline → GitHub Pages (`.github/workflows/godot-android-ci.yml`, `tests/verify_workspace.py`, `godot/README.md`):** Removed Android APK export, debug keystore generation, and APK artifact upload from CI; added `build-web` (template verification + `--export-release "Web"`) and `deploy-pages` (`actions/upload-pages-artifact@v3`, `actions/deploy-pages@v4`). Preserved headless GUT validation, backend Python runner, and Firebase files intact.

## [0.2.0-third-person-horror] - 2026-12-22
### Changed
- **Third-Person Player & Camera Rig (`godot/scenes/player/Player.tscn`, `godot/scripts/player/third_person_controller.gd`):** Replaced the first-person rig with an articulated sci-fi cadet character, `SpringArm3D` over-the-shoulder camera rig with collision avoidance, procedural idle/walk/sprint/crouch/interaction animations, shoulder `SpotLight3D` flashlight, footstep timing, and dual raycast + proximity interaction sensor (preserving `first_person_controller.gd`).
- **ORBIT-7 Research Facility & PBR Textures (`godot/assets/textures/*.png`, `godot/scenes/world/FacilityRoom01.tscn`):** Generated 11 seamless procedural PBR textures (floor/wall/concrete/crate albedo, normal, roughness + hazard trim), rebuilt Bay 01 (`20m x 16m x 5.2m`) with structural pillars, ceiling trusses, pipes, observation window corridor, dust particles, articulated Bot-01 with headlamp & dual arms, twin sliding airlock blast doors, `DataLogTerminal`, and `EmergencyBreaker`.
- **Psychological Horror & Cinematics (`godot/scripts/world/horror_director.gd`, `godot/shaders/horror_vignette.gdshader`, `godot/shaders/hologram_pulse.gdshader`):** Added ACES tonemapping, moody exponential fog, flickering fluorescent ballast lights, micro-power dips, corrupted hologram glitch shaders, screen-space vignette/grain with dynamic fear pulse, skippable intro & power-restoration cinematic camera sweeps, and full accessibility overrides (High Contrast / Reduced Motion).
- **Immersive Audio & Android HUD (`godot/audio/*.wav`, `godot/scripts/autoload/audio_manager.gd`, `godot/scenes/ui/HUD.tscn`, `godot/scripts/ui/hud.gd`):** Generated 9 new WAV assets (facility hum, horror tension score, footsteps, flicker buzz, horror stinger, robot servo, lockdown alarm, flashlight click) with looping ambience/music, 3D spatial `AudioStreamPlayer3D` SFX, Android Flashlight/Sprint/Crouch buttons, Skip Cinematic button, and Security Log popup. Preserved Mission 01, Bot-01 route logic, block drag-and-drop, Progress Passport scoring, and CI compatibility.

## [0.1.3-runtime-prep] - 2026-12-15
### Added
- **Portable Godot 4.3+ Guide (`godot/README.md`):** Added exact Godot 4.3+ import/launch steps, GUT `v9.4.0` setup instructions, and Android export templates + SDK/JDK 17 setup documentation.
- **CI Headless Validation & GUT Setup (`.github/workflows/godot-android-ci.yml`):** Added `validate-godot-headless` job fetching `bitwes/Gut` `v9.4.0`, running headless resource `--import`, headless `--quit` boot smoke check, and GUT tests before Android debug APK export.
- **Headless Scene Load Test (`godot/tests/test_mission_01_runner.gd`):** Added `test_primary_scenes_load_cleanly()` to verify `AppRoot.tscn`, `FacilityRoom01.tscn`, `Player.tscn`, and `MissionTerminalUI.tscn` load cleanly in Godot 4.3.

## [0.1.2-m1-stabilization] - 2026-12-15
### Fixed
- **Bot-01 Orientation & Shortest-Angle Turning (`godot/scripts/world/robot_unit.gd`):** Corrected `DIR_YAW` for east (`PI * 0.5`) and west (`-PI * 0.5`) to match the `+Z` front lamp, and updated turn tweens to use `wrapf(..., -PI, PI)` for shortest-angle interpolation.
- **Terminal Block Drag-and-Drop (`godot/scenes/ui/MissionTerminalUI.tscn`, `mission_terminal_ui.gd`, `draggable_block_button.gd`, `sequence_drop_zone.gd`):** Added touch-friendly drag-and-drop insertion and sequence reordering alongside tap-to-add and tap-to-remove.
- **High Contrast Accessibility Theme (`godot/scenes/main/AppRoot.tscn`, `app_root.gd`, `game_state.gd`, `facility_room_01.gd`):** Wired the `HighContrastCheck` settings toggle and dynamic high-contrast `Theme` across menus and Bay 01 UI overlays.
- **Progress Passport Scoring Precedence (`godot/scripts/autoload/game_state.gd`, `facility_room_01.gd`):** Fixed `2+ fails` precedence ahead of hints, tracked per-run attempt/hint counters via `begin_mission_run`, and prevented replay score farming/penalties.
- **Bay 01 Room Restart (`godot/scripts/world/facility_room_01.gd`, `first_person_controller.gd`):** Restored exact initial player transform and zeroed camera pitch/yaw on Pause → Restart.
- **Simulation vs. Real Execution Clarity (`server/pythonRunner/simulationAdapter.ts`, `src/App.tsx`):** Explicitly stated that dev simulation only performs sample token substring matching, never validates Python syntax or executes code, and never marks missions completed.

## [0.1.1-runner] - 2026-12-15
### Added
- **Python Runner Integration Foundation:** Express entrypoint (`server.ts`), `PythonRunnerAdapter` interfaces (`server/pythonRunner/types.ts`), server-side test registry (`testRegistry.ts`), isolated sandbox HTTP adapter (`sandboxAdapter.ts`), labeled dev simulation adapter (`simulationAdapter.ts`), Bearer session auth (`auth.ts`), in-memory rate limiter (`rateLimiter.ts`), and `POST /api/python/execute`.
- **Documentation & Tests:** Added `/docs/PYTHON_RUNNER_DEPLOYMENT.md`, interactive runner check UI in `/src/App.tsx`, and Node.js integration tests (`tests/python_runner.test.ts`).

## [0.1.0-m1] - 2026-12-15
### Added
- **Milestone 0 Foundation:** Godot 4.3 project configuration (`godot/project.godot`), Android export preset template (`godot/export_presets.cfg`), vector app icon, English localization table, hologram shader, GitHub Actions Android CI, and Firebase Firestore rules + Cloud Functions stubs.
- **Milestone 1 Vertical Slice:** Playable Bay 01 (`FacilityRoom01.tscn`) with first-person movement/look (`Player.tscn`), interactive `TerminalStation`, animated 3D grid `RobotUnit` (Bot-01), `DoorController` blast door, offline `BlockRunner`, Beginner block terminal UI, fast retry overlay, Progress Passport local save (`GameState`), accessibility settings, and 6 `.wav` audio assets.
- **Verification:** Added GUT unit tests (`godot/tests/test_mission_01_runner.gd`) and workspace/schema/rules integrity suite (`tests/verify_workspace.py`).
