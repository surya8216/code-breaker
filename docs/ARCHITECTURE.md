# CODE BREAKER — Architecture Notes

## 1. Core Architectural Principle
Every mission is defined once in data (`godot/missions/*.json`) and rendered across thin presentation layers:
- **Beginner Mode (Offline):** `BlockRunner` executes block sequences deterministically on-device and drives 3D world animations step-by-step.
- **Learning Mode (Milestone 2+):** Fill-in-the-blank & line-ordering checked offline on-device.
- **Developer Mode (Milestone 2+):** Real Python submitted via Firebase Auth to a Firebase Cloud Function (`submitDeveloperCode`), which loads `hiddenTests/{missionId}` privately and calls an isolated external sandbox (Judge0 / Piston).

## 2. Orientation & Mobile Performance Strategy
- **Portrait Menus (`AppRoot.tscn`):** Splash, Dashboard, Progress Passport, and Settings fit one-thumb portrait use (`720x1280` base).
- **Landscape Gameplay (`FacilityRoom01.tscn`):** `GameState.set_landscape_mode()` switches orientation on mobile when entering Bay 01 so the left virtual joystick, right look pad, and side-by-side coding terminal have room.
- **Renderer:** `mobile` renderer with ETC2/ASTC VRAM compression, minimal dynamic shadows (enabled only on `High` graphics preset), and a lightweight `unshaded` spatial hologram shader.

## 3. Progress Passport Scoring Model
Implemented in `godot/scripts/autoload/game_state.gd`:
- First-try pass (0 failures, 0 hints): `+15`
- Pass after hints: `+8`
- Pass after 2+ failures: `+5` (1 failure without hints: `+8`)
- Failed run: `-2` (clamped at `0` minimum, `100` maximum)
- Levels: `0–24 Novice`, `25–59 Learning`, `60–84 Skilled`, `85–100 Mastered` (only when `evidence_count >= 3` unique missions).

## 4. Security Boundaries
- `firebase/hidden_tests/` stays outside `godot/` so hidden tests are never packaged in the APK.
- `firebase/firestore.rules` blocks all client reads/writes to `hiddenTests/*` and blocks client writes to `users/{uid}/rewards/*` and `users/{uid}/skills/*`.
- `GEMINI_API_KEY` and `PYTHON_RUNNER_API_KEY` live exclusively in Cloud Function runtime environment/secrets.
