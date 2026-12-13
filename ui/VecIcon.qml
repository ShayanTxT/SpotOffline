import QtQuick
import QtQuick.Shapes

Item {
    id: root
    property string pathData: ""
    property color iconColor: "#ffffff"
    property int size: 18

    width: size
    height: size

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            xScale: root.width / 24.0
            yScale: root.height / 24.0
        }
        ShapePath {
            fillColor: root.iconColor
            strokeWidth: -1
            PathSvg { path: root.pathData }
        }
    }
}
