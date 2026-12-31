pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.DCommon.Widgets

// The dial, in design units around its own centre (0, 0): two rings and their ticks, a spoke
// and a tile for each action, the badge that reads the angle, and the handle in the corner.
// It only draws: ui/Menu.qml decides what is selected and held.
Item {
    id: root

    // [{ id, icon, label, key, angle }], angles from core/Dial.js
    required property var actions
    property int selected: -1
    // The tile a hold fills, and how much of it, 0 to 1
    property int filling: -1
    property real fill: 0
    // Where the badge stands on the inner ring, in degrees
    property real angle: 0
    // The badge follows the pointer closely, and takes its time between two keys
    property bool following: false
    required property real tile
    required property color accent
    required property color onAccent
    // The handle's icon: the selected action's, or the menu's own
    property string icon: "power_settings_new"

    readonly property real inner: 188
    readonly property real ring: 225
    readonly property real tileAt: 284
    // The shell's own timing for effects: none at all with its motion turned off
    readonly property int quick: Theme.expressiveDurations.expressiveFastEffects
    readonly property int normal: Theme.expressiveDurations.expressiveEffects
    readonly property var curve: Theme.expressiveCurves.expressiveEffects

    // The ticks of one kind, every 5 degrees of the quarter: 2 on the 45s, 1 on the 15s, 0 the rest
    function ticks(kind, length) {
        let d = "";
        for (let a = 0; a <= 90; a += 5) {
            if ((a % 45 === 0 ? 2 : a % 15 === 0 ? 1 : 0) !== kind)
                continue;
            const c = Math.cos(a * Math.PI / 180), s = -Math.sin(a * Math.PI / 180);
            d += `M${face.half + inner * c} ${face.half + inner * s} L${face.half + (inner - length) * c} ${face.half + (inner - length) * s} `;
        }
        return d;
    }

    // A circle with eight soft lobes, the shell's "cookie", for the handle
    function cookie(radius) {
        let d = "";
        for (let i = 0; i < 96; i++) {
            const t = i / 96 * 2 * Math.PI, r = radius * (1 + 0.085 * Math.cos(8 * t));
            d += (i ? "L" : "M") + (radius * 1.1 + r * Math.cos(t)) + " " + (radius * 1.1 + r * Math.sin(t)) + " ";
        }
        return d + "Z";
    }

    Shape {
        id: face

        readonly property real half: root.ring + 4

        x: -half
        y: -half
        width: half * 2
        height: half * 2
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeWidth: 1
            strokeColor: Qt.alpha(Theme.outline, 0.4)

            PathAngleArc {
                centerX: face.half
                centerY: face.half
                radiusX: root.inner
                radiusY: root.inner
                sweepAngle: 360
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeWidth: 2
            strokeColor: Qt.alpha(Theme.outline, 0.6)

            PathAngleArc {
                centerX: face.half
                centerY: face.half
                radiusX: root.ring
                radiusY: root.ring
                sweepAngle: 360
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeWidth: 1
            strokeColor: Qt.alpha(Theme.outline, 0.55)

            PathSvg {
                path: root.ticks(0, 7)
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeWidth: 2
            strokeColor: Theme.outline

            PathSvg {
                path: root.ticks(1, 12)
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeWidth: 3
            strokeColor: Theme.primary
            capStyle: ShapePath.RoundCap

            PathSvg {
                path: root.ticks(2, 19)
            }
        }
    }

    Repeater {
        model: root.actions

        Item {
            id: spoke

            required property var modelData
            required property int index
            readonly property bool current: root.selected === index

            // Everything on a spoke is laid out along x and turned to the action's angle
            rotation: -modelData.angle

            Rectangle {
                x: root.ring
                y: -height / 2
                width: root.tileAt - root.ring - (spoke.current ? 3 : 10)
                height: spoke.current ? 3 : 2
                radius: height / 2
                antialiasing: true
                color: spoke.current ? root.accent : Theme.onSurfaceVariant

                Behavior on width {
                    NumberAnimation {
                        duration: root.normal
                        easing.bezierCurve: root.curve
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: root.quick
                    }
                }
            }

            Rectangle {
                id: pill

                property color base: spoke.current ? root.accent : Theme.surfaceContainerHigh
                // What the hold has covered so far, a shade deeper
                readonly property color held: Qt.tint(root.accent, Qt.alpha(root.onAccent, 0.3))
                readonly property real part: root.filling === spoke.index ? root.fill : 0

                x: root.tileAt
                y: -height / 2
                // The selected tile opens along its spoke to make room for the name
                width: spoke.current ? label.x + label.implicitWidth + height * 0.34 : height
                height: root.tile
                radius: height * 0.33
                antialiasing: true
                border.width: 1.5
                border.color: spoke.current ? Qt.lighter(root.accent, 1.15) : Qt.alpha(Theme.outline, 0.38)
                // One rectangle for the tile and its fill, so the fill keeps the round corners
                gradient: Gradient {
                    orientation: Gradient.Horizontal

                    GradientStop {
                        position: 0
                        color: pill.held
                    }

                    GradientStop {
                        position: pill.part
                        color: pill.part > 0 ? pill.held : pill.base
                    }

                    GradientStop {
                        position: Math.min(1, pill.part + 0.002)
                        color: pill.base
                    }

                    GradientStop {
                        position: 1
                        color: pill.base
                    }
                }
                clip: true

                Behavior on width {
                    NumberAnimation {
                        duration: root.normal
                        easing.bezierCurve: root.curve
                    }
                }

                Behavior on base {
                    ColorAnimation {
                        duration: root.quick
                    }
                }

                DIcon {
                    id: glyph

                    x: (pill.height - width) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: size
                    height: size
                    name: spoke.modelData.icon
                    size: pill.height * 0.46
                    weight: 500
                    smoothTransform: true
                    color: spoke.current ? root.onAccent : Theme.onSurfaceVariant
                    // A resting tile shows its icon across the spoke, the selected one along its
                    // name. The way out keeps pointing right on screen, whatever its spoke.
                    rotation: spoke.modelData.id === "logout" ? spoke.modelData.angle : spoke.current ? 0 : 90

                    Behavior on rotation {
                        NumberAnimation {
                            duration: root.normal
                            easing.bezierCurve: root.curve
                        }
                    }
                }

                Text {
                    id: label

                    x: pill.height * 0.86
                    anchors.verticalCenter: parent.verticalCenter
                    text: spoke.modelData.label
                    color: root.onAccent
                    font.family: Theme.fontFamily
                    font.pixelSize: pill.height * 0.36
                    font.weight: Font.Medium
                    opacity: spoke.current ? 1 : 0
                    visible: opacity > 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: root.quick
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: badge

        property real shown: root.angle

        x: root.inner * Math.cos(shown * Math.PI / 180) - width / 2
        y: -root.inner * Math.sin(shown * Math.PI / 180) - height / 2
        width: 40
        height: 40
        radius: 20
        antialiasing: true
        color: root.accent

        Behavior on shown {
            NumberAnimation {
                duration: root.following ? root.quick / 2 : root.normal
                easing.bezierCurve: root.curve
            }
        }

        Behavior on color {
            ColorAnimation {
                duration: root.quick
            }
        }

        Text {
            anchors.centerIn: parent
            text: Math.round(badge.shown) + "°"
            color: root.onAccent
            font.family: Theme.fontFamily
            font.pixelSize: 15
            font.weight: Font.Bold
        }
    }

    Shape {
        id: handle

        readonly property real size: 21

        x: -size * 1.1
        y: -size * 1.1
        width: size * 2.2
        height: size * 2.2
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillColor: root.accent

            PathSvg {
                path: root.cookie(handle.size)
            }
        }

        DIcon {
            anchors.centerIn: parent
            name: root.icon
            size: 22
            weight: 500
            smoothTransform: true
            color: root.onAccent
        }
    }
}
