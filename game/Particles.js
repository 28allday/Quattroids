// Debris.
//
// Two kinds, and the difference matters. A rock or a saucer bursts into dots.
// The ship does not: it comes apart into the four line segments it was drawn
// from, each tumbling away from where it sat on the hull. Killing the player
// with the same puff of dots used for a rock is the single cheapest way to
// make a death feel like nothing happened.

var particles = []

function spawnExplosion(x, y, count, speed, maxTime) {
    count = count || 8
    speed = speed || 100
    maxTime = maxTime || 1.0

    for (var i = 0; i < count; i++) {
        var angle = Math.random() * Math.PI * 2
        var spd = speed * (0.3 + Math.random() * 0.7)
        particles.push({
            x: x, y: y,
            vx: Math.cos(angle) * spd,
            vy: Math.sin(angle) * spd,
            // Staggered lifetimes: a burst that dies all at once reads as a
            // sprite being switched off.
            timer: maxTime * (0.5 + Math.random() * 0.5),
            maxTime: maxTime,
            kind: "dot"
        })
    }
}

function spawnShipDeath(x, y, angle, vx, vy) {
    var c = Math.cos(angle), s = Math.sin(angle)
    function rot(px, py) {
        return [px * c - py * s, px * s + py * c]
    }

    var nose = [20, 0], lwing = [-14, -12], notch = [-8, 0], rwing = [-14, 12]
    var segments = [[nose, lwing], [lwing, notch], [notch, rwing], [rwing, nose]]

    for (var i = 0; i < segments.length; i++) {
        var a = rot(segments[i][0][0], segments[i][0][1])
        var b = rot(segments[i][1][0], segments[i][1][1])
        var midX = (a[0] + b[0]) / 2
        var midY = (a[1] + b[1]) / 2

        // Each piece flies outward from the hull's centre, so the wreck opens
        // up the way the ship was put together, and keeps a third of the
        // ship's momentum so the debris carries on in the direction of travel.
        var spread = 40 + Math.random() * 40
        var dir = Math.atan2(midY, midX) + (Math.random() - 0.5) * 1.5

        particles.push({
            x: x + midX, y: y + midY,
            vx: vx * 0.3 + Math.cos(dir) * spread,
            vy: vy * 0.3 + Math.sin(dir) * spread,
            lx1: a[0] - midX, ly1: a[1] - midY,
            lx2: b[0] - midX, ly2: b[1] - midY,
            rot: 0,
            rotSpeed: (Math.random() - 0.5) * 4,
            timer: 2.0,
            maxTime: 2.0,
            kind: "line"
        })
    }
}

function update(dt) {
    for (var i = particles.length - 1; i >= 0; i--) {
        var p = particles[i]
        p.x += p.vx * dt
        p.y += p.vy * dt
        p.timer -= dt
        if (p.rotSpeed)
            p.rot += p.rotSpeed * dt
        if (p.timer <= 0)
            particles.splice(i, 1)
    }
}

function anyActive() { return particles.length > 0 }
function count() { return particles.length }
function clear() { particles = [] }

function draw(ctx, pal, lw) {
    for (var i = 0; i < particles.length; i++) {
        var p = particles[i]
        ctx.globalAlpha = Math.max(0, p.timer / p.maxTime)

        if (p.kind === "dot") {
            ctx.fillStyle = pal.explosion
            ctx.beginPath()
            ctx.arc(p.x, p.y, 1.4, 0, Math.PI * 2)
            ctx.fill()
        } else {
            ctx.strokeStyle = pal.ship
            ctx.lineWidth = lw * 2
            var c = Math.cos(p.rot), s = Math.sin(p.rot)
            ctx.beginPath()
            ctx.moveTo(p.x + p.lx1 * c - p.ly1 * s, p.y + p.lx1 * s + p.ly1 * c)
            ctx.lineTo(p.x + p.lx2 * c - p.ly2 * s, p.y + p.lx2 * s + p.ly2 * c)
            ctx.stroke()
        }
    }
    ctx.globalAlpha = 1
}
