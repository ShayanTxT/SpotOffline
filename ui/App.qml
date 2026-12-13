import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects

Item {
    id: root
    property bool dragActive: false
    property bool nowPlayingOpen: false
    property bool immersiveOpen: false
    property bool sortMenuOpen: false
    property string toastMessage: ""
    property bool toastVisible: false
    property string modalMode: "" // "" | "create_playlist" | "add_to_playlist"
    property string modalTrackPath: ""
    property real prevVolume: 0.85
    property var likedMap: ({})
    property real pendingRestoreY: -1

    function rebuildLikedMap() {
        var m = {};
        var arr = backend.likedPaths;
        for (var i = 0; i < arr.length; i++) {
            m[arr[i]] = true;
        }
        likedMap = m;
    }

    Component.onCompleted: rebuildLikedMap()

    // Purple-Black theme palette (subtle cover hue shift, always obsidian violet-black)
    property color rawC1: backend.amb1
    property color rawC2: backend.amb2
    property color rawAccent: backend.ambAccent
    property color c1: Qt.rgba(0.21 + rawC1.r * 0.08, 0.06 + rawC1.g * 0.03, 0.42 + rawC1.b * 0.12, 1.0)
    property color c2: Qt.rgba(0.11 + rawC2.r * 0.05, 0.03 + rawC2.g * 0.02, 0.24 + rawC2.b * 0.09, 1.0)
    property color cAccent: Qt.rgba(0.68 + rawAccent.r * 0.08, 0.36 + rawAccent.g * 0.06, 0.96 + rawAccent.b * 0.04, 1.0)
    Behavior on c1 { ColorAnimation { duration: 950; easing.type: Easing.OutCubic } }
    Behavior on c2 { ColorAnimation { duration: 950; easing.type: Easing.OutCubic } }
    Behavior on cAccent { ColorAnimation { duration: 800; easing.type: Easing.OutCubic } }

    // SVG paths (24x24 viewBox)
    readonly property string icoHome: "M10 20v-6h4v6h5v-8h3L12 3 2 12h3v8z"
    readonly property string icoSettings: "M19.14 12.94c.04-.31.06-.63.06-.94 0-.31-.02-.63-.06-.94l2.03-1.58a.49.49 0 0 0 .12-.61l-1.92-3.32a.49.49 0 0 0-.59-.22l-2.39.96c-.5-.38-1.03-.7-1.62-.94l-.36-2.54a.484.484 0 0 0-.48-.41h-3.84c-.24 0-.43.17-.47.41l-.36 2.54c-.59.24-1.13.57-1.62.94l-2.39-.96a.49.49 0 0 0-.59.22L2.74 8.87c-.12.21-.08.47.12.61l2.03 1.58c-.04.31-.06.63-.06.94s.02.63.06.94l-2.03 1.58a.49.49 0 0 0-.12.61l1.92 3.32c.12.22.37.29.59.22l2.39-.96c.5.38 1.03.7 1.62.94l.36 2.54c.05.24.24.41.48.41h3.84c.24 0 .44-.17.47-.41l.36-2.54c.59-.24 1.13-.56 1.62-.94l2.39.96c.22.08.47 0 .59-.22l1.92-3.32c.12-.22.07-.47-.12-.61l-2.01-1.58zM12 15.6A3.6 3.6 0 1 1 12 8.4a3.6 3.6 0 0 1 0 7.2z"
    readonly property string icoPlay: "M8 5v14l11-7z"
    readonly property string icoPause: "M6 19h4V5H6v14zm8-14v14h4V5h-4z"
    readonly property string icoNext: "M6 18l8.5-6L6 6v12zM16 6v12h2V6h-2z"
    readonly property string icoPrev: "M6 6h2v12H6zm3.5 6l8.5 6V6z"
    readonly property string icoShuffle: "M10.59 9.17L5.41 4 4 5.41l5.17 5.17 1.42-1.41zM14.5 4l2.04 2.04L4 18.59 5.41 20 17.96 7.46 20 9.5V4h-5.5zm.33 9.41l-1.41 1.41 3.13 3.13L14.5 20H20v-5.5l-2.04 2.04-3.13-3.13z"
    readonly property string icoRepeat: "M7 7h10v3l4-4-4-4v3H5v6h2V7zm10 10H7v-3l-4 4 4 4v-3h12v-6h-2v4z"
    readonly property string icoRepeatOne: "M7 7h10v3l4-4-4-4v3H5v6h2V7zm10 10H7v-3l-4 4 4 4v-3h12v-6h-2v4zm-4-2V9h-1l-2 1v1h1.5v4H13z"
    readonly property string icoHeart: "M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z"
    readonly property string icoNote: "M12 3v10.55A4 4 0 1 0 14 17V7h4V3h-6z"
    readonly property string icoSearch: "M15.5 14h-.79l-.28-.27A6.471 6.471 0 0 0 16 9.5 6.5 6.5 0 1 0 9.5 16c1.61 0 3.09-.59 4.23-1.57l.27.28v.79l5 4.99L20.49 19l-4.99-5zm-6 0C7.01 14 5 11.99 5 9.5S7.01 5 9.5 5 14 7.01 14 9.5 11.99 14 9.5 14z"
    readonly property string icoQueue: "M15 6H3v2h12V6zm0 4H3v2h12v-2zM3 16h8v-2H3v2zM17 6v8.18c-.31-.11-.65-.18-1-.18-1.66 0-3 1.34-3 3s1.34 3 3 3 3-1.34 3-3V8h3V6h-5z"
    readonly property string icoVol: "M3 9v6h4l5 5V4L7 9H3zm13.5 3c0-1.77-1.02-3.29-2.5-4.03v8.05c1.48-.73 2.5-2.25 2.5-4.02z"
    readonly property string icoMute: "M16.5 12c0-1.77-1.02-3.29-2.5-4.03v2.21l2.45 2.45c.03-.2.05-.41.05-.63zm2.5 0c0 .94-.2 1.82-.54 2.64l1.51 1.51C20.63 14.91 21 13.5 21 12c0-4.28-2.99-7.86-7-8.77v2.06c2.89.86 5 3.54 5 6.71zM4.27 3L3 4.27 7.73 9H3v6h4l5 5v-6.73l4.25 4.25c-.67.52-1.42.93-2.25 1.18v2.06c1.38-.31 2.63-.95 3.69-1.81L19.73 21 21 19.73l-9-9L4.27 3zM12 4L9.91 6.09 12 8.18V4z"
    readonly property string icoPlus: "M19 13h-6v6h-2v-6H5v-2h6V5h2v6h6v2z"
    readonly property string icoClose: "M19 6.41L17.59 5 12 10.59 6.41 5 5 6.41 10.59 12 5 17.59 6.41 19 12 13.41 17.59 19 19 17.59 13.41 12z"
    readonly property string icoRefresh: "M17.65 6.35A7.958 7.958 0 0 0 12 4c-4.42 0-7.99 3.58-7.99 8s3.57 8 7.99 8c3.73 0 6.84-2.55 7.73-6h-2.08A5.99 5.99 0 0 1 12 18c-3.31 0-6-2.69-6-6s2.69-6 6-6c1.66 0 3.14.69 4.22 1.78L13 11h7V4l-2.35 2.35z"
    readonly property string icoChevron: "M7 10l5 5 5-5z"
    readonly property string icoExpand: "M7 14H5v5h5v-2H7v-3zm-2-4h2V7h3V5H5v5zm12 7h-3v2h5v-5h-2v3zM14 5v2h3v3h2V5h-5z"
    readonly property string icoLibrary: "M4 6H2v14c0 1.1.9 2 2 2h14v-2H4V6zm16-4H8c-1.1 0-2 .9-2 2v12c0 1.1.9 2 2 2h12c1.1 0 2-.9 2-2V4c0-1.1-.9-2-2-2zm-1 9h-4v4h-2v-4H9V9h4V5h2v4h4v2z"

    function sortLabel(key) {
        if (key === "title") return "Title (A–Z)";
        if (key === "artist") return "Artist (A–Z)";
        if (key === "duration") return "Duration";
        return "Recently Added";
    }

    Connections {
        target: backend
        function onToastTriggered(msg) {
            root.toastMessage = msg;
            root.toastVisible = true;
            toastTimer.restart();
        }
        function onThemeUpdated() {
            backdropCrossfade.updateCover(backend.currentCoverUrl);
        }
        function onTrackStarted() {
            root.nowPlayingOpen = true;
        }
        function onLibraryUpdated() {
            root.rebuildLikedMap();
        }
        function onTracksUpdated() {
            if (root.pendingRestoreY >= 0) {
                var saved = root.pendingRestoreY;
                root.pendingRestoreY = -1;
                Qt.callLater(function() {
                    mainList.contentY = Math.min(saved, Math.max(0, mainList.contentHeight - mainList.height));
                });
            }
            if (backend.view === "search") {
                searchRevealAnim.restart();
            }
        }
        function onScenePressed(mx, my) {
            if (searchField.activeFocus) {
                var sp = root.mapFromItem(searchBox, 0, 0);
                if (mx < sp.x || mx > sp.x + searchBox.width || my < sp.y || my > sp.y + searchBox.height) {
                    searchField.focus = false;
                    root.forceActiveFocus();
                }
            }
            if (root.sortMenuOpen) {
                var mp = root.mapFromItem(sortDropMenu, 0, 0);
                var tp = root.mapFromItem(sortTrig, 0, 0);
                var inTrig = (mx >= tp.x && mx <= tp.x + sortTrig.width && my >= tp.y && my <= tp.y + sortTrig.height);
                var inMenu = (mx >= mp.x && mx <= mp.x + sortDropMenu.width && my >= mp.y && my <= mp.y + sortDropMenu.height);
                if (!inTrig && !inMenu) root.sortMenuOpen = false;
            }
        }
    }

    Timer {
        id: toastTimer
        interval: 2200
        onTriggered: root.toastVisible = false
    }

    focus: true
    Keys.onPressed: function(e) {
        if (e.key === Qt.Key_Escape) {
            if (root.modalMode !== "") { root.modalMode = ""; e.accepted = true; return; }
            if (root.immersiveOpen) { root.immersiveOpen = false; e.accepted = true; return; }
            if (root.sortMenuOpen) { root.sortMenuOpen = false; e.accepted = true; return; }
        }
        if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_F) {
            backend.setView("search");
            searchField.forceActiveFocus();
            e.accepted = true;
            return;
        }
        if (searchField.activeFocus || playlistInput.activeFocus) return;
        if (e.key === Qt.Key_Space) {
            backend.togglePlayPause();
            e.accepted = true;
        } else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Right) {
            backend.nextTrack();
            e.accepted = true;
        } else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Left) {
            backend.prevTrack();
            e.accepted = true;
        } else if (e.key === Qt.Key_Right) {
            backend.seek(backend.position + 5);
            e.accepted = true;
        } else if (e.key === Qt.Key_Left) {
            backend.seek(Math.max(0, backend.position - 5));
            e.accepted = true;
        }
    }

    // Outer deep Purple-Black continuous backdrop
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(root.c1.r * 0.42 + 0.03, root.c1.g * 0.28 + 0.015, root.c1.b * 0.48 + 0.05, 1.0) }
            GradientStop { position: 0.50; color: Qt.rgba(root.c2.r * 0.32 + 0.02, root.c2.g * 0.22 + 0.01, root.c2.b * 0.38 + 0.04, 1.0) }
            GradientStop { position: 1.0; color: "#050209" }
        }
        Image {
            anchors.fill: parent
            source: "noise.png"
            fillMode: Image.Tile
            opacity: 0.45
        }
    }

    // Main App Layout
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        anchors.bottomMargin: 0
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            // CLEAN LEFT SIDEBAR (Home, Search, Library, Playlists)
            ColumnLayout {
                Layout.fillWidth: false
                Layout.preferredWidth: 246
                Layout.minimumWidth: 246
                Layout.maximumWidth: 246
                Layout.fillHeight: true
                spacing: 10

                // Brand + Core Nav
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: navCol.implicitHeight + 24
                    radius: 14
                    color: Qt.rgba(0.06, 0.035, 0.105, 0.84)
                    border.width: 1
                    border.color: Qt.rgba(0.68, 0.42, 1.0, 0.13)

                    ColumnLayout {
                        id: navCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.bottomMargin: 8
                            spacing: 10

                            Rectangle {
                                width: 26; height: 26; radius: 13
                                color: root.cAccent
                                VecIcon { anchors.centerIn: parent; pathData: root.icoPlay; iconColor: "#000000"; size: 13 }
                                scale: brandMouse.containsMouse ? 1.12 : 1.0
                                rotation: brandMouse.containsMouse ? 10 : 0
                                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                                Behavior on rotation { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                MouseArea { id: brandMouse; anchors.fill: parent; hoverEnabled: true }
                            }

                            Text {
                                text: "SpotOffline"
                                color: "#ffffff"
                                font.pixelSize: 16
                                font.weight: Font.Bold
                                Layout.fillWidth: true
                            }
                        }

                        // Home
                        Rectangle {
                            Layout.fillWidth: true; height: 40; radius: 10
                            property bool isActive: backend.view === "home"
                            color: isActive ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.18)
                                            : (homeMa.containsMouse ? Qt.rgba(1,1,1,0.07) : "transparent")
                            border.width: isActive ? 1 : 0; border.color: Qt.rgba(1,1,1,0.09)
                            Behavior on color { ColorAnimation { duration: 150 } }
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 11
                                VecIcon { pathData: root.icoHome; iconColor: parent.parent.isActive ? root.cAccent : "#b8bcc6"; size: 18 }
                                Text { text: "Home"; color: parent.parent.isActive ? "#ffffff" : "#b8bcc6"; font.pixelSize: 14; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            }
                            MouseArea { id: homeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.setView("home") }
                        }

                        // Search
                        Rectangle {
                            Layout.fillWidth: true; height: 40; radius: 10
                            property bool isActive: backend.view === "search"
                            color: isActive ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.18)
                                            : (srchNavMa.containsMouse ? Qt.rgba(1,1,1,0.07) : "transparent")
                            border.width: isActive ? 1 : 0; border.color: Qt.rgba(1,1,1,0.09)
                            Behavior on color { ColorAnimation { duration: 150 } }
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 11
                                VecIcon { pathData: root.icoSearch; iconColor: parent.parent.isActive ? root.cAccent : "#b8bcc6"; size: 18 }
                                Text { text: "Search"; color: parent.parent.isActive ? "#ffffff" : "#b8bcc6"; font.pixelSize: 14; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            }
                            MouseArea {
                                id: srchNavMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { backend.setView("search"); searchField.forceActiveFocus(); }
                            }
                        }

                        // Library
                        Rectangle {
                            Layout.fillWidth: true; height: 40; radius: 10
                            property bool isActive: backend.view === "all" || backend.view === "liked"
                            color: isActive ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.18)
                                            : (libNavMa.containsMouse ? Qt.rgba(1,1,1,0.07) : "transparent")
                            border.width: isActive ? 1 : 0; border.color: Qt.rgba(1,1,1,0.09)
                            Behavior on color { ColorAnimation { duration: 150 } }
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 11
                                VecIcon { pathData: root.icoLibrary; iconColor: parent.parent.isActive ? root.cAccent : "#b8bcc6"; size: 17 }
                                Text { text: "Library"; color: parent.parent.isActive ? "#ffffff" : "#b8bcc6"; font.pixelSize: 14; font.weight: Font.DemiBold; Layout.fillWidth: true }
                                Rectangle {
                                    radius: 10; height: 20; width: Math.max(26, libCntTxt.implicitWidth + 14)
                                    color: Qt.rgba(1, 1, 1, 0.07)
                                    Text { id: libCntTxt; anchors.centerIn: parent; text: backend.totalCount; color: "#c5c9d2"; font.pixelSize: 11; font.weight: Font.DemiBold }
                                }
                            }
                            MouseArea { id: libNavMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.setView("all") }
                        }

                        // Settings
                        Rectangle {
                            id: settingsNav
                            Layout.fillWidth: true; height: 40; radius: 10
                            property bool isActive: backend.view === "settings"
                            color: isActive ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.18)
                                            : (setNavMa.containsMouse ? Qt.rgba(1,1,1,0.07) : "transparent")
                            border.width: isActive ? 1 : 0; border.color: Qt.rgba(1,1,1,0.09)
                            Behavior on color { ColorAnimation { duration: 150 } }
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 11
                                VecIcon { pathData: root.icoSettings; iconColor: settingsNav.isActive ? root.cAccent : "#b8bcc6"; size: 17 }
                                Text { text: "Settings"; color: settingsNav.isActive ? "#ffffff" : "#b8bcc6"; font.pixelSize: 14; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            }
                            MouseArea { id: setNavMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.setView("settings") }
                        }
                    }
                }

                // Playlists Card (Liked Songs + User Playlists)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 14
                    color: Qt.rgba(0.06, 0.035, 0.105, 0.84)
                    border.width: 1
                    border.color: Qt.rgba(0.68, 0.42, 1.0, 0.13)
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "PLAYLISTS"; color: Qt.rgba(1,1,1,0.45); font.pixelSize: 11; font.weight: Font.Bold
                                font.letterSpacing: 0.9; Layout.fillWidth: true; Layout.leftMargin: 4
                            }
                            Rectangle {
                                width: 28; height: 28; radius: 14
                                color: newPlMa.containsMouse ? Qt.rgba(1,1,1,0.10) : "transparent"
                                VecIcon { anchors.centerIn: parent; pathData: root.icoPlus; iconColor: "#c9cdd6"; size: 16 }
                                MouseArea {
                                    id: newPlMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.modalMode = "create_playlist"; playlistInput.text = ""; playlistInput.forceActiveFocus(); }
                                }
                            }
                        }

                        // Pinned Liked Songs row
                        Rectangle {
                            Layout.fillWidth: true; height: 48; radius: 10
                            property bool act: backend.view === "liked"
                            color: act ? Qt.rgba(1,1,1,0.13) : (likedSideMa.containsMouse ? Qt.rgba(1,1,1,0.07) : "transparent")
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 6; spacing: 10
                                Rectangle {
                                    width: 36; height: 36; radius: 8
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "#6d28d9" }
                                        GradientStop { position: 1.0; color: "#c084fc" }
                                    }
                                    VecIcon { anchors.centerIn: parent; pathData: root.icoHeart; iconColor: "#ffffff"; size: 16 }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    Text { text: "Liked Songs"; color: "#ffffff"; font.pixelSize: 13; font.weight: Font.DemiBold; Layout.fillWidth: true }
                                    Text { text: backend.likedCount + " songs"; color: Qt.rgba(1,1,1,0.48); font.pixelSize: 11 }
                                }
                            }
                            MouseArea { id: likedSideMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.setView("liked") }
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 3
                            model: backend.playlists
                            ScrollBar.vertical: ScrollBar {
                                width: 6; policy: ScrollBar.AsNeeded
                                background: Item {}
                                contentItem: Rectangle { implicitWidth: 6; radius: 3; color: Qt.rgba(1,1,1, parent.pressed ? 0.42 : (parent.hovered ? 0.28 : 0.15)) }
                            }
                            delegate: Rectangle {
                                width: ListView.view.width
                                height: 48; radius: 10
                                color: modelData.active ? Qt.rgba(1,1,1,0.13)
                                       : (plRowMa.containsMouse ? Qt.rgba(1,1,1,0.07) : "transparent")
                                Behavior on color { ColorAnimation { duration: 140 } }

                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 6; spacing: 10
                                    Rectangle {
                                        width: 36; height: 36; radius: 8
                                        color: modelData.active ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.25) : Qt.rgba(1,1,1,0.08)
                                        VecIcon { anchors.centerIn: parent; pathData: root.icoNote; iconColor: modelData.active ? root.cAccent : "#b8bcc6"; size: 16 }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 1
                                        Text { text: modelData.name; color: "#ffffff"; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                        Text { text: modelData.count + " songs"; color: Qt.rgba(1,1,1,0.48); font.pixelSize: 11 }
                                    }
                                }
                                MouseArea {
                                    id: plRowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.setView("playlist:" + modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            // MAIN CONTENT PANEL
            Rectangle {
                Layout.fillWidth: true
                Layout.minimumWidth: 380
                Layout.fillHeight: true
                radius: 12
                color: "#07030d"
                border.width: 1
                border.color: Qt.rgba(0.68, 0.42, 1.0, 0.13)
                clip: true

                // Full-height continuous blurred cover backdrop + Purple-Black scrim + fine grain
                Item {
                    id: backdropCrossfade
                    anchors.fill: parent
                    clip: true
                    property string slot: "A"
                    property string lastUrl: ""

                    function updateCover(url) {
                        if (url === lastUrl) return;
                        lastUrl = url;
                        if (!url) { bgImgA.opacity = 0; bgImgB.opacity = 0; return; }
                        if (slot === "A") { bgImgB.source = url; bgImgB.opacity = 0.65; bgImgA.opacity = 0; slot = "B"; }
                        else { bgImgA.source = url; bgImgA.opacity = 0.65; bgImgB.opacity = 0; slot = "A"; }
                    }

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(root.c1.r, root.c1.g, root.c1.b, 0.72) }
                            GradientStop { position: 0.48; color: Qt.rgba(root.c2.r, root.c2.g, root.c2.b, 0.50) }
                            GradientStop { position: 1.0; color: "#06030a" }
                        }
                    }

                    Image {
                        id: bgImgA; anchors.fill: parent; sourceSize: Qt.size(96, 96); fillMode: Image.PreserveAspectCrop
                        opacity: 0; visible: opacity > 0.01
                        Behavior on opacity { NumberAnimation { duration: 1000; easing.type: Easing.OutCubic } }
                        layer.enabled: true; layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 44; saturation: 0.25 }
                    }
                    Image {
                        id: bgImgB; anchors.fill: parent; sourceSize: Qt.size(96, 96); fillMode: Image.PreserveAspectCrop
                        opacity: 0; visible: opacity > 0.01
                        Behavior on opacity { NumberAnimation { duration: 1000; easing.type: Easing.OutCubic } }
                        layer.enabled: true; layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 44; saturation: 0.25 }
                    }

                    // Continuous translucent purple-black veil (no sharp cutoff)
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(0.06, 0.025, 0.12, 0.46) }
                            GradientStop { position: 0.40; color: Qt.rgba(0.045, 0.018, 0.09, 0.68) }
                            GradientStop { position: 0.75; color: Qt.rgba(0.032, 0.014, 0.065, 0.84) }
                            GradientStop { position: 1.0; color: Qt.rgba(0.025, 0.012, 0.048, 0.93) }
                        }
                    }

                    Image {
                        anchors.fill: parent
                        source: "noise.png"
                        fillMode: Image.Tile
                        opacity: 0.55
                    }
                }

                // 1) HOME VIEW
                ScrollView {
                    id: homeView
                    property bool activeView: backend.view === "home"
                    visible: activeView || opacity > 0.01
                    enabled: activeView
                    opacity: activeView ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    transform: Translate {
                        y: homeView.activeView ? 0 : 10
                        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }
                    anchors.fill: parent
                    contentWidth: availableWidth
                    clip: true
                    ScrollBar.vertical: ScrollBar {
                        width: 6; policy: ScrollBar.AsNeeded
                        background: Item {}
                        contentItem: Rectangle { implicitWidth: 6; radius: 3; color: Qt.rgba(1,1,1, parent.pressed ? 0.42 : (parent.hovered ? 0.28 : 0.15)) }
                    }

                    ColumnLayout {
                        width: parent.width
                        spacing: 22

                        Item { height: 4 }

                        // Greeting Banner (left-aligned)
                        ColumnLayout {
                            Layout.fillWidth: true; Layout.leftMargin: 24; Layout.rightMargin: 24; spacing: 4
                            Text {
                                text: backend.greetingText
                                color: "#ffffff"
                                font.pixelSize: 28
                                font.weight: Font.ExtraBold
                                horizontalAlignment: Text.AlignLeft
                                Layout.fillWidth: true
                            }
                            Text {
                                text: backend.totalCount + " songs in your offline library"
                                color: Qt.rgba(1, 1, 1, 0.62)
                                font.pixelSize: 13
                                horizontalAlignment: Text.AlignLeft
                                Layout.fillWidth: true
                            }
                        }

                        // Recently Played (or Recently Added fallback when empty)
                        ColumnLayout {
                            id: recentSec
                            Layout.fillWidth: true; Layout.leftMargin: 24; Layout.rightMargin: 24; spacing: 10
                            property var feed: backend.recentlyPlayed.length > 0 ? backend.recentlyPlayed : backend.recentlyAdded
                            Text {
                                text: backend.recentlyPlayed.length > 0 ? "Recently Played" : "Recently Added"
                                color: "#ffffff"; font.pixelSize: 17; font.weight: Font.Bold
                            }

                            Grid {
                                id: recentGrid
                                visible: recentSec.feed.length > 0
                                Layout.fillWidth: true
                                columns: Math.max(2, Math.floor(width / 225))
                                columnSpacing: 10; rowSpacing: 10
                                Repeater {
                                    model: recentSec.feed
                                    delegate: Item {
                                        width: Math.max(165, (recentGrid.width - (recentGrid.columns - 1) * 10) / recentGrid.columns)
                                        height: 60
                                        property bool cur: backend.currentPath === modelData.path
                                        Rectangle {
                                            id: recCard
                                            anchors.fill: parent
                                            radius: 10
                                            color: parent.cur ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.18)
                                                              : (recMa.containsMouse ? Qt.rgba(0.75, 0.50, 1.0, 0.15) : Qt.rgba(1, 1, 1, 0.055))
                                            border.width: 1
                                            border.color: parent.cur ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.42)
                                                                     : (recMa.containsMouse ? Qt.rgba(0.75, 0.50, 1.0, 0.28) : Qt.rgba(1, 1, 1, 0.06))
                                            transform: Translate {
                                                y: recMa.containsMouse ? -2 : 0
                                                Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                            }
                                            Behavior on color { ColorAnimation { duration: 150 } }
                                            Behavior on border.color { ColorAnimation { duration: 150 } }

                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: 6; spacing: 10
                                                Item {
                                                    width: 48; height: 48
                                                    RoundedCover { anchors.fill: parent; sourceUrl: modelData.coverUrl; radius: 8; fallbackSize: 18 }
                                                    Rectangle {
                                                        anchors.fill: parent; radius: 8; color: Qt.rgba(0.05, 0.02, 0.10, 0.52)
                                                        opacity: recMa.containsMouse ? 1.0 : 0.0
                                                        Behavior on opacity { NumberAnimation { duration: 140 } }
                                                        VecIcon { anchors.centerIn: parent; pathData: (cur && backend.isPlaying) ? root.icoPause : root.icoPlay; iconColor: "#ffffff"; size: 16 }
                                                    }
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; spacing: 2
                                                    Text { text: modelData.title; color: cur ? root.cAccent : "#ffffff"; font.pixelSize: 13; font.weight: Font.Bold; elide: Text.ElideRight; Layout.fillWidth: true }
                                                    Text { text: modelData.artist; color: Qt.rgba(1,1,1,0.62); font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                                                }
                                            }
                                            MouseArea { id: recMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.playTrack(modelData.path) }
                                        }
                                    }
                                }
                            }
                        }

                        // Most Played Section
                        ColumnLayout {
                            visible: backend.mostPlayed.length > 0
                            Layout.fillWidth: true; Layout.leftMargin: 24; Layout.rightMargin: 24; spacing: 10
                            Text { text: "Most Played"; color: "#ffffff"; font.pixelSize: 17; font.weight: Font.Bold }

                            Grid {
                                id: mpGrid
                                Layout.fillWidth: true
                                columns: Math.max(2, Math.floor(width / 225))
                                columnSpacing: 10; rowSpacing: 10
                                Repeater {
                                    model: backend.mostPlayed
                                    delegate: Item {
                                        width: Math.max(165, (mpGrid.width - (mpGrid.columns - 1) * 10) / mpGrid.columns)
                                        height: 60
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 10
                                            color: mpMa.containsMouse ? Qt.rgba(0.75, 0.50, 1.0, 0.15) : Qt.rgba(1, 1, 1, 0.055)
                                            border.width: 1; border.color: mpMa.containsMouse ? Qt.rgba(0.75, 0.50, 1.0, 0.28) : Qt.rgba(1, 1, 1, 0.06)
                                            transform: Translate {
                                                y: mpMa.containsMouse ? -2 : 0
                                                Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                            }
                                            Behavior on color { ColorAnimation { duration: 150 } }
                                            Behavior on border.color { ColorAnimation { duration: 150 } }

                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: 6; spacing: 10
                                                RoundedCover { width: 48; height: 48; sourceUrl: modelData.coverUrl; radius: 8; fallbackSize: 18 }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; spacing: 2
                                                    Text { text: modelData.title; color: "#ffffff"; font.pixelSize: 13; font.weight: Font.Bold; elide: Text.ElideRight; Layout.fillWidth: true }
                                                    Text { text: modelData.artist + " · " + modelData.playCount + " plays"; color: Qt.rgba(1,1,1,0.62); font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                                                }
                                            }
                                            MouseArea { id: mpMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.playTrack(modelData.path) }
                                        }
                                    }
                                }
                            }
                        }

                        // Your Playlists Section (compact cards + gentle hover play badge)
                        ColumnLayout {
                            Layout.fillWidth: true; Layout.leftMargin: 24; Layout.rightMargin: 24; spacing: 10
                            Text { text: "Your Playlists"; color: "#ffffff"; font.pixelSize: 17; font.weight: Font.Bold }

                            Grid {
                                id: plGrid
                                Layout.fillWidth: true
                                columns: Math.max(2, Math.floor(width / 165))
                                columnSpacing: 12; rowSpacing: 12
                                Repeater {
                                    model: backend.playlistCards
                                    delegate: Item {
                                        width: Math.max(138, (plGrid.width - (plGrid.columns - 1) * 12) / plGrid.columns)
                                        height: 174
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 12
                                            color: plCardMa.containsMouse ? Qt.rgba(0.75, 0.50, 1.0, 0.14) : Qt.rgba(1, 1, 1, 0.055)
                                            border.width: 1; border.color: plCardMa.containsMouse ? Qt.rgba(0.75, 0.50, 1.0, 0.28) : Qt.rgba(1, 1, 1, 0.07)
                                            scale: plCardMa.containsMouse ? 1.025 : 1.0
                                            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                            Behavior on color { ColorAnimation { duration: 160 } }

                                            ColumnLayout {
                                                anchors.fill: parent; anchors.margins: 10; spacing: 8
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 8
                                                    gradient: Gradient {
                                                        GradientStop { position: 0.0; color: modelData.isLiked ? "#6d28d9" : root.c1 }
                                                        GradientStop { position: 1.0; color: modelData.isLiked ? "#c084fc" : root.c2 }
                                                    }
                                                    RoundedCover {
                                                        anchors.fill: parent
                                                        sourceUrl: modelData.coverUrl
                                                        radius: 8
                                                        fallbackBg: "transparent"
                                                        fallbackPath: modelData.isLiked ? root.icoHeart : root.icoNote
                                                        fallbackColor: "#ffffff"
                                                        fallbackSize: 34
                                                    }
                                                    // Gentle Play badge on hover
                                                    Rectangle {
                                                        width: 34; height: 34; radius: 17
                                                        color: root.cAccent
                                                        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 8
                                                        anchors.bottomMargin: plCardMa.containsMouse ? 8 : 2
                                                        opacity: plCardMa.containsMouse ? 1.0 : 0.0
                                                        Behavior on opacity { NumberAnimation { duration: 180 } }
                                                        Behavior on anchors.bottomMargin { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                                        VecIcon { anchors.centerIn: parent; pathData: root.icoPlay; iconColor: "#090312"; size: 15 }
                                                    }
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; spacing: 2
                                                    Text { text: modelData.name; color: "#ffffff"; font.pixelSize: 13; font.weight: Font.Bold; elide: Text.ElideRight; Layout.fillWidth: true }
                                                    Text { text: modelData.count + " songs"; color: Qt.rgba(1,1,1,0.58); font.pixelSize: 11 }
                                                }
                                            }
                                            MouseArea { id: plCardMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.setView(modelData.id) }
                                        }
                                    }
                                }
                            }
                        }

                        // Quick Picks Section (compact 2-column track picks below playlists)
                        ColumnLayout {
                            visible: backend.quickPicksHome.length > 0
                            Layout.fillWidth: true; Layout.leftMargin: 24; Layout.rightMargin: 24; spacing: 10
                            Text { text: "Quick Picks"; color: "#ffffff"; font.pixelSize: 17; font.weight: Font.Bold }

                            Grid {
                                id: qpGrid
                                Layout.fillWidth: true
                                columns: Math.max(1, Math.floor(width / 280))
                                columnSpacing: 10; rowSpacing: 8
                                Repeater {
                                    model: backend.quickPicksHome
                                    delegate: Item {
                                        width: Math.max(220, (qpGrid.width - (qpGrid.columns - 1) * 10) / qpGrid.columns)
                                        height: 54
                                        property bool cur: backend.currentPath === modelData.path
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 10
                                            color: parent.cur ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.17)
                                                              : (qpRowMa.containsMouse ? Qt.rgba(0.75, 0.50, 1.0, 0.13) : Qt.rgba(1, 1, 1, 0.045))
                                            border.width: 1
                                            border.color: parent.cur ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.36)
                                                                     : (qpRowMa.containsMouse ? Qt.rgba(0.75, 0.50, 1.0, 0.24) : Qt.rgba(1, 1, 1, 0.05))
                                            Behavior on color { ColorAnimation { duration: 150 } }
                                            Behavior on border.color { ColorAnimation { duration: 150 } }

                                            RowLayout {
                                                anchors.fill: parent; anchors.leftMargin: 7; anchors.rightMargin: 12; spacing: 10
                                                Item {
                                                    width: 40; height: 40
                                                    RoundedCover { anchors.fill: parent; sourceUrl: modelData.coverUrl; radius: 8; fallbackSize: 16 }
                                                    Rectangle {
                                                        anchors.fill: parent; radius: 8; color: Qt.rgba(0.05, 0.02, 0.10, 0.52)
                                                        opacity: qpRowMa.containsMouse ? 1.0 : 0.0
                                                        Behavior on opacity { NumberAnimation { duration: 140 } }
                                                        VecIcon { anchors.centerIn: parent; pathData: (cur && backend.isPlaying) ? root.icoPause : root.icoPlay; iconColor: "#ffffff"; size: 14 }
                                                    }
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; spacing: 2
                                                    Text { text: modelData.title; color: cur ? root.cAccent : "#ffffff"; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                                    Text { text: modelData.artist; color: Qt.rgba(1,1,1,0.58); font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                                                }
                                                Text { text: modelData.durationText; color: Qt.rgba(1,1,1,0.50); font.pixelSize: 11 }
                                            }
                                            MouseArea { id: qpRowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.playTrack(modelData.path) }
                                        }
                                    }
                                }
                            }
                        }

                        Item { height: 18 }
                    }
                }

                // 2) SETTINGS VIEW (Folders, Telegram Import, Tray Setting)
                ScrollView {
                    id: settingsView
                    property bool activeView: backend.view === "settings"
                    visible: activeView || opacity > 0.01
                    enabled: activeView
                    opacity: activeView ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    transform: Translate {
                        y: settingsView.activeView ? 0 : 10
                        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }
                    anchors.fill: parent
                    contentWidth: availableWidth
                    clip: true
                    ScrollBar.vertical: ScrollBar {
                        width: 6; policy: ScrollBar.AsNeeded
                        background: Item {}
                        contentItem: Rectangle { implicitWidth: 6; radius: 3; color: Qt.rgba(1,1,1, parent.pressed ? 0.42 : (parent.hovered ? 0.28 : 0.15)) }
                    }

                    ColumnLayout {
                        width: Math.min(720, parent.width - 48)
                        x: 24; y: 20
                        spacing: 18

                        Text { text: "Settings"; color: "#ffffff"; font.pixelSize: 28; font.weight: Font.ExtraBold }

                        // Telegram Import Card
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: tgCardCol.implicitHeight + 32; radius: 14
                            color: Qt.rgba(1,1,1,0.06); border.width: 1; border.color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.28)
                            ColumnLayout {
                                id: tgCardCol; anchors.fill: parent; anchors.margins: 16; spacing: 10
                                Text { text: "Import from Telegram Export"; color: "#ffffff"; font.pixelSize: 16; font.weight: Font.Bold }
                                Text {
                                    text: "Select a Telegram ChatExport folder (result.json or HTML). SpotOffline fixes audio extensions, embeds separate cover images directly into your tracks, and keeps your Telegram Playlist in exact chat order."
                                    color: Qt.rgba(1,1,1,0.68); font.pixelSize: 13; wrapMode: Text.WordWrap; Layout.fillWidth: true
                                }
                                Rectangle {
                                    width: 210; height: 38; radius: 19; color: root.cAccent
                                    scale: tgSetMa.pressed ? 0.95 : (tgSetMa.containsMouse ? 1.03 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 150 } }
                                    Text { anchors.centerIn: parent; text: "Import Telegram Export"; color: "#000000"; font.pixelSize: 13; font.weight: Font.Bold }
                                    MouseArea { id: tgSetMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.importTelegramExport() }
                                }
                            }
                        }

                        // Music Folders Card
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: fldCardCol.implicitHeight + 32; radius: 14
                            color: Qt.rgba(1,1,1,0.06); border.width: 1; border.color: Qt.rgba(1,1,1,0.08)
                            ColumnLayout {
                                id: fldCardCol; anchors.fill: parent; anchors.margins: 16; spacing: 12
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Music Folders"; color: "#ffffff"; font.pixelSize: 16; font.weight: Font.Bold; Layout.fillWidth: true }
                                    Rectangle {
                                        width: 96; height: 32; radius: 16; color: resSetMa.containsMouse ? Qt.rgba(1,1,1,0.14) : Qt.rgba(1,1,1,0.08)
                                        Text { anchors.centerIn: parent; text: "↻ Rescan"; color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        MouseArea { id: resSetMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.rescan() }
                                    }
                                }

                                Repeater {
                                    model: backend.folders
                                    delegate: Rectangle {
                                        Layout.fillWidth: true; height: 38; radius: 10
                                        color: Qt.rgba(0,0,0,0.28); border.width: 1; border.color: Qt.rgba(1,1,1,0.06)
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8; spacing: 8
                                            Text { text: modelData.path; color: "#d5d8e0"; font.pixelSize: 12; elide: Text.ElideMiddle; Layout.fillWidth: true }
                                            Rectangle {
                                                width: 26; height: 26; radius: 13; color: rmSetFldMa.containsMouse ? Qt.rgba(1,0.3,0.3,0.25) : "transparent"
                                                VecIcon { anchors.centerIn: parent; pathData: root.icoClose; iconColor: "#c8ccd6"; size: 13 }
                                                MouseArea { id: rmSetFldMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.removeFolder(modelData.path) }
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    spacing: 10
                                    Rectangle {
                                        width: 132; height: 36; radius: 18; color: addFSetMa.containsMouse ? Qt.rgba(1,1,1,0.16) : Qt.rgba(1,1,1,0.09)
                                        Text { anchors.centerIn: parent; text: "+ Add Folder"; color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        MouseArea { id: addFSetMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.pickFolder() }
                                    }
                                    Rectangle {
                                        width: 132; height: 36; radius: 18; color: addFilesSetMa.containsMouse ? Qt.rgba(1,1,1,0.16) : Qt.rgba(1,1,1,0.09)
                                        Text { anchors.centerIn: parent; text: "+ Add Files"; color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        MouseArea { id: addFilesSetMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.pickFiles() }
                                    }
                                }
                            }
                        }

                        // Window Behavior Card
                        Rectangle {
                            Layout.fillWidth: true; height: 64; radius: 14
                            color: Qt.rgba(1,1,1,0.06); border.width: 1; border.color: Qt.rgba(1,1,1,0.08)
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 16; spacing: 12
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 2
                                    Text { text: "Minimize to System Tray"; color: "#ffffff"; font.pixelSize: 14; font.weight: Font.Bold }
                                    Text { text: "Keep playing and updating Windows SMTC when closing window"; color: Qt.rgba(1,1,1,0.58); font.pixelSize: 12 }
                                }
                                Rectangle {
                                    width: 46; height: 26; radius: 13
                                    color: backend.minimizeToTray ? root.cAccent : Qt.rgba(1,1,1,0.22)
                                    Behavior on color { ColorAnimation { duration: 180 } }
                                    Rectangle {
                                        width: 20; height: 20; radius: 10; color: "#ffffff"; y: 3
                                        x: backend.minimizeToTray ? 23 : 3
                                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.setMinimizeToTray(!backend.minimizeToTray) }
                                }
                            }
                        }

                        Item { height: 20 }
                    }
                }

                // 3) SEARCH / LIBRARY / PLAYLIST VIEW
                ColumnLayout {
                    id: listViewContainer
                    property bool activeView: backend.view !== "home" && backend.view !== "settings"
                    visible: activeView || opacity > 0.01
                    enabled: activeView
                    opacity: activeView ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    transform: Translate {
                        y: listViewContainer.activeView ? 0 : 10
                        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }
                    anchors.fill: parent
                    spacing: 0

                    Timer {
                        id: searchDebounce
                        interval: 75
                        onTriggered: backend.setSearch(searchField.text)
                    }

                    // Top Search + Sort Bar
                    Rectangle {
                        Layout.fillWidth: true; height: 64; z: 20
                        color: mainList.contentY > 10 ? Qt.rgba(0.055, 0.028, 0.10, 0.92) : "transparent"
                        Behavior on color { ColorAnimation { duration: 200 } }

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 20; anchors.rightMargin: 20; spacing: 12

                            Rectangle {
                                id: searchBox
                                Layout.fillWidth: true
                                Layout.preferredWidth: (backend.view === "search" || searchField.activeFocus) ? 520 : 380
                                Layout.maximumWidth: (backend.view === "search" || searchField.activeFocus) ? 520 : 380
                                Behavior on Layout.preferredWidth { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                                Behavior on Layout.maximumWidth { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                                height: 38; radius: 19
                                color: searchField.activeFocus ? Qt.rgba(0.66, 0.36, 0.98, 0.16)
                                                               : (searchBoxMa.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.075))
                                border.width: searchField.activeFocus ? 1.5 : 1
                                border.color: searchField.activeFocus ? root.cAccent : Qt.rgba(0.68, 0.42, 1.0, 0.18)
                                Behavior on color { ColorAnimation { duration: 180 } }
                                Behavior on border.color { ColorAnimation { duration: 180 } }

                                MouseArea {
                                    id: searchBoxMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.IBeamCursor
                                    onClicked: searchField.forceActiveFocus()
                                }

                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 10; spacing: 8
                                    VecIcon {
                                        Layout.preferredWidth: 16; Layout.preferredHeight: 16
                                        pathData: root.icoSearch
                                        iconColor: searchField.activeFocus ? root.cAccent : "#b8bcc6"
                                        size: 16
                                        scale: searchField.activeFocus ? 1.12 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                                    }
                                    TextInput {
                                        id: searchField; Layout.fillWidth: true; color: "#ffffff"; font.pixelSize: 13; clip: true; selectByMouse: true
                                        onTextChanged: {
                                            if (text === "") { searchDebounce.stop(); backend.setSearch(""); }
                                            else searchDebounce.restart();
                                        }
                                        Text {
                                            visible: !searchField.text
                                            width: parent.width; elide: Text.ElideRight
                                            text: "Search songs, artists... (Ctrl+F)"
                                            color: Qt.rgba(1,1,1,0.42); font.pixelSize: 13
                                        }
                                    }
                                    Rectangle {
                                        visible: Layout.preferredWidth > 1
                                        Layout.preferredWidth: searchField.text.length > 0 ? (srchCntTxt.implicitWidth + 14) : 0
                                        Layout.preferredHeight: 20
                                        radius: 10
                                        color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.22)
                                        opacity: searchField.text.length > 0 ? 1.0 : 0.0
                                        scale: searchField.text.length > 0 ? 1.0 : 0.85
                                        clip: true
                                        Behavior on Layout.preferredWidth { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                        Behavior on opacity { NumberAnimation { duration: 160 } }
                                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                                        Text { id: srchCntTxt; anchors.centerIn: parent; text: backend.tracks.length + " found"; color: "#e9d5ff"; font.pixelSize: 10; font.weight: Font.Bold }
                                    }
                                    Rectangle {
                                        Layout.preferredWidth: searchField.text.length > 0 ? 20 : 0
                                        Layout.preferredHeight: 20
                                        radius: 10
                                        color: clrSrchMa.containsMouse ? Qt.rgba(1,1,1,0.22) : Qt.rgba(1,1,1,0.12)
                                        opacity: searchField.text.length > 0 ? 1.0 : 0.0
                                        scale: searchField.text.length > 0 ? 1.0 : 0.5
                                        visible: opacity > 0.01
                                        Behavior on opacity { NumberAnimation { duration: 150 } }
                                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                                        VecIcon { anchors.centerIn: parent; pathData: root.icoClose; iconColor: "#ffffff"; size: 11 }
                                        MouseArea {
                                            id: clrSrchMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: { searchDebounce.stop(); searchField.text = ""; searchField.forceActiveFocus(); }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Item {
                                width: sortTrig.width; height: 34
                                Rectangle {
                                    id: sortTrig; width: sortTrigRow.implicitWidth + 24; height: 34; radius: 17
                                    color: sortTrigMa.containsMouse ? Qt.rgba(1,1,1,0.14) : Qt.rgba(1,1,1,0.08)
                                    border.width: 1; border.color: Qt.rgba(1,1,1,0.09)
                                    RowLayout {
                                        id: sortTrigRow; anchors.centerIn: parent; spacing: 6
                                        Text { text: root.sortLabel(backend.sortBy); color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        VecIcon {
                                            pathData: root.icoChevron; iconColor: "#c8ccd6"; size: 15
                                            rotation: root.sortMenuOpen ? 180 : 0
                                            Behavior on rotation { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                        }
                                    }
                                    MouseArea { id: sortTrigMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.sortMenuOpen = !root.sortMenuOpen }
                                }

                                Rectangle {
                                    id: sortDropMenu
                                    width: 184; height: sortCol.implicitHeight + 12
                                    anchors.right: parent.right; anchors.top: sortTrig.bottom; anchors.topMargin: root.sortMenuOpen ? 6 : 0
                                    radius: 12; color: Qt.rgba(0.08, 0.045, 0.14, 0.97); border.width: 1; border.color: Qt.rgba(0.68, 0.42, 1.0, 0.22)
                                    opacity: root.sortMenuOpen ? 1.0 : 0.0; scale: root.sortMenuOpen ? 1.0 : 0.94; visible: opacity > 0.01
                                    Behavior on opacity { NumberAnimation { duration: 160 } }
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    Column {
                                        id: sortCol; anchors.fill: parent; anchors.margins: 6; spacing: 2
                                        Repeater {
                                            model: [
                                                { key: "recent", label: "Recently Added" },
                                                { key: "title", label: "Title (A–Z)" },
                                                { key: "artist", label: "Artist (A–Z)" },
                                                { key: "duration", label: "Duration" }
                                            ]
                                            delegate: Rectangle {
                                                width: parent.width; height: 34; radius: 8
                                                property bool active: backend.sortBy === modelData.key
                                                color: optMa.containsMouse ? Qt.rgba(1,1,1,0.09) : (active ? Qt.rgba(1,1,1,0.05) : "transparent")
                                                RowLayout {
                                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                                    Text { text: modelData.label; color: active ? root.cAccent : "#d5d8e0"; font.pixelSize: 12; font.weight: Font.DemiBold; Layout.fillWidth: true }
                                                    Text { visible: active; text: "✓"; color: root.cAccent; font.pixelSize: 12; font.weight: Font.Bold }
                                                }
                                                MouseArea { id: optMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { backend.setSortBy(modelData.key); root.sortMenuOpen = false; } }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    ListView {
                        id: mainList
                        Layout.fillWidth: true; Layout.fillHeight: true
                        leftMargin: 20; rightMargin: 20; bottomMargin: 20
                        clip: true; spacing: 3
                        model: backend.tracks
                        transform: Translate { id: mainListTranslate; y: 0 }
                        ParallelAnimation {
                            id: searchRevealAnim
                            NumberAnimation { target: mainList; property: "opacity"; from: 0.42; to: 1.0; duration: 190; easing.type: Easing.OutCubic }
                            NumberAnimation { target: mainListTranslate; property: "y"; from: 10; to: 0; duration: 220; easing.type: Easing.OutCubic }
                        }
                        ScrollBar.vertical: ScrollBar {
                            width: 6; policy: ScrollBar.AsNeeded
                            background: Item {}
                            contentItem: Rectangle { implicitWidth: 6; radius: 3; color: Qt.rgba(1,1,1, parent.pressed ? 0.42 : (parent.hovered ? 0.28 : 0.15)) }
                        }

                        header: ColumnLayout {
                            width: mainList.width - 40
                            spacing: 14

                            Item { Layout.preferredHeight: 4 }

                            RowLayout {
                                Layout.fillWidth: true; spacing: backend.view === "search" ? 0 : 20
                                Item {
                                    width: backend.view === "search" ? 0 : 146
                                    height: backend.view === "search" ? 0 : 136
                                    opacity: backend.view === "search" ? 0.0 : 1.0
                                    visible: width > 1
                                    clip: true
                                    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                    Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                    Behavior on opacity { NumberAnimation { duration: 160 } }
                                    Rectangle {
                                        width: 122; height: 122; radius: 61
                                        x: backend.isPlaying && backend.heroCoverUrl ? 22 : 8; y: 7
                                        color: "#111216"; border.width: 2; border.color: Qt.rgba(1,1,1,0.10)
                                        Behavior on x { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                                        Rectangle {
                                            anchors.centerIn: parent; width: 38; height: 38; radius: 19; color: root.c1
                                            Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: "#09090c" }
                                        }
                                        RotationAnimation on rotation {
                                            from: 0; to: 360; duration: 7000; loops: Animation.Infinite
                                            running: backend.isPlaying && root.visible && !root.immersiveOpen
                                        }
                                    }
                                    Rectangle {
                                        width: 134; height: 134; radius: 14
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: backend.isLikedView ? "#6d28d9" : root.cAccent }
                                            GradientStop { position: 1.0; color: backend.isLikedView ? "#c084fc" : root.c1 }
                                        }
                                        RoundedCover {
                                            anchors.fill: parent; sourceUrl: backend.heroCoverUrl; radius: 14; fallbackBg: "transparent"
                                            fallbackPath: backend.isLikedView ? root.icoHeart : root.icoNote; fallbackColor: "#ffffff"; fallbackSize: 48
                                            showShadow: true; shadowColor: Qt.rgba(0,0,0,0.65)
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 6; Layout.alignment: Qt.AlignBottom
                                    Text { text: backend.view === "search" ? "SEARCH RESULTS" : backend.heroKind; color: Qt.rgba(1,1,1,0.78); font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 1.2 }
                                    Text { text: backend.view === "search" ? (searchField.text ? "Results for \"" + searchField.text + "\"" : "Search Library") : backend.heroTitle; color: "#ffffff"; font.pixelSize: 32; font.weight: Font.ExtraBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                    Text { text: backend.heroSub; color: Qt.rgba(1,1,1,0.68); font.pixelSize: 13 }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 12
                                Rectangle {
                                    width: 48; height: 48; radius: 24; color: root.cAccent
                                    scale: playAllMa.pressed ? 0.92 : (playAllMa.containsMouse ? 1.08 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                                    VecIcon { anchors.centerIn: parent; pathData: root.icoPlay; iconColor: "#000000"; size: 20 }
                                    MouseArea { id: playAllMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.playAll() }
                                }
                                Rectangle {
                                    width: 116; height: 34; radius: 17
                                    color: shufAllMa.containsMouse ? Qt.rgba(1,1,1,0.14) : Qt.rgba(1,1,1,0.08)
                                    border.width: 1; border.color: Qt.rgba(1,1,1,0.10)
                                    Text { anchors.centerIn: parent; text: "Shuffle Play"; color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                    MouseArea { id: shufAllMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.shufflePlay() }
                                }
                                Rectangle {
                                    visible: backend.isPlaylistView
                                    width: 118; height: 34; radius: 17
                                    color: delPlMa.containsMouse ? Qt.rgba(1,0.3,0.3,0.20) : Qt.rgba(1,1,1,0.06)
                                    border.width: 1; border.color: Qt.rgba(1,0.4,0.4,0.28)
                                    Text { anchors.centerIn: parent; text: "Delete Playlist"; color: "#ff8a8a"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                    MouseArea { id: delPlMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.deleteCurrentPlaylist() }
                                }
                            }

                            Column {
                                Layout.fillWidth: true; Layout.bottomMargin: 4
                                RowLayout {
                                    width: parent.width; height: 30; spacing: 12
                                    Text { text: "#"; color: Qt.rgba(1,1,1,0.45); font.pixelSize: 11; font.weight: Font.Bold; horizontalAlignment: Text.AlignHCenter; Layout.preferredWidth: 38 }
                                    Text { text: "TITLE"; color: Qt.rgba(1,1,1,0.45); font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 0.8; Layout.fillWidth: true; Layout.preferredWidth: 200 }
                                    Text { text: "ALBUM"; color: Qt.rgba(1,1,1,0.45); font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 0.8; Layout.fillWidth: true; Layout.preferredWidth: 110 }
                                    Item { Layout.preferredWidth: 68 }
                                    Text { text: "TIME"; color: Qt.rgba(1,1,1,0.45); font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 0.8; horizontalAlignment: Text.AlignRight; Layout.preferredWidth: 52; Layout.rightMargin: 8 }
                                }
                                Rectangle { width: parent.width; height: 1; color: Qt.rgba(1,1,1,0.07) }
                            }
                        }

                        footer: Item {
                            width: mainList.width - 40
                            height: backend.tracks.length === 0 ? 180 : 12
                            Column {
                                visible: backend.tracks.length === 0
                                anchors.centerIn: parent; spacing: 8
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "No tracks found"; color: "#ffffff"; font.pixelSize: 18; font.weight: Font.Bold }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "Go to Settings (⚙) to add a folder or import from Telegram."
                                    color: Qt.rgba(1,1,1,0.6); font.pixelSize: 13
                                }
                            }
                        }

                        delegate: Rectangle {
                            id: rowRect
                            width: mainList.width - 40
                            height: 54; radius: 10
                            property bool isCur: backend.currentPath === modelData.path
                            property bool isLiked: root.likedMap[modelData.path] === true
                            property bool hovered: rowHover.hovered || rowMa.containsMouse || rowLikeMa.containsMouse || rowPlMa.containsMouse || rowPlayIconMa.containsMouse
                            color: isCur ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.16)
                                         : (hovered ? Qt.rgba(0.75, 0.50, 1.0, 0.11) : "transparent")
                            border.width: isCur ? 1 : 0
                            border.color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.34)
                            Behavior on color { ColorAnimation { duration: 140 } }

                            HoverHandler { id: rowHover }

                            MouseArea {
                                id: rowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: backend.playTrack(modelData.path)
                            }

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 12

                                Item {
                                    Layout.preferredWidth: 38; height: 24
                                    Text { anchors.centerIn: parent; visible: !rowRect.isCur && !rowRect.hovered; text: index + 1; color: Qt.rgba(1,1,1,0.45); font.pixelSize: 13 }
                                    Row {
                                        anchors.centerIn: parent; visible: rowRect.isCur && !rowRect.hovered; spacing: 2.5; height: 14
                                        Repeater {
                                            model: [0, 150, 300]
                                            delegate: Rectangle {
                                                width: 3; radius: 1.5; color: root.cAccent; anchors.bottom: parent.bottom
                                                height: backend.isPlaying ? 14 : 4
                                                SequentialAnimation on height {
                                                    running: rowRect.isCur && backend.isPlaying && root.visible
                                                    loops: Animation.Infinite
                                                    PauseAnimation { duration: modelData }
                                                    NumberAnimation { from: 4; to: 14; duration: 360; easing.type: Easing.InOutQuad }
                                                    NumberAnimation { from: 14; to: 4; duration: 360; easing.type: Easing.InOutQuad }
                                                }
                                            }
                                        }
                                    }
                                    VecIcon {
                                        anchors.centerIn: parent; visible: rowRect.hovered
                                        pathData: (rowRect.isCur && backend.isPlaying) ? root.icoPause : root.icoPlay
                                        iconColor: "#ffffff"; size: 15
                                        MouseArea {
                                            id: rowPlayIconMa
                                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: function(m) {
                                                m.accepted = true;
                                                if (rowRect.isCur) backend.togglePlayPause();
                                                else backend.playTrack(modelData.path);
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true; Layout.preferredWidth: 200; spacing: 12
                                    Item {
                                        width: 40; height: 40
                                        scale: rowRect.hovered ? 1.06 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                        RoundedCover { anchors.fill: parent; sourceUrl: modelData.coverUrl; radius: 8; fallbackSize: 18; fallbackColor: "#9ca3af" }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 2
                                        Text { text: modelData.title; color: rowRect.isCur ? root.cAccent : "#ffffff"; font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                        Text { text: modelData.artist; color: Qt.rgba(1,1,1,0.62); font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                                    }
                                }

                                Text { text: modelData.album; color: Qt.rgba(1,1,1,0.55); font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true; Layout.preferredWidth: 110 }

                                Row {
                                    Layout.preferredWidth: 68; spacing: 4
                                    opacity: (rowRect.hovered || rowRect.isLiked) ? 1.0 : 0.0
                                    Behavior on opacity { NumberAnimation { duration: 150 } }
                                    Rectangle {
                                        width: 30; height: 30; radius: 15
                                        color: rowLikeMa.containsMouse ? Qt.rgba(1,1,1,0.12) : "transparent"
                                        VecIcon {
                                            anchors.centerIn: parent; pathData: root.icoHeart; iconColor: rowRect.isLiked ? root.cAccent : "#b8bcc6"; size: 15
                                            scale: rowRect.isLiked ? 1.05 : 1.0
                                            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                                        }
                                        MouseArea { id: rowLikeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: function(m) { m.accepted = true; backend.toggleLike(modelData.path); } }
                                    }
                                    Rectangle {
                                        width: 30; height: 30; radius: 15
                                        color: rowPlMa.containsMouse ? Qt.rgba(1,1,1,0.12) : "transparent"
                                        VecIcon { anchors.centerIn: parent; pathData: backend.isPlaylistView ? root.icoClose : root.icoPlus; iconColor: "#b8bcc6"; size: 14 }
                                        MouseArea {
                                            id: rowPlMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: function(m) {
                                                m.accepted = true;
                                                if (backend.isPlaylistView) {
                                                    root.pendingRestoreY = mainList.contentY;
                                                    backend.removeFromCurrentPlaylist(modelData.path);
                                                }
                                                else {
                                                    if (backend.playlists.length === 0) { root.modalMode = "create_playlist"; playlistInput.text = ""; playlistInput.forceActiveFocus(); }
                                                    else { root.modalTrackPath = modelData.path; root.modalMode = "add_to_playlist"; }
                                                }
                                            }
                                        }
                                    }
                                }

                                Text { text: modelData.durationText; color: Qt.rgba(1,1,1,0.58); font.pixelSize: 12; horizontalAlignment: Text.AlignRight; Layout.preferredWidth: 52 }
                            }
                        }
                    }
                }
            }

            // LIVE NOW PLAYING PANE (Large Cover + Cover Color + Synced Lyrics + Up Next Queue)
            Rectangle {
                id: nowPlayingPane
                Layout.fillWidth: false
                Layout.preferredWidth: root.nowPlayingOpen ? 324 : 0
                Layout.minimumWidth: root.nowPlayingOpen ? 324 : 0
                Layout.maximumWidth: root.nowPlayingOpen ? 324 : 0
                Layout.fillHeight: true
                radius: 14
                color: Qt.rgba(0.055, 0.028, 0.10, 0.88)
                border.width: root.nowPlayingOpen ? 1 : 0
                border.color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.26)
                clip: true
                opacity: root.nowPlayingOpen ? 1.0 : 0.0
                visible: Layout.preferredWidth > 1
                Behavior on Layout.preferredWidth { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                Behavior on Layout.minimumWidth { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                Behavior on Layout.maximumWidth { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 240 } }

                // Cover-colored gradient wash at top of Now Playing pane
                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    height: 290
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(root.c1.r, root.c1.g, root.c1.b, 0.55) }
                        GradientStop { position: 0.6; color: Qt.rgba(root.c2.r, root.c2.g, root.c2.b, 0.22) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                ColumnLayout {
                    width: 296; height: parent.height - 24
                    x: 14; y: 12
                    spacing: 10

                    // Header
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "NOW PLAYING"; color: Qt.rgba(1,1,1,0.78); font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 1.1; Layout.fillWidth: true }
                        Rectangle {
                            width: 28; height: 28; radius: 14
                            color: paneExpMa.containsMouse ? Qt.rgba(1,1,1,0.12) : "transparent"
                            VecIcon { anchors.centerIn: parent; pathData: root.icoExpand; iconColor: "#d5d8e0"; size: 15 }
                            MouseArea { id: paneExpMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (backend.currentPath !== "") root.immersiveOpen = true }
                        }
                        Rectangle {
                            width: 28; height: 28; radius: 14
                            color: paneCloseMa.containsMouse ? Qt.rgba(1,1,1,0.12) : "transparent"
                            VecIcon { anchors.centerIn: parent; pathData: root.icoClose; iconColor: "#d5d8e0"; size: 15 }
                            MouseArea { id: paneCloseMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.nowPlayingOpen = false }
                        }
                    }

                    // Large Cover Art
                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        width: 196; height: 196
                        scale: backend.isPlaying ? 1.0 : 0.95
                        Behavior on scale { NumberAnimation { duration: 360; easing.type: Easing.OutBack } }
                        RoundedCover {
                            anchors.fill: parent; sourceUrl: backend.currentCoverUrl; radius: 16; fallbackSize: 54
                            showShadow: true; shadowColor: root.cAccent
                        }
                    }

                    // Title + Artist + Like
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 2
                            Text { text: backend.currentTitle; color: "#ffffff"; font.pixelSize: 16; font.weight: Font.Bold; elide: Text.ElideRight; Layout.fillWidth: true }
                            Text { text: backend.currentArtist; color: Qt.rgba(1,1,1,0.70); font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                        Rectangle {
                            width: 32; height: 32; radius: 16
                            color: paneLikeMa.containsMouse ? Qt.rgba(1,1,1,0.12) : "transparent"
                            VecIcon { anchors.centerIn: parent; pathData: root.icoHeart; iconColor: backend.currentLiked ? root.cAccent : "#b8bcc6"; size: 17 }
                            MouseArea { id: paneLikeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.toggleLike(backend.currentPath) }
                        }
                    }

                    // Synced Lyrics Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: backend.lyricsLines.length > 0 ? 132 : 36
                        radius: 10
                        color: Qt.rgba(1,1,1,0.06)
                        border.width: 1; border.color: Qt.rgba(1,1,1,0.07)
                        clip: true

                        ListView {
                            id: paneLyricsList
                            visible: backend.lyricsLines.length > 0
                            anchors.fill: parent; anchors.margins: 10
                            clip: true; spacing: 8
                            model: backend.lyricsLines
                            currentIndex: backend.activeLyricIndex
                            highlightFollowsCurrentItem: true
                            highlightMoveDuration: 340
                            preferredHighlightBegin: height * 0.32
                            preferredHighlightEnd: height * 0.56
                            highlightRangeMode: ListView.ApplyRange
                            ScrollBar.vertical: ScrollBar {
                                width: 5; policy: ScrollBar.AsNeeded
                                background: Item {}
                                contentItem: Rectangle { implicitWidth: 5; radius: 2.5; color: Qt.rgba(1,1,1,0.22) }
                            }
                            delegate: Text {
                                width: ListView.view.width
                                property bool active: index === backend.activeLyricIndex
                                text: modelData.text || "♪"
                                wrapMode: Text.WordWrap
                                color: active ? "#ffffff" : Qt.rgba(1,1,1,0.42)
                                font.pixelSize: active ? 14 : 12
                                font.weight: active ? Font.Bold : Font.Medium
                                Behavior on color { ColorAnimation { duration: 200 } }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (modelData.time >= 0) backend.seek(modelData.time) }
                            }
                        }

                        Text {
                            visible: backend.lyricsLines.length === 0
                            anchors.centerIn: parent
                            text: "No synced lyrics (.lrc) for this track"
                            color: Qt.rgba(1,1,1,0.42); font.pixelSize: 11
                        }
                    }

                    // Up Next Queue
                    Text { text: "UP NEXT"; color: Qt.rgba(1,1,1,0.55); font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 0.9 }

                    ListView {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        clip: true; spacing: 4
                        model: backend.upNextItems
                        ScrollBar.vertical: ScrollBar {
                            width: 5; policy: ScrollBar.AsNeeded
                            background: Item {}
                            contentItem: Rectangle { implicitWidth: 5; radius: 2.5; color: Qt.rgba(1,1,1,0.20) }
                        }
                        delegate: Rectangle {
                            width: ListView.view.width; height: 46; radius: 8
                            color: upMa.containsMouse ? Qt.rgba(1,1,1,0.09) : "transparent"
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 5; spacing: 9
                                RoundedCover { width: 34; height: 34; sourceUrl: modelData.coverUrl; radius: 7; fallbackSize: 15 }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    Text { text: modelData.title; color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                    Text { text: modelData.artist; color: Qt.rgba(1,1,1,0.55); font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                                }
                            }
                            MouseArea { id: upMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.playFromQueue(modelData.path) }
                        }
                    }
                }
            }
        }

        // BOTTOM PLAYER BAR
        Rectangle {
            Layout.fillWidth: true
            height: 88
            radius: 14
            color: Qt.rgba(0.048, 0.024, 0.088, 0.92)
            border.width: 1
            border.color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.25)

            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 16; spacing: 16

                RowLayout {
                    Layout.fillWidth: true; Layout.preferredWidth: 260; spacing: 12

                    Item {
                        width: 58; height: 58
                        scale: nowCovMa.containsMouse ? 1.07 : (backend.isPlaying ? 1.0 : 0.94)
                        Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutBack } }
                        RoundedCover {
                            anchors.fill: parent; sourceUrl: backend.currentCoverUrl; radius: 10; fallbackSize: 22
                            showShadow: true; shadowColor: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, backend.isPlaying ? 0.55 : 0.20)
                        }
                        Rectangle {
                            anchors.fill: parent; radius: 10; color: Qt.rgba(0,0,0,0.45)
                            opacity: nowCovMa.containsMouse && backend.currentPath !== "" ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 150 } }
                            VecIcon { anchors.centerIn: parent; pathData: root.icoExpand; iconColor: "#ffffff"; size: 18 }
                        }
                        MouseArea {
                            id: nowCovMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: if (backend.currentPath !== "") root.immersiveOpen = !root.immersiveOpen
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 2
                        Text { text: backend.currentTitle; color: "#ffffff"; font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: backend.currentArtist; color: Qt.rgba(1,1,1,0.65); font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                    }

                    Rectangle {
                        width: 32; height: 32; radius: 16
                        color: nowLikeMa.containsMouse ? Qt.rgba(1,1,1,0.10) : "transparent"
                        VecIcon {
                            anchors.centerIn: parent; pathData: root.icoHeart; iconColor: backend.currentLiked ? root.cAccent : "#b8bcc6"; size: 16
                            scale: backend.currentLiked ? 1.08 : 1.0
                            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                        }
                        MouseArea { id: nowLikeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.toggleLike(backend.currentPath) }
                    }
                }

                // Center Controls + Seek Bar
                ColumnLayout {
                    Layout.fillWidth: true; Layout.preferredWidth: 420; spacing: 6

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter; spacing: 14
                        Rectangle {
                            width: 32; height: 32; radius: 16; color: shufMa.containsMouse ? Qt.rgba(1,1,1,0.10) : "transparent"
                            VecIcon { anchors.centerIn: parent; pathData: root.icoShuffle; iconColor: backend.shuffle ? root.cAccent : "#b8bcc6"; size: 17 }
                            MouseArea { id: shufMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.toggleShuffle() }
                        }
                        Rectangle {
                            width: 34; height: 34; radius: 17; color: prevMa.containsMouse ? Qt.rgba(1,1,1,0.10) : "transparent"
                            scale: prevMa.pressed ? 0.88 : 1.0; Behavior on scale { NumberAnimation { duration: 120 } }
                            VecIcon { anchors.centerIn: parent; pathData: root.icoPrev; iconColor: "#ffffff"; size: 20 }
                            MouseArea { id: prevMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.prevTrack() }
                        }
                        Rectangle {
                            width: 40; height: 40; radius: 20; color: "#ffffff"
                            scale: ppMa.pressed ? 0.90 : (ppMa.containsMouse ? 1.08 : 1.0); Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                            VecIcon { anchors.centerIn: parent; pathData: backend.isPlaying ? root.icoPause : root.icoPlay; iconColor: "#000000"; size: 19 }
                            MouseArea { id: ppMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.togglePlayPause() }
                        }
                        Rectangle {
                            width: 34; height: 34; radius: 17; color: nextMa.containsMouse ? Qt.rgba(1,1,1,0.10) : "transparent"
                            scale: nextMa.pressed ? 0.88 : 1.0; Behavior on scale { NumberAnimation { duration: 120 } }
                            VecIcon { anchors.centerIn: parent; pathData: root.icoNext; iconColor: "#ffffff"; size: 20 }
                            MouseArea { id: nextMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.nextTrack() }
                        }
                        Rectangle {
                            width: 32; height: 32; radius: 16; color: repMa.containsMouse ? Qt.rgba(1,1,1,0.10) : "transparent"
                            VecIcon { anchors.centerIn: parent; pathData: backend.repeat === "one" ? root.icoRepeatOne : root.icoRepeat; iconColor: backend.repeat !== "off" ? root.cAccent : "#b8bcc6"; size: 17 }
                            MouseArea { id: repMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: backend.cycleRepeat() }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        Text { text: backend.formatTime(seekArea.dragging ? seekArea.previewSecs : backend.position); color: Qt.rgba(1,1,1,0.68); font.pixelSize: 11; Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight }
                        Item {
                            id: seekContainer; Layout.fillWidth: true; height: 20
                            property real ratio: seekArea.dragging ? seekArea.dragRatio : (backend.duration > 0 ? Math.min(1.0, Math.max(0.0, backend.position / backend.duration)) : 0.0)
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter; width: parent.width
                                height: (seekArea.containsMouse || seekArea.dragging) ? 6 : 4; radius: height / 2; color: Qt.rgba(1,1,1,0.18)
                                Behavior on height { NumberAnimation { duration: 150 } }
                                Rectangle { height: parent.height; radius: parent.radius; width: parent.width * seekContainer.ratio; color: root.cAccent }
                                Rectangle {
                                    width: 13; height: 13; radius: 6.5; color: "#ffffff"
                                    x: Math.max(0, Math.min(parent.width - width, parent.width * seekContainer.ratio - width / 2))
                                    anchors.verticalCenter: parent.verticalCenter
                                    scale: (seekArea.containsMouse || seekArea.dragging) ? 1.0 : 0.0
                                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                }
                            }
                            Rectangle {
                                visible: (seekArea.containsMouse || seekArea.dragging) && backend.duration > 0
                                x: Math.max(0, Math.min(parent.width - width, seekArea.hoverX - width / 2)); y: -24
                                width: tipTxt.implicitWidth + 14; height: 22; radius: 6
                                color: Qt.rgba(0.08, 0.04, 0.14, 0.96); border.width: 1; border.color: Qt.rgba(0.68, 0.42, 1.0, 0.22)
                                Text { id: tipTxt; anchors.centerIn: parent; text: backend.formatTime(seekArea.hoverRatio * backend.duration); color: "#ffffff"; font.pixelSize: 11; font.weight: Font.DemiBold }
                            }
                            MouseArea {
                                id: seekArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                property bool dragging: false; property real dragRatio: 0; property real hoverX: 0; property real hoverRatio: 0
                                property real previewSecs: dragRatio * backend.duration
                                function calcRatio(mx) { return Math.max(0, Math.min(1, mx / Math.max(1, width))); }
                                onEntered: { hoverX = mouseX; hoverRatio = calcRatio(mouseX); }
                                onPositionChanged: { hoverX = mouseX; hoverRatio = calcRatio(mouseX); if (dragging) dragRatio = hoverRatio; }
                                onPressed: { dragging = true; dragRatio = calcRatio(mouseX); }
                                onReleased: { if (dragging) { dragging = false; backend.seek(calcRatio(mouseX) * backend.duration); } }
                            }
                        }
                        Text { text: backend.formatTime(backend.duration); color: Qt.rgba(1,1,1,0.68); font.pixelSize: 11; Layout.preferredWidth: 36 }
                    }
                }

                // Right: Now Playing Pane Toggle + Volume
                RowLayout {
                    Layout.fillWidth: true; Layout.preferredWidth: 260; spacing: 8
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: 32; height: 32; radius: 16; color: npBtnMa.containsMouse ? Qt.rgba(1,1,1,0.10) : "transparent"
                        VecIcon { anchors.centerIn: parent; pathData: root.icoQueue; iconColor: root.nowPlayingOpen ? root.cAccent : "#b8bcc6"; size: 17 }
                        MouseArea { id: npBtnMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.nowPlayingOpen = !root.nowPlayingOpen }
                    }

                    Rectangle {
                        width: 32; height: 32; radius: 16; color: muteMa.containsMouse ? Qt.rgba(1,1,1,0.10) : "transparent"
                        VecIcon { anchors.centerIn: parent; pathData: backend.volume <= 0.001 ? root.icoMute : root.icoVol; iconColor: "#b8bcc6"; size: 17 }
                        MouseArea {
                            id: muteMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (backend.volume > 0.001) { root.prevVolume = backend.volume; backend.setVolume(0); }
                                else backend.setVolume(root.prevVolume > 0.05 ? root.prevVolume : 0.85);
                            }
                        }
                    }

                    Item {
                        width: 96; height: 20
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter; width: parent.width
                            height: volArea.containsMouse || volArea.pressed ? 6 : 4; radius: height / 2; color: Qt.rgba(1,1,1,0.18)
                            Behavior on height { NumberAnimation { duration: 140 } }
                            Rectangle { height: parent.height; radius: parent.radius; width: parent.width * backend.volume; color: root.cAccent }
                            Rectangle {
                                width: 12; height: 12; radius: 6; color: "#ffffff"
                                x: Math.max(0, Math.min(parent.width - width, parent.width * backend.volume - width / 2))
                                anchors.verticalCenter: parent.verticalCenter
                                scale: volArea.containsMouse || volArea.pressed ? 1.0 : 0.0
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                            }
                        }
                        MouseArea {
                            id: volArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            function setV(mx) { backend.setVolume(Math.max(0, Math.min(1, mx / Math.max(1, width)))); }
                            onPressed: setV(mouseX); onPositionChanged: if (pressed) setV(mouseX)
                        }
                    }
                }
            }
        }
    }

    // CINEMATIC IMMERSIVE NOW-PLAYING OVERLAY
    Rectangle {
        id: immersiveOverlay
        anchors.fill: parent; z: 50
        opacity: root.immersiveOpen ? 1.0 : 0.0; scale: root.immersiveOpen ? 1.0 : 0.96; visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

        color: "#06030b"
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(root.c1.r, root.c1.g, root.c1.b, 0.72) }
                GradientStop { position: 0.55; color: Qt.rgba(root.c2.r, root.c2.g, root.c2.b, 0.44) }
                GradientStop { position: 1.0; color: "#06030b" }
            }
        }

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 32; spacing: 20
            RowLayout {
                Layout.fillWidth: true
                Text { text: "NOW PLAYING"; color: Qt.rgba(1,1,1,0.75); font.pixelSize: 12; font.weight: Font.Bold; font.letterSpacing: 1.4; Layout.fillWidth: true }
                Rectangle {
                    width: 36; height: 36; radius: 18; color: immCloseMa.containsMouse ? Qt.rgba(1,1,1,0.16) : Qt.rgba(1,1,1,0.09)
                    VecIcon { anchors.centerIn: parent; pathData: root.icoClose; iconColor: "#ffffff"; size: 18 }
                    MouseArea { id: immCloseMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.immersiveOpen = false }
                }
            }

            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; Layout.maximumWidth: 1080; Layout.alignment: Qt.AlignHCenter; spacing: 48
                ColumnLayout {
                    Layout.alignment: Qt.AlignVCenter; spacing: 20
                    Item {
                        width: 390; height: 310; Layout.alignment: Qt.AlignHCenter
                        Rectangle {
                            width: 280; height: 280; radius: 140; y: 15; x: backend.isPlaying ? 102 : 45
                            color: "#0d0e12"; border.width: 2; border.color: Qt.rgba(1,1,1,0.12)
                            Behavior on x { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                            Rectangle { anchors.centerIn: parent; width: 210; height: 210; radius: 105; color: "transparent"; border.width: 1; border.color: Qt.rgba(1,1,1,0.06) }
                            Rectangle { anchors.centerIn: parent; width: 150; height: 150; radius: 75; color: "transparent"; border.width: 1; border.color: Qt.rgba(1,1,1,0.06) }
                            Rectangle {
                                anchors.centerIn: parent; width: 88; height: 88; radius: 44; color: root.cAccent
                                Rectangle { anchors.centerIn: parent; width: 18; height: 18; radius: 9; color: "#09090c" }
                            }
                            RotationAnimation on rotation { from: 0; to: 360; duration: 6500; loops: Animation.Infinite; running: backend.isPlaying && root.immersiveOpen }
                        }
                        Item {
                            width: 300; height: 300; y: 5
                            scale: backend.isPlaying ? 1.0 : 0.94
                            Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
                            RoundedCover {
                                anchors.fill: parent; sourceUrl: backend.currentCoverUrl; radius: 18; fallbackSize: 78; fallbackColor: "#ffffff"
                                showShadow: true; shadowColor: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.55)
                            }
                        }
                    }
                    Text { text: backend.currentTitle; color: "#ffffff"; font.pixelSize: 26; font.weight: Font.ExtraBold; horizontalAlignment: Text.AlignHCenter; Layout.alignment: Qt.AlignHCenter; Layout.maximumWidth: 380; elide: Text.ElideRight }
                    Text { text: backend.currentArtist + (backend.currentAlbum ? " · " + backend.currentAlbum : ""); color: Qt.rgba(1,1,1,0.68); font.pixelSize: 15; horizontalAlignment: Text.AlignHCenter; Layout.alignment: Qt.AlignHCenter; Layout.maximumWidth: 380; elide: Text.ElideRight }
                }

                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.maximumHeight: 440; clip: true; spacing: 16
                    model: backend.lyricsLines; currentIndex: backend.activeLyricIndex
                    highlightFollowsCurrentItem: true; highlightMoveDuration: 380
                    preferredHighlightBegin: height * 0.38; preferredHighlightEnd: height * 0.58; highlightRangeMode: ListView.ApplyRange
                    ScrollBar.vertical: ScrollBar {
                        width: 6; policy: ScrollBar.AsNeeded; background: Item {}
                        contentItem: Rectangle { implicitWidth: 6; radius: 3; color: Qt.rgba(1,1,1, parent.pressed ? 0.42 : (parent.hovered ? 0.28 : 0.15)) }
                    }
                    delegate: Text {
                        width: ListView.view.width; property bool active: index === backend.activeLyricIndex
                        text: modelData.text || "♪"; wrapMode: Text.WordWrap
                        color: active ? "#ffffff" : Qt.rgba(1,1,1,0.34); font.pixelSize: active ? 25 : 19; font.weight: active ? Font.ExtraBold : Font.SemiBold
                        Behavior on color { ColorAnimation { duration: 220 } }
                        Behavior on font.pixelSize { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (modelData.time >= 0) backend.seek(modelData.time) }
                    }
                    footer: Text { visible: backend.lyricsLines.length === 0; text: "No embedded or .lrc lyrics for this track."; color: Qt.rgba(1,1,1,0.45); font.pixelSize: 16; padding: 20 }
                }
            }
        }
    }

    // MODAL OVERLAY
    Rectangle {
        anchors.fill: parent; z: 60; color: Qt.rgba(0,0,0,0.62)
        opacity: root.modalMode !== "" ? 1.0 : 0.0; visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 180 } }
        MouseArea { anchors.fill: parent; onClicked: root.modalMode = "" }

        Rectangle {
            anchors.centerIn: parent; width: 360; height: modalCol.implicitHeight + 36; radius: 14
            color: "#140c24"; border.width: 1; border.color: Qt.rgba(0.68, 0.42, 1.0, 0.24)
            scale: root.modalMode !== "" ? 1.0 : 0.94; Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: modalCol; anchors.fill: parent; anchors.margins: 18; spacing: 12
                Text { text: root.modalMode === "create_playlist" ? "Create Playlist" : "Add to Playlist"; color: "#ffffff"; font.pixelSize: 16; font.weight: Font.Bold }
                Rectangle {
                    visible: root.modalMode === "create_playlist"; Layout.fillWidth: true; height: 40; radius: 8
                    color: Qt.rgba(0,0,0,0.45); border.width: 1; border.color: Qt.rgba(1,1,1,0.12)
                    TextInput {
                        id: playlistInput; anchors.fill: parent; anchors.margins: 10; color: "#ffffff"; font.pixelSize: 14; selectByMouse: true
                        onAccepted: if (text.trim() !== "") { backend.createPlaylist(text.trim()); root.modalMode = ""; }
                        Text { visible: !playlistInput.text; text: "Playlist name..."; color: Qt.rgba(1,1,1,0.4); font.pixelSize: 14 }
                    }
                }
                ListView {
                    visible: root.modalMode === "add_to_playlist"
                    Layout.fillWidth: true; Layout.preferredHeight: Math.min(200, Math.max(44, backend.playlists.length * 42))
                    clip: true; spacing: 4; model: backend.playlists
                    delegate: Rectangle {
                        width: ListView.view.width; height: 38; radius: 8
                        color: pickPlMa.containsMouse ? Qt.rgba(1,1,1,0.10) : Qt.rgba(1,1,1,0.04)
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                            Text { text: modelData.name; color: "#ffffff"; font.pixelSize: 13; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            Text { text: modelData.count; color: Qt.rgba(1,1,1,0.5); font.pixelSize: 12 }
                        }
                        MouseArea { id: pickPlMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { backend.addToPlaylist(modelData.id, root.modalTrackPath); root.modalMode = ""; } }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8; Item { Layout.fillWidth: true }
                    Rectangle {
                        width: 84; height: 34; radius: 17; color: Qt.rgba(1,1,1,0.09)
                        Text { anchors.centerIn: parent; text: "Cancel"; color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.modalMode = "" }
                    }
                    Rectangle {
                        visible: root.modalMode === "create_playlist"; width: 84; height: 34; radius: 17; color: root.cAccent
                        Text { anchors.centerIn: parent; text: "Create"; color: "#000000"; font.pixelSize: 12; font.weight: Font.Bold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (playlistInput.text.trim() !== "") { backend.createPlaylist(playlistInput.text.trim()); root.modalMode = ""; } }
                    }
                }
            }
        }
    }

    // FLOATING TOAST
    Rectangle {
        z: 70; anchors.horizontalCenter: parent.horizontalCenter
        y: root.toastVisible ? parent.height - 134 : parent.height - 118
        width: toastTxt.implicitWidth + 32; height: 34; radius: 17
        color: Qt.rgba(0.09, 0.045, 0.16, 0.96); border.width: 1; border.color: Qt.rgba(0.68, 0.42, 1.0, 0.24)
        opacity: root.toastVisible ? 1.0 : 0.0; visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Text { id: toastTxt; anchors.centerIn: parent; text: root.toastMessage; color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
    }

    // DRAG & DROP OVERLAY
    Rectangle {
        anchors.fill: parent; anchors.margins: 12; z: 80; radius: 16
        color: Qt.rgba(0.045, 0.02, 0.09, 0.90); border.width: 2; border.color: root.cAccent
        opacity: root.dragActive ? 1.0 : 0.0; visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Text { anchors.centerIn: parent; text: "Drop audio files, folders, or Telegram export here"; color: root.cAccent; font.pixelSize: 18; font.weight: Font.Bold }
    }
}
