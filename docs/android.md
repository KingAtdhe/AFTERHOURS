# Android

## What the package is

| Preset (`client/export_presets.cfg`) | For | Processors |
|---|---|---|
| Android | playtest APK | ARM64 and ARMv7 |
| Android test | `tests/android_steps` only: adds `client/probe` (feature `probe`) | x86_64 |
| Android store (AAB) | Play Console upload, later | ARM64 and ARMv7 |

Package `org.afterhours.world`, landscape in both directions, Android 7 (API 24) and newer, target API 36, permission INTERNET only: the game asks the player for nothing. `client/probe` never enters the player's APK; the preset excludes it.

### Size

Textures are ETC2, which Godot stores uncompressed. `tools/shrink_apk.py` deflates them, aligns the APK again and signs it; every file keeps its exact bytes. Sizes in MB:

| | 0.5.1 | with own characters and duets (0.6.0) |
|---|---:|---:|
| exported by Godot, both processors | 198 | 231 |
| after `shrink_apk.py` | 151 | 167 |
| the same with ARM64 only | about 122 | about 139 |

One APK with both processors stays the playtest default: people get one file that always fits. ARMv7 costs 28 MB and is needed only by phones from about 2016 and cheap ones sold later with 32 bit Android. On Google Play the AAB solves this by itself, because each phone downloads its own part.

### Rebuild on Linux

1. Install Godot 4.8 stable and its matching export templates using the editor's template manager.
2. Install OpenJDK 21, the Android SDK command-line tools under `cmdline-tools/latest`, Platform Tools, Android Platform 36 and Build Tools 36.1.0.
3. In Godot Editor Settings under Export → Android set the Java SDK path, Android SDK path and a local Android debug keystore. Keep keystores and passwords outside the repository.
4. From the repository root, with ANDROID_HOME set:

```bash
mkdir -p build
godot --headless --path client --import
godot --headless --path client --export-debug Android "$PWD/build/large.apk"
KEYSTORE_PASSWORD=android python3 tools/shrink_apk.py build/large.apk build/AFTERHOURS.apk \
  --build-tools "$ANDROID_HOME/build-tools/36.1.0" --keystore ~/.android/debug.keystore
```

### Signing and updates

Android installs an update only when it is signed with the same key as the installed app. A key made afresh in every build forces players to uninstall first, and uninstalling deletes their save. `.github/workflows/android-apk.yml` therefore uses the repository secret `ANDROID_DEBUG_KEYSTORE` (base64 of a debug keystore with the usual alias `androiddebugkey` and password `android`) when it exists. Without it each build has its own key, as before.

### Store bundle

The AAB needs Godot's Gradle template (`android_source.zip` from the export templates): `godot --headless --path client --install-android-build-template --export-release "Android store (AAB)" build/afterhours.aab` with the release key given in the environment (`GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER`, `_PASSWORD`). `client/android/` is generated and stays out of the repository.

## Playing it on a virtual phone

`.github/workflows/android-emulator.yml` runs for every push to `agent/android` and by hand. It builds the test preset, starts emulators with KVM and plays the course in `tests/android_steps/run.py`: the character creator with a typed name, menu, settings, first steps, stick and camera with one and two fingers, café shift, delivery, shop, wardrobe, emotes, dance challenge, conversation, a fist bump with a resident, sitting, five people in view at High, all districts, decorating by finger, photo, online page with the keyboard and a real room server, home button, screen off, rotation, back button, restart, an old save, a camera cutout and a twelve minute run that watches memory.

On your own emulator or phone (the test preset holds x86_64 only; tick your processor in it for a phone):

```bash
python3 tests/android_steps/run.py --apk build/test.apk --out out            # everything
python3 tests/android_steps/run.py --out out --only first_start,settings,home  # installed already
```

It removes an installed AFTERHOURS first when `--apk` is given, with its save. Results in `out/`: a picture per step, `report.json`, `summary.md`, `logcat.txt`, `errors.txt`, memory dumps. Exit code 1 means a failed step, a crash or an error line from Godot.

Every action is a touch or key sent by Android. The probe only answers what is on the screen and where; it never acts for the player, except that `scale` lowers the 3D resolution while walking, because the emulator draws in software. `edges` and `comeback` are extra steps for diagnosis and run only when named.

The emulator must draw through ANGLE (`-gpu swangle_indirect`). With the older `swiftshader_indirect` nearly the whole 3D picture is missing: that driver counts uniform blocks against the limit for loose uniforms and refuses Godot's shaders.

Results also go to the branch `agent/android-results` as small pictures, numbers and log excerpts: one commit, overwritten by every run.

A new step is a function with `@step` in `run.py`; `[steps: name,name]` in a commit message on the branch runs only those.

## What the game does on a phone

- `game/quality.gd`: low, medium and high; at the first start chosen from the graphics chip and memory, then corrected from measured frame rate. 30 or 60 frames are a separate choice. After 30 seconds without a touch the game runs at 30 frames, after three minutes the screen may turn off.
- `ui/safe.gd`: moves controls out of camera cutouts. It works for every control placed directly on a CanvasLayer; see the comment there for backgrounds and layers that follow the 3D picture.
- `ui/cover.gd`: loading picture for the start and for travelling; the place is drawn once behind it, so shaders compile and textures load there and not while walking.
- `game/phone.gd`: silent during calls, own music steps back when another app is already playing, Back in the menu leaves the game. It also stops drawing as soon as the window loses the focus.

## Known limit

Godot 4.8 can come back from the background with a black, frozen picture when a frame was being drawn while Android took the window away (`EGL_BAD_SURFACE` in the log). Leaving and returning once more repairs it. On the emulator, which needs half a second for a frame, this happened in 10 of 64 returns before the game stopped drawing on focus loss and in 1 of 48 after. Phones draw a frame in a fraction of that time, so it should be far rarer there; it needs a fix in the engine.

## Only a real phone can tell

Frame rate, heat and battery on real graphics chips, driver bugs of Adreno, Mali and PowerVR, sound latency, how the stick feels under a thumb, and maker-specific cutouts and gestures. The emulator proves the program, not the graphics speed.
