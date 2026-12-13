import QtQuick
import QtQuick.Window
import QtQuick.Shapes
import QtQml

// Caelestia login transition.
// Stays black (click-through overlay on every screen) until the shell is ready, then reveals the desktop
// with a "zoom in" iris that opens from the centre while the black fades away. Exits by itself.
// "Ready" = the sentinel file written by wait-ready.sh (see ~/.config/caelestia-boot/fade.conf).
QtObject {
    id: app

    readonly property int minHoldMs: 1500       // never reveal earlier than this
    readonly property int maxWaitMs: 35000      // reveal anyway after this long (safety)
    readonly property int revealMs: 1800        // length of the zoom/fade reveal
    readonly property string readyUrl: "file://@READY@"

    property real iris: 0.0        // 0 = closed (all black) .. 1 = fully open
    property real level: 1.0       // overlay opacity
    property bool holdDone: false
    property bool shellReady: false
    property bool revealing: false

    function tryReveal() {
        if (revealing || !holdDone || !shellReady) return
        revealing = true
        revealAnim.start()
    }

    property var minHold: Timer {
        interval: app.minHoldMs; running: true
        onTriggered: { app.holdDone = true; app.tryReveal() }
    }
    property var poll: Timer {
        interval: 150; running: !app.shellReady; repeat: true
        onTriggered: {
            var x = new XMLHttpRequest()
            x.onreadystatechange = function() {
                if (x.readyState === XMLHttpRequest.DONE && x.responseText.length > 0) {
                    app.shellReady = true
                    app.tryReveal()
                }
            }
            x.open("GET", app.readyUrl)
            x.send()
        }
    }
    property var maxWait: Timer {
        interval: app.maxWaitMs; running: true
        onTriggered: { app.holdDone = true; app.shellReady = true; app.tryReveal() }
    }

    property var revealAnim: ParallelAnimation {
        NumberAnimation { target: app; property: "iris"; to: 1.0; duration: app.revealMs; easing.type: Easing.OutCubic }
        SequentialAnimation {
            PauseAnimation { duration: app.revealMs * 0.35 }
            NumberAnimation { target: app; property: "level"; to: 0.0; duration: app.revealMs * 0.65; easing.type: Easing.InOutSine }
        }
        onFinished: Qt.quit()
    }

    property var overlays: Instantiator {
        model: Qt.application.screens
        delegate: Window {
            id: win
            screen: modelData
            visible: true
            visibility: Window.FullScreen
            color: "transparent"
            flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowTransparentForInput

            Item {
                anchors.fill: parent
                opacity: app.level
                Rectangle {            // solid black while closed (no pinhole at the centre)
                    anchors.fill: parent
                    color: "#000000"
                    visible: app.iris <= 0
                }
                Shape {
                    anchors.fill: parent
                    visible: app.iris > 0
                    ShapePath {
                        strokeColor: "transparent"
                        fillGradient: RadialGradient {
                            centerX: win.width / 2
                            centerY: win.height / 2
                            centerRadius: 2 + app.iris * Math.sqrt(win.width * win.width + win.height * win.height) * 0.95
                            focalX: centerX
                            focalY: centerY
                            GradientStop { position: 0.0;  color: "#00000000" }
                            GradientStop { position: 0.55; color: "#00000000" }
                            GradientStop { position: 1.0;  color: "#ff000000" }
                        }
                        startX: 0; startY: 0
                        PathLine { x: win.width; y: 0 }
                        PathLine { x: win.width; y: win.height }
                        PathLine { x: 0; y: win.height }
                        PathLine { x: 0; y: 0 }
                    }
                }
            }
        }
    }
}
