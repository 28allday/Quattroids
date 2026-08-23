import QtQuick

// Three letters and Enter -- the arcade's own ceremony, kept intact.
//
// Type them or nudge them: a letter key sets the current box and advances, the
// up/down arrows walk the alphabet, left/right choose a box. The blinking box
// is the one you are editing.
Item {
    id: root

    required property var game

    readonly property real u: root.game.zoom
    readonly property real boxW: Math.floor(width * 0.06)
    readonly property real boxH: Math.floor(boxW * 1.3)
    readonly property real gap: Math.floor(boxW * 0.4)

    Text {

        textFormat: Text.PlainText
        id: banner
        width: parent.width
        y: parent.height * 0.25
        horizontalAlignment: Text.AlignHCenter
        text: "NEW HIGH SCORE"
        color: root.game.palette.bright
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontLarge
        opacity: root.visible ? 0.7 + Math.sin(root.game.clock * 4) * 0.3 : 0
    }

    Text {

        textFormat: Text.PlainText
        id: value
        width: parent.width
        y: banner.y + banner.height + 16 * root.u
        horizontalAlignment: Text.AlignHCenter
        text: root.game.score
        color: root.game.palette.hud
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontMedium
    }

    Row {
        id: boxes
        anchors.horizontalCenter: parent.horizontalCenter
        y: value.y + value.height + 32 * root.u
        spacing: root.gap

        Repeater {
            model: 3

            Item {
                width: root.boxW
                height: root.boxH

                readonly property bool selected: index === root.game.entryPosition
                // Half-second blink on the active box. Slower than the ship's
                // spawn blink on purpose: this one is an invitation, not a
                // warning.
                readonly property bool blinkOn:
                    Math.floor(root.game.entryBlink * 3) % 2 === 0

                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: parent.selected ? Math.max(2, Math.round(3 * root.u))
                                                  : Math.max(1, Math.round(2 * root.u))
                    border.color: parent.selected
                                  ? (parent.blinkOn ? root.game.palette.bright
                                                    : root.game.palette.dim)
                                  : root.game.palette.dim
                }

                // Up/down carets, so the arrow keys are discoverable without
                // reading the hint line.
                Repeater {
                    model: parent.selected ? 2 : 0
                    Canvas {
                        width: 14 * root.u
                        height: 10 * root.u
                        x: (root.boxW - width) / 2
                        y: index === 0 ? -height - 4 * root.u
                                       : root.boxH + 4 * root.u
                        opacity: 0.5
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.reset()
                            ctx.fillStyle = root.game.palette.bright
                            ctx.beginPath()
                            if (index === 0) {
                                ctx.moveTo(0, height); ctx.lineTo(width, height)
                                ctx.lineTo(width / 2, 0)
                            } else {
                                ctx.moveTo(0, 0); ctx.lineTo(width, 0)
                                ctx.lineTo(width / 2, height)
                            }
                            ctx.closePath()
                            ctx.fill()
                        }
                    }
                }

                Text {

                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: root.game.entryLetters[index]
                    color: root.game.palette.hud
                    font.family: root.game.fontFamily
                    font.pixelSize: root.game.fontLarge
                }
            }
        }
    }

    Text {

        textFormat: Text.PlainText
        width: parent.width
        y: boxes.y + boxes.height + 32 * root.u
        horizontalAlignment: Text.AlignHCenter
        text: "TYPE LETTERS / ARROWS / ENTER TO CONFIRM"
        color: root.game.palette.dim
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontSmall
    }
}
