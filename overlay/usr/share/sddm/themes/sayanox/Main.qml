// Sayanox OS SDDM theme (Phase 1: branding)
// Minimal login screen: gradient background in the Sayanox boot colors
// (same #1E2A38 -> #2E3B4E palette as the Plymouth splash), username
// pre-filled with the live user, password field, Log In button.
// Uses the classic SDDM greeter API (sddm.login) so it works with the
// sddm package from Debian trixie without extra QML modules.

import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

Rectangle {
    id: root
    gradient: Gradient {
        GradientStop { position: 0.0; color: "#1E2A38" }
        GradientStop { position: 1.0; color: "#2E3B4E" }
    }

    function doLogin() {
        var sessionIndex = 0;
        try {
            if (typeof sessionModel !== "undefined" && sessionModel.lastIndex !== undefined)
                sessionIndex = sessionModel.lastIndex;
            sddm.login(usernameField.text, passwordField.text, sessionIndex);
        } catch (e) {
            console.log("Sayanox SDDM theme: login unavailable: " + e);
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: 340
        spacing: 14

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: "Sayanox OS"
            color: "#FFFFFF"
            font.pixelSize: 34
            font.bold: true
        }

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: "Live session"
            color: "#B8C4D4"
            font.pixelSize: 14
        }

        TextField {
            id: usernameField
            Layout.fillWidth: true
            text: "sayanox"
            placeholderText: "Username"
            color: "#FFFFFF"
            Keys.onReturnPressed: passwordField.forceActiveFocus()
            Keys.onEnterPressed: passwordField.forceActiveFocus()
        }

        TextField {
            id: passwordField
            Layout.fillWidth: true
            echoMode: TextInput.Password
            placeholderText: "Password"
            color: "#FFFFFF"
            onAccepted: root.doLogin()
            Component.onCompleted: forceActiveFocus()
            Keys.onEnterPressed: root.doLogin()
        }

        Button {
            Layout.fillWidth: true
            text: "Log In"
            onClicked: root.doLogin()
        }

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: "Live user: sayanox  /  password: sayanox"
            color: "#8A99AD"
            font.pixelSize: 12
        }
    }
}
