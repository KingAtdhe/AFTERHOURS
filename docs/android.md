# Android debug package

The Android preset targets ARMv7 and ARM64, landscape, package `org.afterhours.world`, version 0.3.0, with internet access for the multiplayer client. The Godot template declares minimum Android API 24 and target API 36. Hardware compatibility needs device testing.

## Rebuild on Linux

1. Install Godot 4.8 stable and its matching export templates using the editor's template manager.
2. Install OpenJDK 21, the Android SDK command-line tools under `cmdline-tools/latest`, Platform Tools, Android Platform 36 and Build Tools 36.1.0. With Android Studio these packages are in SDK Manager. This preset uses the standard APK template without a Gradle rebuild.
3. In Godot Editor Settings under Export → Android set the Java SDK path, Android SDK path and a local Android debug keystore. Keep the keystore and credentials outside the repository.
4. From the repository root, with ANDROID_HOME set to the local SDK directory, run the commands below.

```bash
mkdir -p build
godot --headless --path client --import
godot --headless --path client --export-debug Android "$PWD/build/AFTERHOURS.apk"
"$ANDROID_HOME/build-tools/36.1.0/apksigner" verify --verbose build/AFTERHOURS.apk
"$ANDROID_HOME/build-tools/36.1.0/aapt2" dump badging build/AFTERHOURS.apk
```

## Device acceptance

Use a dedicated test device authorized for USB debugging. Run `adb install -r build/AFTERHOURS.apk` and launch AFTERHOURS. An existing installation signed by another debug key cannot be updated in place. Preserve saved game data before removing any installation.

Check launch in landscape, HUD edges with display cutouts, simultaneous movement and camera controls, system back, suspend/resume, saved progress after restart and network interruption. Measure sustained frame times on physical devices in each quality mode. The 30 FPS target allows 33.3 ms per frame and 60 FPS allows 16.7 ms. Verify thermal stability during extended play.

The debug build uses development signing. Store publication requires separate release signing, a production service environment and physical device validation. The standard template can produce a missing optional themed launcher icon warning in aapt2. Verify adaptive and monochrome launcher icons before release.
