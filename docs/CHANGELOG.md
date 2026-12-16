# Changelog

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
