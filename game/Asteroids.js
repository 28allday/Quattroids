.import "World.js" as World

// The rocks.
//
// Shapes are generated once at startup rather than per rock: five lumpy
// twelve-sided variants per size, and every asteroid on screen is one of them
// under a rotation. That is how the arcade did it and it is why a field of
// rocks reads as a set of objects rather than as noise.

var SIZES = {
    large:  { radius: 45, minSpeed: 40, maxSpeed: 80,  points: 20 },
    medium: { radius: 22, minSpeed: 60, maxSpeed: 120, points: 50 },
    small:  { radius: 11, minSpeed: 80, maxSpeed: 160, points: 100 }
}

var NUM_VARIANTS = 5
var NUM_VERTICES = 12

var shapes = { large: [], medium: [], small: [] }
var active = []

function generateShape(baseRadius) {
    var verts = []
    for (var i = 0; i < NUM_VERTICES; i++) {
        // Jitter the angle as well as the radius. Radius alone gives a
        // twelve-point star; moving the vertices round the circle too is what
        // makes the silhouette look broken off something.
        var angle = i / NUM_VERTICES * Math.PI * 2 + (Math.random() - 0.5) * 0.3
        var r = baseRadius * (0.7 + Math.random() * 0.6)
        verts.push([Math.cos(angle) * r, Math.sin(angle) * r])
    }
    return verts
}

function init() {
    for (var size in SIZES) {
        shapes[size] = []
        for (var i = 0; i < NUM_VARIANTS; i++)
            shapes[size].push(generateShape(SIZES[size].radius))
    }
    active = []
}

function makeRock(x, y, size, speedMult) {
    var info = SIZES[size]
    var angle = Math.random() * Math.PI * 2
    var speed = World.randRange(info.minSpeed, info.maxSpeed) * (speedMult || 1)
    return {
        x: x, y: y,
        vx: Math.cos(angle) * speed,
        vy: Math.sin(angle) * speed,
        rot: 0,
        rotSpeed: (Math.random() - 0.5) * 3,
        size: size,
        shapeIdx: World.randInt(0, NUM_VARIANTS - 1),
        radius: info.radius
    }
}

function spawnWave(wave) {
    var config = World.waveConfig(wave)
    for (var i = 0; i < config.asteroidCount; i++) {
        // Keep the spawn away from the middle: the ship starts there, and a
        // wave that opens on top of you is not difficulty, it is a coin flip.
        var x, y
        do {
            x = World.randInt(0, World.GAME_W)
            y = World.randInt(0, World.GAME_H)
        } while (Math.abs(x - World.GAME_W / 2) <= 150
                 && Math.abs(y - World.GAME_H / 2) <= 150)

        active.push(makeRock(x, y, "large", config.speedMultiplier))
    }
}

function update(dt) {
    for (var i = 0; i < active.length; i++) {
        var a = active[i]
        a.x = World.wrapX(a.x + a.vx * dt)
        a.y = World.wrapY(a.y + a.vy * dt)
        a.rot += a.rotSpeed * dt
    }
}

// Splits large into two mediums, medium into two smalls, small into nothing.
// Returns what was destroyed so the caller can score it and place the
// explosion, or null for an index that no longer exists.
function destroy(idx) {
    var a = active[idx]
    if (!a)
        return null

    var result = { x: a.x, y: a.y, size: a.size, points: SIZES[a.size].points }

    var childSize = a.size === "large" ? "medium"
                  : (a.size === "medium" ? "small" : null)
    if (childSize) {
        for (var c = 0; c < 2; c++)
            active.push(makeRock(a.x, a.y, childSize))
    }

    active.splice(idx, 1)
    return result
}

function count() { return active.length }
function getAll() { return active }
function clear() { active = [] }

// ------------------------------------------------------------------ drawing

function drawAt(ctx, a, ox, oy) {
    var shape = shapes[a.size][a.shapeIdx]
    if (!shape)
        return
    var c = Math.cos(a.rot), s = Math.sin(a.rot)
    ctx.beginPath()
    for (var i = 0; i < shape.length; i++) {
        var x = shape[i][0] * c - shape[i][1] * s + ox
        var y = shape[i][0] * s + shape[i][1] * c + oy
        if (i === 0) ctx.moveTo(x, y)
        else ctx.lineTo(x, y)
    }
    ctx.closePath()
    ctx.stroke()
}

function draw(ctx, pal, lw) {
    ctx.strokeStyle = pal.asteroid
    ctx.lineWidth = lw * 1.5

    var W = World.GAME_W, H = World.GAME_H
    for (var i = 0; i < active.length; i++) {
        var a = active[i]
        drawAt(ctx, a, a.x, a.y)
        // Ghosts across the seam. Without these a rock straddling the edge
        // vanishes from one side before appearing on the other, and the field
        // stops feeling continuous.
        if (a.x < a.radius)      drawAt(ctx, a, a.x + W, a.y)
        if (a.x > W - a.radius)  drawAt(ctx, a, a.x - W, a.y)
        if (a.y < a.radius)      drawAt(ctx, a, a.x, a.y + H)
        if (a.y > H - a.radius)  drawAt(ctx, a, a.x, a.y - H)
    }
}
