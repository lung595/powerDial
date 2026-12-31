#!/usr/bin/env python3
# The menu on the real desktop, worked by a virtual keyboard and a virtual pointer, in dry run
# only: what a full hold, an early release, an instant action, Escape and a click away really
# do. Each case prints the menu's own log (`dms ipc call powerDial status`) and passes or fails.
#
# It refuses to start unless the plugin's "Dry run" setting is on, and presses nothing unless
# the menu is open: no key ever reaches an app, no action ever runs.
# Needs niri and write access to /dev/uinput. Run: python3 -I tests/live.py
import fcntl, json, math, os, struct, subprocess, sys, time

EV_SYN, EV_KEY, EV_ABS = 0, 1, 3
BTN_LEFT = 0x110
UI_SET_EVBIT, UI_SET_KEYBIT, UI_SET_ABSBIT = 0x40045564, 0x40045565, 0x40045567
UI_ABS_SETUP, UI_DEV_SETUP, UI_DEV_CREATE = 0x401c5504, 0x405c5503, 0x5501
SPAN = 65535
# The keys where QWERTY and QWERTZ have them: none of the shell's shortcuts is Y or Z
KEYS = {"ESC": 1, "TAB": 15, "ENTER": 28, "UP": 103, "DOWN": 108}
for row, first in (("QWERTYUIOP", 16), ("ASDFGHJKL", 30), ("ZXCVBNM", 44), ("1234567890", 2)):
    KEYS.update({letter: first + i for i, letter in enumerate(row)})


def device(name, product, keys, absolute=False):
    fd = os.open("/dev/uinput", os.O_WRONLY)
    fcntl.ioctl(fd, UI_SET_EVBIT, EV_KEY)
    for key in keys:
        fcntl.ioctl(fd, UI_SET_KEYBIT, key)
    if absolute:
        # A left button and no BTN_TOUCH: an absolute pointer, not a touchscreen
        fcntl.ioctl(fd, UI_SET_EVBIT, EV_ABS)
        for axis in (0, 1):
            fcntl.ioctl(fd, UI_SET_ABSBIT, axis)
            fcntl.ioctl(fd, UI_ABS_SETUP, struct.pack("H2x6i", axis, 0, 0, SPAN, 0, 0, 0))
    fcntl.ioctl(fd, UI_DEV_SETUP, struct.pack("HHHH80sI", 0x06, 0x1d6b, product, 1, name, 0))
    fcntl.ioctl(fd, UI_DEV_CREATE)
    return fd


def emit(fd, kind, code, value):
    os.write(fd, struct.pack("llHHi", 0, 0, kind, code, value))
    os.write(fd, struct.pack("llHHi", 0, 0, EV_SYN, 0, 0))


def call(*words):
    return subprocess.run(["dms", "ipc", "call", "powerDial", *words], capture_output=True, text=True).stdout.strip()


def status():
    return json.loads(call("status"))


def niri(*words):
    return json.loads(subprocess.run(["niri", "msg", "-j", *words], capture_output=True, text=True).stdout)


first = status()
if not first["dryRun"]:
    sys.exit("Dry run is off: turn it on in the plugin's settings first. Nothing was pressed.")
HOLD = first["holdMs"] / 1000
ACTIONS = first["actions"]
by_id = {a["id"]: a for a in ACTIONS}

outputs = niri("outputs")
screen = outputs[niri("focused-output")["name"]]["logical"]
wide = max(o["logical"]["x"] + o["logical"]["width"] for o in outputs.values())
tall = max(o["logical"]["y"] + o["logical"]["height"] for o in outputs.values())
# The menu's own geometry (ui/Menu.qml): design units, the dial's centre, the tiles' middle
unit = min(screen["width"] / 1920, screen["height"] / 1200)
centre = (30 * unit, screen["height"] - 30 * unit)

keyboard = device(b"powerDial test keyboard", 0x5d, KEYS.values())
pointer = device(b"powerDial test pointer", 0x5e, [BTN_LEFT], absolute=True)
time.sleep(0.8)


def move(x, y):
    """The pointer to a point of the focused screen, in its logical pixels"""
    os.write(pointer, struct.pack("llHHi", 0, 0, EV_ABS, 0, round((screen["x"] + x) / wide * SPAN)))
    emit(pointer, EV_ABS, 1, round((screen["y"] + y) / tall * SPAN))
    time.sleep(0.06)


def tile(action):
    a = math.radians(by_id[action]["angle"])
    return centre[0] + 310 * unit * math.cos(a), centre[1] - 310 * unit * math.sin(a)


def onto(action):
    # By way of the hub: the pointer has to really move before it chooses
    move(centre[0] + 20 * unit, centre[1] - 20 * unit)
    move(*tile(action))


def must_be_open():
    s = status()
    if not (s["open"] and s["dryRun"]):
        raise RuntimeError("the menu is not open in dry run: nothing pressed")


def down(key):
    must_be_open()
    emit(keyboard, EV_KEY, KEYS[key], 1)


def up(key):
    emit(keyboard, EV_KEY, KEYS[key], 0)


def tap(key):
    down(key)
    time.sleep(0.04)
    up(key)


