// core/Dial.js: where the actions sit, what the pointer means, what a press does.
// Run: gjs tests/dial.test.js
imports.searchPath.unshift(imports.system.programPath.replace(/\/[^/]+$/, ""));
const { load, eq, done } = imports.harness;
const Dial = load("core/Dial.js");

// The user's own menu has up to 7 actions: all on the arc, top to bottom, clear of the frame
for (const n of [1, 2, 4, 7, 9]) {
    const at = Dial.angles(n);
    eq(at.length, n, n + " angles");
    eq(at.every(a => a >= 10 && a <= 80), true, n + " actions stay inside the quarter");
    eq(at.every((a, i) => i === 0 || a < at[i - 1]), true, n + " actions go down the arc");
}
eq(Dial.angles(0), [], "no action, no angle");
eq(Dial.angles(4), [78, 56, 34, 12], "four actions");
eq(Dial.tileSize(4, 310, 52, 10), 52, "four tiles keep their size");
eq(Dial.tileSize(7, 310, 52, 10), 52, "seven tiles still fit");
eq(Dial.tileSize(9, 310, 52, 10) < 52, true, "nine tiles shrink");

const at = Dial.angles(4), hub = 64, reach = 600;
const toward = (deg, far) => [far * Math.cos(deg * Math.PI / 180), far * Math.sin(deg * Math.PI / 180)];
eq(Dial.pick(at, ...toward(78, 300), hub, reach), 0, "on the first tile");
eq(Dial.pick(at, ...toward(40, 300), hub, reach), 2, "between two tiles: the nearer one");
eq(Dial.pick(at, ...toward(46, 300), hub, reach), 1, "just past the middle: the other one");
eq(Dial.pick(at, ...toward(3, 500), hub, reach), 3, "low on the arc, still in reach");
eq(Dial.pick(at, ...toward(45, 40), hub, reach), -1, "on the hub: nothing");
eq(Dial.pick(at, ...toward(45, 601), hub, reach), -1, "past the reach: nothing");
eq(Dial.pick(at, ...toward(120, 300), hub, reach), -1, "behind the dial: nothing");
eq(Dial.pick([], ...toward(45, 300), hub, reach), -1, "no action to pick");

// The shell's rules: lock and restart at once, the rest held, sleep on the release
eq(Dial.press("lock", true), "run", "lock runs at once");
eq(Dial.press("restart", true), "run", "restarting the shell runs at once");
for (const a of ["reboot", "poweroff", "logout", "softreboot", "hibernate", "suspend", "custom:0", "bootnext:x"])
    eq(Dial.press(a, true), "hold", a + " asks for a hold");
eq(Dial.press("poweroff", false), "run", "no confirmation: power off at once");
eq(Dial.press("hibernate", false), "wait", "no confirmation: hibernate still waits for the release");
eq(Dial.held("poweroff"), "run", "a full hold powers off");
eq(Dial.held("hibernate"), "wait", "a full hold on hibernate waits for the release");
eq(Dial.held("suspend"), "wait", "a full hold on suspend waits for the release");
eq(Dial.describe("lock").length > 10 && Dial.describe("custom:2").length > 10 && Dial.describe("bootnext:w").length > 10, true, "every action has its sentence");

done();
