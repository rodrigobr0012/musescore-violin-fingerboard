// Speaks note names (Portuguese). voice/<0-6><n|s|b>.wav: C to B; natural, sharp, flat.
import QtQuick
import QtMultimedia

Item {
    id: v
    property var now: null
    function say(key) {
        if (now) now.stop();
        now = null;
        for (var i = 0; i < clips.count; i++) {
            var c = clips.itemAt(i);
            if (c.key === key) { now = c.fx; now.play(); return; }
        }
    }
    function hush() { if (now) now.stop(); now = null; }
    Repeater {
        id: clips
        model: 21
        Item {
            readonly property string key: Math.floor(index / 3) + "nsb"[index % 3]
            readonly property alias fx: fx
            SoundEffect { id: fx; source: Qt.resolvedUrl("voice/" + key + ".wav") }
        }
    }
}
