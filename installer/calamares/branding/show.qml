// Sayanox OS Calamares install slideshow (Phase 3).
// Presentation API: slides advance via nextSlide()/previousSlide().
// Images are resolved relative to this branding directory.

import QtQuick 2.15
import Presentation 1.0

Presentation {
    id: presentation
    anchors.fill: parent

    function nextSlide() { slideShow.nextSlide() }
    function previousSlide() { slideShow.previousSlide() }
    function onActivate() { }
    function onLeave() { }

    SlideShow {
        id: slideShow
        anchors.fill: parent

        Slide {
            anchors.fill: parent
            Image {
                anchors.fill: parent
                source: "welcome.png"
                fillMode: Image.PreserveAspectCrop
            }
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -40
                width: parent.width * 0.85
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Welcome to Sayanox OS"
                font.pointSize: 28
                font.bold: true
                color: "white"
            }
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 16
                width: parent.width * 0.85
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "A Linux-based operating system where the Sayanox programming language is a first-class citizen."
                font.pointSize: 14
                color: "white"
            }
        }

        Slide {
            anchors.fill: parent
            Rectangle {
                anchors.fill: parent
                color: "#1E2A38"
            }
            Image {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -90
                width: 160
                height: 160
                source: "logo.svg"
                fillMode: Image.PreserveAspectFit
            }
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 30
                width: parent.width * 0.85
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Language-first userspace"
                font.pointSize: 22
                font.bold: true
                color: "white"
            }
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 80
                width: parent.width * 0.85
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "System tools are written in Sayanox (.sa): sx fetch, sx doctor, sx install, sx backup..."
                font.pointSize: 13
                color: "#B8C4D4"
            }
        }

        Slide {
            anchors.fill: parent
            Rectangle {
                anchors.fill: parent
                color: "#1E2A38"
            }
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -40
                width: parent.width * 0.85
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Debian base, .deb packages"
                font.pointSize: 22
                font.bold: true
                color: "white"
            }
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 16
                width: parent.width * 0.85
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Minimal Debian 13 trixie + KDE Plasma 6. ID_LIKE=debian keeps every .deb repository working."
                font.pointSize: 13
                color: "#B8C4D4"
            }
        }
    }
}
