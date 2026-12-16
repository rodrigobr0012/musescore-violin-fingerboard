// Speaks note names. voice/<en|pt>/<0-6><n|s|b>.wav: C to B; natural, sharp, flat.
import QtQuick
import QtMultimedia

Item {
    id: v
    property var now: null
    function say(key, lang) {
        if (now) now.stop();
        now = null;
        for (var i = 0; i < clips.count; i++) {
            var c = clips.itemAt(i);
            if (c.key === lang + "/" + key) { now = c.fx; now.play(); return; }
        }
    }
    function hush() { if (now) now.stop(); now = null; }
    Repeater {
        id: clips
        model: 42
        Item {
            readonly property string key: (index < 21 ? "en/" : "pt/") + Math.floor(index % 21 / 3) + "nsb"[index % 3]
            readonly property alias fx: fx
            SoundEffect { id: fx; source: Qt.resolvedUrl("voice/" + key + ".wav") }
        }
    }
}
