import QtQuick
import QtQuick.Effects

Item {
    id: root
    property string sourceUrl: ""
    property int radius: 12
    property string fallbackPath: "M12 3v10.55A4 4 0 1 0 14 17V7h4V3h-6z"
    property color fallbackBg: Qt.rgba(1, 1, 1, 0.08)
    property color fallbackColor: "#b8bcc6"
    property int fallbackSize: 22
    property bool showShadow: false
    property color shadowColor: Qt.rgba(0, 0, 0, 0.6)

    // Lightweight soft glow/shadow behind rounded artwork (no extra GPU FBO)
    Rectangle {
        visible: root.showShadow && root.sourceUrl !== ""
        anchors.fill: parent
        anchors.margins: -6
        anchors.topMargin: -2
        anchors.bottomMargin: -8
        radius: root.radius + 6
        color: "transparent"
        border.width: 6
        border.color: Qt.rgba(root.shadowColor.r, root.shadowColor.g, root.shadowColor.b, 0.22)
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.fallbackBg
        visible: root.sourceUrl === ""
        VecIcon {
            anchors.centerIn: parent
            pathData: root.fallbackPath
            iconColor: root.fallbackColor
            size: root.fallbackSize
        }
    }

    Image {
        id: img
        anchors.fill: parent
        source: root.sourceUrl
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }

    Rectangle {
        id: maskRect
        anchors.fill: parent
        radius: root.radius
        color: "#ffffff"
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: parent
        visible: root.sourceUrl !== ""
        source: img
        maskEnabled: true
        maskSource: maskRect
        maskThresholdMin: 0.5
        maskSpreadAtMin: 0.2
    }
}
