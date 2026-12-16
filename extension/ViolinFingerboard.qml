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
    version: "1.4.1"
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
        tapes: "Fitas", rhythm: "Ritmo", voice: "Voz", noScore: "Abra uma partitura.", error: "Erro: ",
        settings: "Configurações", close: "Fechar", volume: "Volume", metronome: "Metrônomo", all: "Geral", muted: "mudo",
        mixerNote: "Instrumento, metrônomo e geral são os do Mixer: o MuseScore salva esses volumes com a partitura.",
        shortcuts: "Atalhos", none: "Nenhum", press: "Aperte as teclas…", pressHint: "Esc cancela, Backspace deixa sem atalho.",
        actions: { speed: "Velocidade: 50, 75, 100%", view: "Trocar a vista", tapes: "Fitas", rhythm: "Ritmo", voice: "Voz" },
        used: "%1 já é usado pelo MuseScore.", usedHere: "%1 já é usado em “%2”.", restore: "Restaurar atalhos padrão",
        openNote: "A tecla que abre este painel se muda no MuseScore, em Início → Plugins.", language: "Idioma"
    } : {
        rest: "Rest", restHint: "Don't play now", hint: "Click a note or press play", out: "Outside first position",
        open: "%1 string · open, no finger", finger: "%1 string · finger %2 (%3)",
        next: "Next: %1", nextOpen: "Next: %1 · open %2 string", nextFinger: "Next: %1 · %2 string, finger %3",
        undock: "Undock", dock: "Dock", play: "Play", pause: "Pause", views: ["Neck", "Front", "Full"],
        tapes: "Tapes", rhythm: "Rhythm", voice: "Voice", noScore: "Open a score.", error: "Error: ",
        settings: "Settings", close: "Close", volume: "Volume", metronome: "Metronome", all: "Master", muted: "muted",
        mixerNote: "Instrument, metronome and master are those of the Mixer: MuseScore saves these volumes with the score.",
        shortcuts: "Shortcuts", none: "None", press: "Press the keys…", pressHint: "Esc cancels, Backspace leaves it without a shortcut.",
        actions: { speed: "Speed: 50, 75, 100%", view: "Change the view", tapes: "Tapes", rhythm: "Rhythm", voice: "Voice" },
        used: "%1 is already used by MuseScore.", usedHere: "%1 is already used for “%2”.", restore: "Restore default shortcuts",
        openNote: "The key that opens this panel is set in MuseScore, in Home → Plugins.", language: "Language"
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
        property bool rhythm: true
        property bool voice: true
        property string language: ""
        property real voiceVolume: 1
        property string key_speed: "F4"
        property string key_view: "F5"
        property string key_tapes: "Shift+F3"
        property string key_rhythm: "Shift+F4"
        property string key_voice: "Shift+F5"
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
        if (!keymap) {
            try {
                keymap = Qt.createQmlObject("import Muse.Shortcuts; ShortcutsInstanceModel {}", root, "shortcuts");
                keymap.init();
            } catch (e) {
                console.log("ViolinFingerboard: cannot read the shortcuts in use: " + e);
                keymap = null;
            }
        }
        scoreKey = "";
        active = true;
        place();
    }
    function stop() { active = false; settingsOpen = false; place(); }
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
        onClosing: root.stop()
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
        // the time a note lasts, for the rhythm: tied notes count as one, and so do rests in a row
        for (var i = 0; i < ns.length; i++) {
            ns[i].joined = i > 0 && (ns[i].place ? ns[i].tied && !!ns[i - 1].place : !ns[i - 1].place);
            ns[i].from = ns[i].joined ? ns[i - 1].from : ns[i].tick;
        }
        for (i = ns.length - 1; i >= 0; i--) ns[i].to = i + 1 < ns.length && ns[i + 1].joined ? ns[i + 1].to : ns[i].end;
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
        timeNote(i, tick, perMs);
        if (i !== spokenIdx) {
            spokenIdx = i;
            if (i >= 0 && !notes[i].tied) speak(notes[i].place);
        }
    }

    // ---- rhythm: how much of the note is left ----
    property int timedFrom: -1                 // start of the note being timed
    function timeNote(i, tick, perMs) {
        var view = stage.item, n = i < 0 ? null : notes[i];
        if (!view) return;
        if (!prefs.rhythm || !n || !(n.place || next) || !(n.place || next).ok) { timedFrom = -1; view.stopTime(); return; }
        if (Date.now() - lastMove > 150) { view.holdTime(); return; }       // paused: wait where it is
        var length = n.to - n.from, left = Math.max(0, Math.min(1, (n.to - tick) / length));
        if (n.from !== timedFrom) { timedFrom = n.from; view.beats = beatsIn(n.from, n.to); }
        else if (view.draining && Math.abs(view.remaining - left) * length / perMs < 80) return;
        view.runTime(left, (n.to - tick) / perMs);
    }
    function beatsIn(from, to) {               // beats inside a note, as parts of it
        var r = [];
        for (var k = 0; k < measures.length && measures[k].tick < to; k++) {
            var stop = k + 1 < measures.length ? Math.min(to, measures[k + 1].tick) : to;
            if (stop <= from) continue;
            for (var t = measures[k].tick; t < stop; t += measures[k].beat) if (t > from) r.push((t - from) / (to - from));
        }
        return r.length < 12 ? r : [];
    }

    // ---- voice ----
    property int spokenIdx: -1                 // last note spoken during playback
    property string selKey: ""                 // last note clicked
    function speak(place) {
        if (prefs.voice && place && place.say && voice.item) voice.item.say(place.say, root.pt ? "pt" : "en");
    }
    readonly property bool hasVoice: voice.status === Loader.Ready
    function sample() { if (voice.item) voice.item.say(cur && cur.say ? cur.say : "5n", pt ? "pt" : "en"); }
    function setLanguage(code) { if (voice.item) voice.item.hush(); prefs.language = code; }
    Binding { target: voice.item; property: "volume"; value: prefs.voiceVolume * prefs.voiceVolume; when: root.hasVoice }
    Loader {
        id: voice
        active: root.active
        source: "Voice.qml"
        onStatusChanged: if (status === Loader.Error) console.log("ViolinFingerboard: voice not available in this build")
    }

    // ---- volumes of the Mixer ----
    property var mixer: null
    function openMixer() {
        try {
            mixer = Qt.createQmlObject("import QtQuick; import Muse.Ui; import MuseScore.Playback; Item { property alias model: m; "
                + "NavigationSection { id: s; name: 'ViolinFingerboard'; order: 0; type: NavigationSection.Ignore } MixerPanelModel { id: m; navigationSection: s } }", root, "mixer");
        } catch (e) { console.log("ViolinFingerboard: no mixer: " + e); mixer = null; }
    }
    function closeMixer() { if (mixer) mixer.destroy(); mixer = null; }
    // the instrument being followed, the metronome and everything together
    readonly property var channels: mixer && curScore ? listChannels(mixer.model, mixer.model.count, lastStaff) : []
    function listChannels(model, count, staff) {
        var part = 0, seen = 0, r = [];
        for (var i = 0; i < curScore.parts.length; i++)
            if (staff * 4 >= curScore.parts[i].startTrack && staff * 4 < curScore.parts[i].endTrack) part = i;
        for (i = 0; i < count; i++) {
            var item = model.get(i).channelItem;       // types: 1 instrument, 3 metronome, 5 master
            if (!item) continue;
            if (item.type === 1 && seen++ === part) r.push({ item: item, label: "" });
            if (item.type === 3) r.push({ item: item, label: tr_.metronome });
            if (item.type === 5) r.push({ item: item, label: tr_.all });
        }
        return r;
    }
    function loudness(db) { return db <= -60 ? 0 : Math.pow(10, db / 40); }       // 1 is 0 dB, 0.5 is -12 dB
    function decibels(part) { return part <= 0 ? -60 : Math.max(-60, 40 * Math.log(part) / Math.LN10); }

    // ---- shortcuts, while the panel is open ----
    readonly property var actions: ["speed", "view", "tapes", "rhythm", "voice"]
    property var keymap: null                  // the shortcuts the program uses now
    readonly property var used: {
        var r = {};
        if (keymap) for (var k in keymap.shortcuts) r[sameKeys(k)] = true;
        return r;
    }
    function act(name) {
        if (name === "speed" && pb) pb.tempoMultiplier = pb.tempoMultiplier < 0.74 ? 0.75 : pb.tempoMultiplier < 0.99 ? 1 : 0.5;
        if (name === "view") setView((prefs.view + 1) % 3);
        if (name === "tapes") prefs.tapes = !prefs.tapes;
        if (name === "rhythm") prefs.rhythm = !prefs.rhythm;
        if (name === "voice" && hasVoice) prefs.voice = !prefs.voice;
    }
    function setView(i) { prefs.view = i; if (stage.item) stage.item.setView(i); }
    function sameKeys(seq) {                   // one spelling for each combination, to compare
        var m = seq.toLowerCase().split(", ")[0].match(/^((?:(?:ctrl|shift|alt|meta|num)\+)*)(.+)$/);
        if (!m) return "";
        var other = { enter: "return", pageup: "pgup", pagedown: "pgdown", "delete": "del", insert: "ins", escape: "esc" };
        return m[1].split("+").filter(Boolean).sort().concat([other[m[2]] || m[2]]).join("+");
    }
    function takenByProgram(seq) { return seq !== "" && used[sameKeys(seq)] === true; }
    function whyNot(seq, name) {
        if (takenByProgram(seq)) return tr_.used.arg(seq);
        for (var i = 0; i < actions.length; i++)
            if (actions[i] !== name && sameKeys(prefs["key_" + actions[i]]) === sameKeys(seq)) return tr_.usedHere.arg(seq).arg(tr_.actions[actions[i]]);
        return "";
    }
    function sequenceOf(key, modifiers) {
        var names = {}, n = "";
        names[Qt.Key_Space] = "Space"; names[Qt.Key_Return] = "Return"; names[Qt.Key_Enter] = "Enter"; names[Qt.Key_Tab] = "Tab";
        names[Qt.Key_Left] = "Left"; names[Qt.Key_Right] = "Right"; names[Qt.Key_Up] = "Up"; names[Qt.Key_Down] = "Down";
        names[Qt.Key_Home] = "Home"; names[Qt.Key_End] = "End"; names[Qt.Key_PageUp] = "PgUp"; names[Qt.Key_PageDown] = "PgDown";
        names[Qt.Key_Insert] = "Ins"; names[Qt.Key_Delete] = "Del"; names[Qt.Key_Backspace] = "Backspace"; names[Qt.Key_Escape] = "Esc";
        if (names[key]) n = names[key];
        else if (key >= Qt.Key_F1 && key <= Qt.Key_F35) n = "F" + (key - Qt.Key_F1 + 1);
        else if (key > 0x20 && key < 0x100) n = String.fromCharCode(key);
        if (n === "") return "";
        return (modifiers & Qt.MetaModifier ? "Meta+" : "") + (modifiers & Qt.ControlModifier ? "Ctrl+" : "")
            + (modifiers & Qt.AltModifier ? "Alt+" : "") + (modifiers & Qt.ShiftModifier ? "Shift+" : "") + n;
    }
    function restoreKeys() {
        prefs.key_speed = "F4"; prefs.key_view = "F5"; prefs.key_tapes = "Shift+F3"; prefs.key_rhythm = "Shift+F4"; prefs.key_voice = "Shift+F5";
    }
    Repeater {
        model: root.actions
        Item {
            Shortcut {
                sequence: prefs["key_" + modelData]
                context: Qt.ApplicationShortcut
                autoRepeat: false
                enabled: root.active && (!root.keymap || root.keymap.active) && !root.takenByProgram(prefs["key_" + modelData])
                onActivated: root.act(modelData)
            }
        }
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
        if (timedFrom >= 0) { timedFrom = -1; if (stage.item) stage.item.stopTime(); }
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
    property bool settingsOpen: false
    readonly property real cornerWidth: corner.width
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
            visible: !root.settingsOpen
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
            z: 3
            Btn { label: root.docked ? root.tr_.undock : root.tr_.dock; visible: root.scoreView !== null && !root.settingsOpen; onClicked: root.setDocked(!root.docked) }
            Btn { icon: 0xEF55; label: root.tr_.settings; on: root.settingsOpen; onClicked: root.settingsOpen = !root.settingsOpen }
            Btn { icon: 0xEF14; label: root.tr_.close; visible: root.scoreView !== null && root.docked; onClicked: root.stop() }
        }
        Loader {
            id: settings
            anchors.fill: parent
            z: 2
            readonly property bool open: root.settingsOpen && root.active
            onOpenChanged: if (open) setSource("SettingsPanel.qml", { app: root, prefs: prefs }); else source = "";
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
                    onClicked: root.setView(index)
                }
            }
            Item { width: 10; height: 32 }
            Btn { label: root.tr_.tapes; on: prefs.tapes; onClicked: root.act("tapes") }
            Btn { label: root.tr_.rhythm; visible: root.pb !== null; on: prefs.rhythm; onClicked: root.act("rhythm") }
            Btn { label: root.tr_.voice; visible: root.hasVoice; on: prefs.voice; onClicked: root.act("voice") }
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
