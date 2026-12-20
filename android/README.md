# AFTERHOURS 0.2.0 Android debug build

These nine files contain the complete APK in byte order. From this directory on Linux run

```sh
cat part-0[0-8] > AFTERHOURS-0.2.0.apk
echo 'c8a37b74747f72eb68954aea075cfa8e5fd7549e3e0a75018c47823db9f8d280  AFTERHOURS-0.2.0.apk' | sha256sum -c -
```
