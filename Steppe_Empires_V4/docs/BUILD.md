# Сборка Степные Империи (Godot 4.3)

## Требования
- Godot 4.3.stable (GL Compatibility)
- Для Android: Android SDK + export templates 4.3, JDK 17
- Для Windows: export templates 4.3

## ПК (Windows)
1. Открыть `Steppe_Empires_V4/project.godot` в Godot 4.3
2. Project → Export → **Windows Desktop**
3. Export Project → `build/Steppe_Empires.exe`

CLI (если templates установлены):
```bash
godot --headless --path Steppe_Empires_V4 --export-release "Windows Desktop" build/Steppe_Empires.exe
```

## Android APK
1. Editor → Manage Export Templates → установить 4.3.stable
2. Export → **Android** (package `org.godotengine.steppeempires`)
3. Указать debug keystore или release keystore
4. Export → `build/Steppe_Empires.apk`

CLI:
```bash
godot --headless --path Steppe_Empires_V4 --export-debug "Android" build/Steppe_Empires.apk
```

## Проверки перед релизом
```bash
cd Steppe_Empires_V4
./tests/run_all_unit_tests.sh
godot --headless --path . --script tests/battle_regression_test.gd
godot --headless --path . --script tests/performance_300_units_test.gd
```

## Управление
- ПК: мышь, WASD/edge scroll, 1–9 группы
- Android: тап выбор, drag камера, кнопки приказов ≥48dp

Главная сцена: `scenes/MainMenu.tscn` → бой `scenes/Battle.tscn`.
