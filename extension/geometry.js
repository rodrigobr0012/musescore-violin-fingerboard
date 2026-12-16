// Violin geometry in millimetres. y = 0 at the nut, scroll towards +y, bridge at y = -325; +z faces the viewer.
var STRING_LEN = 325;

function lerp(a, b, t) { return a + (b - a) * t; }
function clamp01(t) { return Math.max(0, Math.min(1, t)); }
function smooth(t) { t = clamp01(t); return t * t * (3 - 2 * t); }

function boardHalf(y) { return 12 + 9 * (-y / 270); }
function boardZ(x) { return Math.sqrt(42 * 42 - x * x) - 42; }
function stringX(s, y) { return (s - 1.5) * lerp(5.4, 11.2, -y / STRING_LEN); }
function stringZ(s, y) { return boardZ(stringX(s, y)) + lerp(1.2, 6.5, -y / STRING_LEN); }
function semiY(n) { return -STRING_LEN * (1 - Math.pow(2, -n / 12)); }

// ---- meshes ----
// P, N, C: flat position, normal and colour arrays; I: triangle indexes; Q: the same surface as quads.
function newMesh() { return { P: [], N: [], C: [], I: [], Q: [] }; }

// the form Qt Quick 3D wants
function forQt(m) {
    var r = { p: [], n: [], c: [], i: m.I };
    for (var k = 0; k < m.P.length; k += 3) {
        r.p.push(Qt.vector3d(m.P[k], m.P[k + 1], m.P[k + 2]));
        r.n.push(Qt.vector3d(m.N[k], m.N[k + 1], m.N[k + 2]));
        r.c.push(Qt.vector4d(m.C[k], m.C[k + 1], m.C[k + 2], 1));
    }
    return r;
}

// f(u, v) -> [x, y, z]; col(u, v, point) -> [r, g, b]
function grid(m, f, nu, nv, col) {
    var base = m.P.length / 3, pts = [], nor = [], i, j;
    for (j = 0; j <= nv; j++)
        for (i = 0; i <= nu; i++) { pts.push(f(i / nu, j / nv)); nor.push([0, 0, 0]); }
    function tri(a, b, c) {
        var A = pts[a], B = pts[b], C = pts[c];
        var ux = B[0] - A[0], uy = B[1] - A[1], uz = B[2] - A[2], vx = C[0] - A[0], vy = C[1] - A[1], vz = C[2] - A[2];
        var nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
        if (nx * nx + ny * ny + nz * nz < 1e-12) return;
        [a, b, c].forEach(function (k) { nor[k][0] += nx; nor[k][1] += ny; nor[k][2] += nz; });
        m.I.push(base + a, base + b, base + c);
    }
    var w = nu + 1;
    for (j = 0; j < nv; j++)
        for (i = 0; i < nu; i++) {
            var a = j * w + i;
            tri(a, a + 1, a + w + 1); tri(a, a + w + 1, a + w);
            m.Q.push(base + a, base + a + 1, base + a + w + 1, base + a + w);
        }
    // seam: coincident edge points (tubes) share their normal
    for (j = 0; j <= nv; j++) {
        var l = j * w, r = l + nu, P = pts[l], Q = pts[r];
        if (Math.abs(P[0] - Q[0]) + Math.abs(P[1] - Q[1]) + Math.abs(P[2] - Q[2]) < 1e-6)
            for (i = 0; i < 3; i++) nor[l][i] = nor[r][i] = nor[l][i] + nor[r][i];
    }
    for (i = 0; i < pts.length; i++) {
        var N = nor[i], L = Math.sqrt(N[0] * N[0] + N[1] * N[1] + N[2] * N[2]) || 1;
        m.P.push(pts[i][0], pts[i][1], pts[i][2]);
        m.N.push(N[0] / L, N[1] / L, N[2] / L);
        var c = col ? col((i % w) / nu, Math.floor(i / w) / nv, pts[i]) : [1, 1, 1];
        m.C.push(c[0], c[1], c[2]);
    }
    return m;
}

