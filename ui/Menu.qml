pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Dial.js" as Core

// The menu itself, filling its window: the frame and panel (Backdrop), the time and the
// selected action (Details), the dial in the bottom left corner (Dial), and the keys and the
// pointer that work them. The actions, their order, the hold and its length are the shell's
// own power menu settings; what a press means is core/Dial.js (Core here).
FocusScope {
    id: root

    // PowerDial.qml: it runs the actions, keeps the log and closes the menu
    required property var plugin
    // Open; false while it leaves
    property bool shown: false
    // Out of sight after closing: the window can go
    signal gone

    // Drawn for a 1920 by 1200 screen and scaled to this one
    readonly property real unit: Math.min(width / 1920, height / 1200)
    // The dial's centre, from the left and from the bottom, and its black disc
    // Far enough from the edges for the whole handle to show
    readonly property real cx: 30
    readonly property real cy: 30
    readonly property real disc: 262
    // The pointer selects nothing on the hub in the middle, nor past half the screen's height
    readonly property real hub: 64
    readonly property real reach: height / unit / 2

    // [{ id, icon, label, key, angle }]
    readonly property var actions: plugin.actions
    readonly property var angles: actions.map(a => a.angle)
    property int selected: -1
    readonly property var action: actions[selected] ?? null
    // The pointer chose last, not a key: the badge reads the pointer's own angle
    property bool byPointer: false
    property real pointerAngle: 0

    readonly property bool confirm: SettingsData.powerActionConfirm
    readonly property int holdMs: SettingsData.powerActionHoldDuration * 1000
    // The action being held, the tile that shows it (it empties after a release), and how full
    property int holding: -1
    property int filling: -1
    property real fill: 0
    // A sleep action that waits for the release
    property string waiting: ""
    // What pressed last: "key" or "mouse"
    property string by: ""
    // A hold was let go too soon: the hint says so for a moment
    property bool nudge: false

    readonly property bool danger: action?.id === "poweroff"
    readonly property color accent: danger ? Theme.error : Theme.primary
    readonly property color onAccent: danger ? Theme.onError : Theme.onPrimary
    // The frame and the disc: black, with a little of the theme in it
    readonly property color ink: Qt.tint("black", Qt.alpha(Theme.surfaceContainerLowest, 0.4))
    // Without the compositor's blur the desktop would show through sharp: the panel goes solid
    readonly property bool blurred: Theme.blurLayersActive

    readonly property var card: {
        const run = plugin.dryRun ? "DRY RUN  ·  " : "";
        if (!action)
            return {
                key: "",
                icon: "power_settings_new",
                title: "Power",
                text: "Point at an action, use the arrows, or press its key.",
                hint: run + "HOLD TO CONFIRM  ·  ESC TO CLOSE"
            };
        const verb = waiting === action.id ? "RELEASE TO " : !Core.needsHold(action.id, confirm) ? "PRESS TO " : nudge ? "KEEP HOLDING TO " : "HOLD TO ";
        return {
            key: action.id,
            icon: action.icon,
            title: action.label,
            text: Core.describe(action.id),
            hint: run + verb + action.label.toUpperCase() + (action.key ? "  ·  " + action.key : "")
        };
    }

    // How far in the panel and the texts are, and how far out of its corner the dial is. One
    // move each: the tiles come with the dial, the texts with the panel. Leaving is the same
    // move back, shorter.
    readonly property bool up: shown && ready
    property bool ready: false
    property real fade: up ? 1 : 0
    property real grow: up ? 1 : 0

    Behavior on fade {
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveFastEffects
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastEffects
        }
    }

    Behavior on grow {
        // Reduced motion: the dial is there with the panel, it does not travel
        enabled: !Theme.reduceMotion

        NumberAnimation {
            duration: root.up ? Theme.expressiveDurations.expressiveFastSpatial : Theme.expressiveDurations.expressiveFastEffects
            // The gentler of the shell's spatial curves: the disc is big, and a big thing that bounces looks heavy
            easing.bezierCurve: root.up ? Theme.expressiveCurves.expressiveDefaultSpatial : Theme.expressiveCurves.expressiveFastEffects
        }
    }

    function leave() {
        if (!up && fade === 0)
            gone();
    }

    onFadeChanged: leave()
    onUpChanged: {
        leave();
        if (up)
            lost.stop();
        else
            lost.restart();
    }
    onShownChanged: if (shown)
        forceActiveFocus()
    Component.onCompleted: {
        ready = true;
        forceActiveFocus();
    }

    function select(index) {
        if (index === selected || waiting !== "")
            return;
        cancel(false);
        nudge = false;
        selected = index;
    }

    function step(by) {
        if (actions.length === 0)
            return;
        byPointer = false;
        select(selected < 0 ? (by > 0 ? 0 : actions.length - 1) : (selected + by + actions.length) % actions.length);
    }

    // The action under a point of the window, selected; -1 for none
    function point(x, y) {
        const dx = x / unit - cx, dy = (height - y) / unit - cy;
        const index = Core.pick(angles, dx, dy, hub, reach);
        byPointer = true;
        if (index >= 0)
            pointerAngle = Math.max(0, Math.min(90, Core.angleAt(dx, dy)));
        select(index);
        return selected;
    }

    function press(index, source) {
        if (waiting !== "" || !shown)
            return;
        const id = actions[index].id;
        by = source;
        switch (Core.press(id, confirm)) {
        case "run":
            run(id);
            break;
        case "wait":
            wait(id);
            break;
        default:
            nudge = false;
            drain.stop();
            holding = index;
            filling = index;
            plugin.note("hold", id, by);
            hold.restart();
        }
    }

    function release(source) {
        if (waiting !== "") {
            const id = waiting;
            waiting = "";
            giveUp.stop();
            run(id);
            return;
        }
        if (holding >= 0 && by === source)
            cancel(true);
    }

    // The hold was kept to its end
    function kept() {
        const id = actions[holding].id;
        holding = -1;
        if (Core.held(id) === "wait")
            wait(id);
        else
            run(id);
    }

    function wait(id) {
        waiting = id;
        plugin.note("wait", id, by);
        giveUp.restart();
    }

    function cancel(early) {
        if (holding < 0)
            return;
        plugin.note("cancel", actions[holding].id, by);
        hold.stop();
        holding = -1;
        drain.restart();
        if (!early)
            return;
        nudge = true;
        nudgeOff.restart();
    }

    function run(id) {
        plugin.close("");
        plugin.run(id, by);
    }

    function dismiss(source) {
        cancel(false);
        plugin.close(source);
    }

    // The action whose key this is: the letter or digit its hint shows. Ctrl is not a shortcut,
    // and fromCharCode truncates to 16 bits, so the special keys (0x01xxxxxx) go first.
    function keyIndex(event) {
        if (event.modifiers & Qt.ControlModifier || event.key > Qt.Key_Z)
            return -1;
        const key = String.fromCharCode(event.key);
        return /^[A-Z0-9]$/.test(key) ? actions.findIndex(a => a.key === key) : -1;
    }

    focus: true

    Keys.onPressed: event => {
        event.accepted = true;
        if (event.isAutoRepeat || !shown || waiting !== "")
            return;
        switch (event.key) {
        case Qt.Key_Escape:
            dismiss("key");
            return;
        case Qt.Key_Up:
        case Qt.Key_Left:
        case Qt.Key_Backtab:
            step(-1);
            return;
        case Qt.Key_Down:
        case Qt.Key_Right:
        case Qt.Key_Tab:
            step(1);
            return;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (selected >= 0)
                press(selected, "key");
            return;
        }
        const index = keyIndex(event);
        if (index < 0)
            return;
        byPointer = false;
        select(index);
        press(index, "key");
    }

    Keys.onReleased: event => {
        event.accepted = true;
        if (!event.isAutoRepeat)
            release("key");
    }

    NumberAnimation {
        id: hold

        target: root
        property: "fill"
        from: 0
        to: 1
        duration: root.holdMs
        onFinished: root.kept()
    }

    NumberAnimation {
        id: drain

        target: root
        property: "fill"
        to: 0
        duration: Theme.expressiveDurations.expressiveFastEffects
    }

    Timer {
        id: nudgeOff

        interval: Timing.hold
        onTriggered: root.nudge = false
    }

    // The way out is drawn frame by frame, and a screen that is locked or asleep draws none:
    // the window goes all the same, or it would still be fading out at the next unlock
    Timer {
        id: lost

        interval: 500
        onTriggered: root.gone()
    }

    // A key that never comes back up (a stuck or unplugged keyboard) must not hold the action for ever
    Timer {
        id: giveUp

        interval: Timing.timeoutShort
        onTriggered: root.release(root.by)
    }

    Item {
        id: canvas

        width: root.width / root.unit
        height: root.height / root.unit
        scale: root.unit
        transformOrigin: Item.TopLeft

        Backdrop {
            id: backdrop

            property color light: root.accent

            anchors.fill: parent
            opacity: root.fade
            cx: root.cx
            cy: root.cy
            disc: root.disc * root.grow
            frame: root.ink
            tint: Qt.alpha(Theme.surfaceContainerLowest, root.blurred ? 0.7 : 0.97)
            tintEdge: Qt.alpha(Theme.surfaceContainer, root.blurred ? 0.76 : 0.98)
            glow: light
            line: Qt.alpha(Theme.outline, 0.3)

            Behavior on light {
                ColorAnimation {
                    duration: Theme.expressiveDurations.expressiveEffects
                }
            }
        }

        Details {
            anchors.fill: parent
            opacity: root.fade
            card: root.card
            accent: backdrop.light
        }

        // The selected action's name down the rail, as a bar would show its window's title
        Row {
            x: backdrop.rail / 2 - width / 2
            y: (canvas.height - height) / 2
            rotation: 90
            spacing: 7
            opacity: root.fade

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                width: size
                height: size
                rotation: -90
                name: root.card.icon
                size: 15
                smoothTransform: true
                color: Theme.onSurfaceVariant
            }

            Text {
                text: root.card.title
                color: Theme.onSurfaceVariant
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }

        // The disc outlives the panel: as the menu closes the desktop comes back around it
        // while it draws into its corner, and it is first out on the way in
        Rectangle {
            x: root.cx - width / 2
            y: canvas.height - root.cy - height / 2
            width: root.disc * 2
            height: width
            radius: width / 2
            color: root.ink
            scale: root.grow
            opacity: Theme.reduceMotion ? root.fade : 1
            antialiasing: true
        }

        Dial {
            x: root.cx
            y: canvas.height - root.cy
            scale: root.grow
            opacity: Theme.reduceMotion ? root.fade : 1
            actions: root.actions
            selected: root.selected
            filling: root.filling
            fill: root.fill
            angle: !root.action ? 0 : root.byPointer ? root.pointerAngle : root.action.angle
            following: root.byPointer
            tile: Core.tileSize(root.actions.length, 310, 52, 10)
            accent: root.accent
            onAccent: root.onAccent
            icon: root.card.icon
        }
    }

    MouseArea {
        // Where the pointer already was as the menu opened chooses nothing: it has to move first
        property point first: Qt.point(-1, -1)
        property bool moved: false

        anchors.fill: parent
        enabled: root.shown
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onPositionChanged: mouse => {
            if (!moved) {
                if (first.x < 0) {
                    first = Qt.point(mouse.x, mouse.y);
                    return;
                }
                if (Math.abs(mouse.x - first.x) + Math.abs(mouse.y - first.y) < 4)
                    return;
                moved = true;
            }
            root.point(mouse.x, mouse.y);
        }
        onPressed: mouse => {
            moved = true;
            // A press away from every action, or with another button, closes the menu
            if (root.point(mouse.x, mouse.y) < 0 || mouse.button !== Qt.LeftButton)
                root.dismiss("mouse");
            else
                root.press(root.selected, "mouse");
        }
        onReleased: root.release("mouse")
        onCanceled: root.cancel(false)
    }
}
