import QtQuick
import "World.js" as World
import "Ship.js" as Ship
import "Asteroids.js" as Asteroids
import "Bullets.js" as Bullets
import "Saucers.js" as Saucers
import "Particles.js" as Particles

// Quattroids -- the cabinet's contents.
//
// Deliberately free of Quickshell imports: this file plus game/*.js is a plain
// QtQuick component that will run in any QML window, which is what makes the
// feel tunable without restarting a shell. Panel.qml adds the parts that
// genuinely need the shell -- a window, keyboard focus, the theme colours, and
// the high score table on disk.
//
// Three structural rules worth knowing before editing:
//
//   * Run state (score, lives, wave) is QML properties here rather than fields
//     on the World module, so the HUD is a set of bindings instead of
//     something redrawn by hand every frame.
//   * The mutable JS modules are imported by this file and no other. A
//     non-library .js gets a fresh copy per importing document, so a second
//     importer would silently get a second, empty game.
//   * A QML component cannot poll the keyboard, so held keys are tracked here
//     and passed into Ship.update.
Item {
    id: game

    focus: true

    // ------------------------------------------------------------ interface

    // Seeded from disk by the host: [{initials: "AAA", score: 1234}, ...],
    // highest first. Emitted back on every change.
    property var scores: []
    signal scoresUpdated(var list)
    signal quitRequested()

    // Owned by the host, not by the game: M asks, the host decides and stores
    // it. Toggling an incoming binding from in here would break the binding
    // and quietly stop the setting persisting.
    property bool soundEnabled: true
    signal soundToggleRequested()

    property string fontFamily: "monospace"

    // Theme. Defaults are the stock terminal-ish greys so the game stands up
    // on its own in a plain window; Panel.qml overwrites them from the live
    // Omarchy palette, which is why switching theme recolours the game with no
    // restart.
    property color colBackground: "#101315"
    property color colForeground: "#cacccc"
    property color colAccent:     "#7aa2f7"
    property color colUrgent:     "#a55555"
    property color colMuted:      "#707880"

    // What the drawing code actually reads. Kept as one object so the JS
    // modules take a palette rather than five arguments.
    readonly property var palette: ({
        bg:        game.colBackground,
        ship:      game.colForeground,
        asteroid:  game.colAccent,
        bullet:    game.colForeground,
        saucer:    game.colUrgent,
        thrust:    game.colAccent,
        explosion: game.colAccent,
        dim:       game.colMuted,
        bright:    game.colAccent,
        hud:       game.colForeground
    })

    // ------------------------------------------------------------ run state

    property string phase: "title"     // title | playing | gameOver | entry
    property int score: 0
    property int lives: 3
    property int wave: 1
    property int nextExtraLife: 10000
    property real gameOverTimer: 0
    property real clock: 0             // seconds since load; drives all pulses

    readonly property int highScore: game.scores.length > 0 ? game.scores[0].score : 0

    // ---- timers the loop owns
    property real respawnDelay: 0
    property real waveDelay: 0
    readonly property real respawnDelayTime: 2.0
    readonly property real waveDelayTime: 2.0

    // ---- the beat
    //
    // Two alternating low notes that speed up as the field empties: the
    // arcade's entire soundtrack, and the reason a wave with one rock left
    // feels tense rather than tedious. The interval is derived from how much
    // of the wave is left, so it accelerates as you clear it.
    property real beatTimer: 0
    property int beatWhich: 1
    property int beatWaveStart: 4

    function beatInterval() {
        var ratio = Asteroids.count() / Math.max(game.beatWaveStart, 1)
        return 0.1 + 0.7 * Math.max(0, ratio)
    }

    // ---------------------------------------------------------------- input

    // Held state, updated by the key handlers: a QML item is told which keys
    // are down rather than asking.
    property bool holdLeft: false
    property bool holdRight: false
    property bool holdThrust: false

    function clearHeld() {
        game.holdLeft = false
        game.holdRight = false
        game.holdThrust = false
    }

    onActiveFocusChanged: if (!activeFocus) clearHeld()

    Keys.onPressed: function (e) {
        switch (e.key) {
        case Qt.Key_Left:  case Qt.Key_A: game.holdLeft = true;   e.accepted = true; return
        case Qt.Key_Right: case Qt.Key_D: game.holdRight = true;  e.accepted = true; return
        case Qt.Key_Up:    case Qt.Key_W: game.holdThrust = true; e.accepted = true; return
        }

        // Everything below is an edge, so auto-repeat must not reach it --
        // a held Space would otherwise fire at the keyboard's repeat rate
        // rather than the game's four-bullet limit.
        if (e.isAutoRepeat) {
            e.accepted = true
            return
        }
        e.accepted = true

        // Mute works in every phase except initials entry, where M is a letter
        // someone is trying to type.
        if (e.key === Qt.Key_M && game.phase !== "entry") {
            game.soundToggleRequested()
            return
        }

        switch (game.phase) {
        case "title":
            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)
                game.startGame()
            else if (e.key === Qt.Key_Escape)
                game.quitRequested()
            else
                e.accepted = false
            return

        case "playing":
            if (e.key === Qt.Key_Space)
                game.fire()
            else if (e.key === Qt.Key_Shift)
                game.hyperspace()
            else if (e.key === Qt.Key_Escape)
                game.quitRequested()
            else
                e.accepted = false
            return

        case "gameOver":
            if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter)
                    && game.gameOverTimer > 2.0)
                game.finishRun()
            else if (e.key === Qt.Key_Escape)
                game.quitRequested()
            else
                e.accepted = false
            return

        case "entry":
            game.entryKey(e)
            return
        }
    }

    Keys.onReleased: function (e) {
        if (e.isAutoRepeat)
            return
        switch (e.key) {
        case Qt.Key_Left:  case Qt.Key_A: game.holdLeft = false;   e.accepted = true; break
        case Qt.Key_Right: case Qt.Key_D: game.holdRight = false;  e.accepted = true; break
        case Qt.Key_Up:    case Qt.Key_W: game.holdThrust = false; e.accepted = true; break
        }
    }

    // ------------------------------------------------------------- lifecycle

    function resetTitle() {
        game.phase = "title"
        Asteroids.clear()
        Bullets.clear()
        Saucers.clear()
        Particles.clear()
        Asteroids.spawnWave(1)     // decorative drift behind the title
        sound.stopAll()
    }

    function startGame() {
        game.phase = "playing"
        game.score = 0
        game.lives = 3
        game.wave = 1
        game.nextExtraLife = 10000
        game.gameOverTimer = 0
        game.respawnDelay = 0
        game.waveDelay = 0

        Ship.init()
        Asteroids.clear()
        Bullets.clear()
        Saucers.clear()
        Particles.clear()
        Asteroids.spawnWave(1)

        game.beatWaveStart = Asteroids.count()
        game.beatTimer = 0
        game.beatWhich = 1
        sound.play("beat1")
    }

    function addScore(points) {
        game.score += points
        while (game.score >= game.nextExtraLife) {
            game.lives += 1
            game.nextExtraLife += 10000
            sound.play("extra_life")
        }
    }

    function fire() {
        var s = Ship.get()
        if (!s.alive)
            return
        var m = Ship.muzzle()
        if (Bullets.fire(m[0], m[1], s.angle, s.vx, s.vy, "player"))
            sound.play("fire")
    }

    function hyperspace() {
        var s = Ship.get()
        if (!s.alive)
            return
        if (Ship.hyperspace())
            game.killShip()     // the one-in-four that lands you inside a rock
    }

    // Every way of dying funnels through here so the wreck, the sound, the
    // life and the respawn clock can never disagree.
    function killShip() {
        var s = Ship.get()
        Particles.spawnShipDeath(s.x, s.y, s.angle, s.vx, s.vy)
        Ship.die()
        sound.play("ship_explode")
        sound.stopLoop("thrust")
        game.lives -= 1
        game.respawnDelay = game.respawnDelayTime
    }

    function endRun() {
        game.phase = "gameOver"
        game.gameOverTimer = 0
        sound.stopLoop("thrust")
        sound.stopLoop("saucer_large")
        sound.stopLoop("saucer_small")
    }

    // Enter on the game-over screen: either the initials prompt or back to the
    // title.
    function finishRun() {
        if (game.qualifies(game.score)) {
            game.entryLetters = ["A", "A", "A"]
            game.entryPosition = 0
            game.entryBlink = 0
            game.phase = "entry"
        } else {
            game.resetTitle()
        }
    }

    // ------------------------------------------------------- the score table

    readonly property int maxScores: 10

    function qualifies(value) {
        if (value <= 0)
            return false
        if (game.scores.length < game.maxScores)
            return true
        return value > game.scores[game.scores.length - 1].score
    }

    function recordScore(initials, value) {
        var list = game.scores.slice()
        list.push({ initials: initials.toUpperCase(), score: value })
        list.sort(function (a, b) { return b.score - a.score })
        while (list.length > game.maxScores)
            list.pop()
        game.scores = list
        game.scoresUpdated(list)
    }

    // ---- initials entry
    property var entryLetters: ["A", "A", "A"]
    property int entryPosition: 0
    property real entryBlink: 0

    function entryKey(e) {
        var letters = game.entryLetters.slice()
        if (e.key === Qt.Key_Left) {
            game.entryPosition = Math.max(0, game.entryPosition - 1)
        } else if (e.key === Qt.Key_Right) {
            game.entryPosition = Math.min(2, game.entryPosition + 1)
        } else if (e.key === Qt.Key_Up || e.key === Qt.Key_Down) {
            var step = e.key === Qt.Key_Up ? 1 : -1
            var code = letters[game.entryPosition].charCodeAt(0) + step
            if (code > 90) code = 65
            if (code < 65) code = 90
            letters[game.entryPosition] = String.fromCharCode(code)
            game.entryLetters = letters
        } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            game.recordScore(letters.join(""), game.score)
            game.resetTitle()
        } else if (e.key >= Qt.Key_A && e.key <= Qt.Key_Z) {
            // Typing a letter is faster than nudging it, and advances -- so
            // three keystrokes and Enter is the whole interaction.
            letters[game.entryPosition] = String.fromCharCode(e.key)
            game.entryLetters = letters
            if (game.entryPosition < 2)
                game.entryPosition += 1
        } else if (e.key === Qt.Key_Escape) {
            game.recordScore(letters.join(""), game.score)
            game.resetTitle()
        }
        e.accepted = true
    }

    // ------------------------------------------------------------ inspection

    // The mutable modules are importable from this file and nowhere else -- a
    // second importer would get a second, empty game -- so the headless
    // harness cannot reach them directly. These hand out the live objects
    // instead: a headless harness reads and moves them to set a scenario up,
    // then drives the real step().
    function peek() {
        return {
            rocks: Asteroids.getAll(),
            bullets: Bullets.getAll(),
            ship: Ship.get(),
            saucer: Saucers.get(),
            particles: Particles.count()
        }
    }

    function debugClearRocks() { Asteroids.clear() }
    function debugSpawnSaucer() { return Saucers.spawn(game.score) }
    function debugFire(x, y, angle, owner) {
        return Bullets.fire(x, y, angle, 0, 0, owner || "player")
    }

    // ----------------------------------------------------------- the loop

    // Off in the headless harness, which drives step() itself at a fixed dt so
    // a test is not at the mercy of the frame rate.
    property bool autoRun: true

    FrameAnimation {
        running: game.visible && game.autoRun
        // Clamped: a frame the compositor sat on for half a second must not
        // teleport every rock across the field, or through the ship.
        onTriggered: game.step(Math.min(frameTime, 0.05))
    }

    function step(dt) {
        game.clock += dt

        if (game.phase === "title") {
            Asteroids.update(dt)
            field.requestPaint()
            return
        }

        if (game.phase === "gameOver") {
            game.gameOverTimer += dt
            Asteroids.update(dt)
            Particles.update(dt)
            field.requestPaint()
            return
        }

        if (game.phase === "entry") {
            game.entryBlink += dt
            Asteroids.update(dt)
            field.requestPaint()
            return
        }

        // ---- playing
        var s = Ship.get()

        if (s.alive) {
            Ship.update(dt, { left: game.holdLeft, right: game.holdRight,
                              thrust: game.holdThrust })
            if (s.thrustOn)
                sound.startLoop("thrust")
            else
                sound.stopLoop("thrust")
        }

        Asteroids.update(dt)
        Bullets.update(dt)
        Particles.update(dt)

        var events = Saucers.update(dt, game.score, s.x, s.y)
        if (events.spawned) {
            var spawnedSaucer = Saucers.get()
            sound.startLoop(spawnedSaucer.size === "small" ? "saucer_small"
                                                           : "saucer_large")
        }
        if (events.despawned)
            game.silenceSaucer()
        if (events.fire)
            Bullets.fire(events.fire.x, events.fire.y, events.fire.angle,
                         0, 0, "saucer")

        // ---- the beat
        game.beatTimer += dt
        if (game.beatTimer >= game.beatInterval()) {
            game.beatTimer = 0
            sound.play(game.beatWhich === 1 ? "beat1" : "beat2")
            game.beatWhich = game.beatWhich === 1 ? 2 : 1
        }

        game.collide(s)
        game.respawnAndWaves(dt, s)

        field.requestPaint()
    }

    function silenceSaucer() {
        sound.stopLoop("saucer_large")
        sound.stopLoop("saucer_small")
    }

    // Collision order matters and is the original's: bullets resolve before
    // the ship, so a rock you shot on the same frame you touched it counts as
    // destroyed rather than killing you.
    function collide(s) {
        var bullets = Bullets.getAll()
        var asteroids = Asteroids.getAll()

        // ---- bullets vs rocks
        for (var bi = bullets.length - 1; bi >= 0; bi--) {
            var b = bullets[bi]
            var hit = false
            for (var ai = asteroids.length - 1; ai >= 0 && !hit; ai--) {
                var a = asteroids[ai]
                if (!World.circleHit(b.x, b.y, 2, a.x, a.y, a.radius))
                    continue
                var result = Asteroids.destroy(ai)
                if (result) {
                    game.addScore(result.points)
                    var burst = result.size === "large" ? 12
                              : (result.size === "medium" ? 8 : 5)
                    Particles.spawnExplosion(result.x, result.y, burst, 80)
                    sound.play("explode_" + result.size)
                }
                Bullets.remove(bi)
                hit = true
            }
        }

        // ---- player bullets vs saucer
        var saucer = Saucers.get()
        if (saucer) {
            for (var pi = bullets.length - 1; pi >= 0; pi--) {
                var pb = bullets[pi]
                if (pb.owner !== "player")
                    continue
                if (!World.circleHit(pb.x, pb.y, 2, saucer.x, saucer.y, saucer.radius))
                    continue
                var kill = Saucers.destroy()
                game.addScore(kill.points)
                Particles.spawnExplosion(kill.x, kill.y, 15, 120)
                sound.play("explode_large")
                game.silenceSaucer()
                Bullets.remove(pi)
                break
            }
        }

        if (!s.alive || s.invulnerable)
            return

        var col = Ship.collider()

        // ---- ship vs rocks
        for (var ri = asteroids.length - 1; ri >= 0; ri--) {
            var rock = asteroids[ri]
            if (World.circleHit(col.x, col.y, col.r, rock.x, rock.y, rock.radius)) {
                game.killShip()
                return
            }
        }

        // ---- ship vs saucer: both die
        saucer = Saucers.get()
        if (saucer && World.circleHit(col.x, col.y, col.r,
                                      saucer.x, saucer.y, saucer.radius)) {
            var rammed = Saucers.destroy()
            game.killShip()
            game.addScore(rammed.points)
            Particles.spawnExplosion(rammed.x, rammed.y, 15, 120)
            game.silenceSaucer()
            return
        }

        // ---- saucer bullets vs ship
        for (var si = bullets.length - 1; si >= 0; si--) {
            var sb = bullets[si]
            if (sb.owner !== "saucer")
                continue
            if (World.circleHit(sb.x, sb.y, 2, col.x, col.y, col.r)) {
                Bullets.remove(si)
                game.killShip()
                return
            }
        }
    }

    function respawnAndWaves(dt, s) {
        if (!s.alive) {
            game.respawnDelay -= dt
            if (game.respawnDelay <= 0) {
                if (game.lives > 0) {
                    // Only respawn into a clear middle. Without this the game
                    // can put you back exactly where a rock is about to be,
                    // and take the next life before you have touched a key.
                    var safe = true
                    var rocks = Asteroids.getAll()
                    for (var i = 0; i < rocks.length; i++) {
                        var d = World.wrappedDist(World.GAME_W / 2, World.GAME_H / 2,
                                                  rocks[i].x, rocks[i].y)
                        if (d.dist < rocks[i].radius + 80) {
                            safe = false
                            break
                        }
                    }
                    if (safe)
                        Ship.respawn()
                } else if (!Particles.anyActive() || game.respawnDelay < -1.5) {
                    // Let the wreck finish before the screen changes.
                    game.endRun()
                }
            }
        }

        if (Asteroids.count() === 0 && !Saucers.isActive()) {
            game.waveDelay += dt
            if (game.waveDelay >= game.waveDelayTime) {
                game.waveDelay = 0
                game.wave += 1
                Asteroids.spawnWave(game.wave)
                game.beatWaveStart = Asteroids.count()
            }
        } else {
            game.waveDelay = 0
        }
    }

    // ---------------------------------------------------------------- sound

    Sound {
        id: sound
        muted: !game.soundEnabled
    }

    // Surfaced for the host's tooltip -- "no sound" is worth explaining once.
    readonly property bool soundAvailable: sound.available

    // --------------------------------------------------------------- layout

    // The field is 1024x768 and the stage is the largest 4:3 box that fits.
    // Unlike Quattro GP this is vector art, not a pixel grid, so the scale
    // does not need to be a whole number -- the lines are drawn at the
    // cabinet's real size and stay sharp at any of them.
    readonly property real zoom: Math.max(0.1, Math.min(game.width / World.GAME_W,
                                                        game.height / World.GAME_H))
    readonly property real stageW: World.GAME_W * game.zoom
    readonly property real stageH: World.GAME_H * game.zoom

    // Text sizes, as ratios of stage height, so they scale with the cabinet.
    readonly property int fontSmall: Math.max(10, Math.floor(game.stageH * 0.018))
    readonly property int fontMedium: Math.max(12, Math.floor(game.stageH * 0.025))
    readonly property int fontLarge: Math.max(16, Math.floor(game.stageH * 0.045))

    Rectangle {
        id: stage
        width: game.stageW
        height: game.stageH
        anchors.centerIn: parent
        color: game.colBackground
        clip: true

        Canvas {
            id: field
            anchors.fill: parent

            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                ctx.fillStyle = game.colBackground
                ctx.fillRect(0, 0, width, height)

                ctx.save()
                ctx.scale(game.zoom, game.zoom)
                ctx.lineCap = "round"
                ctx.lineJoin = "round"

                // One field unit is `zoom` device pixels, so a line meant to
                // be ~1.5px on screen is 1.5/zoom units wide here. Everything
                // below takes this as `lw` and multiplies.
                var lw = 1 / game.zoom
                var pal = game.palette

                Asteroids.draw(ctx, pal, lw)
                Saucers.draw(ctx, pal, lw, game.clock)
                Bullets.draw(ctx, pal)
                Ship.draw(ctx, pal, lw)
                Particles.draw(ctx, pal, lw)

                if (game.phase === "playing" || game.phase === "gameOver") {
                    // Lives, as little ships. Drawn on the field rather than
                    // in the overlay because it is the ship's own outline and
                    // that code lives with the ship.
                    for (var i = 0; i < Math.min(game.lives, 10); i++)
                        Ship.drawIcon(ctx, pal, 26 + i * 26, 74, 0.55, lw * 1.5)
                }

                ctx.restore()
            }
        }

        Hud {
            anchors.fill: parent
            visible: game.phase === "playing" || game.phase === "gameOver"
            game: game
        }

        TitleScreen {
            anchors.fill: parent
            visible: game.phase === "title"
            game: game
        }

        GameOverScreen {
            anchors.fill: parent
            visible: game.phase === "gameOver"
            game: game
        }

        ScoreEntry {
            anchors.fill: parent
            visible: game.phase === "entry"
            game: game
        }
    }

    Component.onCompleted: {
        Asteroids.init()
        Ship.init()
        game.resetTitle()
    }
}
