# Kombat 2.5D (`v1.2.0`)

A Mortal Kombat–inspired **2.5D fighting game** built with **Godot 4.5.1-stable** (`GL Compatibility` / OpenGL ES 3), engineered for **locked 60 FPS** on the **Samsung Galaxy Tab S6 Lite** (`2000x1200` landscape).

## Features

- **Performance-Tuned Rendering**: `gl_compatibility`, `scaling_3d/scale=0.55`, zero heavy shaders or `GPUParticles3D`, pre-pooled impact sparks & projectiles, and crisp native `2000x1200` vector UI.
- **2.5D Combat Core (`scripts/combat/`)**: Fixed 60 Hz state machine, frame data (`MoveData` / `MoveLibrary`), 7-frame input buffer, `Rect2` X/Y hitboxes/hurtboxes, corner-safe pushboxes, cross-up auto-facing, hitstop, blocking/chip damage, combos, double-tap dashes, **`SP1`** projectile fireball, **`SP2`** advancing rush strike, **`0–100%` Super Meter**, **`SUPER`** (`Fatal X-Strike`), and match-point **`FINISH HIM!`** window.
- **Tablet-First Controls & HUD**: Independent per-finger multitouch D-pad (with double-tap dash) + `LP`/`HP`/`LK`/`HK`/`BLOCK`/`SP1`/`SP2`/`SUPER`, safe-area padding against Android gesture bars, auto-fade on keyboard input, MK-style health bars with delayed damage trails, round pips, combo counters, Title Screen (`Play vs CPU` / `2P / Training`), and instant `REMATCH`.
- **Procedural Audio (`scripts/audio_manager.gd`)**: Zero-asset 16-bit PCM synthesized SFX (whooshes, hits, blocks, dashes, fireballs, Super, gong, `FINISH HIM!`, K.O., UI clicks).
- **Android Lifecycle & Persistent Settings**: Auto-pause on app background/focus loss, Android Back button navigation, and persistent `user://settings.cfg` (`SFX Volume`, `Touch Opacity`, `Touch Scale`, `FPS Overlay`).
- **Package Identity**: `com.goatedmax.kombat25d` (`Kombat 2.5D`), custom icon (`icon.svg`), dark boot splash.

## Controls

| Action | Touch (Tablet) | Keyboard (Desktop) |
| :--- | :--- | :--- |
| Move / Crouch / Jump | Left 8-way D-pad | `WASD` or Arrow keys |
| Dash Forward / Back | Double-tap Left/Right on D-pad | Double-tap `A`/`D` or `Left`/`Right` |
| Light / Heavy Punch | `LP` / `HP` | `J` / `K` |
| Light / Heavy Kick | `LK` / `HK` | `L` / `U` |
| Specials / Super | `SP1` / `SP2` / `SUPER` (at 100%) | `I` / `O` / `P` or `Enter` |
| Block | Hold `BLOCK` (or walk back for high/mid) | `Space` |

---

## Swapping in Mixamo `.glb` Fighter Models

Both fighters use a plug-and-play adapter (`scripts/fighter_animator.gd`) mounted on **`ModelRoot`** inside `scenes/fighter_rig.tscn`. When no `.glb` is assigned, the game cleanly falls back to the articulated procedural mannequin.

1. Export a rigged character from **Mixamo** (T-pose, `.fbx` / `.glb` with skin) and bundle your combat animations (`idle`, `walk`, `crouch`, `jump`, `lp`, `hp`, `lk`, `hk`, `sp1`, `sp2`, `super`, `block`, `hitstun`, `ko`, `victory`) into a single multi-clip `.glb` (for example in Blender NLA editor → *glTF 2.0 Export*).
2. Drop the `.glb` file into **`assets/models/`** (e.g., `assets/models/fighter_frost.glb`).
3. In Godot's **Import** dock, select the `.glb`, open **Advanced → Skeleton3D**, and set **Retarget → Bone Map** to a new **`SkeletonProfileHumanoid`** resource if retargeting shared clips. Click **Reimport**.
4. Select `Fighters/Player1/FighterRig` (or `Player2/FighterRig`) in `scenes/main.tscn`, and set **Model Glb Path** to `res://assets/models/fighter_frost.glb` (or instance the `.glb` directly as a child of `ModelRoot`).
5. Run the game—`FighterAnimator` automatically detects the `Skeleton3D` + `AnimationPlayer`, hides the placeholder `SkeletonProxy`, and smoothly cross-fades combat states to matching clip names (case-insensitive, supports common aliases like `jab`, `cross`, `roundhouse`, `guard`, `death`, `win`).

---

## Building the Android APK (GitHub Actions)

Every push to `main` (or manual **Run workflow** trigger) runs `.github/workflows/build-android.yml` on Godot **4.5.1-stable** with JDK 17 and Android SDK/NDK 35/r28b:

```bash
git add .
git commit -m "Update Kombat 2.5D"
git push
```

Download **`kombat-25d-android-debug-apk`** from **Actions → Artifacts**, extract `kombat-25d-debug.apk` (with ZArchiver on Android or `unzip`), and install on your Galaxy Tab S6 Lite.
