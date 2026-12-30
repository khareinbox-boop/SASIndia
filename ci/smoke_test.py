"""Starts the app on an emulator and checks the main screens. Never submits a form."""
import re, subprocess, sys, time
import xml.etree.ElementTree as ET

PKG = "org.sasindia.app"

def adb(*a):
    return subprocess.run(["adb", *a], capture_output=True, text=True).stdout

def nodes():
    for _ in range(4):
        adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
        try:
            return [(n.get("text") or n.get("content-desc") or "", n.get("bounds"))
                    for n in ET.fromstring(adb("shell", "cat", "/sdcard/ui.xml")).iter("node")]
        except ET.ParseError:
            time.sleep(1)
    return []

def report(kind, title, text):
    print(f"::{kind} title={title}::{text}"[:3500].replace("\n", " "), flush=True)

def expect(title, want, seconds):
    end, seen = time.time() + seconds, []
    while time.time() < end:
        seen = nodes()
        if any(want in t for t, _ in seen):
            report("notice", title, "PASS: " + " | ".join(t for t, _ in seen if t)[:900])
            return seen
        time.sleep(1)
    crash = adb("logcat", "-d", "-b", "crash")[-1500:]
    report("error", title, f"'{want}' not found. Seen: {[t for t, _ in seen if t]} Crash: {crash}")
    sys.exit(1)

def tap(seen, label):
    b = next(b for t, b in seen if t == label)
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", b))
    adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))

print(adb("install", "-r", sys.argv[1]))
# Slow the machine-speed race: the opening screen lasts 2.5 s, so try a few launches.
for _ in range(5):
    adb("shell", "am", "force-stop", PKG)
    adb("shell", "am", "start", "-n", PKG + "/.MainActivity")
    first = nodes()
    if any("litigation Organization" in t for t, _ in first):
        report("notice", "Opening screen", "PASS: " + " | ".join(t for t, _ in first if t))
        break
else:
    report("warning", "Opening screen", "Not captured in time")

home = expect("Home", "Report a case", 30)
if any(t == "Admin panel" for t, _ in home):
    report("error", "Home", "Staff section visible while signed out")
    sys.exit(1)
tap(home, "Login")
seen = expect("Login tab", "SAS Admin Login", 60)
tap(seen, "Report")
seen = expect("Report tab", "Animal Cruelty Case Registration", 60)
tap(seen, "Home")
expect("Back to home", "Track my case", 20)
if not adb("shell", "pidof", PKG).strip():
    report("error", "Crash", adb("logcat", "-d", "-b", "crash")[-1500:])
    sys.exit(1)
