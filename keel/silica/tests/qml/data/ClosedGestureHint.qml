// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// GestureHintAnimation with a target of its own, for tst_closed_gesturehint.
import QtQuick 2.6
import Sailfish.Silica.private 1.0

Item {
    property Item moved
    property alias running: hint.running

    GestureHintAnimation {
        id: hint
        target: moved
        property: "y"
        amplitude: 30
        running: true
    }
}
