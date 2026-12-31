.pragma library

// The dial as numbers: where each action sits on the quarter circle, which one the pointer
// means, and what a press does. Angles are degrees, counterclockwise from the right, seen from
// the dial's centre; lengths are design units (ui/Menu.qml scales them to the screen).

// How far the first and the last action stay from the frame: more when the actions are few,
// and never under 10 degrees, where the top tile would reach over the rail
function pad(count) {
    return Math.max(10, 18 - 1.5 * count);
}

// One angle per action, the first on top
function angles(count) {
    if (count <= 0)
        return [];
    if (count === 1)
        return [45];
    var out = [];
    for (var i = 0; i < count; i++)
        out.push(90 - pad(count) - (90 - 2 * pad(count)) * i / (count - 1));
    return out;
}

// A tile's side: `most`, or what leaves `gap` between two neighbours whose middles are
// `radius` from the centre.
// shortcut: past a dozen actions the tiles go under 24 and overlap, a second ring if anyone has that many
function tileSize(count, radius, most, gap) {
    if (count < 2)
        return most;
    var step = (90 - 2 * pad(count)) / (count - 1);
    return Math.min(most, Math.max(24, step * Math.PI / 180 * radius - gap));
}

// The angle of a point dx right of the centre and dy above it
function angleAt(dx, dy) {
    return Math.atan2(dy, dx) * 180 / Math.PI;
}

// The action the pointer means, or -1: on the hub in the middle, past `reach`, or behind the dial
function pick(at, dx, dy, hub, reach) {
    var far = Math.sqrt(dx * dx + dy * dy);
    if (far < hub || far > reach)
        return -1;
    var a = angleAt(dx, dy);
    if (a < -8 || a > 98)
        return -1;
    var best = -1;
    for (var i = 0; i < at.length; i++) {
        if (best < 0 || Math.abs(a - at[i]) < Math.abs(a - at[best]))
            best = i;
    }
    return best;
}

// Sleep actions run on the release, not the press: the release itself would wake the machine
function wakes(action) {
    return action === "suspend" || action === "hibernate";
}

// The shell's rule (Modules/PowerMenu/PowerMenuContent.qml): locking and restarting the shell
// lose nothing, so they never ask for a hold
function needsHold(action, confirm) {
    return confirm && action !== "lock" && action !== "restart";
}

// What a press on an action starts: "hold" it first, "run" it now, or "wait" for the release
function press(action, confirm) {
    if (needsHold(action, confirm))
        return "hold";
    return wakes(action) ? "wait" : "run";
}

// What a hold kept to its end does
function held(action) {
    return wakes(action) ? "wait" : "run";
}

// One sentence on what an action does. Boot entries and the user's own buttons have ids of
// the shell's making: "bootnext:<id>", "custom:<n>".
function describe(action) {
    switch (action) {
    case "reboot":
        return "Closes everything and starts the computer again.";
    case "softreboot":
        return "Restarts the system without going back through the firmware.";
    case "poweroff":
        return "Closes everything and turns the computer off.";
    case "logout":
        return "Ends your session and closes every open app.";
    case "lock":
        return "Locks the screen and leaves everything running behind it.";
    case "restart":
        return "Restarts the shell. Your windows stay where they are.";
    case "suspend":
        return "Puts the computer to sleep, ready to wake in a moment.";
    case "hibernate":
        return "Saves the session to disk and turns the computer off.";
    case "firmwaresetup":
        return "Reboots straight into the firmware's settings.";
    case "switchuser":
        return "Keeps your session and lets someone else sign in.";
    }
    return action.indexOf("bootnext:") === 0 ? "Reboots once into this system." : "Runs your own command.";
}
