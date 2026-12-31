import QtQuick
import QtQuick.Shapes

// The frame around the screen and the tinted panel inside it, in design units. The panel is
// the whole screen but for a border, a rail down the left, and the bite the dial's disc takes
// out of the bottom left corner: the frame runs into the disc along two small fillets, so the
// two read as one black shape. The compositor blurs the desktop behind the panel's tint.
Shape {
    id: root

    // The disc: its centre from the left and from the bottom, and its radius now (it grows as the menu opens)
    required property real cx
    required property real cy
    required property real disc
    property real rail: 44
    property real border: 10
    property real corner: 28

    required property color frame
    // The panel's tint, in its middle and toward its edges
    required property color tint
    required property color tintEdge
    // The light that comes out of the dial's corner
    required property color glow
    required property color line

    readonly property string outline: {
        const w = width, h = height, b = border, q = corner, l = rail;
        const x = cx, y = h - cy, r = disc;
        let d = `M${l + q} ${b} H${w - b - q} A${q} ${q} 0 0 1 ${w - b} ${b + q} V${h - b - q} A${q} ${q} 0 0 1 ${w - b - q} ${h - b} `;
        // The fillets' radius. A disc still inside the corner bites nothing: a plain round corner
        const f = Math.min(22, (r - 40) / 3);
        if (f < 1)
            return d + `H${l + q} A${q} ${q} 0 0 1 ${l} ${h - b - q} V${b + q} A${q} ${q} 0 0 1 ${l + q} ${b} Z`;
        // A fillet is a circle that touches one edge of the panel and the disc: its centre is f
        // from the edge and r + f from the disc's, and it meets the disc on the line between the two
        const by = h - b - f - y, bx = Math.sqrt((r + f) * (r + f) - by * by);
        const lx = l + f - x, ly = Math.sqrt((r + f) * (r + f) - lx * lx);
        const k = r / (r + f);
        d += `H${x + bx} A${f} ${f} 0 0 1 ${x + bx * k} ${y + by * k} `;
        d += `A${r} ${r} 0 0 0 ${x + lx * k} ${y - ly * k} `;
        d += `A${f} ${f} 0 0 1 ${l} ${y - ly} `;
        return d + `V${b + q} A${q} ${q} 0 0 1 ${l + q} ${b} Z`;
    }

    preferredRendererType: Shape.CurveRenderer

    // Everything but the panel, which is a hole in it
    ShapePath {
        strokeWidth: -1
        fillColor: root.frame
        fillRule: ShapePath.OddEvenFill

        PathSvg {
            path: `M0 0 H${root.width} V${root.height} H0 Z ${root.outline}`
        }
    }

    ShapePath {
        strokeWidth: -1
        fillGradient: RadialGradient {
            centerX: root.width * 0.5
            centerY: root.height * 0.55
            centerRadius: root.width * 0.7
            focalX: centerX
            focalY: centerY

            GradientStop {
                position: 0
                color: root.tint
            }

            GradientStop {
                position: 1
                color: root.tintEdge
            }
        }

        PathSvg {
            path: root.outline
        }
    }

    ShapePath {
        strokeWidth: -1
        fillGradient: RadialGradient {
            centerX: root.cx
            centerY: root.height - root.cy
            centerRadius: 720
            focalX: centerX
            focalY: centerY
            // The light starts at the disc's rim, not under it
            focalRadius: Math.max(0, root.disc - 30)

            GradientStop {
                position: 0
                color: Qt.alpha(root.glow, 0.42)
            }

            GradientStop {
                position: 0.2
                color: Qt.alpha(root.glow, 0.24)
            }

            GradientStop {
                position: 0.6
                color: Qt.alpha(root.glow, 0.09)
            }

            GradientStop {
                position: 1
                color: "transparent"
            }
        }

        PathSvg {
            path: root.outline
        }
    }

    ShapePath {
        fillColor: "transparent"
        strokeWidth: 1.5
        strokeColor: root.line

        PathSvg {
            path: root.outline
        }
    }
}
