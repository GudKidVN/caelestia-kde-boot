import QtQuick

// Plain black splash: no logo, no spinner. ksplashqml sets `stage` as login progresses.
Rectangle {
    id: root
    color: "#000000"
    property int stage
}
