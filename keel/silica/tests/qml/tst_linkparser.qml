// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// LinkParser (Sailfish.Silica.private), as in Silica: setting `text` shows
// the escaped text at once, then the links once an asynchronous parse ends
// (`parsing` meanwhile); a `shortenUrl` change alone does not parse again;
// each property has its own change signal. LinkedLabel still shows links.
import QtQuick 2.0
import QtTest 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private

Item {
    id: root
    width: 540
    height: 960

    Component {
        id: parserComponent
        Private.LinkParser { }
    }

    LinkedLabel {
        id: label
        width: 500
        plainText: "Go to https://example.org/x <b>now</b>"
    }

    SignalSpy { id: textSpy; signalName: "textChanged" }
    SignalSpy { id: linkedSpy; signalName: "linkedTextChanged" }
    SignalSpy { id: shortenSpy; signalName: "shortenUrlChanged" }
    SignalSpy { id: parsingSpy; signalName: "parsingChanged" }

    TestCase {
        name: "LinkParser"
        when: windowShown

        function spyOn(p) {
            var spies = [textSpy, linkedSpy, shortenSpy, parsingSpy]
            for (var i = 0; i < spies.length; ++i) {
                spies[i].target = p
                spies[i].clear()
            }
        }

        function test_escaped_text_first_then_links() {
            var p = createTemporaryObject(parserComponent, root)
            compare(p.parsing, false)
            spyOn(p)
            p.text = "see https://example.org & <b>"
            compare(textSpy.count, 1)
            compare(p.linkedText, "see https://example.org &amp; &lt;b&gt;", "escaped, no link yet")
            compare(p.parsing, true)
            compare(parsingSpy.count, 1)
            tryCompare(p, "parsing", false)
            compare(parsingSpy.count, 2)
            verify(p.linkedText.indexOf('<a href="https://example.org">') >= 0, p.linkedText)
            verify(p.linkedText.indexOf("&lt;b&gt;") >= 0, p.linkedText)
            compare(linkedSpy.count, 2)
            compare(shortenSpy.count, 0)
        }

        function test_shorten_url_alone_does_not_parse() {
            var p = createTemporaryObject(parserComponent, root)
            p.text = "https://example.org/a/very/long/path/to/something"
            tryCompare(p, "parsing", false)
            var before = p.linkedText
            spyOn(p)
            p.shortenUrl = true
            compare(shortenSpy.count, 1)
            compare(p.parsing, false)
            wait(50)
            compare(linkedSpy.count, 0)
            compare(textSpy.count, 0)
            compare(p.linkedText, before, "not parsed again")
            // The next text change parses with it.
            p.text = "https://example.org/a/very/long/path/to/something "
            tryCompare(p, "parsing", false)
            verify(p.linkedText.indexOf(">example.org/a/very/long/pat…</a>") >= 0, p.linkedText)
        }

        function test_empty_text() {
            var p = createTemporaryObject(parserComponent, root)
            p.text = "https://example.org"
            spyOn(p)
            p.text = ""
            compare(p.linkedText, "")
            compare(p.parsing, false)
            compare(parsingSpy.count, 1)
            wait(50)
            compare(p.linkedText, "", "the earlier parse was dropped")
        }

        function test_latest_text_wins() {
            var p = createTemporaryObject(parserComponent, root)
            p.text = "https://one.example.org"
            p.text = "https://two.example.org"
            tryCompare(p, "parsing", false)
            wait(50)
            verify(p.linkedText.indexOf("two.example.org") >= 0, p.linkedText)
            verify(p.linkedText.indexOf("one.example.org") < 0, p.linkedText)
        }

        // A burst (list delegates in a flick) shares the parse thread: every
        // parser still ends with the links of its own latest text.
        function test_burst_of_parsers() {
            var parsers = []
            for (var i = 0; i < 40; ++i) {
                var p = createTemporaryObject(parserComponent, root)
                for (var n = 0; n < 5; ++n)
                    p.text = "item " + i + " https://n" + n + ".example.org/" + i
                parsers.push(p)
            }
            for (var j = 0; j < parsers.length; ++j) {
                tryCompare(parsers[j], "parsing", false)
                verify(parsers[j].linkedText.indexOf('<a href="https://n4.example.org/' + j + '">') >= 0,
                       parsers[j].linkedText)
                verify(parsers[j].linkedText.indexOf("n3.example.org") < 0, parsers[j].linkedText)
            }
        }

        // A parser destroyed mid-parse gets no late result, and the shared
        // worker keeps serving the others.
        function test_destroyed_while_parsing() {
            var long = ""
            for (var i = 0; i < 2000; ++i)
                long += "word https://example.org/" + i + " "
            var gone = parserComponent.createObject(root)
            gone.text = long
            compare(gone.parsing, true)
            gone.destroy()
            wait(0)
            var p = createTemporaryObject(parserComponent, root)
            p.text = "after https://after.example.org"
            tryCompare(p, "parsing", false)
            verify(p.linkedText.indexOf('<a href="https://after.example.org">') >= 0, p.linkedText)
        }

        function test_linked_label_shows_links() {
            tryVerify(function() { return label.text.indexOf('<a href="https://example.org/x">') >= 0 },
                      2000, label.text)
            verify(label.text.indexOf("&lt;b&gt;") >= 0, label.text)
            label.plainText = "mail a.b@example.com"
            tryVerify(function() { return label.text.indexOf('<a href="mailto:a.b@example.com">') >= 0 },
                      2000, label.text)
        }
    }
}
