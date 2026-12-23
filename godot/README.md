# CODE BREAKER — Godot 4.3+ Project & Web (HTML5) Build Guide

**THINK. CODE. BREAK THE SYSTEM.**  
Portable Godot 4.3+ project for **CODE BREAKER (Third-Person Sci-Fi Horror Vertical Slice — ORBIT-7 Bay 01)**.

- **Entry point:** `project.godot` (`config_version=5`, `gl_compatibility` / WebGL 2.0 override for Web exports, main scene `res://scenes/main/AppRoot.tscn`)
- **Required Engine:** **Godot 4.3 Standard (GDScript)** or newer 4.3.x release (4.3+ compatible; `.NET`/Mono edition is not required)
- **Primary Target Platform:** **Web (HTML5 / WebAssembly)** — single-threaded export (`variant/thread_support=false`) deployed to **GitHub Pages** so no COOP/COEP headers are required
- **Secondary Local Preset:** Android (`[preset.1]` preserved in `export_presets.cfg` for optional local builds; removed from GitHub Actions CI)

---

## 1. Importing & Running in Godot 4.3+ (Desktop Editor)

1. Extract this portable ZIP archive so `project.godot` sits inside the target folder (for example, `code_breaker_godot/project.godot`).
2. Launch **Godot 4.3+** Project Manager.
3. Click **Import**, browse to `project.godot`, and click **Import & Edit**.
4. Wait for Godot's initial resource import to finish (`assets/textures/*.png`, `audio/*.wav`, `shaders/*.gdshader`, `assets/icons/app_icon.svg`, and `scenes/*.tscn`).
5. Press **F5** (or click the Play button) to run `res://scenes/main/AppRoot.tscn`:
   - Tap **Play as Guest** -> **Enter Bay 01** (skippable intro cinematic sweeps Bay 01 into the third-person camera).
   - Move with **WASD** (or the on-screen virtual joystick), look with mouse drag (`pointing/emulate_touch_from_mouse=true`), **Shift** / **Sprint**, **C** / **Crouch**, **F** / **Light** (flashlight).
   - Explore the Security Log & Emergency Breaker, then walk to the glowing `TerminalStation`, press **E** (or tap **Use Terminal**), skip/read the briefing, add `move_forward()`, `move_forward()`, `move_forward()`, `press_switch()`, and tap **RUN CODE**.
   - Local saves persist to `user://code_breaker_save.json`.

---

## 2. Installing GUT & Running Headless Unit Tests

Unit tests live in `tests/test_mission_01_runner.gd` and require **GUT (Godot Unit Test) v9.4.0** (matching Godot 4.3.x) installed at `addons/gut/`.

### Option A — AssetLib (Inside Godot Editor)
1. Open the **AssetLib** tab in Godot 4.3.
2. Search for **GUT - Godot Unit Testing (Godot 4)** (version `9.4.0`).
3. Download and install only the `addons/gut/` folder into this project.
4. Enable **GUT** under **Project -> Project Settings -> Plugins** (optional for CLI).

### Option B — Command Line (macOS / Linux / CI)
From the folder containing `project.godot`:

```bash
curl -fsSL https://github.com/bitwes/Gut/archive/refs/tags/v9.4.0.tar.gz -o /tmp/gut.tar.gz
tar -xzf /tmp/gut.tar.gz -C /tmp
mkdir -p addons
cp -r /tmp/Gut-9.4.0/addons/gut addons/gut
rm -rf /tmp/gut.tar.gz /tmp/Gut-9.4.0

# Import assets & class_name cache, then execute GUT headlessly
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
```

On Windows PowerShell, extract `https://github.com/bitwes/Gut/archive/refs/tags/v9.4.0.zip` and copy `addons/gut` into this project folder, then run the same `godot --headless` commands.

---

## 3. Web (HTML5) Export & GitHub Pages Deployment

The primary build target is the **`Web` (`[preset.0]`)** export preset using **single-threaded WebAssembly** (`variant/thread_support=false`) and **`gl_compatibility` (WebGL 2.0)**.

### A. Automatic Deployment via GitHub Actions → GitHub Pages
1. In your GitHub repository (`surya8216/code-breaker`), open **Settings → Pages**.
2. Under **Build and deployment → Source**, select **GitHub Actions**.
3. Push changes to `main` (or trigger **Actions → Godot Headless Validation & GitHub Pages Web Deploy → Run workflow**).
4. Once `validate-godot-headless`, `build-web`, and `deploy-pages` succeed, the live website is served at:
   `https://surya8216.github.io/code-breaker/`

