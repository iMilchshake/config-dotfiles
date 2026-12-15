pragma ComponentBehavior: Bound
// Wallpaper carousel, launched by ~/.config/hypr/scripts/wallpaper-picker.sh (key hints are in the footer)
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets

ShellRoot {
    id: root

    readonly property string wallDir: Quickshell.env("WALLPAPER_DIR")
    readonly property string thumbDir: Quickshell.env("WALLPAPER_THUMBS")
    readonly property string monitor: Quickshell.env("WALLPAPER_MONITOR") // focused when opened

    // Nord, matching waybar/swaync
    readonly property color bg: "#d92e3440" // dark at 85%
    readonly property color dark: "#2e3440"
    readonly property color pill: "#3b4252"
    readonly property color border: "#4c566a"
    readonly property color accent: "#88c0d0"
    readonly property color fg: "#d8dee9"
    readonly property string fontFamily: "FiraCode Nerd Font Propo"

    // Tab cycles: this monitor, the other monitors, all ("")
    readonly property var targets: [monitor].concat(Quickshell.screens.map(s => s.name).filter(n => n !== monitor), [""])
    property int targetIndex: 0
    readonly property string target: targets[Math.min(targetIndex, targets.length - 1)]
    property bool previewing: false // panel hidden so the previewed wallpaper is visible
    property var original: null     // monitor -> wallpaper before opening, from `awww query`
    property string previewed: ""   // "<target>|<path>" last previewed, to skip redundant awww calls
    property var touched: []        // monitors changed by previews

    function selectedPath() { return wallpapers.get(list.currentIndex, "filePath"); }
    function outputs(t) { return t ? [t] : targets.filter(n => n); }

    function setWallpaper(path, output, transition) {
        const cmd = ["awww", "img", "--transition-fps", "60"].concat(transition);
        if (output) cmd.push("-o", output);
        cmd.push(path);
        Quickshell.execDetached(cmd);
    }

    function restore(monitors) {
        for (const mon of monitors)
            if (original?.[mon]) setWallpaper(original[mon], mon, ["-t", "fade", "--transition-duration", "0.4"]);
    }

    function preview() {
        const path = selectedPath();
        const key = target + "|" + path;
        if (previewed !== key) {
            setWallpaper(path, target, ["-t", "grow", "--transition-duration", "0.6"]);
            previewed = key;
            touched = touched.concat(outputs(target).filter(m => !touched.includes(m)));
        }
        previewing = true;
    }

    function apply() {
        const path = selectedPath();
        if (previewed !== target + "|" + path)
            setWallpaper(path, target, ["-t", "grow", "--transition-duration", "1"]);
        restore(touched.filter(m => !outputs(target).includes(m)));
        Qt.quit();
    }

    function cancel() {
        restore(touched);
        Qt.quit();
    }

    function cycleTarget(delta) {
        targetIndex = (targetIndex + delta + targets.length) % targets.length;
        if (previewing) preview();
    }

    function step(delta) {
        if (delta < 0) list.decrementCurrentIndex();
        else list.incrementCurrentIndex();
        if (previewing) preview();
    }

    // Preselect this monitor's wallpaper once both the folder and `awww query` are loaded
    function preselect() {
        if (wallpapers.status !== FolderListModel.Ready || original === null || list.ready) return;
        for (let i = 0; i < wallpapers.count; i++)
            if (wallpapers.get(i, "filePath") === original[monitor]) list.currentIndex = i;
        list.positionViewAtIndex(list.currentIndex, ListView.Center);
        Qt.callLater(() => list.ready = true);
    }

    FolderListModel {
        id: wallpapers
        folder: "file://" + root.wallDir
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp"] // same list as wallpaper-picker.sh
        caseSensitive: false
        showDirs: false
        onStatusChanged: root.preselect()
    }

    Process {
        running: true
        command: ["awww", "query"]
        // Lines look like ": DP-2: 1920x1080, scale: 1, currently displaying: image: /path"
        stdout: StdioCollector {
            onStreamFinished: {
                const map = {};
                for (const line of text.split("\n")) {
                    const m = line.match(/^:?\s*([^:\s]+): .*image: (.+)$/);
                    if (m) map[m[1]] = m[2];
                }
                root.original = map;
                root.preselect();
            }
        }
    }

    PanelWindow {
        screen: Quickshell.screens.find(s => s.name === root.monitor) ?? Quickshell.screens[0]
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "wallpaper-picker"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        // Blur behind the panel only, none while previewing
        BackgroundEffect.blurRegion: Region { item: root.previewing ? null : panel; radius: panel.radius }

        // Click outside: cancel, or while previewing bring the panel back
        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (root.previewing) root.previewing = false;
                else root.cancel();
            }
        }

        Rectangle {
            id: panel
            property bool shown: false

            anchors.centerIn: parent
            width: parent.width - 160
            height: 360
            radius: 12
            color: root.bg
            border { color: root.border; width: 1 }
            opacity: shown && !root.previewing ? 1 : 0
            scale: shown && !root.previewing ? 1 : 0.96
            Component.onCompleted: shown = true
            Behavior on opacity { NumberAnimation { duration: 180 } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            // Keep clicks on the panel from closing it; while previewing the hidden panel takes no clicks
            MouseArea { anchors.fill: parent; enabled: !root.previewing }

            ListView {
                id: list
                property bool ready: false
                readonly property int itemW: 480
                readonly property int itemH: 270

                anchors { fill: parent; topMargin: 20; bottomMargin: 40 }
                orientation: ListView.Horizontal
                model: wallpapers
                spacing: 8
                clip: true
                interactive: false
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: (width - itemW) / 2
                preferredHighlightEnd: (width + itemW) / 2
                highlightMoveDuration: ready ? 250 : 0
                Component.onCompleted: forceActiveFocus()

                // All keys by hand: ListView's own key navigation is off while interactive is false
                Keys.onPressed: event => {
                    switch (event.key) {
                    case Qt.Key_Left: case Qt.Key_H: root.step(-1); break;
                    case Qt.Key_Right: case Qt.Key_L: root.step(1); break;
                    case Qt.Key_Tab: root.cycleTarget(1); break;
                    case Qt.Key_Backtab: root.cycleTarget(-1); break;
                    case Qt.Key_Space:
                        if (root.previewing) root.previewing = false;
                        else root.preview();
                        break;
                    case Qt.Key_Return: case Qt.Key_Enter: root.apply(); break;
                    case Qt.Key_Escape: root.cancel(); break;
                    default: return;
                    }
                    event.accepted = true;
                }

                delegate: Item {
                    id: card
                    required property int index
                    required property string fileName
                    readonly property bool selected: ListView.isCurrentItem

                    width: list.itemW
                    height: list.height

                    ClippingRectangle {
                        anchors.centerIn: parent
                        width: list.itemW
                        height: list.itemH
                        radius: 10
                        color: root.border
                        border { color: card.selected ? root.accent : "transparent"; width: 2 }
                        scale: card.selected ? 1 : 0.82
                        opacity: card.selected ? 1 : 0.45
                        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 250 } }

                        Image {
                            anchors.fill: parent
                            source: "file://" + root.thumbDir + "/" + encodeURIComponent(card.fileName) + ".jpg"
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.previewing
                        onClicked: {
                            if (card.selected) root.apply();
                            else list.currentIndex = card.index;
                        }
                    }
                }
            }

            // Wheel layer above the cards (NoButton lets clicks through); one step per notch,
            // accumulated because touchpads send many small deltas
            MouseArea {
                property real acc: 0
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                onWheel: wheel => {
                    acc += wheel.angleDelta.y || wheel.angleDelta.x;
                    while (acc >= 120) { root.step(-1); acc -= 120; }
                    while (acc <= -120) { root.step(1); acc += 120; }
                }
            }

            // Footer: counter · target selector · key hints
            Item {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14 }
                height: 24

                Text {
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    text: (list.currentIndex + 1) + " / " + list.count
                    color: root.fg
                    font { family: root.fontFamily; pixelSize: 13 }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: targetRow.width + 6
                    height: 24
                    radius: 6
                    color: root.pill

                    Row {
                        id: targetRow
                        anchors.centerIn: parent
                        spacing: 2

                        Repeater {
                            model: root.targets
                            delegate: Rectangle {
                                id: segment
                                required property string modelData
                                required property int index
                                readonly property bool active: root.target === modelData

                                width: label.implicitWidth + 20
                                height: 18
                                radius: 4
                                color: active ? root.accent : "transparent"
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    id: label
                                    anchors.centerIn: parent
                                    text: segment.modelData || "All monitors"
                                    color: segment.active ? root.dark : root.fg
                                    font { family: root.fontFamily; pixelSize: 12 }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !root.previewing
                                    onClicked: root.targetIndex = segment.index
                                }
                            }
                        }
                    }
                }

                Text {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: "<b>tab</b> target   <b>space</b> preview   <b>enter</b> apply   <b>esc</b> cancel"
                    textFormat: Text.StyledText
                    color: root.fg
                    opacity: 0.6
                    font { family: root.fontFamily; pixelSize: 12 }
                }
            }
        }
    }
}
