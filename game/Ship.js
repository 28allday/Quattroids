.import "World.js" as World

// The player's ship: state, physics, and the four lines it is drawn from.

var ROTATION_SPEED = 4.712     // ~270 deg/sec
var THRUST_ACCEL = 300
var MAX_SPEED = 400
var INVULN_TIME = 3.0
var HYPER_COOLDOWN = 0.5
var COLLISION_RADIUS = 14

// Nose at angle 0, so `angle` points where the ship points and the same
// rotation serves the physics and the drawing. The rear notch is what makes it
// read as an arrowhead rather than a triangle.
var SHAPE = [
    [20, 0],       // nose
    [-14, -12],    // left wing
    [-8, 0],       // rear notch
    [-14, 12]      // right wing
]

var ship = {}

function init() {
    ship.x = World.GAME_W / 2
    ship.y = World.GAME_H / 2
    ship.vx = 0
    ship.vy = 0
    ship.angle = -Math.PI / 2   // pointing up
    ship.alive = true
    ship.invulnerable = true
    ship.invulnTimer = INVULN_TIME
    ship.thrustOn = false
    ship.hyperCooldown = 0
}

function get() {
    return ship
}

// `input` is {left, right, thrust} of held keys. A QML component cannot poll
// the keyboard, so the host tracks what is held and passes it in.
function update(dt, input) {
    if (!ship.alive)
        return

    ship.invulnTimer = Math.max(0, ship.invulnTimer - dt)
    if (ship.invulnTimer <= 0)
        ship.invulnerable = false
    ship.hyperCooldown = Math.max(0, ship.hyperCooldown - dt)

    if (input.left)
        ship.angle -= ROTATION_SPEED * dt
    if (input.right)
        ship.angle += ROTATION_SPEED * dt

    ship.thrustOn = !!input.thrust
    if (ship.thrustOn) {
        ship.vx += Math.cos(ship.angle) * THRUST_ACCEL * dt
        ship.vy += Math.sin(ship.angle) * THRUST_ACCEL * dt
        // There is no drag: the only thing that ever slows the ship is
        // thrusting the other way, and the cap is what keeps that survivable.
        var speed = Math.sqrt(ship.vx * ship.vx + ship.vy * ship.vy)
        if (speed > MAX_SPEED) {
            ship.vx = ship.vx / speed * MAX_SPEED
            ship.vy = ship.vy / speed * MAX_SPEED
        }
    }

    ship.x = World.wrapX(ship.x + ship.vx * dt)
    ship.y = World.wrapY(ship.y + ship.vy * dt)
}

function die() {
    ship.alive = false
    ship.thrustOn = false
}

function respawn() {
    ship.x = World.GAME_W / 2
    ship.y = World.GAME_H / 2
    ship.vx = 0
    ship.vy = 0
    ship.angle = -Math.PI / 2
    ship.alive = true
    ship.invulnerable = true
    ship.invulnTimer = INVULN_TIME
    ship.thrustOn = false
}

// Returns true when the jump killed you. One in four, which is the whole point
// of the mechanic: it is the button you press when the alternative is worse.
function hyperspace() {
    if (ship.hyperCooldown > 0 || !ship.alive)
        return false
    ship.hyperCooldown = HYPER_COOLDOWN

    if (Math.random() < 0.25)
        return true

    ship.x = World.randInt(50, World.GAME_W - 50)
    ship.y = World.randInt(50, World.GAME_H - 50)
    ship.vx = 0
    ship.vy = 0
    return false
}

// A circle, not the hull. Generous to the player at the wings, mean at the
// nose -- which is the trade the arcade made too.
function collider() {
    return { x: ship.x, y: ship.y, r: COLLISION_RADIUS }
}

function transformPoint(px, py, angle, cx, cy) {
    var c = Math.cos(angle), s = Math.sin(angle)
    return [cx + px * c - py * s, cy + px * s + py * c]
}

function muzzle() {
    return transformPoint(16, 0, ship.angle, ship.x, ship.y)
}

// ------------------------------------------------------------------ drawing

function outlinePath(ctx, cx, cy, angle, scale) {
    ctx.beginPath()
    for (var i = 0; i < SHAPE.length; i++) {
        var p = transformPoint(SHAPE[i][0] * scale, SHAPE[i][1] * scale,
                               angle, cx, cy)
        if (i === 0) ctx.moveTo(p[0], p[1])
        else ctx.lineTo(p[0], p[1])
    }
    ctx.closePath()
}

function draw(ctx, pal, lw) {
    if (!ship.alive)
        return

    // Blink through the spawn invulnerability. Eight times a second is fast
    // enough to read as "not solid yet" without making the ship hard to aim.
    if (ship.invulnerable && Math.floor(ship.invulnTimer * 8) % 2 === 0)
        return

    ctx.strokeStyle = pal.ship
    ctx.lineWidth = lw * 2
    outlinePath(ctx, ship.x, ship.y, ship.angle, 1)
    ctx.stroke()

    if (ship.thrustOn) {
        // Flame length and brightness are re-rolled every frame. A steady
        // flame looks like a fifth part of the ship; a jittering one looks
        // like combustion.
        ctx.globalAlpha = 0.6 + Math.random() * 0.4
        ctx.strokeStyle = pal.thrust
        ctx.lineWidth = lw * 1.5

        var flameLen = 8 + Math.random() * 8
        var l = transformPoint(-8, -4, ship.angle, ship.x, ship.y)
        var t = transformPoint(-8 - flameLen, 0, ship.angle, ship.x, ship.y)
        var r = transformPoint(-8, 4, ship.angle, ship.x, ship.y)

        ctx.beginPath()
        ctx.moveTo(l[0], l[1])
        ctx.lineTo(t[0], t[1])
        ctx.lineTo(r[0], r[1])
        ctx.stroke()
        ctx.globalAlpha = 1
    }
}

// The lives indicator. Same outline, half size, no rotation.
function drawIcon(ctx, pal, cx, cy, scale, lw) {
    ctx.strokeStyle = pal.ship
    ctx.lineWidth = lw
    outlinePath(ctx, cx, cy, -Math.PI / 2, scale)
    ctx.stroke()
}
