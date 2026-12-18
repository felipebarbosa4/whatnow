// Original WhatNow panel, cue, compass, divider and control states.
// Run from the repository root with node tools/draw_folio.cjs.
const fs = require("node:fs");
const size = 512;
const tga = Buffer.alloc(18 + size * size * 4);
tga[2] = 2; // Uncompressed true color, BGRA, origin at bottom left.
tga.writeUInt16LE(size, 12);
tga.writeUInt16LE(size, 14);
tga[16] = 32;
tga[17] = 8;
const { abs, min, max, hypot, exp, round, sin, cos, PI } = Math;
const byte = n => max(0, min(255, round(n)));
let seed = 838;
function grain() {
    seed = (Math.imul(1664525, seed) + 1013904223) >>> 0;
    return seed / 4294967296 - 0.5;
}
function paint(left, top, width, height, sample) {
    for (let y = 0; y < height; y++) {
        for (let x = 0; x < width; x++) {
            const [r, g, b, a = 255] = sample(x, y, min(x, width-1-x), min(y, height-1-y));
            tga.set([byte(b), byte(g), byte(r), byte(a)], 18 + 4 * ((size-1-top-y) * size + left+x));
        }
    }
}
const brass = (v, a) => [v, v * 0.77, v * 0.45, a];
const clear = [0, 0, 0, 0];
paint(2, 2, 508, 332, (x, y, u, v) => {
    const edge = min(u, v, u+v-7);
    if (edge < 0) return clear;
    const patina = grain()*19 + cos(x/36)*12 + sin(y/18)*9;
    if (edge === 0 || edge === 3) return [10, 9, 8];
    if (edge === 1) return brass(145 + patina + 48 * (1-y/331));
    if (edge === 2 || edge === 5) return brass(65 + patina);
    if (u+v === 23 && u >= 5 && v >= 5) return brass(128 + patina);
    if (abs(u-11)+abs(v-11) <= 3) return brass(v < 12 ? 240 : 142);
    const glow = exp(-y/48) * (0.6 + u/400);
    const n = grain()*9 + sin(x/13 + sin(y/9))*1.3 + sin(y/3)*0.6
        - 10*exp(-edge/10) - 5*exp(-(331-y)/50);
    return [20+31*glow+n, 25+23*glow+n, 29+12*glow+n, 248];
});
paint(2, 338, 326, 72, (x, y, u, v) => {
    const fade = min(1, u/60 + (x < 100 ? 1 : 0));
    if (x+v < 6) return clear;
    if (x+v === 6 || x === 1 || v === 1) return brass(216-x*0.35+grain()*28, 245*fade);
    if (v === 0 || x === 0) return [6, 7, 8, 245*fade];
    if (x === 3 || v === 3) return brass(108, 158*fade);
    const g = 22*exp(-x/54) + 7*exp(-y/14);
    const n = grain()*8;
    return [16+g+n, 21+g*0.6+n, 24+g*0.25+n, 238*fade];
});
// A compass rose with split facets, a fine annulus and a black hub.
paint(338, 340, 64, 64, (x, y) => {
    x -= 31.5; y -= 31.5;
    const r = hypot(x, y);
    if (r < 5) return r < 3 ? [30, 26, 23] : brass(240);
    for (let i = 0; i < 8; i++) {
        const a = i * PI / 4;
        const along = x * sin(a) + y * cos(a);
        const side = x * cos(a) - y * sin(a);
        if (along > 0 && along / (i % 2 ? 20 : 32) + abs(side)/6 < 1)
            return brass((side < 0 ? 245 : 159) - (i % 2)*46);
    }
    if (abs(r-21) < 0.9 || abs(r-24) < 0.6) return brass(182, 220);
    return clear;
});
paint(2, 496, 508, 14, (x, y, u) => {
    const d = abs(x-253.5), v = abs(y-6.5);
    if (d+v <= 5) return brass(v+d < 3 ? 151 : 232);
    if (d+v <= 9 && d+v >= 8) return brass(142);
    if (d > 12 && v <= 0.5) return brass(176, 185 * u/254);
    return clear;
});
for (let i = 0; i < 5; i++) {
    paint(2+168*(i%3), 414+40*Math.floor(i/3), 164, 36, (x, y, u, v) => {
        const e = min(u, v, u+v-4);
        if (e < 0) return clear;
        if (i === 4) return brass(255, e < 2 ? 120 : 33);
        if (e === 0) return [8, 8, 7];
        const light = exp(-y/10) * 30 + grain()*8;
        if (e === 1) return brass([112, 197, 88, 56][i] + light);
        if (e === 2 && y < 8) return brass(i === 1 ? 121 : 67);
        const n = light + 9 * u/82;
        if (i === 1) return [69+n, 47+n*0.85, 23+n*0.55];
        if (i === 2) return [32+n/4, 26+n/4, 19+n/4];
        if (i === 3) return [23, 25, 27];
        return [21+n, 26+n, 29+n];
    });
}
fs.writeFileSync("addon/WhatNow/Media/Folio.tga", tga);
