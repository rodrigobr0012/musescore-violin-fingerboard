// A button in the colours of the program, with a text or an icon from its icon font.
import QtQuick

Rectangle {
    id: btn
    property string label: ""
    property int icon: 0            // code in the icon font; the label is then only read aloud
    property bool on: false
    signal clicked
    width: icon ? 32 : t.implicitWidth + 22; height: 32; radius: 4
    color: on ? ui.theme.accentColor : ui.theme.buttonColor
    opacity: area.containsMouse ? 0.8 : 1
    Accessible.role: Accessible.Button
    Accessible.name: label
    Text {
        id: t
        anchors.centerIn: parent
        color: ui.theme.fontPrimaryColor
        font: btn.icon ? Qt.font({ family: ui.theme.iconsFont.family, pixelSize: 16 }) : Qt.font({ family: Qt.application.font.family, pixelSize: 13 })
        text: btn.icon ? String.fromCharCode(btn.icon) : btn.label
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: btn.clicked() }
}
