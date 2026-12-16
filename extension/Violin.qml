// The violin view: camera, finger markers and labels. The drawing itself is done by SceneQuick3D.qml or, where
// Qt Quick 3D is not available (official builds of the program), by SceneCanvas.qml.
import QtQuick
import "geometry.js" as G

Item {
    id: v
    property var cur: null          // {string, semis, finger} or null
    property var next: null
    property var places: []
    property var fingerColors: []
    property var stringNames: ["G", "D", "A", "E"]
    property bool animate: true
    property bool tapes: true       // learning tapes

    // ---- camera ----
    property real yaw: 0
    property real pitch: 0
    property real roll: 0
    property real dist: 500
    property real cx: 0
    property real cy: 0
    property int view: 0
    readonly property var views: [
        { yaw: 20, pitch: -42, roll: 22, dist: 345, cx: 0, cy: -34 },
        { yaw: 0, pitch: 0, roll: 0, dist: 430, cx: 0, cy: -14 },
        { yaw: 22, pitch: -14, roll: 0, dist: 1010, cx: 0, cy: -184 }]
    function setView(i, instant) {
        view = i;
        var t = views[i];
        move.stop();
        if (instant || !animate) { yaw = t.yaw; pitch = t.pitch; roll = t.roll; dist = t.dist; cx = t.cx; cy = t.cy; return; }
        move.t = t; move.start();
    }
    ParallelAnimation {
        id: move
        property var t: v.views[0]
        NumberAnimation { target: v; property: "yaw"; to: move.t.yaw; duration: 450; easing.type: Easing.InOutCubic }
        NumberAnimation { target: v; property: "pitch"; to: move.t.pitch; duration: 450; easing.type: Easing.InOutCubic }
        NumberAnimation { target: v; property: "roll"; to: move.t.roll; duration: 450; easing.type: Easing.InOutCubic }
        NumberAnimation { target: v; property: "dist"; to: move.t.dist; duration: 450; easing.type: Easing.InOutCubic }
        NumberAnimation { target: v; property: "cx"; to: move.t.cx; duration: 450; easing.type: Easing.InOutCubic }
        NumberAnimation { target: v; property: "cy"; to: move.t.cy; duration: 450; easing.type: Easing.InOutCubic }
    }
    Component.onCompleted: setView(view, true)

    // narrow panels: step the camera back so the violin still fits
    readonly property real fit: Math.max(1, 0.58 / Math.max(0.2, width / Math.max(1, height)))

    function spot(p) {              // 3D point of a place on the fingerboard
        if (!p) return Qt.vector3d(0, 0, 0);
        var y = G.semiY(p.semis) + 2.5;
        return Qt.vector3d(G.stringX(p.string, y), y, G.stringZ(p.string, y) + 0.4);
    }
    // 3D point -> screen; shared by the markers and the canvas renderer
    function onScreen(q) {
        var d = Math.PI / 180, a = yaw * d, b = -pitch * d, c = roll * d;
        var x = q.x - cx, y = q.y - cy, z = q.z;
        var x1 = x * Math.cos(a) - z * Math.sin(a), z1 = x * Math.sin(a) + z * Math.cos(a);
        var y2 = y * Math.cos(b) + z1 * Math.sin(b), z2 = -y * Math.sin(b) + z1 * Math.cos(b);
        var x3 = x1 * Math.cos(c) + y2 * Math.sin(c), y3 = -x1 * Math.sin(c) + y2 * Math.cos(c);
        var k = height / 2 / Math.tan(18 * d) / Math.max(1, dist * fit - z2);
        return Qt.point(width / 2 + x3 * k, height / 2 - y3 * k);
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#4a5a56" }
            GradientStop { position: 1; color: "#333f3d" }
        }
    }

    Loader {
        id: scene
        anchors.fill: parent
        Component.onCompleted: setSource("SceneQuick3D.qml", { v: v })
        onStatusChanged: if (status === Loader.Error && String(source).indexOf("Quick3D") >= 0) fallback.start()
    }
    Timer { id: fallback; interval: 1; onTriggered: scene.setSource("SceneCanvas.qml", { v: v }) }

    // ---- open strings: no finger, so no circle. The whole string vibrates: green now, dashed yellow next ----
    readonly property bool openNow: !!cur && cur.semis === 0
    readonly property bool openNext: !!next && next.semis === 0 && !(openNow && cur.string === next.string)
    Canvas {
        id: openStrings
        anchors.fill: parent
        readonly property string key: !v.openNow && !v.openNext ? "" : [v.yaw, v.pitch, v.roll, v.dist * v.fit, v.cx, v.cy, width, height,
            v.openNow ? v.cur.string : -1, v.openNext ? v.next.string : -1].join()
        onKeyChanged: requestPaint()
        onPaint: {
            var c = getContext("2d");
            c.reset();
            if (v.openNext) vibrate(c, v.next.string, false);
            if (v.openNow) vibrate(c, v.cur.string, true);
        }

        // one edge of the vibrating string: side -1 or 1; 0 is the string itself
        function edge(s, side) {
            var r = [], n = 60;
            for (var i = 0; i <= n; i++) {
                var y = -G.STRING_LEN * i / n, swing = 3.1 * Math.pow(Math.sin(Math.PI * i / n), 0.6);
                r.push(v.onScreen(Qt.vector3d(G.stringX(s, y) + side * swing, y, G.stringZ(s, y) + 0.6)));
            }
            return r;
        }
        function path(c, pts) {
            c.beginPath();
            pts.forEach(function (q, i) { if (i) c.lineTo(q.x, q.y); else c.moveTo(q.x, q.y); });
        }
        function vibrate(c, s, now) {
            var a = edge(s, 1), b = edge(s, -1);
            path(c, a.concat(b.slice().reverse()));
            c.closePath();
            c.fillStyle = now ? "rgba(70, 214, 130, 0.42)" : "rgba(255, 224, 138, 0.22)"; c.fill();
            c.lineWidth = 2.5; c.strokeStyle = now ? "#7df0ab" : "#ffe08a";
            if (!now) c.setLineDash([4, 3]);           // in line widths; tells the next note from the strings around it
            path(c, a); c.stroke();
            path(c, b); c.stroke();
            if (!now) { c.setLineDash([]); return; }
            c.lineWidth = 2; c.strokeStyle = "white";
            path(c, edge(s, 0)); c.stroke();
        }
    }

    // ---- 2D labels pinned to 3D points ----
    Repeater {
        model: 4
        Rectangle {
            readonly property bool on: !!v.cur && v.cur.string === index
            readonly property var q: v.onScreen(Qt.vector3d(G.stringX(index, -134), -134, G.stringZ(index, -134)))
            visible: v.view !== 2
            x: q.x - width / 2; y: q.y - height / 2
            width: lab.implicitWidth + 10; height: 20; radius: 10
            color: on ? "#ffe08a" : "#b0201c1a"
            Text {
                id: lab
                anchors.centerIn: parent
                text: v.stringNames[index]; font.pixelSize: 12; font.bold: parent.on
                color: parent.on ? "#221a08" : "#e9e4da"
            }
        }
    }
    Repeater {                      // finger number next to each tape
        model: G.TAPES
        Text {
            readonly property real by: G.semiY(modelData.semis) + 2.5
            readonly property var q: v.onScreen(Qt.vector3d(G.boardHalf(by) + 6, by, -3))
            visible: v.tapes && v.view !== 2
            x: q.x - width / 2; y: q.y - height / 2
            text: modelData.finger; font.pixelSize: 17; font.bold: true
            color: v.fingerColors.length ? Qt.lighter(v.fingerColors[modelData.finger], 1.35) : "white"
            style: Text.Outline; styleColor: "#202826"
        }
    }
    Rectangle {                     // next note
        readonly property var q: v.onScreen(v.spot(v.next))
        visible: !!v.next && !v.openNext && !(v.cur && v.cur.string === v.next.string && v.cur.semis === v.next.semis)
        width: 30; height: 30; radius: 15
        x: q.x - 15; y: q.y - 15
        color: "transparent"; border.width: 3; border.color: "#ffe08a"; opacity: 0.85
    }
    Rectangle {                     // current note
        readonly property var q: v.onScreen(v.spot(v.cur))
        visible: !!v.cur && !v.openNow
        width: 36; height: 36; radius: 18
        x: q.x - 18; y: q.y - 18
        color: v.cur ? v.fingerColors[v.cur.finger] : "transparent"
        border.width: 3; border.color: "white"
        Text { anchors.centerIn: parent; text: v.cur ? v.cur.finger : ""; color: "white"; font.pixelSize: 19; font.bold: true }
    }

    MouseArea {                     // drag to turn, wheel to zoom
        anchors.fill: parent
        property real px
        property real py
        onPressed: function (m) { move.stop(); px = m.x; py = m.y; }
        onPositionChanged: function (m) {
            v.yaw = Math.max(-180, Math.min(180, v.yaw - (m.x - px) * 0.4));
            v.pitch = Math.max(-85, Math.min(85, v.pitch + (m.y - py) * 0.4));
            px = m.x; py = m.y;
        }
        onWheel: function (w) { v.dist = Math.max(120, Math.min(1800, v.dist * Math.pow(0.999, w.angleDelta.y))); }
        onDoubleClicked: v.setView(v.view)
    }
}