function tube(m, a, b, ra, rb, sides, col) {
    var d = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], L = Math.sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]);
    d = d.map(function (q) { return q / L; });
    var h = Math.abs(d[0]) < 0.8 ? [1, 0, 0] : [0, 1, 0];
    var e = [d[1] * h[2] - d[2] * h[1], d[2] * h[0] - d[0] * h[2], d[0] * h[1] - d[1] * h[0]];
    var eL = Math.sqrt(e[0] * e[0] + e[1] * e[1] + e[2] * e[2]); e = e.map(function (q) { return q / eL; });
    var g = [d[1] * e[2] - d[2] * e[1], d[2] * e[0] - d[0] * e[2], d[0] * e[1] - d[1] * e[0]];
    return grid(m, function (u, v) {
        var t = u >= 1 ? 0 : u * 2 * Math.PI, r = lerp(ra, rb, v), c = Math.cos(t) * r, s = Math.sin(t) * r;
        return [0, 1, 2].map(function (k) { return lerp(a[k], b[k], v) + e[k] * c + g[k] * s; });
    }, sides, 1, col);
}

// profile [[x, radius], ...] revolved around an axis parallel to x
function lathe(m, cy, cz, prof, sides, sy, sz, col) {
    for (var k = 0; k + 1 < prof.length; k++) (function (A, B) {
        grid(m, function (u, v) {
            var t = u >= 1 ? 0 : u * 2 * Math.PI, r = lerp(A[1], B[1], v);
            return [lerp(A[0], B[0], v), cy + Math.cos(t) * r * sy, cz + Math.sin(t) * r * sz];
        }, sides, Math.max(1, Math.round(Math.abs(B[0] - A[0]) / 6)), col);
    })(prof[k], prof[k + 1]);
    return m;
}

// ---- wood ----
function wood(p, light) {
    var g = 0.93 + 0.05 * Math.sin(p[0] * 2.1 + 0.7 * Math.sin(p[1] * 0.03)) + 0.03 * Math.sin(p[0] * 5.3 + p[1] * 0.02);
    var k = g * light;
    return [0.40 * k, 0.085 * k, 0.016 * k];
}
function flame(p, light) {
    var g = 0.9 + 0.13 * Math.sin(p[1] * 0.75 + p[0] * 0.12 + Math.sin(p[1] * 0.11) * 1.5);
    return [0.39 * g * light, 0.083 * g * light, 0.016 * g * light];
}

