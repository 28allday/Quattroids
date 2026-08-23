import QtQuick

// The attract screen: name, controls, the prompt, and the table.
//
// The rocks behind it are the live game field -- the title state runs the
// asteroid update and nothing else, so what drifts behind the name is the same
// code that will try to kill you a moment later.
Item {
    id: root

    required property var game

    readonly property real u: root.game.zoom

    Text {

        textFormat: Text.PlainText
        id: title
        width: parent.width
        y: parent.height * 0.18
        horizontalAlignment: Text.AlignHCenter
        text: "QUATTROIDS"
        color: root.game.palette.bright
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontLarge
        font.letterSpacing: root.game.fontLarge * 0.18
    }

    // Two faint rules boxing the name in. Wireframe furniture, matching the
    // way everything else on screen is drawn from lines.
    Repeater {
        model: [title.y - 10 * root.u, title.y + title.height + 10 * root.u]
        Rectangle {
            x: parent.width * 0.2
            y: Math.round(modelData)
            width: parent.width * 0.6
            height: Math.max(1, Math.round(root.u))
            color: root.game.palette.asteroid
            opacity: 0.2
        }
    }

    Text {

        textFormat: Text.PlainText
        width: parent.width
        y: parent.height * 0.42
        horizontalAlignment: Text.AlignHCenter
        text: "ARROWS / WASD: MOVE    SPACE: FIRE    SHIFT: HYPERSPACE    M: "
              + (root.game.soundEnabled ? "MUTE" : "UNMUTE")
        color: root.game.palette.hud
        opacity: 0.4
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontSmall
    }

    Text {

        textFormat: Text.PlainText
        width: parent.width
        y: parent.height * 0.54
        horizontalAlignment: Text.AlignHCenter
        text: "PRESS ENTER TO START"
        color: root.game.palette.bright
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontMedium
        // Pulse driven off the game clock rather than a NumberAnimation, so
        // every blinking thing in the game keeps the same phase.
        opacity: root.visible ? 0.5 + Math.sin(root.game.clock * 3) * 0.3 : 0
    }

    Text {

        textFormat: Text.PlainText
        width: parent.width
        y: parent.height * 0.68
        horizontalAlignment: Text.AlignHCenter
        visible: root.game.scores.length > 0
        text: "HIGH SCORES"
        color: root.game.palette.bright
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontMedium
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.68 + root.game.fontMedium * 1.8
        width: parent.width * 0.4
        spacing: Math.round(3 * root.u)

        Repeater {
            model: root.game.scores

            Item {
                width: parent.width
                height: rank.height

                Text {

                    textFormat: Text.PlainText
                    id: rank
                    text: (index + 1 < 10 ? " " : "") + (index + 1) + ". "
                          + modelData.initials
                    color: index === 0 ? root.game.palette.bright
                                       : root.game.palette.hud
                    opacity: index === 0 ? 1.0 : 0.8
                    font.family: root.game.fontFamily
                    font.pixelSize: root.game.fontSmall
                }

                Text {

                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    text: modelData.score
                    color: rank.color
                    opacity: rank.opacity
                    font.family: root.game.fontFamily
                    font.pixelSize: root.game.fontSmall
                }
            }
        }
    }
}
