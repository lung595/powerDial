import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins
import "core/Dial.js" as Core
import "ui"

// A power menu over the whole screen: the blurred desktop in a black frame, the time, and a
// dial in the bottom left corner with a tile for each action (ui/Menu.qml). The actions, their
// order and the hold that confirms them are the shell's own power menu settings, and they run
// the way its menu runs them.
//
// Opened by `dms ipc call powerDial toggle`, on the screen that has the focus. Its window
// exists from the opening until the menu has left the screen: closed, nothing of it is loaded.
PluginComponent {
    id: root

    // Settings: actions are logged and not run, for trying the menu out
    readonly property bool dryRun: pluginData.dryRun ?? false
    property bool open: false
    property bool live: false
    property var screen: null
    // The shell's power menu actions, in its order, each with its place on the dial:
    // [{ id, icon, label, key, angle }]
    readonly property var actions: {
        const ids = (SettingsData.powerMenuActions || ["reboot", "logout", "poweroff", "lock", "suspend", "restart"]).filter(a => SessionService.isPowerActionSupported(a)).concat(SessionService.extraPowerActions);
        const at = Core.angles(ids.length);
        return ids.map((id, i) => {
            const d = SessionService.getPowerActionData(id);
            return {
                id: id,
                icon: d.icon,
                label: d.label,
                key: d.key,
                angle: at[i]
            };
        });
    }
    // What the menu did, the newest last, as `dms ipc call powerDial status` tells it
    property var recent: []

    function note(what, action, by) {
        recent = recent.concat([{
                    t: Date.now(),
                    what: what,
                    action: action,
                    by: by
                }]).slice(-40);
        console.info("powerDial:", what, action, by);
    }

    function show() {
        if (open)
            return;
        screen = CompositorService.getFocusedScreen();
        live = true;
        open = true;
        note("open", "", "");
    }

    function close(by) {
        if (!open)
            return;
        open = false;
        note("close", "", by);
    }

    // The one place an action happens
    function run(action, by) {
        note(dryRun ? "dry-run" : "run", action, by);
        if (dryRun)
            return;
        // The shell's lock is its own module's: its IPC is the way in from a plugin
        if (action === "lock")
            Quickshell.execDetached(["dms", "ipc", "call", "lock", "lock"]);
        else if (action === "switchuser")
            PopoutService.openSwitchUser();
        else
            SessionService.executePowerAction(action);
    }

    LazyLoader {
        active: root.live

        PanelWindow {
            id: window

            screen: root.screen
            color: "transparent"
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            // Over the bar too: the menu has its own frame
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "dms:power-dial"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            // The compositor blurs the desktop behind the whole window; the frame is opaque over it.
            // It cannot fade a blur, so the blur goes as the menu starts to leave, while the
            // panel's tint still hides the change, and not at the end over a bare desktop
            WindowBlur {
                targetWindow: window
                blurEnabled: root.open
                blurWidth: window.width
                blurHeight: window.height
            }

            Menu {
                anchors.fill: parent
                plugin: root
                shown: root.open
                onGone: if (!root.open)
                    root.live = false
            }
        }
    }

    IpcHandler {
        target: "powerDial"

        function toggle(): string {
            if (root.open)
                root.close("ipc");
            else
                root.show();
            return root.open ? "open" : "closed";
        }

        function open(): string {
            root.show();
            return "open";
        }

        function close(): string {
            root.close("ipc");
            return "closed";
        }

        function status(): string {
            return JSON.stringify({
                open: root.open,
                loaded: root.live,
                dryRun: root.dryRun,
                screen: root.screen?.name ?? "",
                holdMs: SettingsData.powerActionConfirm ? SettingsData.powerActionHoldDuration * 1000 : 0,
                actions: root.actions.map(a => ({
                            id: a.id,
                            key: a.key,
                            angle: a.angle
                        })),
                recent: root.recent
            });
        }
    }
}