// ---- body ----
var TOP = -132, BODY_LEN = 355, TILT = 0.118;
var UP = [[0, 0], [2, 24], [7, 43], [20, 64], [42, 80], [62, 84], [84, 81], [104, 74], [114, 73], [123, 79]];
var MID = [[123, 79], [129, 69], [142, 59], [162, 54.5], [182, 56], [202, 63], [216, 73], [224, 86]];
var LOW = [[224, 86], [234, 85], [252, 93], [275, 102], [295, 104], [315, 99], [335, 80], [347, 54], [353, 28], [355, 0]];
function spline(pts, y) {
    var k = 0;
    while (k < pts.length - 2 && y > pts[k + 1][0]) k++;
    function slope(i) {
        var a = pts[Math.max(0, i - 1)], b = pts[Math.min(pts.length - 1, i + 1)];
        return (b[1] - a[1]) / (b[0] - a[0]);
    }
    var A = pts[k], B = pts[k + 1], h = B[0] - A[0], t = clamp01((y - A[0]) / h), t2 = t * t, t3 = t2 * t;
    return (2 * t3 - 3 * t2 + 1) * A[1] + (t3 - 2 * t2 + t) * h * slope(k) + (3 * t2 - 2 * t3) * B[1] + (t3 - t2) * h * slope(k + 1);
}
function bodyHalf(d) { return Math.max(0, spline(d <= 123 ? UP : d <= 224 ? MID : LOW, d)); }
// stations along the body, denser at the ends
function bodyStations() {
    var r = [], i;
    for (i = 0; i <= 12; i++) r.push(20 * (1 - Math.cos(i / 12 * Math.PI / 2)));
    for (i = 1; i <= 34; i++) r.push(20 + 103 * i / 34);
    for (i = 1; i <= 34; i++) r.push(123 + 101 * i / 34);
    for (i = 1; i <= 32; i++) r.push(224 + 99 * i / 32);
    for (i = 1; i <= 16; i++) r.push(323 + 32 * Math.sin(i / 16 * Math.PI / 2));
    return r;
}
function bodyPoint(x, d, z) {   // the body is tilted relative to the neck
    var c = Math.cos(TILT), s = Math.sin(TILT);
    return [x, TOP - d * c + z * s * 0.2, -17 + z - d * s];
}
function arch(u, d) {
    var g = Math.pow(Math.sin(Math.PI * clamp01(d / BODY_LEN)), 0.55);
    return 15 * g * Math.pow(Math.cos(u * Math.PI / 2), 1.5);
}
function body() {
    var m = newMesh(), st = bodyStations(), nv = st.length - 1;
    function burst(u, d) { var e = Math.max(Math.abs(u), Math.abs(d / BODY_LEN * 2 - 1)); return 1.08 - 0.45 * Math.pow(e, 5); }
    function at(v) { return st[Math.round(v * nv)]; }
    grid(m, function (u, v) { var d = at(v), q = u * 2 - 1; return bodyPoint(q * bodyHalf(d), d, arch(q, d)); }, 40, nv,
         function (u, v, p) { return wood(p, burst(u * 2 - 1, at(v))); });
    grid(m, function (u, v) { var d = at(v), q = u * 2 - 1; return bodyPoint(q * bodyHalf(d), d, -37 - arch(q, d)); }, 24, nv,
         function (u, v, p) { return flame(p, burst(u * 2 - 1, at(v))); });
    [-1, 1].forEach(function (side) {
        function wall(inset, z0, z1, light) {
            grid(m, function (u, v) {
                var d = at(v), w = Math.max(0, bodyHalf(d) - inset);
                return bodyPoint(side * w, d, lerp(z0, z1, u));
            }, 1, nv, function (u, v, p) { return flame(p, light); });
        }
        wall(0, 0, -4, 0.62); wall(3, -4, -33, 0.8); wall(0, -33, -37, 0.62);
    });
    return m;
}
function bodyDark() {   // purfling and f-holes
    var m = newMesh(), st = bodyStations(), nv = st.length - 1;
    [-1, 1].forEach(function (side) {
        grid(m, function (u, v) {
            var d = Math.max(4, Math.min(BODY_LEN - 4, st[Math.round(v * nv)])), w = bodyHalf(d), x = Math.max(0, w - 4.2 - u * 1.1);
            return bodyPoint(side * x, d, arch(w > 0 ? x / w : 0, d) + 0.35);
        }, 1, nv);
        function onTop(x, d) { return bodyPoint(side * x, d, arch(x / bodyHalf(d), d) + 0.45); }
        grid(m, function (u, v) {   // f-hole stem
            var t = v * 2 - 1, cx = 35 + 9 * t + 5.5 * Math.sin(t * Math.PI), d = 196 + 33 * t;
            var w = 3.1 * (1 - 0.6 * Math.abs(t));
            return onTop(cx + (u * 2 - 1) * w, d);
        }, 2, 26);
        [[25, 168, 3.6], [45.5, 224, 4.4]].forEach(function (c) {
            grid(m, function (u, v) { var a = u * 2 * Math.PI; return onTop(c[0] + Math.cos(a) * c[2] * v, c[1] + Math.sin(a) * c[2] * v); }, 18, 1);
        });
    });
    return m;
}

