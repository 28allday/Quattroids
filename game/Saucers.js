.import "World.js" as World

// The UFO.
//
// One saucer at a time, every fifteen seconds. The large one fires wild and is
// worth 200; the small one aims at you and is worth 1000, and which you get
// depends on your score -- so the game answers a good run by sending the thing
// that shoots straight.
//
// `update()` returns a fire order rather than pushing into Bullets itself, so
// the host owns the bullet list -- which is what keeps every mutable module
// importable from exactly one place.

var SPAWN_INTERVAL = 15

var DEFS = {
    large: { speed: 150, fireRate: 1.5, radius: 20, points: 200 },
    small: { speed: 200, fireRate: 1.0, radius: 12, points: 1000 }
}

// The classic profile: a hull, a dome, and the line where they meet.
var SHAPE_LARGE = [[-20, 0], [-10, -8], [10, -8], [20, 0], [10, 6], [-10, 6], [-20, 0]]
var SHAPE_LARGE_TOP = [[-10, -8], [-6, -14], [6, -14], [10, -8]]
var SHAPE_SMALL = [[-12, 0], [-6, -5], [6, -5], [12, 0], [6, 4], [-6, 4], [-12, 0]]
var SHAPE_SMALL_TOP = [[-6, -5], [-3, -9], [3, -9], [6, -5]]

var saucer = null
var spawnTimer = 0

function chooseSize(score) {
    if (score >= 40000) return "small"
    if (score >= 10000) return Math.random() < 0.6 ? "small" : "large"
    return "large"
}

function spawn(score) {
    var size = chooseSize(score)
    var def = DEFS[size]
    var fromLeft = Math.random() < 0.5
    saucer = {
        x: fromLeft ? -20 : World.GAME_W + 20,
        y: World.randInt(80, World.GAME_H - 80),
        vx: (fromLeft ? 1 : -1) * def.speed,
        vy: 0,
        size: size,
        radius: def.radius,
        points: def.points,
        fireTimer: def.fireRate * 0.5,
        fireRate: def.fireRate,
        altTimer: 1 + Math.random() * 2,
        alive: true
    }
    return saucer
}

// Returns {spawned, despawned, fire} so the host can drive the hum and the
// bullet list without inspecting internals every frame.
function update(dt, score, shipX, shipY) {
    var events = { spawned: false, despawned: false, fire: null }

    if (!saucer) {
        spawnTimer += dt
        if (spawnTimer >= SPAWN_INTERVAL) {
            spawnTimer = 0
            spawn(score)
            events.spawned = true
        }
        return events
    }

    var s = saucer
    s.x += s.vx * dt
    s.y = World.wrapY(s.y + s.vy * dt)

    // It crosses in a straight line but changes altitude at random intervals,
    // which is what stops you from parking on its row and waiting.
    s.altTimer -= dt
    if (s.altTimer <= 0) {
        s.altTimer = 1 + Math.random() * 2
        s.vy = (Math.random() - 0.5) * 200
    }

    if ((s.vx > 0 && s.x > World.GAME_W + 30) || (s.vx < 0 && s.x < -30)) {
        saucer = null
        events.despawned = true
        return events
    }

    s.fireTimer -= dt
    if (s.fireTimer <= 0) {
        s.fireTimer = s.fireRate
        var angle
        if (s.size === "large") {
            angle = Math.random() * Math.PI * 2
        } else {
            // Aimed, with about 20 degrees of error. Enough to be dodgeable,
            // not enough to be ignored.
            var d = World.wrappedDist(s.x, s.y, shipX, shipY)
            angle = Math.atan2(d.dy, d.dx) + (Math.random() - 0.5) * 0.35
        }
        events.fire = { x: s.x, y: s.y, angle: angle }
    }

    return events
}

function get() { return saucer }
function isActive() { return saucer !== null }

function destroy() {
    if (!saucer)
        return null
    var result = { points: saucer.points, x: saucer.x, y: saucer.y, size: saucer.size }
    saucer = null
    return result
}

function clear() {
    saucer = null
    spawnTimer = 0
}

// ------------------------------------------------------------------ drawing

function strokeShape(ctx, shape, ox, oy) {
    ctx.beginPath()
    for (var i = 0; i < shape.length; i++) {
        var x = shape[i][0] + ox, y = shape[i][1] + oy
        if (i === 0) ctx.moveTo(x, y)
        else ctx.lineTo(x, y)
    }
    ctx.stroke()
}

function draw(ctx, pal, lw, time) {
    if (!saucer)
        return

    // The hull pulses. It is the only thing on the field that does, which is
    // how you notice a saucer has arrived without looking away from your ship.
    ctx.globalAlpha = 0.7 + Math.sin(time * 10) * 0.3
    ctx.strokeStyle = pal.saucer
    ctx.lineWidth = lw * 1.5

    var big = saucer.size === "large"
    strokeShape(ctx, big ? SHAPE_LARGE : SHAPE_SMALL, saucer.x, saucer.y)
    strokeShape(ctx, big ? SHAPE_LARGE_TOP : SHAPE_SMALL_TOP, saucer.x, saucer.y)

    var half = big ? 10 : 6
    var lip = big ? -8 : -5
    ctx.beginPath()
    ctx.moveTo(saucer.x - half, saucer.y + lip)
    ctx.lineTo(saucer.x + half, saucer.y + lip)
    ctx.stroke()

    ctx.globalAlpha = 1
}
