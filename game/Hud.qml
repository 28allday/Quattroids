import QtQuick

// Score, best, and the wave counter.
//
// Text is QML rather than canvas drawing: the field is stroked through a
// scaled 2D context, and glyphs pushed through that same scale come out soft.
// These are laid out in field units multiplied by the zoom, so they sit
// exactly where the canvas would have put them while being rendered at the
// cabinet's real resolution.
//
// The lives indicator is NOT here -- it is the ship's own outline, so it is
// drawn on the canvas by Ship.js.
Item {
    id: root

    required property var game

    readonly property real u: root.game.zoom   // one field unit, in pixels

    Text {

        textFormat: Text.PlainText
        x: Math.round(16 * root.u)
        y: Math.round(14 * root.u)
        text: ("00000" + root.game.score).slice(-6)
        color: root.game.palette.hud
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontMedium
    }

    Text {

        textFormat: Text.PlainText
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(16 * root.u)
        visible: root.game.highScore > 0
        text: ("00000" + root.game.highScore).slice(-6)
        color: root.game.palette.dim
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontSmall
    }

    // Wave number, opposite the score, so the difficulty ramp is visible
    // rather than merely felt.
    Text {
        textFormat: Text.PlainText
        x: parent.width - width - Math.round(16 * root.u)
        y: Math.round(16 * root.u)
        text: "WAVE " + root.game.wave
        color: root.game.palette.dim
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontSmall
    }
}
