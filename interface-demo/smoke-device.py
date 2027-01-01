#!/usr/bin/env python3
"""Exercise the Android launcher activity, readings, navigation and persisted theme via adb."""
import re
import subprocess
import time
import xml.etree.ElementTree as ET

PKG = "io.sdvg.pocket.preview.lite"
COMPONENT = PKG + "/.PreviewActivity"

def adb(*args, timeout=30):
    return subprocess.run(["adb", *args], check=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, text=True, timeout=timeout).stdout

def tree():
    adb("shell", "uiautomator", "dump", "/sdcard/sdvg-window.xml")
    return ET.fromstring(adb("shell", "cat", "/sdcard/sdvg-window.xml"))

def on_screen(label):
    observed = []
    errors = []
    for attempt in range(12):
        try:
            root = tree()
            observed = [(n.get("package"), n.get("text"), n.get("content-desc")) for n in root.iter("node") if n.get("text") or n.get("content-desc")]
            hit = next((node for node in root.iter("node") if node.get("package")==PKG and node.get("text") == label), None)
            if hit is not None:
                return hit
            if attempt in (2, 5, 8):
                adb("shell", "input", "swipe", "540", "1840", "540", "840", "380")
        except (ET.ParseError, subprocess.CalledProcessError, subprocess.TimeoutExpired) as exc:
            errors.append(str(exc))
        time.sleep(0.7)
    print("Visible UI in disposable emulator:", observed[:24])
    print("Last UI-dump errors:", errors[-2:])
    print(adb("shell", "logcat", "-d", "-s", "AndroidRuntime:E")[-6000:])
    raise AssertionError(f"Screen control not found: {label}")

def tap(label):
    box = on_screen(label).get("bounds", "")
    coords = list(map(int, re.findall(r"\d+", box)))
    assert len(coords) == 4 and coords[0] < coords[2] and coords[1] < coords[3], box
    adb("shell", "input", "tap", str((coords[0] + coords[2]) // 2), str((coords[1] + coords[3]) // 2))

def launch():
    result = adb("shell", "am", "start", "-W", "-S", "-n", COMPONENT)
    assert "Status: ok" in result, result

launch()
tap("Подобрать настройки")
on_screen("Профили производительности")
on_screen("Выбрано: Авто")
tap("Выбрать сбалансированный")
on_screen("Выбрано: Сбалансированный")
on_screen("85% рендер • 45 FPS • 8 чанков обзора • 5 чанков симуляции")
tap("Выбрать лёгкий")
on_screen("Выбрано: Лёгкий")
on_screen("70% рендер • 30 FPS • 5 чанков обзора • 5 чанков симуляции")
tap("Скопировать настройки")
launch()
tap("Подобрать настройки")
on_screen("Выбрано: Лёгкий")
adb("shell", "input", "keyevent", "KEYCODE_BACK")
on_screen("Подобрать настройки")
tap("Проверить устройство")
on_screen("Проверка устройства")
for metric in ("Android", "Архитектура", "ОЗУ устройства", "Свободно во внутренней памяти", "OpenGL ES"):
    on_screen(metric)
values = [node.get("text", "") for node in tree().iter("node")]
assert any(re.search(r"\bAPI [0-9]+\b", value) for value in values), values
assert any("x86_64" in value or "arm64-v8a" in value for value in values), values
tap("Обновить показатели")
on_screen("Проверка устройства")
adb("shell", "input", "keyevent", "KEYCODE_BACK")
on_screen("Проверить устройство")
tap("Включить тёмную тему")
on_screen("Включить светлую тему")
adb("shell", "am", "force-stop", PKG)
launch()
on_screen("Включить светлую тему")
tap("Включить светлую тему")
on_screen("Включить тёмную тему")
print("Android activity smoke: launcher entry, device readings, refresh, Back, and theme persistence passed")

# Simple launch observations on this emulator; not comparative and not a performance assertion.
samples = []
for _ in range(3):
    result = adb("shell", "am", "start", "-S", "-W", "-n", COMPONENT)
    assert "Status: ok" in result, result
    match = re.search(r"^TotalTime:\s*(\d+)", result, re.M)
    if match is not None: samples.append(int(match.group(1)))
print("Emulated cold activity start samples (ms):", samples)
pss = adb("shell", "dumpsys", "meminfo", PKG)
print("Emulated UI memory:", next((line.strip() for line in pss.splitlines() if "TOTAL PSS:" in line), "not reported"))
