// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// ApplicationWindow. API from the Silica public documentation; implementation
// clean-room. It is an item (Silica's window item, Private.Window, which
// filters its children's mouse events for DragFilter), so it works as the
// root of the QQuickView that SailfishApp::createView() returns.
//
// On a phone, via Keel.Shell (direct mode, ADR-0016, or keel-shell,
// keel/shell/PROTOCOL.md):
//   * deviceOrientation follows Shell.orientation (degrees: 0 portrait,
//     90 landscape, 180 inverted portrait, 270 inverted landscape) and the UI
//     orientation is reported back with Shell.setContentOrientation().
//   * the cover is rendered into a second top-level window whose title is
//     "<KEEL_SHELL_COVER_TITLE>:<app name>" (default marker "keel:cover").
//     In direct mode Shell.prepareCoverWindow() tags it CATEGORY=cover
//     before it is first shown, so Lipstick takes it as the app's cover;
//     under keel-shell, keel-shell maps it to such a window. Cover.status
//     follows Shell.coverStatus.
//   * activate() calls Shell.activate().
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window 2.15 as QtWindow
import Keel 1.0
import Sailfish.Silica.private 1.0
import Sailfish.Silica.private 1.0 as Private // Window (QtQuick has one too)
import Sailfish.Silica 1.0 as KeelSilica // Silica's Screen (its rounded corners)
import Sailfish.Silica.Background 1.0 as Background