### B. Local Web Export (Godot 4.3+ Editor or CLI)
1. Install export templates via **Editor → Manage Export Templates…** (`4.3.stable`).
2. Select **Project → Export… → Web** (`export_path="../build/web/index.html"`).
3. Or run from the repository root:
   ```bash
   mkdir -p build/web
   godot --headless --path godot --import
   godot --headless --path godot --export-release "Web" ../build/web/index.html
   ```
4. Serve `build/web/` over HTTP (for example, `python3 -m http.server 8080 -d build/web`) and open `http://localhost:8080` in a WebGL 2.0 browser. Do not open `index.html` directly via `file://`.

---

## 4. Optional Local Android Export Templates & SDK Setup

Android export has been removed from CI, but `[preset.1]` (`Android`) remains preserved locally if needed later.

### A. Install Godot 4.3 Export Templates
1. Open Godot 4.3 → **Editor → Manage Export Templates…**.
2. Click **Download and Install** for your exact Godot version (e.g., `4.3.stable`).
3. Templates install to:
   - **Windows:** `%APPDATA%\Godot\export_templates\4.3.stable\`
   - **macOS:** `~/Library/Application Support/Godot/export_templates/4.3.stable/`
   - **Linux:** `~/.local/share/godot/export_templates/4.3.stable/`

### B. Install Java 17 & Android SDK (`minSdk 24` / `targetSdk 34`)
1. Install **OpenJDK 17** and ensure `JAVA_HOME` is set.
2. Install **Android Studio** (or Android Command-Line Tools) and use **SDK Manager** to install:
   - **Android SDK Platform 34** (Android 14)
   - **Android SDK Build-Tools 34.0.0** (or newer `34.x`)
   - **Android SDK Platform-Tools** (`adb`)
   - *(Optional, only if enabling Gradle custom builds)* **Android NDK** matching Godot 4.3 recommendations.
3. In Godot: **Editor → Editor Settings → Export → Android**:
   - **Android SDK Path:** path to your Android `Sdk` directory (containing `platform-tools/`, `platforms/`, `build-tools/`).
   - **Java SDK Path:** path to JDK 17.
   - **Debug Keystore:** generate or select a local `debug.keystore` (`androiddebugkey` / password `android`):
     ```bash
     keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android \
       -keystore ~/.android/debug.keystore -storepass android \
       -dname "CN=Android Debug,O=Android,C=US" -validity 9999
     ```

### C. Export Debug APK or Release AAB
1. Open **Project → Export…** and select the **Android** preset (`export_presets.cfg`, package `com.codebreaker.orbit7`).
2. **Debug APK (sideload testing):** Click **Export Project…**, save `code_breaker_debug.apk`, and install on a USB/wireless-debugging Android device via:
   ```bash
   adb install -r code_breaker_debug.apk
   ```
3. **Release AAB (Google Play):** Generate a private release `.keystore` outside the project directory, configure Release Keystore credentials in your local export dialog or CI secrets (never commit keystores or passwords), switch **Gradle Build → Export Format** to **Export AAB**, and export `.aab`.

---

## 5. Runtime Validation Checklist (Must Run in Godot 4.3 / Browser)

- [ ] Project imports cleanly with zero missing `res://` warnings (`AppRoot.tscn`, `FacilityRoom01.tscn`).
- [ ] GUT unit tests pass under `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`.
- [ ] Web (HTML5) export builds cleanly via `--export-release "Web" ../build/web/index.html` with `gl_compatibility` / WebGL 2.0.
- [ ] Audio unlocks cleanly after the first click/tap (`Play as Guest`) in Chrome/Firefox/Safari.
- [ ] Third-person movement (WASD + virtual joystick), mouse/touch look without double-sensitivity, and raycast/proximity Interact work in Bay 01.
- [ ] Terminal block drag-and-drop insertion/reordering and tap-to-add/remove both work.
- [ ] Bot-01 turns via shortest angle (`wrapf`), faces east (`+X`) toward the switch, and opens Blast Door 01.
- [ ] High Contrast UI toggle updates contrast across menus and Bay 01 overlays.
- [ ] Pause → Restart restores player spawn `(-4, 0, 4.2)` and resets camera pitch to `0.0`.
- [ ] Local save (`user://code_breaker_save.json` in browser IndexedDB) and Progress Passport scores persist across page reload.
