import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Window
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "game"

// Quattroids for omarchy-shell. Summoned through the shell host:
//   omarchy-shell shell toggle nosignal.quattroids
//
// This file is the cabinet, not the game. Everything that has to know about
// the shell lives here -- the window, keyboard focus, the theme colours and
// the high score table on disk -- and game/Game.qml stays pure QtQuick so it
// can be run and tuned in a plain QML window without restarting the shell.
//
// `keepLoaded: true` in manifest.json matters: without it the host's Loader
// destroys this instance on hide, so closing the panel mid-wave would drop the
// game rather than pause it. Hidden, the scene stops rendering and
// FrameAnimation stops with it -- which is exactly the pause you want.
Item {
    id: root

    property bool opened: false

    readonly property string selfId: "nosignal.quattroids"

    // Injected by the shell host after the Loader resolves. Used to keep the
    // host's open-flag honest on close(), and to self-restore if the host's
    // panel Instantiator rebuild destroys a visibly-open instance.
    property var shell: null
    onShellChanged: {
        if (!root.opened && root.shell && root.shell.openPanelIds
                && root.shell.openPanelIds[root.selfId] === true)
            root.open("{}")
    }

    // ---------------------------------------------------------------- theme

    // Unlike Quattro GP -- a fixed-palette 1982 cabinet -- this one follows the
    // desktop. The shell's Color singleton supplies the palette live, so a
    // theme switch recolours the game mid-wave with no restart.
    //
    // The mapping keeps the original's intent: rocks in the accent (which
    // Color derives from the theme's color4), saucers in the urgent red, and
    // everything the player owns in the foreground.
    //
    // Forced opaque. Omarchy themes routinely give the shell surfaces an alpha
    // -- a see-through menu is the point -- but a play field you can read the
    // desktop through is unplayable, and the first build of this cabinet was
    // exactly that: rocks drifting over a file manager.
    function opaque(c) { return Qt.rgba(c.r, c.g, c.b, 1.0) }

    property color background: root.opaque(Commons.Color.menu.background)
    // The accent, not `Commons.Color.menu.border`. The menu border is a low-contrast
    // colour meant to separate a popup from the desktop by a hair; at two
    // pixels around a dark play field it is invisible in practice. The accent
    // is the same colour the asteroids are drawn in and the same one Hyprland
    // outlines the focused window with, so the cabinet reads as a thing with
    // an edge.
    property color border: root.opaque(Commons.Color.accent)
    // Two pixels of accent, all four sides, whatever the theme says.
    //
    // NOT `Border.surfaceSpec("menu", ...)`, which is what this used first.
    // That helper reads the theme's own menu border and treats the colour and
    // width passed to it as *fallbacks* for when the theme is silent -- so on
    // any theme that defines a menu border, both were ignored, and the cabinet
    // came out edged in a low-contrast hairline that could not be seen against
    // a dark play field. `Border.flat` states the edge outright.
    property var borderSpec: Border.flat(root.border, root.frameWidth)

    readonly property int cornerRadius: Style.cornerRadius

    // The cabinet's edge, in pixels. The surface has to be this much bigger
    // than the play field on every side or the field simply covers the border:
    // a Rectangle draws its border *inside* its own bounds, and a child filling
    // the same rect paints straight over it. The theme's corner radius is
    // added on top of that for the same reason it was before -- so a rounded
    // corner does not clip the field.
    readonly property int frameWidth: 2

    // ------------------------------------------------------- self-registration

    // `omarchy plugin enable` only writes the bar.layout entry for a
    // panel+bar-widget plugin, so the keybinding dies with the bar icon unless
    // the plugin claims its own plugins[] entry. Upstream fix is PR #6510;
    // until it lands, self-register on first open. Idempotent, jq-guarded.
    //
    // Harness: sh -c <script> plugin-selfref <id> -- $0 is the label, $1 the id.
    property bool selfRefEnsured: false
    readonly property string ensureSelfRefScript: [
        'umask 077',
        'id="$1"',
        'f="$HOME/.config/omarchy/shell.json"',
        '[ -f "$f" ] || exit 0',
        '[ -L "$f" ] && exit 0',
        'command -v jq >/dev/null 2>&1 || exit 0',
        'jq -e --arg id "$id" \'any(.plugins[]?; (.id // empty) == $id)\' "$f" >/dev/null && exit 0',
        'tmp="$f.selfref.$$"',
        'jq --arg id "$id" \'.plugins = ((.plugins // []) + [{id: $id}])\' "$f" > "$tmp" || {',
        '  rm -f "$tmp"; exit 1;',
        '}',
        '[ -s "$tmp" ] || { rm -f "$tmp"; exit 1; }',
        'chmod --reference="$f" "$tmp" 2>/dev/null || true',
        'mv "$tmp" "$f"'
    ].join("\n")

    function ensureSelfReference() {
        if (root.selfRefEnsured) return
        root.selfRefEnsured = true
        Quickshell.execDetached(["sh", "-c", root.ensureSelfRefScript,
                                 "plugin-selfref", root.selfId])
    }

    // ---------------------------------------------------------- persistence

    readonly property string stateDir:
        (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state"))
        + "/omarchy-quattroids"
    readonly property string statePath: root.stateDir + "/state.json"

    property var scores: []
    property bool soundEnabled: true
    property bool stateLoaded: false

    // Largest state.json the cabinet will read. Ten rows of three letters and
    // a number is a few hundred bytes; anything near this was not written by
    // the game and is treated as no scores yet.
    readonly property int stateCap: 65536

    function applyState(text) {
        try {
            if (text.length > root.stateCap) text = ""
            var o = JSON.parse(text)
            if (o && Array.isArray(o.scores)) {
                // Filter rather than trust: this file is hand-editable, and a
                // malformed row would otherwise reach the score table and
                // render as undefined.
                var clean = []
                for (var i = 0; i < o.scores.length; i++) {
                    var e = o.scores[i]
                    // Initials are typed as A-Z only, so the stored ones are
                    // held to the same alphabet; anything else was edited in.
                    if (e && typeof e.score === "number" && isFinite(e.score)
                            && typeof e.initials === "string")
                        clean.push({ initials: e.initials.toUpperCase()
                                                .replace(/[^A-Z]/g, "").substring(0, 3),
                                     score: Math.max(0, Math.floor(e.score)) })
                    if (clean.length >= 10) break
                }
                clean.sort(function (a, b) { return b.score - a.score })
                root.scores = clean.slice(0, 10)
            }
            if (o && typeof o.soundEnabled === "boolean")
                root.soundEnabled = o.soundEnabled
        } catch (e) {
            // A missing or corrupt file just means no scores yet.
        }
        root.stateLoaded = true
    }

    function saveState() {
        if (!root.stateLoaded) return
        stateFile.setText(JSON.stringify({
            scores: root.scores,
            soundEnabled: root.soundEnabled
        }, null, 2))
    }

    // Write-only: atomic replace on save. The read is NOT done here — FileView
    // has no size bound, and state.json is a user-writable file — so it goes
    // through the bounded helper below instead.
    FileView {
        id: stateFile
        path: root.statePath
        preload: false
        atomicWrites: true
        printErrors: false
    }

    // Make the state dir, then read at most stateCap + 1 bytes of state.json
    // (one over, so an oversized file is detected rather than truncated into
    // something that might still parse). A missing file is an empty read.
    Process {
        id: stateLoader
        command: ["bash", "-c",
                  'mkdir -p -- "$1" && head -c "$3" -- "$2" 2>/dev/null; exit 0',
                  "quattroids-state", root.stateDir, root.statePath,
                  String(root.stateCap + 1)]
        stdout: StdioCollector {
            onStreamFinished: root.applyState(this.text)
        }
    }

    Component.onCompleted: stateLoader.running = true

    // ----------------------------------------------------------- open/close

    function open(payloadJson) {
        root.opened = true
        root.ensureSelfReference()
        Qt.callLater(function () { cabinet.focusGame() })
    }

    function close() {
        if (!root.opened) return
        root.opened = false
        if (root.shell && typeof root.shell.hide === "function")
            root.shell.hide(root.selfId)
    }

    function toggle() {
        if (root.opened) root.close(); else root.open("{}")
    }

    // -------------------------------------------------------------- window

    PanelWindow {
        id: panel
        visible: root.opened
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        WlrLayershell.namespace: "omarchy-quattroids"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive
                                                 : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        BorderSurface {
            id: surface
            anchors.centerIn: parent
            width: cabinet.width + 2 * root.frameWidth + root.cornerRadius
            height: cabinet.height + 2 * root.frameWidth + root.cornerRadius
            radius: root.cornerRadius
            color: root.background
            borderSpec: root.borderSpec
            clip: true

            // Swallow clicks so they don't fall through to the close-on-click
            // backdrop behind.
            MouseArea { anchors.fill: parent; onClicked: {} }

            Item {
                id: cabinet
                anchors.centerIn: parent

                // The largest 4:3 box that leaves the bar and the usual gaps
                // alone. No integer-scale dance here: the game is stroked
                // vectors, not a pixel grid, so it is drawn at whatever size
                // the cabinet ends up and stays sharp.
                readonly property real availW: panel.width - Style.gapsOut * 4
                readonly property real availH: panel.height - Style.bar.sizeHorizontal
                                               - Style.gapsOut * 4
                // Fraction of the available area the cabinet takes. It started
                // at 0.9, which swallowed the screen -- a full-screen game is
                // a game you have to close to get anything done, and this one
                // is meant to sit on the desktop beside your work. 0.55 is the
                // settled size: comfortably under half the desktop, still big
                // enough that a small asteroid is a target rather than a dot.
                readonly property real fraction: 0.55

                readonly property real boxW: Math.max(320, availW * fraction)
                readonly property real boxH: Math.max(240, availH * fraction)

                width: Math.round(Math.min(boxW, boxH * 4 / 3))
                height: Math.round(width * 3 / 4)

                function focusGame() { game.forceActiveFocus() }

                Game {
                    id: game
                    anchors.fill: parent

                    // Explicitly stopped while hidden rather than relying on a
                    // hidden window not producing frames. It does amount to
                    // the same thing today, but "the game pauses when you
                    // close it" is a promise the README makes, and it should
                    // not rest on Qt's render loop happening to stall.
                    autoRun: root.opened

                    fontFamily: Style.fontFamily

                    colBackground: root.opaque(Commons.Color.background)
                    colForeground: Commons.Color.foreground
                    colAccent: Commons.Color.accent
                    colUrgent: Commons.Color.urgent
                    colMuted: Commons.Color.muted

                    scores: root.scores
                    soundEnabled: root.soundEnabled

                    onScoresUpdated: function (list) {
                        root.scores = list
                        root.saveState()
                    }
                    onSoundToggleRequested: {
                        root.soundEnabled = !root.soundEnabled
                        root.saveState()
                    }
                    onQuitRequested: root.close()
                }
            }
        }
    }
}
