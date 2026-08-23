import QtQuick

// Game over, revealed in three beats.
//
// The staging is the original's and is worth keeping: half a second of nothing
// while the wreck is still tumbling, then the words, then the score, then the
// prompt. Showing all three at once lands on top of your own explosion and
// reads as the game closing the window on you.
Item {
    id: root

    required property var game

    Text {

        textFormat: Text.PlainText
        id: banner
        width: parent.width
        y: parent.height * 0.35
        horizontalAlignment: Text.AlignHCenter
        visible: root.game.gameOverTimer > 0.5
        text: "GAME OVER"
        color: root.game.palette.bright
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontLarge
        font.letterSpacing: root.game.fontLarge * 0.12
        opacity: root.visible ? 0.7 + Math.sin(root.game.clock * 3) * 0.3 : 0
    }

    Text {

        textFormat: Text.PlainText
        id: finalScore
        width: parent.width
        y: banner.y + banner.height + root.game.fontMedium * 0.6
        horizontalAlignment: Text.AlignHCenter
        visible: root.game.gameOverTimer > 1.5
        text: "SCORE: " + ("00000" + root.game.score).slice(-6)
        color: root.game.palette.hud
        opacity: 0.7
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontMedium
    }

    Text {

        textFormat: Text.PlainText
        width: parent.width
        y: finalScore.y + finalScore.height + root.game.fontMedium * 1.4
        horizontalAlignment: Text.AlignHCenter
        visible: root.game.gameOverTimer > 2.5
        text: root.game.qualifies(root.game.score) ? "PRESS ENTER — NEW HIGH SCORE"
                                                   : "PRESS ENTER"
        color: root.game.palette.bright
        font.family: root.game.fontFamily
        font.pixelSize: root.game.fontSmall
        opacity: root.visible ? 0.5 + Math.sin(root.game.clock * 3) * 0.3 : 0
    }
}
