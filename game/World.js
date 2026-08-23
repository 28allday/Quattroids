.pragma library

// The play field, and the arithmetic everything else shares.
//
// The cabinet is given a 4:3 area and the whole 1024x768 field is always on
// screen, so nothing here has to reason about a partly visible field.
//
// Run state -- score, lives, wave -- deliberately does NOT live here. It is
// properties on Game.qml, so the HUD is a set of bindings rather than
// something that has to be redrawn by hand. What is left is pure arithmetic,
// which is why this file can be `.pragma library`: one shared stateless copy,
// safe for the other modules to `.import`.
//
// Coordinates below are field units. The renderer applies one scale factor.

var GAME_W = 1024
var GAME_H = 768

function wrapX(x) {
    return ((x % GAME_W) + GAME_W) % GAME_W
}

function wrapY(y) {
    return ((y % GAME_H) + GAME_H) % GAME_H
}

// Distance across the seam: the shortest route between two points on a field
// that wraps, which is what every collision test wants. Returns the components
// as well as the length -- the small saucer's aim needs them.
function wrappedDist(x1, y1, x2, y2) {
    var dx = x2 - x1
    var dy = y2 - y1
    if (Math.abs(dx) > GAME_W / 2)
        dx -= GAME_W * (dx > 0 ? 1 : -1)
    if (Math.abs(dy) > GAME_H / 2)
        dy -= GAME_H * (dy > 0 ? 1 : -1)
    return { dx: dx, dy: dy, dist: Math.sqrt(dx * dx + dy * dy) }
}

function circleHit(x1, y1, r1, x2, y2, r2) {
    return wrappedDist(x1, y1, x2, y2).dist < r1 + r2
}

function randRange(lo, hi) {
    return lo + Math.random() * (hi - lo)
}

function randInt(lo, hi) {
    return Math.floor(lo + Math.random() * (hi - lo + 1))
}

// Wave table. Four rocks, then more, levelling off at
// eleven; speed creeps up for the first eleven waves and then stops, so a good
// run stays hard rather than becoming impossible.
function waveConfig(wave) {
    var counts = [4, 6, 8, 10, 11]
    return {
        asteroidCount: counts[Math.min(wave, counts.length) - 1],
        speedMultiplier: 1.0 + (Math.min(wave, 11) - 1) * 0.08
    }
}
