# Фаза 2

Игровая сцена Фазы 2 подключена в Battle_Phase2.tscn. Автоматические проверки определены в .github/workflows/phase2-godot-check.yml.

Android export workflow now installs platform-tools, Android 33 and Build Tools 33.0.2 and writes Java/SDK paths into Godot editor settings before export.

Android CI toolchain was expanded: SDK platform 34, Build Tools 34.0.0, NDK 23.2.8568313 and CMake 3.10.2 are now installed and verified before export. The workflow fails early with a clear message if sdkmanager or any required component is missing.

CI correction: Android SDK Manager does not provide cmake;3.10.2 on this runner. Switched to the available cmake;3.22.1 package and matching directory verification.

Final CI adjustment: removed the unnecessary CMake installation/check. Godot 4.3 Android export uses the configured JDK, Android platform/build-tools and NDK; CMake was the package lookup blocker, not a required component of this export preset.