// ---- neck, pegbox and scroll ----
function neck() {
    var m = newMesh();
    grid(m, function (u, v) {
        var y = lerp(2, -139, v), w = boardHalf(Math.min(0, y)) - 0.7, a = Math.PI * u;
        var depth = 14 + 2 * v + 34 * Math.pow(smooth((-y - 98) / 40), 1.6);
        var k = smooth((-y - 98) / 40), e = lerp(1, 0.55, k);
        return [-w * Math.cos(a), y, -3 - depth * Math.pow(Math.sin(a), e)];
    }, 24, 44, function (u, v, p) { return flame(p, 1.0); });
    // pegbox: two walls and a floor, tapering towards the scroll
    function half(y) { return lerp(13.2, 9.6, (y - 2) / 80); }
    function front(y) { return -1.5 - 7 * smooth((y - 2) / 80); }
    function back(y) { return lerp(-17, -33, smooth((y - 2) / 70)); }
    var n = 14, c = function (u, v, p) { return flame(p, 1.0); }, dark = function (u, v, p) { return flame(p, 0.28); };
    function strip(fa, fb, col) { grid(m, function (u, v) { var y = lerp(2, 82, v), A = fa(y), B = fb(y); return [lerp(A[0], B[0], u), y, lerp(A[1], B[1], u)]; }, 1, n, col); }
    [-1, 1].forEach(function (s) {
        strip(function (y) { return [s * half(y), back(y)]; }, function (y) { return [s * half(y), front(y)]; }, c);
        strip(function (y) { return [s * half(y), front(y)]; }, function (y) { return [s * (half(y) - 4), front(y)]; }, c);
        strip(function (y) { return [s * (half(y) - 4), front(y)]; }, function (y) { return [s * (half(y) - 4), back(y) + 5]; }, dark);
    });
    strip(function (y) { return [-half(y), back(y)]; }, function (y) { return [half(y), back(y)]; }, c);
    strip(function (y) { return [-half(y) + 4, back(y) + 5]; }, function (y) { return [half(y) - 4, back(y) + 5]; }, dark);
    // scroll: a coiled rectangular band; every turn is smaller and wider
    var CY = 96, CZ = -12.5, A0 = -0.75, A1 = Math.PI * 4.6;
    function R(a) { return 22.5 * Math.exp(-0.115 * a); }
    function W(a) { return 9.6 + 8.6 * Math.pow(clamp01((a - 1.2) / (A1 - 1.2)), 0.8); }
    function sp(a, r, x) { return [x, CY + r * Math.sin(a), CZ - r * Math.cos(a)]; }
    var N = 150;
    function shade(a, p) { return flame(p, 1.12 - 0.1 * Math.sin(a)); }
    grid(m, function (u, v) { var a = lerp(A0, A1, v); return sp(a, R(a), (u * 2 - 1) * W(a)); }, 2, N, function (u, v, p) { return flame(p, 1.05); });
    [-1, 1].forEach(function (s) {
        grid(m, function (u, v) {
            var a = lerp(A0, A1, v), r0 = R(a), r1 = a + 2 * Math.PI < A1 ? R(a + 2 * Math.PI) * 0.97 : 0;
            return sp(a, lerp(r0, r1, u), s * (W(a) - 1.3 * Math.sin(u * Math.PI)));
        }, 6, N, function (u, v, p) { return flame(p, 1.0 - 0.45 * Math.pow(u, 3)); });
    });
    lathe(m, CY, CZ, [[-20.5, 0], [-20.5, 3.6], [-18, 4.4], [18, 4.4], [20.5, 3.6], [20.5, 0]], 20, 1, 1, function (u, v, p) { return flame(p, 0.75); });
    return m;
}

