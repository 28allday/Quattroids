.import "World.js" as World

// Shots, from both sides.
//
// Bullets are the one thing on the field that does NOT wrap -- they expire at
// the edge and on a timer. That is the rule the whole game balances on: it
// puts a hard limit on your reach, so a rock on the far side of the field is
// genuinely out of range rather than merely inconvenient.

var BULLET_SPEED = 600
var BULLET_LIFETIME = 0.667
var MAX_PLAYER_BULLETS = 4

var active = []

// Returns false when the player already has four in the air -- the caller uses
// that to decide whether to play the fire sound.
function fire(x, y, angle, shipVx, shipVy, owner) {
    owner = owner || "player"
    if (owner === "player") {
        var count = 0
        for (var i = 0; i < active.length; i++)
            if (active[i].owner === "player") count++
        if (count >= MAX_PLAYER_BULLETS)
            return false
    }

    // Inheriting the ship's velocity is what makes firing while drifting feel
    // right, and it is also why you can outrun your own shots.
    active.push({
        x: x, y: y,
        vx: shipVx + Math.cos(angle) * BULLET_SPEED,
        vy: shipVy + Math.sin(angle) * BULLET_SPEED,
        timer: BULLET_LIFETIME,
        owner: owner
    })
    return true
}

function update(dt) {
    for (var i = active.length - 1; i >= 0; i--) {
        var b = active[i]
        b.x += b.vx * dt
        b.y += b.vy * dt
        b.timer -= dt
        if (b.timer <= 0 || b.x < -5 || b.x > World.GAME_W + 5
                || b.y < -5 || b.y > World.GAME_H + 5)
            active.splice(i, 1)
    }
}

function getAll() { return active }
function remove(idx) { active.splice(idx, 1) }
function clear() { active = [] }

function draw(ctx, pal) {
    for (var i = 0; i < active.length; i++) {
        var b = active[i]
        ctx.fillStyle = b.owner === "player" ? pal.bullet : pal.saucer
        ctx.beginPath()
        ctx.arc(b.x, b.y, 1.8, 0, Math.PI * 2)
        ctx.fill()
    }
}