Private.Window {
    id: window

    // --- Public API ------------------------------------------------------------
    property var initialPage
    // As in Silica: its default cover until the app sets one; none for null,
    // undefined or "".
    property var cover: Qt.resolvedUrl("private/DefaultCover.qml")
    readonly property alias pageStack: stack
    default property alias _contentChildren: content.data
    readonly property alias contentItem: content

    property int allowedOrientations: Orientation.All
    // As in Silica: the dconf key default_allowed_orientations when it holds
    // 1...15, else Portrait | Landscape | LandscapeInverted below
    // Screen.Large and All from Large up (Config, plugin/cpp/private/misc.h).
    readonly property int defaultAllowedOrientations: Private.Config._keelDefaultAllowedOrientations(
                                                          KeelSilica.Screen ? KeelSilica.Screen.sizeCategory : 1)
    property int defaultPageCutoutMode: CutoutMode.AvoidLandscapeCutout
    // Allowed orientations of pages that do not set their own (older Sailfish
    // SDK app templates set this).
    property int _defaultPageOrientations: Orientation.Portrait
    // Writable so tests and apps without keel-shell can drive it.
    property int deviceOrientation: Shell.connected || Shell.direct ? _fromDegrees(Shell.orientation)
                                                                   : Orientation.Portrait
    readonly property int orientation: _effectiveOrientation
    readonly property real screenRotation: _degrees(_effectiveOrientation)
    property real bottomMargin: 0
    readonly property ApplicationBackground background: ApplicationBackground {
        // Silica's BSD rule (design/silica-spec/6-background-gpu.adoc,
        // section 9): no wallpaper of the app's own without an image, the
        // plain ImageWallpaper without a filter, else ThemeImageWallpaper.
        wallpaper: image.toString() === ""
                   ? undefined
                   : (filter === "" ? window._imageWallpaperComponent : window._themeWallpaperComponent)
        // On a phone the app's wallpaper is a window of its own under the
        // app window, as in Silica: ApplicationBackground makes it from
        // this component the first time the app sets an image. Off the
        // phone Keel draws it in the app window (appWallpaper below).
        _windowComponent: Shell.phone ? window._wallpaperWindowComponent : null
    }
    readonly property Component _imageWallpaperComponent: Component { Background.ImageWallpaper { } }
    readonly property Component _themeWallpaperComponent: Component { Background.ThemeImageWallpaper { } }
    // Silica's wallpaper window (its BSD ApplicationWindow.qml): a
    // WallpaperWindow, the square of its WallpaperLoader, shown while the
    // loader has an item or a replaced item. The first picture raises the
    // window, not faded inside it (Lipstick cross-fades from the ambience
    // to it), a new one cross-fades in over the old (animateOpacity()), and
    // when the picture goes the window is lowered (Lipstick fades back to
    // the ambience) and held for 1000 ms, so the fade keeps its source,
    // then hidden. No colour, flags, orientation or
    // Lipstick attributes of its own: Lipstick draws the app's colour and
    // material over it.
    readonly property Component _wallpaperWindowComponent: Component {
        Private.WallpaperWindow {
            id: wallpaperWindow
            objectName: "keelWallpaperWindow"

            // Keel's count of the window's raise() / lower() calls (for
            // tests: neither is visible off the phone).
            property int _keelRaised
            property int _keelLowered

            windowWidth: wallpaperLoader.width
            windowHeight: wallpaperLoader.height
            windowVisible: !!(wallpaperLoader.item || wallpaperLoader.replacedItem)

            Background.WallpaperLoader {
                id: wallpaperLoader
                objectName: "keelWallpaperLoader"

                readonly property bool _appWindowVisible: !!window.QtWindow.Window.window
                                                          && window.QtWindow.Window.window.visible

                properties: ({ "imageUrl": window.background.image, "wallpaperFilter": window.background.filter })
                asynchronous: _appWindowVisible
                transitionEnabled: _appWindowVisible
                wallpaper: window.background.wallpaper
                animating: opacityAnimationRunning || lowerAnimation.running

                onAnimate: {
                    if (!replacedItem) {
                        ++wallpaperWindow._keelRaised
                        wallpaperWindow.raise()
                    } else if (!item) {
                        ++wallpaperWindow._keelLowered
                        wallpaperWindow.lower()
                        lowerAnimation.restart()
                    } else {
                        animateOpacity()
                    }
                }
                onCompleteAnimation: {
                    completeOpacityAnimation()
                    lowerAnimation.complete()
                }

                PauseAnimation {
                    id: lowerAnimation
                    duration: 1000
                    running: false
                }
            }
        }
    }
    // The window's palette: a colour scheme set on it goes to Lipstick
    // (BACKGROUND_ATTRIBUTES).
    /*override*/ readonly property Palette palette: Palette { }
    // As in Silica the window is a control: the items in it take its
    // palette and its highlight (palette.h).
    property bool highlighted: false
    readonly property bool __keel_silica_style: true
    readonly property bool __keel_highlight_source: true

    // --- What Silica's BSD QML reads from the window ---------------------------
    // (names from that QML; Keel's implementation)
    property alias __silica_applicationwindow_instance: window
    // Label's default textFormat, as in Silica (Text.AutoText). Apps that
    // show untrusted text set Text.PlainText here or on the Label.
    property int _defaultLabelFormat: Text.AutoText
    // A locked-open pulley menu dims the window content.
    property bool _dimScreen
    readonly property bool _dimmingActive: _dimScreen || dimAnimation.running
    readonly property alias _touchBlockerItem: touchBlocker
    readonly property alias _rotatingItem: rotator
    readonly property alias _contentScale: contentScale
    readonly property alias indicatorParentItem: indicatorParent
    // While the page turns (DialogHeader hides its background then).
    readonly property alias _rotating: rotationAnimation.running
    // Lipstick draws the wallpaper behind the window (BACKGROUND_VISIBLE).
    property bool _backgroundVisible: true
    // Lipstick may expect a cover window (SAILFISH_HAVE_COVER).
    property bool _haveCoverHint: !!cover
    // The window's opaque part (BACKGROUND_RECT; the Wayland opaque region
    // when _opaque). Empty: none.
    property bool _opaque: false
    property rect _backgroundRect: Qt.rect(0, 0, 0, 0)
    // A background colour the app set itself (background.color otherwise
    // follows Theme._wallpaperOverlayColor, the compositor's tone over the
    // wallpaper: Keel's own drawing below has its own tone).
    readonly property bool _explicitBackgroundColor: window.background._colorExplicit && window.background.color.a > 0
    // As in Silica: transparent unless the app sets a background colour
    // (DialogHeader fills its band with it over the wallpaper).
    readonly property color _backgroundColor: window._explicitBackgroundColor ? window.background.color
                                                                           : Theme.rgba(Theme.overlayBackgroundColor, 0)
    property color dimmedRegionColor: palette.highlightDimmerColor
    // Faded out and in by Silica's page orientation transition. In direct
    // mode Lipstick fades the window (WINDOW_OPACITY); else the content does.
    property real _windowOpacity: 1.0
    // The cover is the app's primary Lipstick window (Silica's
    // _coverIsPrimaryWindow): CATEGORY=silica here, silica-cover on the cover.
    property bool _coverIsPrimaryWindow: false
    // The window is cut round where the screen's corners are (Silica's
    // RoundedWindowCorners; BSD ApplicationWindow: true).
    property bool _roundedCorners: true
    // The pages make room for the keyboard (Silica's BSD ApplicationWindow).
    property bool _resizeContent: true

    // The orientation a page allowing `allowed` takes on a device in
    // `device` orientation (default: the current device orientation; Silica's
    // PageStack.qml calls it with `allowed` only).
    function _selectOrientation(allowed: var, device: var): var {
        if (device === undefined)
            device = deviceOrientation
        if (device & allowed)
            return device
        var order = [Orientation.Portrait, Orientation.Landscape, Orientation.LandscapeInverted,
                     Orientation.PortraitInverted]
        for (var i = 0; i < order.length; ++i)
            if (order[i] & allowed)
                return order[i]
        return Orientation.Portrait
    }

    // Keel keeps these widely used Silica window properties available.
    readonly property bool applicationActive: Shell.connected || Shell.direct
                                              ? Shell.active : Qt.application.state === Qt.ApplicationActive
    property alias _coverWindow: coverWindowLoader.item
    readonly property Item _coverItem: _coverHolder.coverItem

    signal _activateRequested()

    function activate(): void {
        _activateRequested()
        if (Shell.connected || Shell.direct) {
            Shell.activate()
        } else if (QtWindow.Window.window) {
            QtWindow.Window.window.raise()
            QtWindow.Window.window.requestActivate()
        }
    }

    function deactivate(): void {
        if (QtWindow.Window.window)
            QtWindow.Window.window.showMinimized()
    }

    // Pages loaded from URLs are created here so that their context chain is
    // page file -> this file -> the file declaring the ApplicationWindow,
    // which is how Silica pages see `pageStack` and ids from main.qml.
    function _createComponent(url: var): var {
        return Qt.createComponent(url)
    }

    // --- Orientation -----------------------------------------------------------
    function _fromDegrees(d: var): var {
        switch (((d % 360) + 360) % 360) {
        case 90: return Orientation.Landscape
        case 180: return Orientation.PortraitInverted
        case 270: return Orientation.LandscapeInverted
        default: return Orientation.Portrait
        }
    }
    function _degrees(o: var): var {
        switch (o) {
        case Orientation.Landscape: return 90
        case Orientation.PortraitInverted: return 180
        case Orientation.LandscapeInverted: return 270
        default: return 0
        }
    }
    // Silica's Page chooses its own orientation (allowedOrientations, the
    // device orientation, _selectOrientation()); the window follows the
    // current page.
    readonly property int _effectiveOrientation: stack.currentPage ? stack.currentPage.orientation
                                                                   : _selectOrientation(allowedOrientations, deviceOrientation)
    on_EffectiveOrientationChanged: Shell.setContentOrientation(_degrees(_effectiveOrientation))

    // --- Background --------------------------------------------------------------
    // On a phone the window is translucent and Lipstick draws the blurred
    // ambience wallpaper behind it (Keel.Shell sets BACKGROUND_VISIBLE on the
    // window, as Silica's Qt 5 window does), or the app's own wallpaper
    // window (background.image, _wallpaperWindowComponent above), with the
    // app's background.color and material over it (BACKGROUND_ATTRIBUTES):
    // the window itself draws nothing of them, as in Silica. Without a
    // compositor that does (desktop, offscreen screenshots) Keel draws what
    // Lipstick would:
    // the ambience wallpaper (Keel's "Harbour" ambiences by default) cropped
    // to the window, blurred (image://keelambience), toned towards the
    // ambience and overlaid with the fine glass dither of Sailfish OS 4/5.
    // Tone and blur were fitted to published Sailfish screenshots
    // (keel/silica/tests/screenshots/reference/SOURCES.md).
    Item {
        id: defaultBackground
        anchors.fill: parent
        visible: !Shell.phone
        readonly property bool light: Theme.colorScheme === Theme.DarkOnLight
        readonly property color color: window._explicitBackgroundColor ? window.background.color
                                                                     : (light ? "#e9eff2" : "#060b12")
        // The app's own wallpaper (background.image) is drawn by
        // background.wallpaper (appWallpaper below), the ambience's here.
        readonly property string wallpaper: window.background.wallpaper
                                            ? ""
                                            : (Theme._backgroundImage !== ""
                                               ? Theme._backgroundImage
                                               : "qrc:/qt/qml/Sailfish/Silica/ambience/harbour-"
                                                 + (light ? "light" : "dark") + ".jpg")

        Rectangle {
            anchors.fill: parent
            color: defaultBackground.color
        }
        Image {
            id: wallpaperImage
            objectName: "keelAmbienceWallpaper"
            anchors.fill: parent
            visible: !window._explicitBackgroundColor && status === Image.Ready
            smooth: true
            cache: true
            // A new size re-crops and re-blurs: only whole pixels count.
            source: !Shell.phone && defaultBackground.wallpaper !== "" && width > 0 && height > 0
                    ? "image://keelambience/" + encodeURIComponent(defaultBackground.wallpaper)
                      + "?w=" + Math.round(width) + "&h=" + Math.round(height)
                    : ""
            // Another ambience's wallpaper cross-fades in, as Silica's
            // wallpaper window does: the one before fades out above it.
            property url _shown
            onSourceChanged: {
                if (_shown.toString() !== "" && source.toString() !== "" && _shown !== source
                        && window.QtWindow.Window.window && window.QtWindow.Window.window.visible) {
                    previousWallpaper.source = _shown
                    previousWallpaper.opacity = 1
                    previousWallpaperFade.restart()
                }
                _shown = source
            }
        }
        Image {
            id: previousWallpaper
            anchors.fill: parent
            visible: opacity > 0 && status === Image.Ready && !window._explicitBackgroundColor
            opacity: 0
            smooth: true
            cache: true
            NumberAnimation on opacity {
                id: previousWallpaperFade
                running: false
                to: 0
                duration: 400
                easing.type: Easing.InOutQuad
                onFinished: previousWallpaper.source = ""
            }
        }
        // The compositor's tone: a dark ambience's wallpaper is dimmed to
        // about a third and tinted with the highlight dimmer; a light one is
        // washed towards white.
        Rectangle {
            anchors.fill: parent
            visible: wallpaperImage.visible || previousWallpaper.visible
            color: defaultBackground.light ? "white" : "black"
            opacity: defaultBackground.light ? 0.45 : 0.62
        }
        Rectangle {
            anchors.fill: parent
            visible: (wallpaperImage.visible || previousWallpaper.visible) && !defaultBackground.light
            color: Theme.highlightDimmerColor
            opacity: 0.12
        }
        Image {
            anchors.fill: parent
            visible: wallpaperImage.visible || previousWallpaper.visible
            source: "qrc:/qt/qml/Sailfish/Silica/ambience/glass-dither.png"
            fillMode: Image.Tile
            smooth: false
            opacity: defaultBackground.light ? 0.6 : 1.0
        }
        // Off the phone, the app's own wallpaper, as Silica's
        // WallpaperLoader fills its WallpaperWindow: the component
        // background.wallpaper names, given imageUrl and wallpaperFilter,
        // centred, covering, a new one cross-faded in (animateOpacity()).
        // Keel draws it in the app window: no window to raise or lower, so
        // a picture that goes fades out (animateOpacity() with only the
        // replaced item), held as long as Silica holds its window. On the
        // phone the wallpaper window above draws it, never this one.
        Background.WallpaperLoader {
            id: appWallpaper
            objectName: "keelAppWallpaper"
            anchors.fill: parent
            visible: !window._explicitBackgroundColor
            readonly property bool _appWindowVisible: !!window.QtWindow.Window.window
                                                      && window.QtWindow.Window.window.visible
            asynchronous: _appWindowVisible
            transitionEnabled: _appWindowVisible
            wallpaper: !Shell.phone && window.background.wallpaper ? window.background.wallpaper : undefined
            properties: ({ "imageUrl": window.background.image, "wallpaperFilter": window.background.filter })
            animating: opacityAnimationRunning || appWallpaperPause.running
            onAnimate: {
                if (!replacedItem)
                    return              // the first picture: no fade
                animateOpacity()
                if (!item)
                    appWallpaperPause.restart()
            }
            onCompleteAnimation: {
                completeOpacityAnimation()
                appWallpaperPause.complete()
            }
            PauseAnimation {
                id: appWallpaperPause
                duration: 1000
                running: false
            }
        }
    }

    // --- Content ---------------------------------------------------------------------
    // Pages rotate themselves (Silica's BSD Page.qml); the stack and the
    // app's own children stay in screen coordinates.
    Item {
        id: clipping
        // Room for the keyboard on the side it comes from, the foot of the
        // page: the page turns inside the window, the window does not
        // (Silica's clippingItem).
        readonly property real room: Math.max(window.bottomMargin, stack.panelSize)
        anchors {
            fill: parent
            bottomMargin: stack.verticalOrientation && stack.currentOrientation !== Orientation.PortraitInverted ? room : 0
            topMargin: stack.currentOrientation === Orientation.PortraitInverted ? room : 0
            leftMargin: stack.currentOrientation === Orientation.Landscape ? room : 0
            rightMargin: stack.currentOrientation === Orientation.LandscapeInverted ? room : 0
        }
        clip: stack.panelSize > 0
        opacity: (Shell.direct ? 1.0 : window._windowOpacity) * dimming
        property real dimming: window._dimScreen ? Theme.opacityLow : 1.0
        Behavior on dimming { FadeAnimation { id: dimAnimation } }
        // Text selection handles zoom the content (Silica's BSD TextBase.qml).
        transform: Scale {
            id: contentScale
            property bool animationRunning: xAnim.running || yAnim.running
            Behavior on xScale { NumberAnimation { id: xAnim; duration: 100 } }
            Behavior on yScale { NumberAnimation { id: yAnim; duration: 100 } }
        }

        // The app's own children share this item with the page stack, as in
        // Silica: a child with z < 0 (a camera viewfinder) is drawn under
        // the pages, the others over them.
        Item {
            id: content
            property alias _windowOpacity: content.opacity
            anchors.fill: parent

            PageStack {
                id: stack

                // What Silica's ApplicationWindow adds to its stack.
                readonly property int currentOrientation: window._effectiveOrientation
                readonly property bool verticalOrientation: (currentOrientation & Orientation.LandscapeMask) === 0
                readonly property bool horizontalOrientation: !verticalOrientation
                readonly property alias imSize: keyboard.imSize
                readonly property alias panelSize: keyboard.panelSize

                // The keyboard's height on the screen, and the same moved
                // with the keyboard (panelSize), Silica's own.
                VirtualKeyboardObserver {
                    id: keyboard
                    active: window._resizeContent
                    orientation: stack.currentOrientation
                }

                anchors.fill: parent
                focus: true
            }
        }

        Item {
            id: indicatorParent
            anchors.fill: parent
        }

        TouchBlocker {
            id: touchBlocker
            anchors.fill: parent
            enabled: false
        }
    }

    // Overlays that follow the page orientation (_rotatingItem).
    Item {
        id: rotator
        readonly property bool landscape: (window._effectiveOrientation & Orientation.LandscapeMask) !== 0
        anchors.centerIn: parent
        width: landscape ? window.height : window.width
        height: landscape ? window.width : window.height
        rotation: window.screenRotation
        Behavior on rotation {
            SequentialAnimation {
                id: rotationAnimation
                PropertyAction {}
                PauseAnimation { duration: 200 }
            }
        }
    }

    // Notices, over the pages and turned with them, as in Silica (its BSD
    // ApplicationWindow.qml): the current one, cross-faded with the one it
    // replaces, and faded out and in when the page turns.
    Item {
        anchors.centerIn: parent
        width: rotator.width
        height: rotator.height
        // The orientation the page turns to, from the start of its turn.
        rotation: window._degrees(stack.currentPage ? stack.currentPage._windowOrientation : window.orientation)
        Behavior on rotation {
            enabled: window.visible
            SequentialAnimation {
                FadeAnimation { target: noticeLoader; to: 0 }
                PropertyAction {}
                FadeAnimation { target: noticeLoader; to: 1 }
            }
        }

        AnimatedLoader {
            id: noticeLoader

            property var notice: Notices._currentNotice

            width: rotator.width
            height: rotator.height - Math.max(window.bottomMargin, stack.panelSize)
            animating: noticeAnimation.running

            onNoticeChanged: {
                if (notice.empty)
                    source = undefined
                else
                    load(Qt.resolvedUrl("private/NoticeItem.qml"), "",
                         { "notice": notice, "applicationWindow": window })
            }
            onAnimate: {
                if (replacedItem)
                    replacedItem.enabled = false
                if (item)
                    item.opacity = 0
                noticeAnimation.restart()
            }
            onCompleteAnimation: noticeAnimation.complete()

            ParallelAnimation {
                id: noticeAnimation
                FadeAnimation { target: noticeLoader.replacedItem; to: 0 }
                FadeAnimation { target: noticeLoader.item; to: 1 }
            }
        }
    }

    // The window's corners cut round over everything else, where the screen
    // has rounded corners (Screen's corners, from the adaptation's dconf).
    // RoundedWindowCorners has one radius: the smallest of the screen's
    // corners, so no pixel the screen shows is cut.
    RoundedWindowCorners {
        anchors.fill: parent
        z: 1000000
        readonly property var _radii: [KeelSilica.Screen.topLeftCorner.radius || 0,
                                       KeelSilica.Screen.topRightCorner.radius || 0,
                                       KeelSilica.Screen.bottomRightCorner.radius || 0,
                                       KeelSilica.Screen.bottomLeftCorner.radius || 0]
        radius: {
            var r = 0
            for (var i = 0; i < _radii.length; ++i) {
                if (_radii[i] > 0 && (r === 0 || _radii[i] < r))
                    r = _radii[i]
            }
            return r
        }
        corners: !window._roundedCorners ? RoundedWindowCorners.None
                 : (_radii[0] > 0 ? RoundedWindowCorners.TopLeft : 0)
                   | (_radii[1] > 0 ? RoundedWindowCorners.TopRight : 0)
                   | (_radii[2] > 0 ? RoundedWindowCorners.BottomRight : 0)
                   | (_radii[3] > 0 ? RoundedWindowCorners.BottomLeft : 0)
    }

    // --- Cover ---------------------------------------------------------------------
    QtObject {
        id: _coverHolder
        property Item coverItem: null
        // Made here from a component or a file: not the app's own item.
        property bool made: false
        function load(): var {
            if (coverItem || !window.cover)
                return coverItem
            var c = window.cover
            var item = null
            if (c.createObject !== undefined) {
                item = c.createObject(null)
            } else if (typeof c === "object" && c.parent !== undefined) {
                item = c
            } else {
                var comp = window._createComponent(Qt.resolvedUrl(String(c), window))
                if (comp.status === Component.Ready)
                    item = comp.createObject(null)
                else
                    console.warn("ApplicationWindow: cannot load cover", c, comp.errorString())
            }
            made = item !== null && item !== c
            coverItem = item
            return item
        }
        function unload(): void {
            var old = coverItem
            coverItem = null
            if (old && made) {
                old.destroy()
            } else if (old) {
                old.visible = false
                old.parent = null
            }
        }
    }
    // Another cover takes the place of the one shown (as in Silica's BSD
    // ApplicationWindow.qml).
    onCoverChanged: {
        _coverHolder.unload()
        if (_coverWindow && cover)
            _coverWindow._showCover()
    }
    function _loadCover(): var { return _coverHolder.load() }

    // The cover in its window, as Silica's cover window lays it out: a
    // Cover that does not reflow (allowResize false) keeps
    // Theme.coverSizeLarge, scaled by the window's width over that width
    // and centred; one that reflows fills the window at scale 1. An item
    // that is not a Cover fills the window.
    function _layoutCover(item: Item, area: Item): void {
        var fits = function() { return item.allowResize === false && Theme.coverSizeLarge.width > 0 }
        item.width = Qt.binding(function() { return fits() ? Theme.coverSizeLarge.width : area.width })
        item.height = Qt.binding(function() { return fits() ? Theme.coverSizeLarge.height : area.height })
        item.x = Qt.binding(function() { return fits() ? Math.trunc((area.width - Theme.coverSizeLarge.width) / 2) : 0 })
        item.y = Qt.binding(function() { return fits() ? Math.trunc((area.height - Theme.coverSizeLarge.height) / 2) : 0 })
        item.scale = Qt.binding(function() { return fits() && area.width > 0 ? area.width / Theme.coverSizeLarge.width : 1 })
    }

    // The cover is made after the app's first frame, not with it: a second
    // window (its render thread, GL context and QML) competed with that
    // frame, and Lipstick shows a cover only once the app is in the
    // background. It is made at once if the app leaves the foreground
    // first, and after a second if no frame comes (an unexposed window). An
    // app starts inactive (activation is keyboard focus, which comes after
    // the window is mapped), so only leaving the foreground counts.
    property bool _firstFrameShown: false
    // Once made, the cover stays (an app that turns active again before its
    // first frame must not lose it).
    property bool _coverWanted: false
    on_FirstFrameShownChanged: if (_firstFrameShown) _coverWanted = true
    property bool _wasActive: false
    onApplicationActiveChanged: {
        if (applicationActive)
            _wasActive = true
        else if (_wasActive)
            _coverWanted = true
    }
    Connections {
        target: window.QtWindow.Window.window
        enabled: !window._firstFrameShown
        ignoreUnknownSignals: true
        // The first frame with the first page in, its opening transition done.
        function onFrameSwapped() {
            if (stack.depth > 0 && !stack.busy)
                Qt.callLater(function() { window._firstFrameShown = true })
        }
    }
    Timer {
        running: !window._firstFrameShown
        interval: 1000
        onTriggered: window._firstFrameShown = true
    }

    // Another ambience comes in as in Silica (its BSD ApplicationWindow.qml):
    // the window (or an opaque current page) fades out over 400 ms, the new
    // colours wait 600 ms (Shell.deferAmbience) so that they change unseen,
    // and it fades back in over 400 ms.
    property Item _ambienceFadeItem
    Connections {
        target: Shell
        function onAmbienceAboutToChange() {
            if (!window.QtWindow.Window.window || !window.QtWindow.Window.window.visible)
                return
            if (!ambienceChangeTimer.running) {
                var page = stack.currentPage
                window._ambienceFadeItem = page && page._opaqueBackground ? page : window
                ambienceFadeIn.stop()
                ambienceFadeOut.restart()
            }
            ambienceChangeTimer.restart()
        }
    }
    Timer {
        id: ambienceChangeTimer
        interval: 600
        onTriggered: {
            ambienceFadeOut.complete()
            ambienceFadeIn.restart()
        }
    }
    Binding {
        target: Shell
        property: "deferAmbience"
        value: ambienceChangeTimer.running
    }
    NumberAnimation {
        id: ambienceFadeOut
        target: window._ambienceFadeItem
        property: "_windowOpacity"
        to: 0
        easing.type: Easing.InOutQuad
        duration: 400
    }
    NumberAnimation {
        id: ambienceFadeIn
        target: window._ambienceFadeItem
        property: "_windowOpacity"
        to: 1
        easing.type: Easing.InOutQuad
        duration: 400
    }

    Loader {
        id: coverWindowLoader
        active: Shell.coverEnabled && !!window.cover && window._coverWanted
        sourceComponent: QtWindow.Window {
            id: coverWindow
            // PROTOCOL.md section 3: the title carries the marker and is set
            // before the window is shown; the cover must not be a transient
            // of the main window. The window is shown only once it is
            // prepared: in direct mode it must carry CATEGORY=cover before
            // its first buffer reaches Lipstick.
            property bool _prepared: false
            readonly property bool _primary: window._coverIsPrimaryWindow
            function _link(): void {
                Shell.setCoverPrimary(coverWindow, window.QtWindow.Window.window, _primary)
            }
            on_PrimaryChanged: _link()
            // Lipstick draws the cover background behind a transparent
            // cover (CoverBackground), as for Silica's covers.
            readonly property bool _transparent: !!(window._coverItem && window._coverItem.transparent)
            on_TransparentChanged: _sendTransparent()
            function _sendTransparent(): void {
                Shell.setLipstickProperty(coverWindow, "TRANSPARENT", _transparent)
            }
            function _showCover(): void {
                var item = window._loadCover()
                if (item) {
                    item.parent = coverWindow.contentItem
                    item.visible = true
                    window._layoutCover(item, coverWindow.contentItem)
                }
            }
            title: Shell.coverTitle + (Qt.application.name !== "" ? ":" + Qt.application.name : "")
            transientParent: null
            width: Theme.coverSizeLarge.width
            height: Theme.coverSizeLarge.height
            color: "transparent"
            visible: _prepared
            Component.onCompleted: {
                Shell.prepareCoverWindow(coverWindow)
                coverWindow._link()
                coverWindow._showCover()
                coverWindow._sendTransparent()
                _prepared = true
            }
        }
    }

    // Notices are shown in this window (noticeLoader above).
    Component.onDestruction: if (Notices._window === window) Notices._window = null
    Component.onCompleted: {
        Notices._window = window
        if (Private.Config.layoutGrid) {
            var grid = Qt.createComponent(Qt.resolvedUrl("private/LayoutGrid.qml"))
            if (grid.status === Component.Ready)
                grid.createObject(window)
            else
                console.warn("LayoutGrid.qml instantiation failed " + grid.errorString())
        }
        if (initialPage === undefined || initialPage === null || initialPage === "")
            return
        // A page given by URL is relative to the app's file that declares the
        // window (Silica's PageStack would resolve it against its own file).
        var page = initialPage
        if (typeof page !== "object" || (page.createObject === undefined && page.parent === undefined))
            page = Qt.resolvedUrl(String(page), window)
        stack.animatorPush(page)
    }

    // Direct mode: what Lipstick reads from the app window, kept in step
    // with the window's properties (Silica's window property writer).
    QtObject {
        id: lipstickWindow
        readonly property QtObject qtWindow: window.QtWindow.Window.window
        readonly property bool backgroundVisible: window._backgroundVisible
        readonly property bool haveCover: window._haveCoverHint
        readonly property rect backgroundRect: window._backgroundRect
        readonly property rect opaqueRect: window._opaque ? window._backgroundRect : Qt.rect(0, 0, 0, 0)
        readonly property real windowOpacity: window._windowOpacity
        readonly property bool coverIsPrimary: window._coverIsPrimaryWindow
        function send(name: string, value: var): void {
            if (qtWindow)
                Shell.setAppWindowProperty(qtWindow, name, value)
        }
        // CATEGORY=silica only for a primary-window cover; never cleared
        // (Silica writes no CATEGORY otherwise).
        function sendCategory(): void {
            if (coverIsPrimary)
                send("CATEGORY", "silica")
        }
        // Only a non-empty rect is sent, as Silica.
        function sendRect(): void {
            if (backgroundRect.width > 0 && backgroundRect.height > 0)
                send("BACKGROUND_RECT", backgroundRect)
        }
        function sendOpaque(): void {
            if (qtWindow)
                Shell.setOpaqueRect(qtWindow, opaqueRect)
        }
        onQtWindowChanged: {
            send("BACKGROUND_VISIBLE", backgroundVisible)
            send("SAILFISH_HAVE_COVER", haveCover)
            sendCategory()
            send("WINDOW_OPACITY", windowOpacity)
            sendRect()
            sendOpaque()
            sendAttributes()
        }
        onBackgroundVisibleChanged: send("BACKGROUND_VISIBLE", backgroundVisible)
        onHaveCoverChanged: send("SAILFISH_HAVE_COVER", haveCover)
        onCoverIsPrimaryChanged: sendCategory()
        onWindowOpacityChanged: send("WINDOW_OPACITY", windowOpacity)
        onBackgroundRectChanged: sendRect()
        onOpaqueRectChanged: sendOpaque()

        // BACKGROUND_ATTRIBUTES: the JSON of what the app set explicitly
        // (WindowBackground._attributes()), rebuilt only when marked dirty,
        // once per turn of the event loop (Silica's polish).
        property bool attributesDirty: false
        property bool colorSchemeExplicit: false
        property int colorScheme: 0
        function markAttributesDirty(): void {
            if (attributesDirty)
                return
            attributesDirty = true
            Qt.callLater(sendAttributes)
        }
        function sendAttributes(): void {
            if (!attributesDirty || !qtWindow)
                return
            attributesDirty = false
            send("BACKGROUND_ATTRIBUTES", window.background._attributes(colorSchemeExplicit, colorScheme))
        }
        readonly property Connections backgroundConnection: Connections {
            target: window.background
            function onAttributesChanged() { lipstickWindow.markAttributesDirty() }
        }
        // The palette's scheme counts while it is explicit, or when it
        // stops being so.
        readonly property Connections paletteConnection: Connections {
            target: window.palette
            function onChanged() {
                var wasExplicit = lipstickWindow.colorSchemeExplicit
                var isExplicit = window.palette._colorSchemeExplicit
                var scheme = window.palette.colorScheme
                var changed = wasExplicit !== isExplicit || scheme !== lipstickWindow.colorScheme
                lipstickWindow.colorSchemeExplicit = isExplicit
                lipstickWindow.colorScheme = scheme
                if ((wasExplicit || isExplicit) && changed)
                    lipstickWindow.markAttributesDirty()
            }
        }
    }

    Connections {
        target: Shell
        function onCloseRequested() { Qt.quit() }
    }
}
