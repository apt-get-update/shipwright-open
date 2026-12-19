// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// ProxyValidator: fixup does nothing (the wrapped validator's fixup is not
// called) and its setters do not emit QValidator::changed.
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0

Item {
    width: 540
    height: 960

    IntValidator { id: other; bottom: 0; top: 10 }
    ProxyValidator { id: proxy; validator: IntValidator { bottom: 0; top: 50 } }
    SignalSpy { id: changedSpy; target: proxy; signalName: "changed" }

    TextField {
        id: field
        validator: IntValidator { bottom: 0; top: 99; locale: "en" }
    }

    TestCase {
        name: "ProxyValidator"
        when: windowShown

        function test_fixup_is_noop() {
            field.text = ""
            field.forceActiveFocus()
            // A misplaced group separator: Invalid, relaxed to Intermediate
            // (not strict).
            keyClick(Qt.Key_1)
            keyClick(Qt.Key_Comma)
            keyClick(Qt.Key_0)
            compare(field.text, "1,0")
            verify(!field.acceptableInput)
            // Accepting runs the validator's fixup; IntValidator's would
            // make it "10".
            keyClick(Qt.Key_Return)
            compare(field.text, "1,0")
        }

        function test_setters_do_not_emit_changed() {
            changedSpy.clear()
            proxy.strictValidation = true
            proxy.strictValidation = false
            proxy.validator = other
            compare(changedSpy.count, 0)
        }
    }
}