// pegs: G and E near the nut, D and A near the scroll
var PEGS = [{ y: 18, s: -1, z: -9 }, { y: 45, s: -1, z: -14 }, { y: 59, s: 1, z: -16 }, { y: 31, s: 1, z: -11 }];
function ebony() {
    var m = newMesh();
    var dk = function () { return [0.022, 0.019, 0.018]; };
    // fingerboard
    grid(m, function (u, v) { var y = -270 * v, x = (u * 2 - 1) * boardHalf(y); return [x, y, boardZ(x)]; }, 18, 30, dk);
    [-1, 1].forEach(function (s) {
        grid(m, function (u, v) { var y = -270 * v, x = s * boardHalf(y); return [x, y, lerp(boardZ(x), -6.5, u)]; }, 1, 30, dk);
    });
    grid(m, function (u, v) { var y = -270 * v; return [(u * 2 - 1) * boardHalf(y), y, -6.5]; }, 4, 30, dk);
    grid(m, function (u, v) { var x = (u * 2 - 1) * boardHalf(-270); return [x, -270, lerp(boardZ(x), -6.5, v)]; }, 18, 1, dk);
    // nut
    function nz(x) { return boardZ(x) + 1.1; }
    grid(m, function (u, v) {
        var x = (u * 2 - 1) * 12.4, k = [[0, 0], [0.3, 1], [3.6, 1], [4.8, -0.5]][Math.round(v * 3)];
        return [x, k[0], k[1] === 0 ? -5 : k[1] > 0 ? nz(x) : -5];
    }, 18, 3, dk);
    PEGS.forEach(function (p) {
        var s = p.s;
        lathe(m, p.y, p.z, [[-s * 15, 0], [-s * 15, 2.9], [s * 20, 3.9], [s * 20, 5.2], [s * 22, 5.4], [s * 23.5, 3.6], [s * 26, 3.9]], 18, 1, 1, dk);
        // flattened peg head
        var prof = [];
        for (var k = 0; k <= 14; k++) { var t = k / 14 * Math.PI; prof.push([s * (33.5 - 8.5 * Math.cos(t)), 10.5 * Math.pow(Math.sin(t), 0.75)]); }
        grid(m, function (u, v) {
            var q = prof[Math.round(v * 14)], t = u >= 1 ? 0 : u * 2 * Math.PI;
            return [q[0], p.y + Math.cos(t) * q[1], p.z + Math.sin(t) * q[1] * 0.36];
        }, 24, 14, dk);
    });
    // tailpiece
    var T0 = tailZ(-382), T1 = tailZ(-480);
    grid(m, function (u, v) {
        var y = lerp(-380, -482, v), w = lerp(21, 11, Math.pow(v, 0.8)), q = u * 2 - 1;
        return [q * w, y, lerp(T0, T1, v) + 5 * (1 - q * q)];
    }, 12, 12, dk);
    [-1, 1].forEach(function (s) {
        grid(m, function (u, v) { var y = lerp(-380, -482, v); return [s * lerp(21, 11, Math.pow(v, 0.8)), y, lerp(T0, T1, v) - 4 * u]; }, 1, 12, dk);
    });
    // chin rest
    grid(m, function (u, v) {
        var a = u * 2 * Math.PI, r = v, x = -58 + 40 * r * Math.cos(a), y = -452 + 27 * r * Math.sin(a);
        return [x, y, -42 + 7 * Math.pow(r, 2) - (v >= 1 ? 1 : 0)];
    }, 36, 8, dk);
    grid(m, function (u, v) {
        var a = u * 2 * Math.PI;
        return [-58 + 40 * Math.cos(a), -452 + 27 * Math.sin(a), -36 - 9 * v];
    }, 36, 1, dk);
    return m;
}
// learning tape wrapped around the fingerboard, centred where the finger presses
function tape(n) {
    var m = newMesh(), c = semiY(n) + 2.5;
    grid(m, function (u, v) {
        var y = c + 1.5 - 3 * v, w = boardHalf(y) + 0.15, k = u * 22;
        if (k < 1) return [-w, y, lerp(-6.5, boardZ(w) + 0.15, k)];
        if (k > 21) return [w, y, lerp(boardZ(w) + 0.15, -6.5, k - 21)];
        var x = ((k - 1) / 20 * 2 - 1) * w;
        return [x, y, boardZ(x) + 0.15];
    }, 22, 1);
    return m;
}
function tailZ(y) { return lerp(-12, -42, (-382 - y) / 98); }

