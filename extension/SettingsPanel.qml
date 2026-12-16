// The settings of the panel: volumes, shortcuts and language.
import QtQuick

Rectangle {
    id: page
    property var app: null          // the plugin
    property var prefs: null        // what it remembers
    readonly property var txt: app.tr_
    readonly property color fg: ui.theme.fontPrimaryColor
    color: ui.theme.backgroundPrimaryColor

    Component.onCompleted: app.openMixer()
    Component.onDestruction: app.closeMixer()

    component Heading: Text { color: page.fg; font.pixelSize: 15; font.bold: true; topPadding: 18; bottomPadding: 4 }
    component Note: Text { width: parent.width; wrapMode: Text.WordWrap; color: page.fg; opacity: 0.75; font.pixelSize: 12; bottomPadding: 4 }

    component Level: Item {         // name, slider and value; 1 is the normal volume
        id: level
        property string label: ""
        property real value: 1
        property bool muted: false
        signal moved(real to)
        signal released
        width: parent.width; height: 36
        Text {
            id: name
            width: Math.min(120, parent.width * 0.36)
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight; color: page.fg; font.pixelSize: 14; text: level.label
        }
        Text {
            id: amount
            width: 44; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            horizontalAlignment: Text.AlignRight; color: page.fg; font.pixelSize: 13
            text: level.muted ? page.txt.muted : Math.round(level.value * 100) + "%"
        }
        Item {
            id: bar
            anchors { left: name.right; right: amount.left; leftMargin: 10; rightMargin: 4; top: parent.top; bottom: parent.bottom }
            readonly property real run: width - 16
            readonly property real at: Math.max(0, Math.min(1, level.value)) * run
            Rectangle { x: 8; width: bar.run; height: 4; radius: 2; anchors.verticalCenter: parent.verticalCenter; color: page.fg; opacity: 0.25 }
            Rectangle { x: 8; width: bar.at; height: 4; radius: 2; anchors.verticalCenter: parent.verticalCenter; color: ui.theme.accentColor }
            Rectangle {
                x: bar.at; width: 16; height: 16; radius: 8; anchors.verticalCenter: parent.verticalCenter
                color: ui.theme.accentColor; border.width: 2; border.color: page.fg
            }
            MouseArea {
                anchors.fill: parent
                preventStealing: true
                function go(x) { level.moved(Math.round(Math.max(0, Math.min(1, (x - 8) / bar.run)) * 100) / 100); }
                onPressed: function (m) { go(m.x); }
                onPositionChanged: function (m) { go(m.x); }
                onReleased: level.released()
                onDoubleClicked: { level.moved(1); level.released(); }
            }
        }
        Accessible.role: Accessible.Slider
        Accessible.name: label + " " + amount.text
    }

    // ---- catching the keys of a new shortcut ----
    property string catching: ""    // name of the action waiting for its keys
    property string refused: ""     // action whose last choice was refused, and why
    property string why: ""
    property var before: null       // what had the keyboard
    function wait(name) {
        refused = "";
        if (catching === name) { finish(); return; }
        if (catching === "") before = page.Window.activeFocusItem;
        catching = name;
        keys.forceActiveFocus();
    }
    function finish() {
        catching = "";
        if (keys.activeFocus && before) before.forceActiveFocus();
        before = null;
    }
    Item {
        id: keys
        Keys.onShortcutOverride: function (e) { e.accepted = page.catching !== ""; }    // before the shortcuts of the program
        Keys.onPressed: function (e) {
            if (page.catching === "") return;
            e.accepted = true;
            var name = page.catching, bare = e.modifiers === Qt.NoModifier;
            if (bare && e.key === Qt.Key_Escape) { page.finish(); return; }
            if (bare && (e.key === Qt.Key_Backspace || e.key === Qt.Key_Delete)) { page.prefs["key_" + name] = ""; page.finish(); return; }
            var seq = page.app.sequenceOf(e.key, e.modifiers);
            if (seq === "") return;                    // only Ctrl, Shift... so far
            page.why = page.app.whyNot(seq, name);
            if (page.why === "") page.prefs["key_" + name] = seq; else page.refused = name;
            page.finish();
        }
        onActiveFocusChanged: if (!activeFocus) page.catching = ""
    }

    Text {
        id: title
        x: 16; y: 14
        width: page.width - page.app.cornerWidth - 34; height: 24        // up to the buttons in the corner
        fontSizeMode: Text.HorizontalFit; minimumPixelSize: 12; verticalAlignment: Text.AlignVCenter
        color: page.fg; font.pixelSize: 20; font.bold: true; text: page.txt.settings
    }
    Flickable {
        anchors { top: title.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; topMargin: 6; leftMargin: 16; rightMargin: 16 }
        contentHeight: list.height + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: list
            width: parent.width

            Heading { text: page.txt.volume }
            Level {
                visible: page.app.hasVoice
                label: page.txt.voice
                value: page.prefs.voiceVolume
                muted: !page.prefs.voice               // off; moving the slider turns it on
                onMoved: function (to) { page.prefs.voiceVolume = to; page.prefs.voice = true; }
                onReleased: page.app.sample()          // hear how loud it is now
            }
            Repeater {
                model: page.app.channels
                Level {
                    readonly property var item: modelData.item
                    label: modelData.label !== "" ? modelData.label : item ? item.title : ""
                    value: item ? page.app.loudness(item.volumeLevel) : 0
                    muted: !!item && (item.muted || item.forceMute)      // the metronome is muted while it is turned off
                    onMoved: function (to) { if (item) item.volumeLevel = page.app.decibels(to); }
                }
            }
            Note { visible: page.app.channels.length > 0; text: page.txt.mixerNote }

            Heading { text: page.txt.shortcuts }
            Repeater {
                model: page.app.actions
                Column {
                    readonly property string seq: page.prefs["key_" + modelData]
                    readonly property bool taken: page.catching !== modelData && page.app.takenByProgram(seq)
                    width: parent.width
                    visible: modelData !== "voice" || page.app.hasVoice
                    Item {
                        width: parent.width; height: 38
                        Text {
                            anchors { left: parent.left; right: key.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            elide: Text.ElideRight; color: page.fg; font.pixelSize: 14; text: page.txt.actions[modelData]
                        }
                        Btn {
                            id: key
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            on: page.catching === modelData
                            label: on ? page.txt.press : seq !== "" ? seq : page.txt.none
                            onClicked: page.wait(modelData)
                        }
                    }
                    Note {
                        visible: text !== ""
                        text: page.catching === modelData ? page.txt.pressHint : page.refused === modelData ? page.why
                            : taken ? page.txt.used.arg(seq) : ""
                    }
                }
            }
            Item { width: 1; height: 6 }
            Btn { label: page.txt.restore; onClicked: { page.finish(); page.refused = ""; page.app.restoreKeys(); } }
            Item { width: 1; height: 8 }
            Note { text: page.txt.openNote }

            Heading { text: page.txt.language }
            Row {
                spacing: 6
                Btn { label: "English"; on: !page.app.pt; onClicked: page.app.setLanguage("en") }
                Btn { label: "Português"; on: page.app.pt; onClicked: page.app.setLanguage("pt") }
            }
        }
    }
}
