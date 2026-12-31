pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Widgets

// The middle of the menu, in design units: the time, the date, then what the selected action
// is and the one thing to do about it. Two cards take turns, so one action leaves as the next
// comes: the menu never waits for a card to go.
Item {
    id: root

    // { key, icon, title, text, hint }: key names the action, "" for none
    required property var card
    required property color accent
    readonly property bool twelveHour: !SettingsData.use24HourClock
    // The display face the shell ships: wide and heavy for the time and the titles
    readonly property string face: "Google Sans Flex"
    readonly property color quiet: Qt.alpha(Theme.onSurfaceVariant, 0.8)
    readonly property int quick: Theme.expressiveDurations.expressiveFastEffects
    readonly property int normal: Theme.expressiveDurations.expressiveEffects

    property bool flip: false
    readonly property Item front: flip ? second : first

    // The same action with a new hint (a hold let go too soon) changes in place
    onCardChanged: {
        if (front.what?.key !== card.key)
            flip = !flip;
        front.what = card;
    }
    Component.onCompleted: front.what = card

    // The shell's clock: it wakes once a minute, and only while the menu is there
    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    component Digits: Text {
        color: Theme.onSurface
        font.family: root.face
        font.pixelSize: 196
        // The default renderer leaves specks around a 6 this big
        renderType: Text.CurveRendering
        font.variableAxes: ({
                "wght": 950,
                "wdth": 137
            })
    }

    Row {
        id: time

        y: 128
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 6

        Digits {
            id: hours

            text: Qt.formatDateTime(clock.date, root.twelveHour ? "h ap" : "HH").split(" ")[0]
        }

        Digits {
            // The face sets its colon on the baseline; between digits it belongs at mid-height
            text: ":"
            color: Theme.primary
            transform: Translate {
                y: -20
            }
        }

        Digits {
            text: Qt.formatDateTime(clock.date, "mm")
        }

        Text {
            anchors.baseline: hours.baseline
            visible: root.twelveHour
            text: Qt.formatDateTime(clock.date, "AP")
            color: Theme.primary
            font.family: root.face
            font.pixelSize: 46
            font.variableAxes: ({
                    "wght": 800,
                    "wdth": 120
                })
        }
    }

    Row {
        y: 386
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 9

        Text {
            text: Qt.formatDateTime(clock.date, "dddd")
            color: Theme.onSurface
            font.family: root.face
            font.pixelSize: 34
            font.variableAxes: ({
                    "wght": 800
                })
        }

        Text {
            text: "· " + Qt.formatDateTime(clock.date, "MMMM d")
            color: root.quiet
            font.family: root.face
            font.pixelSize: 34
        }
    }

    component Card: Column {
        id: one

        property var what: null
        property bool shown: false
        // How far below its place it still is, on the way in
        property real below: 0

        y: 486
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: shown ? 1 : 0
        visible: opacity > 0
        transform: Translate {
            y: one.below
        }
        onShownChanged: if (shown)
            rise.restart()

        Behavior on opacity {
            NumberAnimation {
                duration: root.quick
            }
        }

        NumberAnimation {
            id: rise

            target: one
            property: "below"
            from: 10
            to: 0
            duration: root.normal
            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
        }

        DIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            width: size
            height: size
            name: one.what?.icon ?? ""
            size: 40
            color: root.accent
        }

        Item {
            width: 1
            height: 18
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: one.what?.title ?? ""
            color: Theme.onSurface
            font.family: root.face
            font.pixelSize: 44
            font.variableAxes: ({
                    "wght": 850
                })
        }

        Item {
            width: 1
            height: 15
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 370
            // Two lines at most, and the hint stays where it is under a single one
            height: 72
            text: one.what?.text ?? ""
            color: root.quiet
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            lineHeight: 35
            lineHeightMode: Text.FixedHeight
            font.family: Theme.fontFamily
            font.pixelSize: 20
        }

        Item {
            width: 1
            height: 25
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: one.what?.hint ?? ""
            color: root.accent
            font.family: root.face
            font.pixelSize: 15
            font.letterSpacing: 0.4
            font.variableAxes: ({
                    "wght": 850
                })
        }
    }

    Card {
        id: first

        shown: !root.flip
    }

    Card {
        id: second

        shown: root.flip
    }
}