function bridge() {
    var m = newMesh(), y = -STRING_LEN, c = function () { return [0.72, 0.47, 0.22]; };
    function top(x) { return boardZ(x) + 6; }
    function bot(x) { var q = Math.abs(x) / 21; return q > 0.55 ? -26 - 1.5 * q : -26 + 7 * Math.cos(q / 0.55 * Math.PI / 2); }
    function pt(u, v, yy) { var q = u * 2 - 1, w = lerp(21, 20, v) * (1 - 0.14 * Math.sin(v * Math.PI)); return [q * w, yy, lerp(bot(q * 21), top(q * 20), v)]; }
    [2, -1.5].forEach(function (o) { grid(m, function (u, v) { return pt(u, v, y + o * (1 - 0.5 * v)); }, 28, 10, c); });
    grid(m, function (u, v) { return pt(u, 1, lerp(y + 1, y - 0.75, v)); }, 28, 1, c);
    [0, 1].forEach(function (e) { grid(m, function (u, v) { return pt(e, v, lerp(y + 2, y - 1.5, u)); }, 1, 10, c); });
    return m;
}

// path of a string: peg, nut, bridge, tailpiece
function stringPath(s) {
    var p = PEGS[s];
    return [[(s - 1.5) * 3.4, p.y, p.z + 3.5], [stringX(s, 2), 2, stringZ(s, 0)],
            [stringX(s, -STRING_LEN), -STRING_LEN, stringZ(s, -STRING_LEN)], [(s - 1.5) * 9, -388, tailZ(-388) + 4.5]];
}
function stringRadius(s) { return [0.62, 0.52, 0.45, 0.36][s]; }
function string(s) {
    var m = newMesh(), r = stringRadius(s), w = stringPath(s);
    for (var k = 0; k < 3; k++) tube(m, w[k], w[k + 1], r, r, 10);
    return m;
}
// learning tape wrapped around the fingerboard, centred where the finger presses
function tape(n) {
    var m = newMesh(), c = semiY(n) + 2.5;
    grid(m, function (u, v) {
        var y = c + 1.5 - 3 * v, w = boardHalf(y) + 0.15, k = u * 22;
        if (k < 1) return [-w, y, lerp(-6.5, boardZ(w) + 0.15, k)];
        if (k > 21) return [w, y, lerp(boardZ(w) + 0.15, -6.5, k - 21)];
        var x = ((k - 1) / 20 * 2 - 1) * w;
        return [x, y, boardZ(x) + 0.15];
    }, 22, 1);
    return m;
}
function tailZ(y) { return lerp(-12, -42, (-382 - y) / 98); }

function bridge() {
    var m = newMesh(), y = -STRING_LEN, c = function () { return [0.72, 0.47, 0.22]; };
    function top(x) { return boardZ(x) + 6; }
    function bot(x) { var q = Math.abs(x) / 21; return q > 0.55 ? -26 - 1.5 * q : -26 + 7 * Math.cos(q / 0.55 * Math.PI / 2); }
    function pt(u, v, yy) { var q = u * 2 - 1, w = lerp(21, 20, v) * (1 - 0.14 * Math.sin(v * Math.PI)); return [q * w, yy, lerp(bot(q * 21), top(q * 20), v)]; }
    [2, -1.5].forEach(function (o) { grid(m, function (u, v) { return pt(u, v, y + o * (1 - 0.5 * v)); }, 28, 10, c); });
    grid(m, function (u, v) { return pt(u, 1, lerp(y + 1, y - 0.75, v)); }, 28, 1, c);
    [0, 1].forEach(function (e) { grid(m, function (u, v) { return pt(e, v, lerp(y + 2, y - 1.5, u)); }, 1, 10, c); });
    return m;
}

function string(s) {
    var m = newMesh(), r = [0.62, 0.52, 0.45, 0.36][s], p = PEGS[s];
    var nut = [stringX(s, 2), 2, stringZ(s, 0)], br = [stringX(s, -STRING_LEN), -STRING_LEN, stringZ(s, -STRING_LEN)];
    tube(m, nut, br, r, r, 10);
    tube(m, nut, [(s - 1.5) * 3.4, p.y, p.z + 3.5], r, r, 8);
    tube(m, br, [(s - 1.5) * 9, -388, tailZ(-388) + 4.5], r, r, 8);
    return m;
}

// Learning tapes: first finger, high second, third and fourth finger in first position.
var TAPES = [{ semis: 2, finger: 1 }, { semis: 4, finger: 2 }, { semis: 5, finger: 3 }, { semis: 7, finger: 4 }];
