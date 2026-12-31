# Power Dial

A full-screen power menu for [Dux Modular Shell](https://github.com/duxlabs-dev/dux-shell): the blurred desktop in a black frame, the time, and a dial in the bottom left corner with a tile for each action.

![The menu with Lock selected](screenshots/lock.png)

## Where it comes from

This is the session menu of the [novae shell](https://github.com/novae-dots/shell), a fork of [caelestia](https://github.com/caelestia-dots/shell), remade to work with Dux Modular Shell. cykler01 shows the original in the video [novae v1.0.0: my Linux desktop's biggest update yet](https://www.youtube.com/watch?v=ys3poK38JT0). All credit for the design goes to them.

The code is written for this plugin: none of novae's, which is under GPL-3.0, is copied. It uses the shell's own actions, settings and theme, and adds the hold to confirm.

## What it does

- Shows the shell's own power menu actions, in the order set in Settings, Power & Sleep.
- Runs them the way the shell's menu does. Lock and Restart DMS run at once. Every other action needs a hold, as long as the shell's setting says; letting go early cancels it. Suspend and Hibernate run on the release, so the release does not wake the machine again.
- Takes its colours from the shell's theme. Power off turns the accent to the error colour.
- Costs nothing while closed: its window exists only from the opening until the menu has left the screen.

## Install

It needs Dux Modular Shell 2.2.0 or later.

```sh
git clone https://github.com/lung595/powerDial ~/.config/dms/plugins/powerDial
```

Then turn on Power Dial in Settings, Plugins.

## Use

Bind a key to `dms ipc call powerDial toggle`. In niri, with the shell's own menu as the fallback while the plugin is off:

```kdl
Mod+X { spawn "sh" "-c" "dms ipc call powerDial toggle 2>&1 | grep -qi 'target not found' && dms ipc call powermenu toggle"; }
```

| Input | Result |
| --- | --- |
| Arrows, Tab | Select the next or the previous action |
| Enter, or the action's letter | Run the selected action: held for most, at once for Lock and Restart DMS |
| Escape | Close |
| Pointer | Selects by angle, up to half the screen's height from the corner |
| Click on an action | Same rule as Enter: held for most |
| Click anywhere else | Close |

Nothing is selected when the menu opens: the pointer chooses only once it moves.

Other IPC calls: `open`, `close`, and `status`, which prints the state, the actions and the menu's recent log as JSON.

## Setting

**Dry run**: actions are logged and not run. The menu shows "DRY RUN" while it is on.

## Tests

```sh
sh tests/run.sh             # the dial's geometry and press rules, under gjs
python3 -I tests/live.py    # the real menu, with a virtual keyboard and pointer
```

`tests/live.py` refuses to start unless Dry run is on. It needs niri and write access to `/dev/uinput`.

## Limits

- The dial is always in the bottom left corner.
- The blur is the compositor's. Without it the panel turns solid.
- Past a dozen actions the tiles overlap.

## License

MIT