def button(pressed):
    if pressed:
        must_be_open()
    emit(pointer, EV_KEY, BTN_LEFT, 1 if pressed else 0)


def closed():
    """Close the menu if a case left it open, and wait for its window to go"""
    for _ in range(40):
        s = status()
        if not s["open"] and not s["loaded"]:
            return
        if s["open"]:
            call("close")
        time.sleep(0.1)
    raise RuntimeError("the menu's window never went away")


def opened():
    closed()
    call("open")
    time.sleep(0.6)
    return time.time() * 1000


FULL = HOLD + 0.2
EARLY = max(0.03, HOLD * 0.35)
failed = 0


def check(name, since, expect, still_open):
    """`expect`: what the log must hold since the case began, "what action by" each, in order"""
    global failed
    time.sleep(0.25)
    s = status()
    log = ["%s %s %s" % (e["what"], e["action"], e["by"]) for e in s["recent"] if e["t"] >= since and e["what"] != "open"]
    log = [" ".join(line.split()) for line in log]
    times = [e["t"] for e in s["recent"] if e["t"] >= since and e["what"] in ("hold", "dry-run")]
    took = " (%d ms from press to action)" % (times[-1] - times[0]) if len(times) == 2 and "hold" in log[0] else ""
    ok = log == expect and s["open"] == still_open and not any(line.startswith("run ") for line in log)
    failed += not ok
    print("%s %s\n      log: %s%s\n      menu %s" % ("PASS" if ok else "FAIL", name, " | ".join(log) or "(nothing)", took, "open" if s["open"] else "closed"))
    if not ok:
        print("      expected: %s, menu %s" % (" | ".join(expect) or "(nothing)", "open" if still_open else "closed"))


try:
    held = next(a["id"] for a in ACTIONS if a["id"] in ("poweroff", "reboot", "logout"))
    key = by_id[held]["key"]

    t = opened()
    down(key); time.sleep(FULL)
    check("keyboard: %s held to the end runs %s once" % (key, held), t, ["hold %s key" % held, "close", "dry-run %s key" % held], False)
    up(key)

    t = opened()
    down(key); time.sleep(EARLY); up(key)
    check("keyboard: %s released after %d ms runs nothing" % (key, EARLY * 1000), t, ["hold %s key" % held, "cancel %s key" % held], True)
    t = time.time() * 1000
    tap("ESC")
    check("keyboard: Escape closes", t, ["close key"], False)

    for instant in ("lock", "restart"):
        if instant in by_id and by_id[instant]["key"]:
            t = opened()
            tap(by_id[instant]["key"])
            check("keyboard: %s runs %s at once" % (by_id[instant]["key"], instant), t, ["close", "dry-run %s key" % instant], False)

    top = ACTIONS[0]["id"]
    t = opened()
    tap("DOWN"); down("ENTER"); time.sleep(FULL)
    check("keyboard: Down then Enter held runs the first action, %s" % top, t, ["hold %s key" % top, "close", "dry-run %s key" % top], False)
    up("ENTER")

    t = opened()
    down("ENTER"); time.sleep(FULL); up("ENTER")
    check("keyboard: Enter held with nothing selected runs nothing", t, [], True)

    for sleep in ("hibernate", "suspend"):
        if sleep in by_id and by_id[sleep]["key"]:
            t = opened()
            down(by_id[sleep]["key"]); time.sleep(FULL)
            check("keyboard: %s held to the end waits for the release" % sleep, t, ["hold %s key" % sleep, "wait %s key" % sleep], True)
            up(by_id[sleep]["key"])
            check("keyboard: then the release runs %s once" % sleep, t, ["hold %s key" % sleep, "wait %s key" % sleep, "close", "dry-run %s key" % sleep], False)
            break

    t = opened()
    onto(held); button(True); time.sleep(FULL)
    check("mouse: a click held to the end on %s runs it once" % held, t, ["hold %s mouse" % held, "close", "dry-run %s mouse" % held], False)
    button(False)

    t = opened()
    onto(held); button(True); time.sleep(EARLY); button(False)
    check("mouse: a click of %d ms on %s runs nothing" % (EARLY * 1000, held), t, ["hold %s mouse" % held, "cancel %s mouse" % held], True)

    for instant in ("lock", "restart"):
        if instant in by_id:
            t = opened()
            onto(instant); button(True); time.sleep(0.04); button(False)
            check("mouse: a click on %s runs it at once" % instant, t, ["close", "dry-run %s mouse" % instant], False)

    t = opened()
    onto(held); move(screen["width"] * 0.5, screen["height"] * 0.3); button(True); time.sleep(FULL); button(False)
    check("mouse: a click held far from the dial closes and runs nothing", t, ["close mouse"], False)

    closed()
    move(*tile(held))
    t = opened()
    down("ENTER"); time.sleep(FULL); up("ENTER")
    check("pointer already on %s at the opening selects nothing" % held, t, [], True)
finally:
    for code in KEYS.values():
        emit(keyboard, EV_KEY, code, 0)
    emit(pointer, EV_KEY, BTN_LEFT, 0)
    closed()

print("\n%s" % ("all passed" if not failed else "%d failed" % failed))
sys.exit(1 if failed else 0)
