// Violin Fingerboard: shows which string and finger to use for the current note (first position) on a 3D violin.
// Follows playback; when stopped, shows the selected note. Made for MuseScore Studio 4.7.
// It uses internals of the program (MuseScore.Playback and the item tree of the main window) that may change:
// without the first it only follows the selected note, without the second it stays in its own window.
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import MuseScore 3.0

MuseScore {
    id: root
    title: "Violin Fingerboard"
    description: "Shows the string and finger for every note on a 3D violin, following playback."
    version: "1.2.0"
    pluginType: "dialog"
    requiresScore: true

    implicitWidth: 520
    implicitHeight: 860
    objectName: "ViolinFingerboardRoot"

    // ---- language: follows the program; Portuguese or English ----
    // "" follows the language of the program; the button in the panel stores "en" or "pt"
    readonly property bool pt: prefs.language === "" ? Qt.locale().name.indexOf("pt") === 0 : prefs.language === "pt"
    readonly property var tr_: pt ? {
        rest: "Pausa", restHint: "Não toque agora", hint: "Clique em uma nota ou dê play", out: "Fora da 1ª posição",
        open: "Corda %1 · solta, sem dedo", finger: "Corda %1 · dedo %2 (%3)",
        next: "Depois: %1", nextOpen: "Depois: %1 · corda %2 solta", nextFinger: "Depois: %1 · corda %2, dedo %3",
        undock: "Soltar", dock: "Encaixar", play: "Tocar", pause: "Pausar", views: ["Braço", "De frente", "Inteiro"],
        tapes: "Fitas", voice: "Voz", noScore: "Abra uma partitura.", error: "Erro: "
    } : {
        rest: "Rest", restHint: "Don't play now", hint: "Click a note or press play", out: "Outside first position",
        open: "%1 string · open, no finger", finger: "%1 string · finger %2 (%3)",
        next: "Next: %1", nextOpen: "Next: %1 · open %2 string", nextFinger: "Next: %1 · %2 string, finger %3",
        undock: "Undock", dock: "Dock", play: "Play", pause: "Pause", views: ["Neck", "Front", "Full"],
        tapes: "Tapes", voice: "Voice", noScore: "Open a score.", error: "Error: "
    }

    // ---- where the panel lives ----
    property bool active: false
    property bool docked: false
    property var mainWin: null                 // main window of the program
    property Item scoreView: null              // score area (tabs + page)
    property Item split: null                  // the page, inside it
    property int tries: 0
    readonly property real dockWidth: !scoreView ? 0
        : Math.max(260, Math.min(prefs.dockWidth > 0 ? prefs.dockWidth : scoreView.width * 0.4, scoreView.width - 320))

    Settings {
        id: prefs
        category: "ViolinFingerboard"
        property bool docked: true
        property real dockWidth: 0
        property int view: 0
        property bool tapes: true
        property bool voice: true
        property string language: ""
    }

    function find(item, name) {
        if (item.objectName === name) return item;
        for (var i = 0; i < item.children.length; i++) {
            var r = find(item.children[i], name);
            if (r) return r;
        }
        return null;
    }

    // Leave the small dialog the program opened and move to the final place.
    function boot() {
        var dlg = root.Window.window;
        var top = dlg;
        while (top && top.transientParent) top = top.transientParent;
        if (!top || top === dlg) return false;
        var paper = find(top.contentItem, "MainNotationView");
        for (var s = paper; s && !(s.orientation !== undefined && s.addItem !== undefined); s = s.parent) ;
        if (!s || !s.parent || !s.parent.parent) return false;
        var view = s.parent.parent;
        var old = null;
        for (var i = 0; i < view.children.length; i++)
            if (view.children[i].objectName === root.objectName) old = view.children[i];
        if (old) {                             // already there: running the plugin again toggles it
            if (old.active) old.stop(); else old.start();
        } else {
            mainWin = top; scoreView = view; split = s;
            root.parent = view;
            root.width = 0; root.height = 0;
            docked = prefs.docked;
            start();
        }
        dlg.close();
        return true;
    }

    function start() {
        if (!pb) {
            try {
                pb = Qt.createQmlObject("import MuseScore.Playback; PlaybackToolBarModel {}", root, "playback");
                pb.load();
            } catch (e) {
                console.log("ViolinFingerboard: no playback model: " + e);
                pb = null;
            }
        }
        scoreKey = "";
        active = true;
        place();
    }
    function stop() { active = false; place(); }
    function setDocked(on) { docked = on; prefs.docked = on; place(); }
    function place() {
        if (!scoreView) return;
        panel.parent = docked ? scoreView : floating.contentItem;
        floating.visible = active && !docked;
    }
    // make room: the score shrinks and the panel takes the strip on the right
    readonly property real reserved: active && docked ? dockWidth : 0
    onReservedChanged: if (split) split.Layout.rightMargin = reserved

    Timer {
        interval: 30; repeat: true
        running: !root.active && root.scoreView === null && root.tries < 40
        onTriggered: {
            var ok = false;
            try { ok = root.boot(); } catch (e) { console.log("ViolinFingerboard: docking: " + e + " " + e.stack); root.tries = 40; }
            if (ok) { root.tries = 1000; return; }
            if (++root.tries >= 40) root.start();   // cannot dock: stay in the dialog
        }
    }

    Window {
        id: floating
        title: root.title
        width: 520; height: 860
        transientParent: root.mainWin
        color: root.bg
        onClosing: root.active = false
    }

    readonly property var strings: [
        { name: noteNames[4], pitch: 55, step: 25 }, { name: noteNames[1], pitch: 62, step: 29 },
        { name: noteNames[5], pitch: 69, step: 33 }, { name: noteNames[2], pitch: 76, step: 37 }]
    readonly property var fingerNames: pt ? ["", "indicador", "médio", "anelar", "mínimo"] : ["", "index", "middle", "ring", "little"]
    readonly property var fingerColors: ["#2e9e5b", "#2f7de1", "#e07b16", "#8e4fd0", "#d23c55"]
    readonly property var noteNames: pt ? ["Dó", "Ré", "Mi", "Fá", "Sol", "Lá", "Si"] : ["C", "D", "E", "F", "G", "A", "B"]
    readonly property color fg: ui.theme.fontPrimaryColor
    readonly property color bg: ui.theme.backgroundPrimaryColor
    readonly property int maxSemis: 7          // up to the fourth finger

    property var pb: null                      // playback toolbar model (or null)
    property var notes: []                     // [{tick, end, place}] ; place = null for rests
    property var measures: []                  // [{tick, beat}]
    property var places: []                    // distinct places used by the score
    property string scoreKey: ""
    property int lastStaff: -1
    property int shownTick: 0                  // where the note on display starts
    property double readAt: 0                  // when the notes were last read, and how long that took (ms)
    property int readMs: 0

    property var cur: null
    property var next: null
    property bool playing: false
    property bool resting: false
    property string problem: ""

    property real lastPos: -1
    property real lastMs: 0
    property double lastMove: 0
    property int beatKey: -1
    property real beatMs: 0

    // ---- note -> string and finger ----
    function placeOf(note) {
        var p = note.pitch, t = note.tpc + 1;
        var letter = [3, 0, 4, 1, 5, 2, 6][((t % 7) + 7) % 7];
        var alter = Math.floor(t / 7) - 2;
        var natural = p - alter;
        var step = (Math.floor(natural / 12) - 1) * 7 + letter;
        var acc = (alter === 1 ? "♯" : alter === -1 ? "♭" : alter === 2 ? "𝄪" : alter === -2 ? "𝄫" : "");
        var say = alter >= -1 && alter <= 1 ? letter + "bns"[alter + 1] : "";
        var written = -1;
        for (var i = 0; i < note.elements.length; i++) {
            var e = note.elements[i];
            if (e.type === Element.FINGERING && /^[0-4]$/.test(e.text)) written = parseInt(e.text);
        }
        var s = -1;
        for (var k = 0; k < 4; k++) if (strings[k].pitch <= p) s = k;
        if (s < 0) return { ok: false, letter: letter, acc: acc, say: say };
        // a written 4th finger on the next open string's pitch stays on the lower string
        if (written === 4 && s > 0 && p - strings[s].pitch === 0) s--;
        var semis = p - strings[s].pitch;
        if (semis > maxSemis) return { ok: false, letter: letter, acc: acc, say: say };
        var finger = semis === 0 ? 0 : Math.max(1, Math.min(4, step - strings[s].step));
        return { ok: true, letter: letter, acc: acc, say: say, string: s, semis: semis, finger: finger };
    }

    function nameOf(place) { return noteNames[place.letter] + place.acc; }

    function samePlace(a, b) {
        return a && b && a.ok && b.ok && a.string === b.string && a.semis === b.semis;
    }

    function topNote(chord) { return chord.notes[chord.notes.length - 1]; }

    function placesKey(list) { return list.map(function (p) { return [p.string, p.semis, p.finger].join(":"); }).join(); }

    function collect(staff) {
        var t0 = Date.now(), ns = [], ms = [], ps = [];
        for (var m = curScore.firstMeasure; m; m = m.nextMeasure)
            ms.push({ tick: m.firstSegment.tick, beat: 1920 / m.timesigActual.denominator });
        var c = curScore.newCursor();
        c.staffIdx = staff;
        c.voice = 0;
        c.rewind(0);
        while (c.segment) {
            var e = c.element;
            if (e && (e.type === Element.CHORD || e.type === Element.REST)) {
                var pl = e.type === Element.CHORD ? placeOf(topNote(e)) : null;
                ns.push({ tick: c.tick, end: c.tick + e.actualDuration.ticks, place: pl, tempo: c.tempo,
                          tied: !!pl && !!topNote(e).tieBack });
                if (pl && pl.ok && !ps.some(function (q) { return samePlace(q, pl); })) ps.push(pl);
            }
            c.next();
        }
        measures = ms; notes = ns;
        if (placesKey(ps) !== placesKey(places)) places = ps;      // the dots are rebuilt only when they change
        lastStaff = staff;
        readAt = Date.now(); readMs = readAt - t0;
    }

    function indexAt(tick) {
        var lo = 0, hi = notes.length - 1, r = -1;
        while (lo <= hi) {
            var mid = (lo + hi) >> 1;
            if (notes[mid].tick <= tick) { r = mid; lo = mid + 1; } else hi = mid - 1;
        }
        return r;
    }

    function show(i) {
        if (i < 0) { cur = null; next = null; resting = false; return; }
        shownTick = notes[i].tick;
        resting = notes[i].place === null;
        if (notes[i].place !== cur) cur = notes[i].place;
        var n = null;
        for (var j = i + 1; j < notes.length && !n; j++) n = notes[j].place;
        if (n !== next) next = n;
    }

    // ---- follow playback ----
    function playMs() { return pb.playPosition * (pb.maxPlayTime.getTime() - new Date(pb.maxPlayTime).setHours(0, 0, 0, 0)); }

    function followPlayback() {
        var mn = pb.measureNumber - 1, bn = pb.beatNumber - 1;
        if (mn < 0 || mn >= measures.length) return;
        var ms = playMs(), key = mn * 64 + bn;
        if (key !== beatKey) { beatKey = key; beatMs = ms; }
        var tick = measures[mn].tick + bn * measures[mn].beat;
        var i = indexAt(tick);
        // inside the beat, by elapsed time (eighth notes etc.)
        var perMs = (i >= 0 ? notes[i].tempo : 2) * division / 1000 * pb.tempoMultiplier;
        tick += Math.max(0, Math.min(measures[mn].beat - 1, (ms - beatMs) * perMs));
        i = indexAt(tick);
        show(i);
        if (i !== spokenIdx) {
            spokenIdx = i;
            if (i >= 0 && !notes[i].tied) speak(notes[i].place);
        }
    }

    // ---- voice ----
    property int spokenIdx: -1                 // last note spoken during playback
    property string selKey: ""                 // last note clicked
    function speak(place) {
        if (prefs.voice && place && place.say && voice.item) voice.item.say(place.say, root.pt ? "pt" : "en");
    }
    Loader {
        id: voice
        active: root.active
        source: "Voice.qml"
        onStatusChanged: if (status === Loader.Error) console.log("ViolinFingerboard: voice not available in this build")
    }

    function followSelection() {
        var els = curScore.selection.elements;
        for (var i = 0; i < els.length; i++) {
            var e = els[i];
            if (e.type !== Element.NOTE) continue;
            var staff = Math.floor(e.track / 4);
            if (staff !== lastStaff) collect(staff);
            var k = indexAt(e.parent.parent.tick);
            show(k);
            cur = placeOf(e);
            resting = false;
            var sk = e.parent.parent.tick + ":" + e.pitch + ":" + e.tpc;
            if (sk !== selKey) { selKey = sk; speak(cur); }
            return;
        }
    }

    function refresh() {
        if (!curScore) { problem = tr_.noScore; return; }
        problem = "";
        var key = curScore.scoreName + "|" + curScore.duration + "|" + curScore.nmeasures;
        if (key !== scoreKey) {
            scoreKey = key; cur = null; next = null; lastPos = -1; beatKey = -1;
            collect(0);
            show(0);
        }
        if (pb) {
            var pos = pb.playPosition, now = Date.now();
            // while stopped, a jump (rewind, clicking a note) does not count as playing
            var jump = !playing && Math.abs(playMs() - lastMs - 250) > 250;
            lastMs = playMs();
            if (lastPos >= 0 && pos !== lastPos && !jump) {
                if (!playing) { collect(lastStaff); beatKey = -1; spokenIdx = -1; }
                lastMove = now;
                playing = true;
            } else if (playing && now - lastMove > 400) {
                playing = false;
            }
            lastPos = pos;
        }
        if (playing) { followPlayback(); return; }
        // MuseScore 4.7 does not tell plugins about edits: read the notes again now and then, less often in long scores
        if (Date.now() - readAt > Math.max(500, 25 * readMs)) {
            collect(Math.min(lastStaff, curScore.nstaves - 1));
            show(indexAt(shownTick));
        }
        followSelection();
    }

    Timer {
        interval: 40; repeat: true; running: root.active
        onTriggered: {
            try { root.refresh(); }
            catch (e) { root.problem = tr_.error + e; console.log("ViolinFingerboard: " + e + " " + e.stack); }
        }
    }

    // ---- user interface ----
    component Btn: Rectangle {
        id: btn
        property string label: ""
        property bool on: false
        signal clicked
        width: t.implicitWidth + 22; height: 32; radius: 4
        color: on ? ui.theme.accentColor : ui.theme.buttonColor
        opacity: area.containsMouse ? 0.8 : 1
        Text { id: t; anchors.centerIn: parent; color: root.fg; font.pixelSize: 13; text: btn.label }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: btn.clicked() }
    }

    Item {
        id: panel
        readonly property bool side: root.docked && root.scoreView !== null
        visible: root.active
        x: side && root.scoreView ? root.scoreView.width - width : 0
        y: side && root.split ? root.split.y : 0
        width: side ? root.dockWidth : parent ? parent.width : 0
        height: side && root.split ? root.split.height : parent ? parent.height : 0
        z: side ? 5 : 0

        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: function (w) { w.accepted = true; } }
        Rectangle { anchors.fill: parent; color: root.bg }

        Loader {
            id: stage
            anchors { top: head.bottom; bottom: controls.top; left: parent.left; right: parent.right; topMargin: 8; bottomMargin: 10 }
            clip: true
            active: root.active
            source: "Violin.qml"
            onLoaded: {
                item.fingerColors = root.fingerColors;
                item.setView(prefs.view, true);
            }
            Binding { target: stage.item; property: "cur"; value: root.cur && root.cur.ok && !root.resting ? root.cur : null }
            Binding { target: stage.item; property: "next"; value: root.next && root.next.ok ? root.next : null }
            Binding { target: stage.item; property: "stringNames"; value: root.strings.map(function (s) { return s.name; }) }
            Binding { target: stage.item; property: "tapes"; value: prefs.tapes }
            Binding { target: stage.item; property: "places"; value: root.places }
        }

        Column {
            id: head
            anchors { top: parent.top; left: parent.left; right: corner.left; topMargin: 10; leftMargin: 16; rightMargin: 8 }
            spacing: 2
            Text {
                color: root.cur && root.cur.ok && !root.resting ? Qt.lighter(root.fingerColors[root.cur.finger], 1.25) : root.fg
                font.pixelSize: 30; font.bold: true
                text: root.problem !== "" ? "…" : root.resting ? root.tr_.rest : root.cur ? root.nameOf(root.cur) : "—"
            }
            Text {
                width: parent.width; wrapMode: Text.WordWrap
                color: root.fg; font.pixelSize: 15
                text: {
                    if (root.problem !== "") return root.problem;
                    if (root.resting) return root.tr_.restHint;
                    if (!root.cur) return root.tr_.hint;
                    if (!root.cur.ok) return root.tr_.out;
                    var s = root.strings[root.cur.string].name, f = root.cur.finger;
                    return f === 0 ? root.tr_.open.arg(s) : root.tr_.finger.arg(s).arg(f).arg(root.fingerNames[f]);
                }
            }
            Text {
                width: parent.width; elide: Text.ElideRight
                color: root.fg; opacity: 0.7; font.pixelSize: 13
                text: !root.next ? " " : !root.next.ok ? root.tr_.next.arg(root.nameOf(root.next))
                    : root.next.finger === 0 ? root.tr_.nextOpen.arg(root.nameOf(root.next)).arg(root.strings[root.next.string].name)
                    : root.tr_.nextFinger.arg(root.nameOf(root.next)).arg(root.strings[root.next.string].name).arg(root.next.finger)
            }
        }
        Row {
            id: corner
            anchors { top: parent.top; right: parent.right; margins: 10 }
            spacing: 6
            visible: root.scoreView !== null
            Btn { label: root.pt ? "PT" : "EN"; onClicked: { if (voice.item) voice.item.hush(); prefs.language = root.pt ? "en" : "pt"; } }
            Btn { label: root.docked ? root.tr_.undock : root.tr_.dock; onClicked: root.setDocked(!root.docked) }
            Btn { label: "✕"; visible: root.docked; onClicked: root.stop() }
        }

        Flow {
            id: controls
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 12 }
            spacing: 6
            Btn { visible: root.pb !== null; label: root.playing ? root.tr_.pause : root.tr_.play; onClicked: cmd("play") }
            Repeater {
                model: [0.5, 0.75, 1]
                Btn {
                    visible: root.pb !== null
                    label: modelData * 100 + "%"
                    on: root.pb !== null && Math.abs(root.pb.tempoMultiplier - modelData) < 0.01
                    onClicked: root.pb.tempoMultiplier = modelData
                }
            }
            Item { width: 10; height: 32 }
            Repeater {
                model: root.tr_.views
                Btn {
                    label: modelData
                    on: prefs.view === index
                    onClicked: { prefs.view = index; if (stage.item) stage.item.setView(index); }
                }
            }
            Item { width: 10; height: 32 }
            Btn { label: root.tr_.tapes; on: prefs.tapes; onClicked: prefs.tapes = !prefs.tapes }
            Btn { label: root.tr_.voice; visible: voice.status !== Loader.Error; on: prefs.voice; onClicked: prefs.voice = !prefs.voice }
        }

        Rectangle {                             // drag to change the width
            visible: panel.side
            width: 4; height: parent.height
            color: ui.theme.strokeColor
            MouseArea {
                anchors { fill: parent; rightMargin: -4; leftMargin: -2 }
                cursorShape: Qt.SplitHCursor
                property real grab
                onPressed: function (m) { grab = m.x; }
                onPositionChanged: function (m) { prefs.dockWidth = Math.max(260, root.dockWidth - (m.x - grab)); }
            }
        }
    }
}
