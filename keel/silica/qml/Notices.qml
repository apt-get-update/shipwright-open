// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Notices singleton: Notices.show(text, duration, anchor, horizontalOffset,
// verticalOffset), every argument after the text optional (Silica public
// documentation); implementation clean-room. As in Silica one notice is
// current at a time: a new one takes its place at once, and it goes 100 ms
// after its duration, or when it is tapped (NoticeItem calls
// _dismissCurrent()). The ApplicationWindow draws `_currentNotice` and
// cross-fades from one to the next. It registers itself as `_window`;
// without one (no window yet) the text goes to the log.
//
// Notice is created by URL, not by type: Notice uses this singleton, and a
// type reference back would make the module's types depend on each other in
// a cycle.
pragma Singleton
import QtQuick

QtObject {
    id: notices

    property Item _window: null
    // The Notice on screen; `empty` when there is none.
    property QtObject _currentNotice: _none
    signal currentNoticeChanged()
    on_CurrentNoticeChanged: currentNoticeChanged()

    readonly property QtObject _none: QtObject {
        readonly property bool empty: true
        readonly property string text: ""
        readonly property int duration: 0
        readonly property int anchor: 0
        readonly property real horizontalOffset: 0
        readonly property real verticalOffset: 0
    }

    property Component _noticeComponent: Qt.createComponent(Qt.resolvedUrl("Notice.qml"))
    property Timer _timer: Timer {
        onTriggered: notices._dismissCurrent()
    }

    // Untyped parameters: callers leave out the last ones.
    function show(text, duration, anchor, horizontalOffset, verticalOffset) {
        var properties = { "text": text === undefined || text === null ? "" : String(text) }
        if (duration !== undefined)
            properties.duration = duration
        if (anchor !== undefined)
            properties.anchor = anchor
        if (horizontalOffset !== undefined)
            properties.horizontalOffset = horizontalOffset
        if (verticalOffset !== undefined)
            properties.verticalOffset = verticalOffset
        // No parent: it lives as long as something shows it, the item that
        // fades out included.
        var notice = _noticeComponent.createObject(null, properties)
        _show(notice)
        return notice
    }

    // A notice shown again while it is current starts its time again.
    function _show(notice: QtObject): void {
        if (!notice)
            return
        if (!_window) {
            console.info("Notice: " + notice.text)
            return
        }
        _currentNotice = notice
        _timer.interval = Math.max(0, notice.duration) + 100
        _timer.restart()
    }

    function _dismiss(notice: QtObject): void {
        if (notice && notice === _currentNotice)
            _dismissCurrent()
    }

    function _dismissCurrent(): void {
        _timer.stop()
        _currentNotice = _none
    }
}
