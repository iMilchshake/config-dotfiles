pragma ComponentBehavior: Bound
// Project menu (monitor layouts), launched by ~/.config/hypr/scripts/display-menu.sh
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

ShellRoot {
    id: root

    readonly property string monitor: Quickshell.env("DISPLAYS_MONITOR") // focused when opened
    readonly property string applyScript: Quickshell.env("HOME") + "/.config/hypr/scripts/apply-display-layout.sh"

    // Nord, matching waybar/swaync
    readonly property color bg: "#d92e3440" // dark at 85%
    readonly property color dark: "#2e3440"
    readonly property color pill: "#3b4252"
    readonly property color border: "#4c566a"
    readonly property color accent: "#88c0d0"
    readonly property color fg: "#d8dee9"
    readonly property string fontFamily: "FiraCode Nerd Font Propo"

    // Written by config/hypr/lib/layouts.lua
    readonly property var data: {
        try {
            return JSON.parse(stateFile.text());
        } catch (e) {
            return null;
        }
    }
    readonly property var layouts: data?.layouts ?? []
    property int selected: {
        const i = layouts.findIndex(l => l.available && l.name === data.active);
        return i >= 0 ? i : layouts.findIndex(l => l.available);
    }

    function move(delta) {
        const n = layouts.length;
        for (let i = 1; i <= n; i++) {
            const j = (((selected + delta * i) % n) + n) % n;
            if (layouts[j].available) {
                selected = j;
                return;
            }
        }
    }

    readonly property int columns: layouts.length > 4 ? 3 : Math.max(layouts.length, 1)
    function moveRow(delta) {
        const i = selected + delta * columns;
        if (layouts[i]?.available) selected = i;
    }

    function apply(index) {
        const layout = layouts[index];
        if (!layout?.available) return;
        if (layout.name !== data.active) Quickshell.execDetached([applyScript, layout.name]);
        Qt.quit();
    }

    // Cards scaling under a resting cursor also emit position changes; only real movement may select
    property var pointer: null
    function pointerMoved(p) {
        const moved = pointer !== null && Math.hypot(p.x - pointer.x, p.y - pointer.y) > 3;
        if (moved || pointer === null) pointer = p;
        return moved;
    }

    // Quit instead of hanging with grabbed keyboard focus
    Component.onCompleted: if (selected < 0) Qt.quit()

    FileView {
        id: stateFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/hypr-layouts.json"
        blockLoading: true
    }

    // Pressing the bind again while open moves on
    IpcHandler {
        target: "menu"
        function next(): void { root.move(1); }
    }

    component DisplayIcon: Item {
        id: icon
        property string name
        property color tint

        // Monitors as x, y, w, h (px), filled, dim, foot positions (fraction of width)
        readonly property var shapes: ({
            main: [
                { x: 0, y: 14, w: 50, h: 44, filled: true, feet: [0.5] },
                { x: 62, y: 14, w: 50, h: 44, dim: true, feet: [0.5] }
            ],
            secondary: [
                { x: 0, y: 14, w: 50, h: 44, dim: true, feet: [0.5] },
                { x: 62, y: 14, w: 50, h: 44, filled: true, feet: [0.5] }
            ],
            extend: [
                { x: 0, y: 14, w: 50, h: 44, filled: true, feet: [0.5] },
                { x: 62, y: 14, w: 50, h: 44, filled: true, feet: [0.5] }
            ],
            // Bright = main, faint = the added screen
            "extend-left": [
                { x: 0, y: 14, w: 50, h: 44, filled: true, dim: true, feet: [0.5] },
                { x: 62, y: 14, w: 50, h: 44, filled: true, feet: [0.5] }
            ],
            "extend-up": [
                { x: 33, y: 0, w: 46, h: 34, filled: true, dim: true, feet: [0.5] },
                { x: 33, y: 38, w: 46, h: 34, filled: true, feet: [0.5] }
            ],
            "extend-right": [
                { x: 0, y: 14, w: 50, h: 44, filled: true, feet: [0.5] },
                { x: 62, y: 14, w: 50, h: 44, filled: true, dim: true, feet: [0.5] }
            ],
            mirror: [
                { x: 34, y: 0, w: 70, h: 54, feet: [0.5] },
                { x: 0, y: 18, w: 70, h: 54, filled: true, feet: [0.5] }
            ],
            tv: [{ x: 0, y: 6, w: 112, h: 60, filled: true, feet: [0.15, 0.85] }]
        })

        width: 112
        height: 72

        Repeater {
            model: icon.shapes[icon.name] ?? [{ x: 24, y: 8, w: 64, h: 56, filled: true, feet: [0.5] }]

            delegate: Item {
                id: mon
                required property var modelData

                x: modelData.x
                y: modelData.y
                width: modelData.w
                height: modelData.h
                opacity: modelData.dim ? 0.4 : 1

                Rectangle {
                    width: parent.width
                    height: parent.height - 8
                    radius: 4
                    color: mon.modelData.filled ? icon.tint : "transparent"
                    border { color: icon.tint; width: 3 }
                }

                Repeater {
                    model: mon.modelData.feet

                    delegate: Rectangle {
                        required property real modelData

                        x: mon.width * modelData - width / 2
                        y: mon.height - 8
                        width: 16
                        height: 6
                        radius: 2
                        color: icon.tint
                    }
                }
            }
        }
    }

    PanelWindow {
        screen: Quickshell.screens.find(s => s.name === root.monitor) ?? Quickshell.screens[0]
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "display-menu"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

        Item {
            anchors.fill: parent
            focus: true
            Component.onCompleted: forceActiveFocus()

            Keys.onPressed: event => {
                switch (event.key) {
                case Qt.Key_Left: case Qt.Key_H: case Qt.Key_Backtab: root.move(-1); break;
                case Qt.Key_Right: case Qt.Key_L: case Qt.Key_Tab: root.move(1); break;
                case Qt.Key_Up: case Qt.Key_K: root.moveRow(-1); break;
                case Qt.Key_Down: case Qt.Key_J: root.moveRow(1); break;
                case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_Space: root.apply(root.selected); break;
                case Qt.Key_Escape: Qt.quit(); break;
                default:
                    if (event.key < Qt.Key_1 || event.key > Qt.Key_9) return;
                    root.apply(event.key - Qt.Key_1);
                }
                event.accepted = true;
            }

            // Click outside closes without changes
            MouseArea {
                anchors.fill: parent
                onClicked: Qt.quit()
            }

            Rectangle {
                id: panel
                property bool shown: false

                anchors.centerIn: parent
                width: cards.width + 64
                height: cards.height + 64
                radius: 12
                color: root.bg
                border { color: root.border; width: 1 }
                opacity: shown ? 1 : 0
                scale: shown ? 1 : 0.96
                Component.onCompleted: shown = true
                Behavior on opacity { NumberAnimation { duration: 180 } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                // Keep clicks on the panel from closing it
                MouseArea { anchors.fill: parent }

                Grid {
                    id: cards
                    anchors.centerIn: parent
                    columns: root.columns
                    spacing: 16

                    Repeater {
                        model: root.layouts

                        delegate: Rectangle {
                            id: card
                            required property var modelData
                            required property int index
                            readonly property bool selected: root.selected === index
                            readonly property bool active: modelData.name === root.data.active

                            width: 200
                            height: 220
                            radius: 10
                            color: root.pill
                            border { color: selected ? root.accent : "transparent"; width: 2 }
                            scale: selected ? 1 : 0.94
                            opacity: !modelData.available ? 0.35 : selected ? 1 : 0.7
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 150 } }

                            DisplayIcon {
                                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 36 }
                                name: card.modelData.icon
                                tint: card.selected ? root.accent : root.fg
                            }

                            Column {
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 }
                                spacing: 6

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: (card.index + 1) + "  " + card.modelData.name
                                    color: root.fg
                                    font { family: root.fontFamily; pixelSize: 16 }
                                }

                                Row {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 6
                                    visible: card.active || !card.modelData.available

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: card.active
                                        width: 6
                                        height: 6
                                        radius: 3
                                        color: root.accent
                                    }

                                    Text {
                                        text: card.modelData.available ? "active" : "not connected"
                                        color: root.fg
                                        opacity: 0.6
                                        font { family: root.fontFamily; pixelSize: 12 }
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                onPositionChanged: mouse => {
                                    if (root.pointerMoved(mapToItem(null, mouse.x, mouse.y)) && card.modelData.available)
                                        root.selected = card.index;
                                }
                                onClicked: root.apply(card.index)
                            }
                        }
                    }
                }
            }
        }
    }
}
