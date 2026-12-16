// The violin drawn on a plain Canvas, for builds without Qt Quick 3D: project, light, sort by depth, paint.
import QtQuick
import "geometry.js" as G

Item {
    id: scene
    property var v: null            // the Violin item: camera, current note, options
    property var meshes: []
    readonly property int curString: v && v.cur ? v.cur.string : -1
    readonly property string key: !v ? "" : [v.yaw, v.pitch, v.roll, v.dist * v.fit, v.cx, v.cy, width, height, curString, v.tapes, v.fingerColors.length,
        v.places.map(function (p) { return [p.string, p.semis, p.finger].join(":"); })].join()
    property real lastMs: 0
    onKeyChanged: canvas.requestPaint()

    Component.onCompleted: {
        var white = [1, 1, 1], list = [
            { m: G.body(), tint: white, spec: 0.16, bias: 0 }, { m: G.bodyDark(), tint: [0.01, 0.004, 0.002], spec: 0, bias: 3 },
            { m: G.neck(), tint: white, spec: 0.14, bias: 0 }, { m: G.ebony(), tint: white, spec: 0.10, bias: 0 },
            { m: G.bridge(), tint: white, spec: 0.03, bias: 0 }];
        G.TAPES.forEach(function (t) { list.push({ m: G.tape(t.semis), finger: t.finger, spec: 0, bias: 5 }); });
        meshes = list;
        canvas.requestPaint();
    }

    Canvas {
        id: canvas
        readonly property int ss: 2     // supersampling: hides the seams between faces and smooths edges
        width: scene.width * ss; height: scene.height * ss
        transformOrigin: Item.TopLeft
        scale: 1 / ss
        antialiasing: false
        smooth: true
        onPaint: {
            var t0 = Date.now(), c = getContext("2d");
            c.reset();
            if (scene.v && scene.meshes.length && width > 0 && height > 0) scene.draw(c, width, height);
            scene.lastMs = Date.now() - t0;
        }
    }

    function css(r, g, b) {             // linear light -> sRGB
        function f(x) { return Math.round(255 * Math.pow(Math.min(1, Math.max(0, x)), 0.4545)); }
        return "rgb(" + f(r) + "," + f(g) + "," + f(b) + ")";
    }

    function draw(c, W, H) {
        var d = Math.PI / 180, a = v.yaw * d, b = -v.pitch * d, e = v.roll * d, D = v.dist * v.fit;
        var ca = Math.cos(a), sa = Math.sin(a), cb = Math.cos(b), sb = Math.sin(b), ce = Math.cos(e), se = Math.sin(e);
        // rows of the world -> camera rotation
        var m00 = ca * ce + sa * sb * se, m01 = cb * se, m02 = -sa * ce + ca * sb * se;
        var m10 = -ca * se + sa * sb * ce, m11 = cb * ce, m12 = sa * se + ca * sb * ce;
        var m20 = sa * cb, m21 = -sb, m22 = ca * cb;
        var f = H / 2 / Math.tan(18 * d), cx = v.cx, cy = v.cy, faces = [];

        for (var k = 0; k < meshes.length; k++) {
            var me = meshes[k], m = me.m, P = m.P, N = m.N, C = m.C, Q = m.Q, n = P.length / 3, tint = me.tint;
            if (me.finger) {
                if (!v.tapes || !v.fingerColors.length) continue;
                var q = Qt.lighter(v.fingerColors[me.finger], 1.25);
                tint = [Math.pow(q.r, 2.2), Math.pow(q.g, 2.2), Math.pow(q.b, 2.2)];
            }
            var X = new Array(n), Y = new Array(n), Z = new Array(n);
            for (var i = 0, j = 0; i < n; i++, j += 3) {
                var x = P[j] - cx, y = P[j + 1] - cy, z = P[j + 2];
                var zz = m20 * x + m21 * y + m22 * z, s = f / Math.max(1, D - zz);
                X[i] = W / 2 + (m00 * x + m01 * y + m02 * z) * s;
                Y[i] = H / 2 - (m10 * x + m11 * y + m12 * z) * s;
                Z[i] = zz;
            }
            for (var h = 0; h < Q.length; h += 4) {
                var p0 = Q[h], p1 = Q[h + 1], p2 = Q[h + 2], p3 = Q[h + 3];
                var x0 = X[p0], x1 = X[p1], x2 = X[p2], x3 = X[p3], y0 = Y[p0], y1 = Y[p1], y2 = Y[p2], y3 = Y[p3];
                if ((x0 < 0 && x1 < 0 && x2 < 0 && x3 < 0) || (x0 > W && x1 > W && x2 > W && x3 > W)
                    || (y0 < 0 && y1 < 0 && y2 < 0 && y3 < 0) || (y0 > H && y1 > H && y2 > H && y3 > H)) continue;
                if (Math.abs((x2 - x0) * (y3 - y1) - (x3 - x1) * (y2 - y0)) < 0.2) continue;
                var A = p0 * 3, B = p2 * 3, A2 = p1 * 3, B2 = p3 * 3;
                var nx = N[A] + N[B] + N[A2] + N[B2], ny = N[A + 1] + N[B + 1] + N[A2 + 1] + N[B2 + 1];
                var nz = N[A + 2] + N[B + 2] + N[A2 + 2] + N[B2 + 2];
                var ex = m00 * nx + m01 * ny + m02 * nz, ey = m10 * nx + m11 * ny + m12 * nz, ez = m20 * nx + m21 * ny + m22 * nz;
                var L = Math.sqrt(ex * ex + ey * ey + ez * ez) || 1;
                if (ez < 0) L = -L;             // two-sided
                ex /= L; ey /= L; ez /= L;
                // three lights fixed to the camera, as in SceneQuick3D.qml
                var l1 = Math.max(0, -0.418 * ex + 0.616 * ey + 0.668 * ez), l2 = Math.max(0, 0.673 * ex - 0.423 * ey + 0.606 * ez);
                var li = 0.05 + 1.35 * l1 + 0.5 * l2 + 0.4 * ez;
                var hl = Math.max(0, -0.229 * ex + 0.337 * ey + 0.913 * ez), sp = Math.pow(hl, 40) * me.spec + 0.006;
                faces.push([(Z[p0] + Z[p1] + Z[p2] + Z[p3]) / 4 + me.bias, x0, y0, x1, y1, x2, y2, x3, y3,
                            css(C[A] * tint[0] * li + sp, C[A + 1] * tint[1] * li + sp, C[A + 2] * tint[2] * li + sp)]);
            }
        }
        // strings as short thick lines, so they sort correctly against the rest
        for (k = 0; k < 4; k++) {
            var w = G.stringPath(k), on = k === curString, col = on ? "#fff1b8" : "#c9b98a";
            for (var g = 0; g < 3; g++) {
                var u = w[g], t = w[g + 1], steps = g === 1 ? 40 : 6, last = null;
                for (i = 0; i <= steps; i++) {
                    var r = i / steps;
                    x = u[0] + (t[0] - u[0]) * r - cx; y = u[1] + (t[1] - u[1]) * r - cy; z = u[2] + (t[2] - u[2]) * r;
                    zz = m20 * x + m21 * y + m22 * z; s = f / Math.max(1, D - zz);
                    var pt = [W / 2 + (m00 * x + m01 * y + m02 * z) * s, H / 2 - (m10 * x + m11 * y + m12 * z) * s, zz];
                    if (last) faces.push([(zz + last[2]) / 2 + 8, last[0], last[1], pt[0], pt[1], Math.max(1.6, 2 * G.stringRadius(k) * s * (on ? 1.3 : 1)), col]);
                    last = pt;
                }
            }
        }
        faces.sort(function (p, q) { return p[0] - q[0]; });
        c.lineCap = "round";
        for (i = 0; i < faces.length; i++) {
            var F = faces[i];
            c.beginPath();
            c.moveTo(F[1], F[2]); c.lineTo(F[3], F[4]);
            if (F.length === 7) { c.lineWidth = F[5]; c.strokeStyle = F[6]; c.stroke(); continue; }
            c.lineTo(F[5], F[6]); c.lineTo(F[7], F[8]); c.closePath();
            c.fillStyle = F[9]; c.fill();
        }
        // places used by this score
        for (i = 0; i < v.places.length; i++) {
            var pl = v.places[i];
            if (pl.semis === 0) continue;
            var o = v.onScreen(v.spot(pl)), rr = 2.2 * f / D;
            c.globalAlpha = 0.6; c.fillStyle = String(v.fingerColors[pl.finger]);
            c.beginPath(); c.arc(o.x * canvas.ss, o.y * canvas.ss, rr, 0, 2 * Math.PI); c.fill(); c.globalAlpha = 1;
        }
    }
}
