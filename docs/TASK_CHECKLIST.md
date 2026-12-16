# CODE BREAKER — Task Checklist & Milestone Gates

## Milestone 0 — Project Foundation
- [x] Godot 4.3 folder hierarchy (`scenes`, `scripts`, `assets`, `missions`, `audio`, `shaders`, `tests`, `docs`)
- [x] `godot/project.godot` configured for Mobile renderer + portrait/landscape flow
- [x] `godot/export_presets.cfg` Android APK/AAB template (no committed secrets)
- [x] Localization table (`godot/assets/localization/en.json`) ready for `te`/`hi`
- [x] Firebase Firestore rules & Cloud Functions scaffolding (`firebase/`)
- [x] GitHub Actions Android CI workflow (`.github/workflows/godot-android-ci.yml`)

## Milestone 1 — Vertical Slice (Mission 1: `m01_robot_route`)
- [x] Portrait Splash -> Dashboard -> Bay 01 flow (< 3 taps)
- [x] First-person `CharacterBody3D` player controller with collision, virtual joystick, touch-drag look, and raycast Interact
- [x] Bay 01 3D room (`FacilityRoom01.tscn`) with Terminal, Bot-01, Obstacles, Floor Switch, Blast Door
- [x] Short skippable 3-line Briefing (`BriefingOverlay.tscn`)
- [x] Offline Beginner Block Terminal (`MissionTerminalUI.tscn`) + `BlockRunner`
- [x] Visible world consequence: Bot-01 steps 3 tiles, presses switch, Blast Door slides open
- [x] Fast 1-tap retry + Progress Passport local save (`user://code_breaker_save.json`)
- [x] Real `.wav` sound cues + accessibility subtitles, text size, color-blind-safe badges, graphics presets

## Milestone Gates Verification Status
- **Gate A** (Project opens and runs cleanly): *Pending Godot 4.3 Editor run on PC/CI (no Godot binary in AI Studio Build container)*
- **Gate B** (Player moves and looks in Bay 01): *Code/scene complete; pending Godot 4.3 runtime test*
- **Gate C** (Terminal interaction opens Mission 1): *Code/scene complete; pending Godot 4.3 runtime test*
- **Gate D** (Beginner solves Mission 1 offline & door opens): *Logic verified via `tests/verify_workspace.py`; 3D animation pending Godot runtime*
- **Gate E** (Progress saves and survives restart): *Code complete; pending Godot runtime persistence test*
- **Gate F** (5-mission build + learner playtest): *Milestone 2 — not started*
- **Gate G** (10-mission MVP + QA & security checks): *Milestone 3 — not started*
