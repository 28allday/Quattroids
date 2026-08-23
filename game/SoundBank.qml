import QtQuick
import QtMultimedia

// The voices. Loaded through a Loader by Sound.qml, and only reached at all if
// `import QtMultimedia` resolves -- which is why this is a separate file
// rather than a block inside Sound.qml. An import that fails takes its whole
// document down with it, so the import that might not be there has to live in
// a document nothing else depends on.
Item {
    id: bank

    property real masterVolume: 0.6
    property bool muted: false

    // One-shots get more than one voice each. SoundEffect.play() on an effect
    // that is already playing restarts it rather than layering, so a single
    // voice would mean the second of two simultaneous explosions cutting the
    // first off -- exactly the moment a wave ends and four rocks go at once.
    // Three voices per sound, used round-robin, gives the overlap back.
    readonly property var oneShots: [
        "beat1", "beat2", "fire", "explode_large", "explode_medium",
        "explode_small", "extra_life", "ship_explode"
    ]
    readonly property int voicesPer: 3

    // Held sounds. These are genuinely continuous, so they loop rather than
    // being re-triggered on a timer -- the WAVs are cross-faded at the seam so
    // the repeat does not tick (see audio/make_sounds.py).
    readonly property var loops: ["thrust", "saucer_large", "saucer_small"]

    // name -> array of SoundEffect, and the next voice to use.
    //
    // `ready` is set explicitly rather than bound to the pool's contents.
    // Bindings do not fire on in-place mutation of a `var` object: the first
    // version of this file registered voices with `pool[name] = ...` inside
    // Component.onCompleted and left `ready` bound to
    // `Object.keys(pool).length > 0`, which had already been evaluated against
    // an empty object and was never invalidated. `ready` stayed false, so
    // Sound.qml's `available` stayed false, so every play() was a no-op and
    // the whole game ran silent with nothing in any log to say why. The pool
    // is now assembled in a local and assigned once.
    property var pool: ({})
    property var cursor: ({})

    property bool ready: false

    Component {
        id: effectComponent
        SoundEffect {
            volume: bank.muted ? 0 : bank.masterVolume
        }
    }

    function makeVoices(name, count, looping) {
        var voices = []
        for (var i = 0; i < count; i++) {
            var fx = effectComponent.createObject(bank, {
                "source": Qt.resolvedUrl("../audio/" + name + ".wav"),
                "loops": looping ? SoundEffect.Infinite : 1
            })
            if (fx)
                voices.push(fx)
        }
        return voices
    }

    function play(name) {
        var voices = bank.pool[name]
        if (!voices || bank.muted)
            return
        var i = bank.cursor[name] % voices.length
        bank.cursor[name] = i + 1
        voices[i].play()
    }

    function startLoop(name) {
        var voices = bank.pool[name]
        if (!voices || bank.muted)
            return
        if (!voices[0].playing)
            voices[0].play()
    }

    function stopLoop(name) {
        var voices = bank.pool[name]
        if (!voices)
            return
        voices[0].stop()
    }

    function stopAll() {
        for (var name in bank.pool)
            for (var i = 0; i < bank.pool[name].length; i++)
                bank.pool[name][i].stop()
    }

    Component.onCompleted: {
        var pool = {}
        var cursor = {}

        for (var i = 0; i < bank.oneShots.length; i++) {
            var voices = makeVoices(bank.oneShots[i], bank.voicesPer, false)
            if (voices.length > 0) {
                pool[bank.oneShots[i]] = voices
                cursor[bank.oneShots[i]] = 0
            }
        }
        for (var j = 0; j < bank.loops.length; j++) {
            var held = makeVoices(bank.loops[j], 1, true)
            if (held.length > 0) {
                pool[bank.loops[j]] = held
                cursor[bank.loops[j]] = 0
            }
        }

        // One assignment each, so the change actually propagates.
        bank.pool = pool
        bank.cursor = cursor
        bank.ready = Object.keys(pool).length > 0
    }
}
