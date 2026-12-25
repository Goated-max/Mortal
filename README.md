# Kombat 2.5D (Godot 4 Android Scaffold)

A clean Godot **4.5.1-stable** (`Mobile` renderer) 2.5D fighting game foundation tuned for the **Samsung Galaxy Tab S6 Lite** (`2000x1200` landscape, target 60 FPS across the Exynos 9611 / Snapdragon 720G / Exynos 1280 revisions).

## What Is Included (Step 1)

- Clean project layout: `scenes/`, `scripts/` (`scripts/core/`), `assets/shaders/`, `assets/models/`, `ui/`, and `android/`
- `project.godot` configured for:
  - Landscape (`sensor_landscape`), `2000x1200` viewport, `canvas_items` stretch, `expand` aspect
  - `mobile` renderer, FXAA enabled (`screen_space_aa=1`), MSAA off for TBDR efficiency, ETC2/ASTC texture compression enabled
  - Tuned directional & positional shadow maps (`1024` mobile overrides, 2-split directional shadows)
  - Multitouch input with `emulate_touch_from_mouse = true`
  - Fixed `60` Hz physics tick
- `scenes/main.tscn`: runnable 3D stage with 2 rim-lit capsule fighters facing each other, dark obsidian floor shader (`assets/shaders/stage_floor.gdshader`) paired with a baked `ReflectionProbe` (`UPDATE_ONCE`, zero `SCREEN_TEXTURE` copies), dramatic key + warm/cool rim lighting, ACES tonemapping, glow, and subtle ember braziers
- `ui/debug_overlay.tscn`: lightweight top-left FPS / frame-time / resolution / GPU readout
- `export_presets.cfg`: Android APK export (`arm64-v8a` + `armeabi-v7a`, immersive fullscreen, tablet sizes enabled)
- `.github/workflows/build-android.yml`: GitHub Actions CI building and uploading a downloadable debug `.apk`

> Note for the 2020 Tab S6 Lite (Exynos 9611 / Mali-G72 MP3): if future heavy VFX push frame times above 16.6 ms, lower `rendering/scaling_3d/scale` in `project.godot` from `1.0` to `0.85` (or `0.75`).

---

## Push to GitHub & Build Your First APK

1. Create an empty repository on GitHub (for example, `kombat-25d`, without adding a README or `.gitignore`).
2. From inside the project folder (`kombat-25d/`), initialize Git and push to `main`:

   ```bash
   git init -b main
   git add .
   git commit -m "Initial Godot 4.5.1 Android 2.5D fighting game scaffold"
   git remote add origin https://github.com/<YOUR_USERNAME>/<YOUR_REPO>.git
   git push -u origin main
   ```

3. Open the repository on GitHub and click the **Actions** tab.
4. Select the **Build Android Debug APK** workflow run triggered by your push (or click **Run workflow** to trigger it manually anytime).
5. Wait for the build to turn green (~3–6 min on first run; faster afterward thanks to caching).
6. Scroll to the **Artifacts** section at the bottom of the workflow run summary and download **`kombat-25d-android-debug-apk`**.
7. Extract the zip to get `kombat-25d-debug.apk`, transfer it to your Galaxy Tab S6 Lite (or install over USB with `adb install -r kombat-25d-debug.apk`), allow installing from unknown sources if prompted, and launch **Kombat 2.5D**.

### Optional: Persistent Debug Keystore Secrets

By default, the workflow generates a fresh temporary `debug.keystore` on every run. If you want subsequent builds to upgrade in place on your tablet without uninstalling first, add these repository secrets under **Settings → Secrets and variables → Actions**:

| Secret | Description |
| :--- | :--- |
| `ANDROID_DEBUG_KEYSTORE_BASE64` | Base64-encoded contents of your `debug.keystore` |
| `ANDROID_DEBUG_KEYSTORE_USER` | Key alias (defaults to `androiddebugkey`) |
| `ANDROID_DEBUG_KEYSTORE_PASSWORD` | Keystore/key password (defaults to `android`) |

*Tip:* Generate a reusable keystore locally and base64-encode it with:
```bash
keytool -genkeypair -keystore debug.keystore -alias androiddebugkey \
  -keyalg RSA -keysize 2048 -validity 10000 -storepass android -keypass android \
  -dname "CN=Android Debug,O=Android,C=US"
base64 -w 0 debug.keystore
```
Never commit `.keystore` or `.jks` files to Git (already excluded in `.gitignore`).
