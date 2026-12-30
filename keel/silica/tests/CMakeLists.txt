# SPDX-FileCopyrightText: 2026 Patrick Quinn
# SPDX-License-Identifier: MIT
#
# QML tests run with the Qt6 qmltestrunner on the offscreen platform against
# the modules staged in ${KEEL_QML_OUTPUT_DIR}.

set(_keel_test_env
    "QT_QPA_PLATFORM=offscreen"
    "QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR}"
    "QML2_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR}"
    "XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime")
file(MAKE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/runtime")
file(CHMOD "${CMAKE_CURRENT_BINARY_DIR}/runtime" PERMISSIONS OWNER_READ OWNER_WRITE OWNER_EXECUTE)

# Component, navigation, Theme default and compatibility tests (no ambience
# overrides in the environment).
add_test(NAME keel_silica_qml
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
            -input "${CMAKE_CURRENT_SOURCE_DIR}/qml")
set_tests_properties(keel_silica_qml PROPERTIES
    ENVIRONMENT "${_keel_test_env}" TIMEOUT 300)

# Ambience plumbing: keel-shell style forwarded dconf keys plus a
# KEEL_THEME_ override, read by the Rust Ambience object.
add_test(NAME keel_silica_ambience_env
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
            -input "${CMAKE_CURRENT_SOURCE_DIR}/ambience")
set_tests_properties(keel_silica_ambience_env PROPERTIES
    ENVIRONMENT "${_keel_test_env};KEEL_AMBIENCE_KEYS=/desktop/jolla/theme/color/highlight:/desktop/jolla/theme/color_scheme:/desktop/sailfish/silica/theme_pixel_ratio;KEEL_AMBIENCE_COLOR_HIGHLIGHT=#0055aa;KEEL_AMBIENCE_COLOR_SCHEME=darkonlight;KEEL_SILICA_THEME_PIXEL_RATIO=2.0;KEEL_THEME_ERROR_COLOR=#ff00ff"
    TIMEOUT 120)

# Theme.fontSize* per text size at the Jolla Phone's pixel ratio 1.5.
add_test(NAME keel_silica_fontsize
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
            -input "${CMAKE_CURRENT_SOURCE_DIR}/fontsize")
set_tests_properties(keel_silica_fontsize PROPERTIES
    ENVIRONMENT "${_keel_test_env};KEEL_THEME_PIXEL_RATIO=1.5" TIMEOUT 60)

# The menus' look after the phone's (Config._keelOldPulley, read once per
# process): patched to the old pulley menu, and not.
foreach(_case IN ITEMS "old:patched" "stock:stock")
    string(REPLACE ":" ";" _parts "${_case}")
    list(GET _parts 0 _name)
    list(GET _parts 1 _dir)
    add_test(NAME keel_silica_oldpulley_${_name}
        COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/oldpulley/tst_oldpulley_${_name}.qml")
    set_tests_properties(keel_silica_oldpulley_${_name} PROPERTIES
        ENVIRONMENT "${_keel_test_env};KEEL_PATCHMANAGER_DIR=${CMAKE_CURRENT_SOURCE_DIR}/oldpulley/${_dir}" TIMEOUT 60)
endforeach()

# ApplicationWindow.defaultAllowedOrientations from dconf's
# default_allowed_orientations and Screen.sizeCategory, one process per case
# (the key is read once per process): through a fake dconf (KEEL_DCONF) and
# the screen's diagonal (KEEL_SCREEN_DIAGONAL).
set(_keel_orientations_env "${_keel_test_env};KEEL_DCONF=${CMAKE_CURRENT_SOURCE_DIR}/defaultorientations/fake-dconf.sh")
foreach(_case IN ITEMS "key:10.1:5" "large:10.1:" "phone:6.3:")
    string(REPLACE ":" ";" _parts "${_case}")
    list(GET _parts 0 _name)
    list(GET _parts 1 _diagonal)
    list(LENGTH _parts _n)
    set(_value "")
    if(_n GREATER 2)
        list(GET _parts 2 _value)
    endif()
    add_test(NAME keel_silica_defaultorientations_${_name}
        COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/defaultorientations/tst_defaultorientations_${_name}.qml")
    set_tests_properties(keel_silica_defaultorientations_${_name} PROPERTIES
        ENVIRONMENT "${_keel_orientations_env};KEEL_SCREEN_DIAGONAL=${_diagonal};KEEL_TEST_DEFAULT_ALLOWED_ORIENTATIONS=${_value}"
        TIMEOUT 60)
endforeach()

# The designers' guide lines (Config.layoutGrid, read once per process): from
# KEEL_LAYOUT_GRID, and from dconf's layoutgrid through a fake dconf.
foreach(_case IN ITEMS "env:on:KEEL_LAYOUT_GRID=1" "key:on:KEEL_TEST_LAYOUT_GRID=true"
                       "false:off:KEEL_TEST_LAYOUT_GRID=false" "unset:off:KEEL_TEST_LAYOUT_GRID=")
    string(REPLACE ":" ";" _parts "${_case}")
    list(GET _parts 0 _name)
    list(GET _parts 1 _file)
    list(GET _parts 2 _env)
    add_test(NAME keel_silica_layoutgrid_${_name}
        COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/layoutgrid/tst_layoutgrid_${_file}.qml")
    set_tests_properties(keel_silica_layoutgrid_${_name} PROPERTIES
        ENVIRONMENT "${_keel_test_env};KEEL_DCONF=${CMAKE_CURRENT_SOURCE_DIR}/layoutgrid/fake-dconf.sh;${_env}"
        TIMEOUT 60)
endforeach()

# Qt's start drag distance set when Sailfish.Silica is imported, before
# Theme exists (silicaplugin.cpp): alone in its process, at ratio 1.5.
add_test(NAME keel_silica_startdragdistance
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
            -input "${CMAKE_CURRENT_SOURCE_DIR}/startdragdistance")
set_tests_properties(keel_silica_startdragdistance PROPERTIES
    ENVIRONMENT "${_keel_test_env};KEEL_THEME_PIXEL_RATIO=1.5" TIMEOUT 60)

# Theme made before any document imports Keel, with Keel on the engine's
# import path only (no QML_IMPORT_PATH): it still finds Keel.Ambience.
add_test(NAME keel_silica_themeattach
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
            -input "${CMAKE_CURRENT_SOURCE_DIR}/themeattach")
set_tests_properties(keel_silica_themeattach PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen;XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime;KEEL_THEME_PIXEL_RATIO=1.5;KEEL_THEME_HIGHLIGHT_COLOR=#00ff00"
    TIMEOUT 60)

# Qt 5's line heights and baselines (plugin/cpp/linemetrics.h,
# plugin/cpp/private/documentlines.h), without font hinting. One process per
# file: each measures the font before Keel is loaded.
foreach(_case IN ITEMS text editor rich)
    add_test(NAME keel_silica_textlines_${_case}
        COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/textlines/tst_textlines_${_case}.qml")
    set_tests_properties(keel_silica_textlines_${_case} PROPERTIES
        ENVIRONMENT "${_keel_test_env};FONTCONFIG_FILE=${CMAKE_CURRENT_SOURCE_DIR}/textlines/fonts.conf" TIMEOUT 60)
endforeach()

# Theme's paddings and cover sizes on the Jolla Phone (JP2601: 1032 px,
# 6.36", pixelRatio 1.5) and on a large screen (1536 px, 10.1", ratio 2).
add_test(NAME keel_silica_themegeometry
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
            -input "${CMAKE_CURRENT_SOURCE_DIR}/themegeometry")
set_tests_properties(keel_silica_themegeometry PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen:configfile=${CMAKE_CURRENT_BINARY_DIR}/jollaphone-screen.json;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};QML2_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime;KEEL_THEME_PIXEL_RATIO=1.5;KEEL_SCREEN_DIAGONAL=6.36"
    TIMEOUT 60)
file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/tablet-screen.json"
    "{\"screens\":[{\"name\":\"tablet\",\"x\":0,\"y\":0,\"width\":1536,\"height\":2048,\"logicalDpi\":96,\"logicalBaseDpi\":96,\"dpr\":1}]}\n")
add_test(NAME keel_silica_themetablet
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
            -input "${CMAKE_CURRENT_SOURCE_DIR}/themetablet")
set_tests_properties(keel_silica_themetablet PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen:configfile=${CMAKE_CURRENT_BINARY_DIR}/tablet-screen.json;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};QML2_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime;KEEL_THEME_PIXEL_RATIO=2.0;KEEL_SCREEN_DIAGONAL=10.1"
    TIMEOUT 60)

# Keel's types found through the engine's import path only (no
# QML_IMPORT_PATH): the theme image provider's ambience, a palette's
# ambience, a private item's Theme. One case per process: once Keel is
# loaded, every lookup finds it.
qt_add_executable(tst_keel_enginelookup enginelookup/tst_enginelookup.cpp)
target_compile_definitions(tst_keel_enginelookup PRIVATE KEEL_QML_DIR="${KEEL_QML_OUTPUT_DIR}")
target_link_libraries(tst_keel_enginelookup PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::Test)
add_dependencies(tst_keel_enginelookup silicaplugin keelplugin)
foreach(_case themeProviderFollowsAmbience paletteFindsAmbience privateItemFindsTheme)
    add_test(NAME keel_silica_enginelookup_${_case} COMMAND tst_keel_enginelookup ${_case})
    set_tests_properties(keel_silica_enginelookup_${_case} PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime;KEEL_THEME_PIXEL_RATIO=1.5;KEEL_THEME_HIGHLIGHT_COLOR=#00ff00;KEEL_THEME_COLOR_SCHEME=darkonlight"
        TIMEOUT 60)
endforeach()

# Theme's values without Keel.Ambience (an engine that cannot import Keel).
qt_add_executable(tst_keel_themefallback themefallback/tst_themefallback.cpp
    ../plugin/cpp/theme.cpp ../plugin/cpp/theme.h ../plugin/cpp/themerules.h ../plugin/cpp/colorrules.h)
target_include_directories(tst_keel_themefallback PRIVATE ../plugin/cpp)
target_link_libraries(tst_keel_themefallback PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Test)
add_test(NAME keel_silica_themefallback COMMAND tst_keel_themefallback)
set_tests_properties(keel_silica_themefallback PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 60)

# AnimatedLoader's finished incubators: freed after a load and with the
# loader (animatedloader.cpp, counted with KEEL_ANIMATEDLOADER_TESTING).
if(TARGET Qt6::QuickPrivate)
    qt_add_executable(tst_keel_animatedloaderincubator animatedloader/tst_animatedloaderincubator.cpp
        ../plugin/cpp/private/animatedloader.cpp ../plugin/cpp/private/animatedloader.h)
    target_compile_definitions(tst_keel_animatedloaderincubator PRIVATE KEEL_ANIMATEDLOADER_TESTING)
    target_include_directories(tst_keel_animatedloaderincubator PRIVATE ../plugin/cpp)
    target_link_libraries(tst_keel_animatedloaderincubator PRIVATE
        Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickPrivate Qt6::Test)
    add_test(NAME keel_silica_animatedloaderincubator COMMAND tst_keel_animatedloaderincubator)
    set_tests_properties(keel_silica_animatedloaderincubator PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 60)
endif()

# WallpaperWindow (plugin/cpp/private/wallpaperwindow.cpp): when it is shown
# and the CATEGORY window property it sets on its surface.
if(TARGET Qt6::GuiPrivate)
    qt_add_executable(tst_keel_wallpaperwindow wallpaperwindow/tst_wallpaperwindow.cpp
        ../plugin/cpp/private/wallpaperwindow.cpp ../plugin/cpp/private/wallpaperwindow.h)
    target_compile_definitions(tst_keel_wallpaperwindow PRIVATE KEEL_HAVE_QPA)
    target_include_directories(tst_keel_wallpaperwindow PRIVATE ../plugin/cpp/private)
    target_link_libraries(tst_keel_wallpaperwindow PRIVATE
        Qt6::Core Qt6::Gui Qt6::GuiPrivate Qt6::Qml Qt6::Quick Qt6::Test)
    add_test(NAME keel_silica_wallpaperwindow COMMAND tst_keel_wallpaperwindow)
    set_tests_properties(keel_silica_wallpaperwindow PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 60)
endif()

# PreeditText's preedit from the platform input context (textsupport.cpp),
# with a fake input context plugin (QT_IM_MODULE=keelfake).
if(TARGET Qt6::GuiPrivate)
    qt_add_plugin(keelfakeinputcontext SHARED CLASS_NAME KeelFakeInputContextPlugin
        preedit/fakeinputcontext.cpp)
    set_target_properties(keelfakeinputcontext PROPERTIES
        LIBRARY_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/plugins/platforminputcontexts")
    target_link_libraries(keelfakeinputcontext PRIVATE Qt6::Core Qt6::Gui Qt6::GuiPrivate)
    add_test(NAME keel_silica_preeditcontext
        COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/preedit")
    set_tests_properties(keel_silica_preeditcontext PROPERTIES
        ENVIRONMENT "${_keel_test_env};QT_PLUGIN_PATH=${CMAKE_CURRENT_BINARY_DIR}/plugins;QT_IM_MODULE=keelfake;KEEL_FAKE_PREEDIT=XY;KEEL_FAKE_PREEDIT_LATER=Z"
        TIMEOUT 60)
endif()

# The pages' room for the keyboard in each orientation, with a fake keyboard
# (QT_IM_MODULE=keelfakekeyboard).
if(TARGET Qt6::GuiPrivate)
    qt_add_plugin(keelfakekeyboard SHARED CLASS_NAME KeelFakeKeyboardPlugin
        keyboard/fakekeyboard.cpp)
    set_target_properties(keelfakekeyboard PROPERTIES
        LIBRARY_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/keyboard/platforminputcontexts")
    target_link_libraries(keelfakekeyboard PRIVATE Qt6::Core Qt6::Gui Qt6::GuiPrivate)
    add_test(NAME keel_silica_keyboard
        COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/keyboard")
    set_tests_properties(keel_silica_keyboard PROPERTIES
        ENVIRONMENT "${_keel_test_env};QT_PLUGIN_PATH=${CMAKE_CURRENT_BINARY_DIR}/keyboard;QT_IM_MODULE=keelfakekeyboard"
        TIMEOUT 60)
endif()

# Direct mode's window close (plugin/cpp/shellclient.cpp), KEEL_DIRECT=1.
add_test(NAME keel_silica_direct
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
            -input "${CMAKE_CURRENT_SOURCE_DIR}/direct")
set_tests_properties(keel_silica_direct PROPERTIES
    ENVIRONMENT "${_keel_test_env};KEEL_DIRECT=1" TIMEOUT 60)

# Screen's cutouts and rounded corners (screen.h), from the values the
# Jolla Phone's dconf has, on a screen of its size.
file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/jollaphone-screen.json"
    "{\"screens\":[{\"name\":\"phone\",\"x\":0,\"y\":0,\"width\":1032,\"height\":2272,\"logicalDpi\":96,\"logicalBaseDpi\":96,\"dpr\":1}]}\n")
add_test(NAME keel_silica_screencutouts
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
            -input "${CMAKE_CURRENT_SOURCE_DIR}/screencutouts")
set_tests_properties(keel_silica_screencutouts PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen:configfile=${CMAKE_CURRENT_BINARY_DIR}/jollaphone-screen.json;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};QML2_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime;KEEL_SCREEN_CUTOUTS=[[310, 0, 414, 66]];KEEL_SCREEN_ROUNDED_CORNERS=[[35, 35, 35], [-35, 35, 35], [40, -40, 40], [-40, -40, 40]];KEEL_THEME_PIXEL_RATIO=1.5;KEEL_SCREEN_DIAGONAL=6.36"
    TIMEOUT 60)

# PagedView's moveDragThreshold on a screen of empty size (-1 x -1 and 0 x 0):
# Silica's 540 px fallback, 540 / 6. (Qt's offscreen platform with no screen at
# all aborts qmltestrunner, so that case is not run.)
file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/invalid-screen.json"
    "{\"screens\":[{\"name\":\"invalid\",\"x\":0,\"y\":0,\"width\":-1,\"height\":-1,\"logicalDpi\":96,\"logicalBaseDpi\":96,\"dpr\":1}]}\n")
file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/empty-screen.json"
    "{\"screens\":[{\"name\":\"empty\",\"x\":0,\"y\":0,\"width\":0,\"height\":0,\"logicalDpi\":96,\"logicalBaseDpi\":96,\"dpr\":1}]}\n")
foreach(_screen invalid empty)
    add_test(NAME keel_silica_pagedviewscreen_${_screen}
        COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/pagedviewscreen")
    set_tests_properties(keel_silica_pagedviewscreen_${_screen} PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen:configfile=${CMAKE_CURRENT_BINARY_DIR}/${_screen}-screen.json;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};QML2_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime"
        TIMEOUT 60)
endforeach()

# Look fidelity (Theme values, colours, ambience background, glass glow) on
# an Xperia 10 profile: a 1080x2520 offscreen screen of 6.0", pixelRatio 1.75.
file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/xperia10-screen.json"
    "{\"screens\":[{\"name\":\"phone\",\"x\":0,\"y\":0,\"width\":1080,\"height\":2520,\"logicalDpi\":96,\"logicalBaseDpi\":96,\"dpr\":1}]}\n")
add_test(NAME keel_silica_fidelity
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
            -input "${CMAKE_CURRENT_SOURCE_DIR}/fidelity")
set_tests_properties(keel_silica_fidelity PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen:configfile=${CMAKE_CURRENT_BINARY_DIR}/xperia10-screen.json;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};QML2_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime;KEEL_SCREEN_DIAGONAL=6.0;KEEL_THEME_PIXEL_RATIO=1.75"
    TIMEOUT 120)

# Rust unit tests of the ambience and palette logic (not with a prebuilt
# cross-compiled native part).
if(NOT KEEL_RUST_PREBUILT_DIR)
    get_target_property(_keel_qmake Qt6::qmake IMPORTED_LOCATION)
    add_test(NAME keel_silica_native_cargo_test
        COMMAND ${CMAKE_COMMAND} -E env "QMAKE=${_keel_qmake}"
                "CARGO_TARGET_DIR=${CMAKE_BINARY_DIR}/silica/cargo" "CARGO_INCREMENTAL=0"
                "CARGO_PROFILE_DEV_DEBUG=0" "CARGO_PROFILE_TEST_DEBUG=0"
                ${KEEL_CARGO} test --manifest-path "${CMAKE_CURRENT_SOURCE_DIR}/../plugin/Cargo.toml" --locked
        WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/../plugin")
    set_tests_properties(keel_silica_native_cargo_test PROPERTIES TIMEOUT 1800)
endif()

# keel-shell contract (keel/shell/PROTOCOL.md): cover window title, peer
# D-Bus (CoverStatus, Orientation, Active, Activate, AmbienceChanged,
# CloseRequested) against a fake keel-shell, plus graceful degradation.
qt_add_executable(tst_keel_shellcontract
    shell/tst_shellcontract.cpp shell/fakeshell.cpp shell/fakeshell.h)
target_compile_definitions(tst_keel_shellcontract PRIVATE
    KEEL_QML_DIR="${KEEL_QML_OUTPUT_DIR}"
    KEEL_COMPATAPP_DIR="${CMAKE_CURRENT_SOURCE_DIR}/qml/compatapp")
target_link_libraries(tst_keel_shellcontract PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::DBus Qt6::Test)
add_dependencies(tst_keel_shellcontract silicaplugin keelplugin)
foreach(_mode shell nodbus noshell)
    add_test(NAME keel_silica_shellcontract_${_mode} COMMAND tst_keel_shellcontract)
    set_tests_properties(keel_silica_shellcontract_${_mode} PROPERTIES
        ENVIRONMENT "${_keel_test_env};KEEL_TEST_MODE=${_mode}" TIMEOUT 120)
endforeach()

# Direct mode's cover actions (plugin/cpp/coveractions.h) on a private
# session bus: Silica's bus name, path and _APP_COVER_ACTION value, and only
# Lipstick triggers.
find_program(KEEL_SILICA_DBUS_RUN_SESSION dbus-run-session)
if(KEEL_SILICA_DBUS_RUN_SESSION)
    qt_add_executable(tst_keel_coveractions shell/tst_coveractions.cpp
        ../plugin/cpp/coveractions.cpp ../plugin/cpp/coveractions.h)
    target_include_directories(tst_keel_coveractions PRIVATE ../plugin/cpp)
    target_link_libraries(tst_keel_coveractions PRIVATE Qt6::Core Qt6::DBus Qt6::Test)
    add_test(NAME keel_silica_coveractions COMMAND ${KEEL_SILICA_DBUS_RUN_SESSION} --config-file=${KEEL_ISOLATED_BUS_CONFIG} -- $<TARGET_FILE:tst_keel_coveractions>)
    set_tests_properties(keel_silica_coveractions PROPERTIES ENVIRONMENT "${_keel_test_env}" TIMEOUT 60)
endif()

# Sailfish.Share on a private session bus: ShareAction against a fake
# system share dialog (and its clipboard fallback), ShareProvider as a share
# target.
if(KEEL_SILICA_DBUS_RUN_SESSION)
    qt_add_executable(tst_keel_share share/tst_share.cpp)
    target_compile_definitions(tst_keel_share PRIVATE KEEL_QML_DIR="${KEEL_QML_OUTPUT_DIR}")
    target_link_libraries(tst_keel_share PRIVATE Qt6::Core Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Test)
    add_dependencies(tst_keel_share silicashareplugin silicaplugin)
    add_test(NAME keel_silica_share COMMAND ${KEEL_SILICA_DBUS_RUN_SESSION} --config-file=${KEEL_ISOLATED_BUS_CONFIG} -- $<TARGET_FILE:tst_keel_share>)
    set_tests_properties(keel_silica_share PROPERTIES ENVIRONMENT "${_keel_test_env};XDG_CACHE_HOME=${CMAKE_CURRENT_BINARY_DIR}/share-cache" TIMEOUT 120)
endif()

# Label's TruncationMode.Fade: on the offscreen (software) scene graph, and
# with OpenGL under Xvfb where xvfb-run is found (the opacity ramp shader).
add_test(NAME keel_silica_labelfade
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}" -input "${CMAKE_CURRENT_SOURCE_DIR}/labelfade")
set_tests_properties(keel_silica_labelfade PROPERTIES ENVIRONMENT "${_keel_test_env}" TIMEOUT 120)
find_program(KEEL_XVFB_RUN xvfb-run)
if(KEEL_XVFB_RUN)
    add_test(NAME keel_silica_labelfade_gl
        COMMAND ${KEEL_XVFB_RUN} -a ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/labelfade")
    set_tests_properties(keel_silica_labelfade_gl PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=xcb;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime"
        TIMEOUT 120)
endif()

# RoundedWindowCorners: the software scene graph's cut, and under Xvfb (where
# xvfb-run is found) the RHI material on OpenGL.
add_test(NAME keel_silica_roundedcorners
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}" -input "${CMAKE_CURRENT_SOURCE_DIR}/roundedcorners")
set_tests_properties(keel_silica_roundedcorners PROPERTIES ENVIRONMENT "${_keel_test_env}" TIMEOUT 120)
if(KEEL_XVFB_RUN)
    add_test(NAME keel_silica_roundedcorners_gl
        COMMAND ${KEEL_XVFB_RUN} -a ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/roundedcorners")
    set_tests_properties(keel_silica_roundedcorners_gl PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=xcb;QT_QUICK_BACKEND=rhi;QSG_RHI_BACKEND=opengl;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime"
        TIMEOUT 120)
    # Background's GPU programs (plugin/cpp/private/background.cpp): the
    # test keel_silica_qml runs on the software scene graph, here on OpenGL.
    add_test(NAME keel_silica_background_gl
        COMMAND ${KEEL_XVFB_RUN} -a ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/qml/tst_backgroundmaterial.qml")
    set_tests_properties(keel_silica_background_gl PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=xcb;QT_QUICK_BACKEND=rhi;QSG_RHI_BACKEND=opengl;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime"
        TIMEOUT 120)
    # Background's source programs and the Materials singleton
    # (plugin/cpp/private/background.cpp, background/*Material*.qml): here
    # on OpenGL, with a live ShaderEffectSource and a moving parent.
    add_test(NAME keel_silica_materials_gl
        COMMAND ${KEEL_XVFB_RUN} -a ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/qml/tst_materials.qml")
    set_tests_properties(keel_silica_materials_gl PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=xcb;QT_QUICK_BACKEND=rhi;QSG_RHI_BACKEND=opengl;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime"
        TIMEOUT 120)
    # FilteredImage's RHI passes (plugin/cpp/private/filteredimage.cpp): the
    # test keel_silica_qml runs the CPU executor, here the shaders on OpenGL.
    add_test(NAME keel_silica_filters_gl
        COMMAND ${KEEL_XVFB_RUN} -a ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/qml/tst_filteredimage.qml")
    set_tests_properties(keel_silica_filters_gl PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=xcb;QT_QUICK_BACKEND=rhi;QSG_RHI_BACKEND=opengl;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime"
        TIMEOUT 120)
    # OverlayGradientBase's GPU program (plugin/cpp/private/overlaygradient.cpp):
    # keel_silica_qml runs its software image, here the shader on OpenGL.
    add_test(NAME keel_silica_overlaygradient_gl
        COMMAND ${KEEL_XVFB_RUN} -a ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/qml/tst_overlaygradient.qml")
    set_tests_properties(keel_silica_overlaygradient_gl PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=xcb;QT_QUICK_BACKEND=rhi;QSG_RHI_BACKEND=opengl;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime"
        TIMEOUT 120)
    # HighlightImageBase's tint material (plugin/cpp/private/highlightimage.cpp):
    # keel_silica_qml runs its software tint, here the shader on OpenGL.
    add_test(NAME keel_silica_highlightimage_gl
        COMMAND ${KEEL_XVFB_RUN} -a ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/qml/tst_highlightimagetint.qml")
    set_tests_properties(keel_silica_highlightimage_gl PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=xcb;QT_QUICK_BACKEND=rhi;QSG_RHI_BACKEND=opengl;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime"
        TIMEOUT 120)
endif()

# Performance fixes seen as counts (tests/perf/tst_perf.cpp): GlassItem and
# OverlayGradientBase share their textures, shaders found after the first
# frame, one RoundedWindowCorners connection, the page stack's drag distance
# read at the press. The GPU cases skip on the offscreen software scene graph
# and run as keel_silica_perf_gl under Xvfb.
qt_add_executable(tst_keel_perf perf/tst_perf.cpp)
target_include_directories(tst_keel_perf PRIVATE ../plugin/cpp/private)
target_compile_definitions(tst_keel_perf PRIVATE KEEL_QML_DIR="${KEEL_QML_OUTPUT_DIR}")
target_link_libraries(tst_keel_perf PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickPrivate Qt6::Test)
add_dependencies(tst_keel_perf silicaplugin silicaprivateplugin silicacoreplugin keelplugin)
add_test(NAME keel_silica_perf COMMAND tst_keel_perf)
set_tests_properties(keel_silica_perf PROPERTIES
    ENVIRONMENT "${_keel_test_env};QSG_RENDER_LOOP=basic" TIMEOUT 120)
if(KEEL_XVFB_RUN)
    add_test(NAME keel_silica_perf_gl COMMAND ${KEEL_XVFB_RUN} -a $<TARGET_FILE:tst_keel_perf>)
    set_tests_properties(keel_silica_perf_gl PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=xcb;QT_QUICK_BACKEND=rhi;QSG_RHI_BACKEND=opengl;QSG_RENDER_LOOP=basic;QML_IMPORT_PATH=${KEEL_QML_OUTPUT_DIR};XDG_RUNTIME_DIR=${CMAKE_CURRENT_BINARY_DIR}/runtime"
        TIMEOUT 120)
endif()

# Label text format: markup in a PlainText Label (or under a window's
# _defaultLabelFormat: Text.PlainText) loads no images, remote or local.
find_package(Qt6 REQUIRED COMPONENTS Network)
qt_add_executable(tst_keel_labelformat labelformat/tst_labelformat.cpp)
target_compile_definitions(tst_keel_labelformat PRIVATE KEEL_QML_DIR="${KEEL_QML_OUTPUT_DIR}")
target_link_libraries(tst_keel_labelformat PRIVATE
    Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::Test)
add_dependencies(tst_keel_labelformat silicaplugin keelplugin)
add_test(NAME keel_silica_labelformat COMMAND tst_keel_labelformat)
set_tests_properties(keel_silica_labelformat PROPERTIES
    ENVIRONMENT "${_keel_test_env}" TIMEOUT 60)

# Format's times on the phone's 12/24-hour setting (dconf
# /sailfish/i18n/lc_timeformat24h, through a fake dconf program), else the
# locale's clock.
qt_add_executable(tst_keel_timeformat timeformat/tst_timeformat.cpp ../plugin/cpp/format.cpp
    ../plugin/cpp/format.h ../plugin/cpp/keeldconf.cpp ../plugin/cpp/keeldconf.h)
keel_use_dconf(tst_keel_timeformat)
target_include_directories(tst_keel_timeformat PRIVATE ../plugin/cpp)
target_compile_definitions(tst_keel_timeformat PRIVATE
    KEEL_FAKE_DCONF="${CMAKE_CURRENT_SOURCE_DIR}/timeformat/fake-dconf.sh")
target_link_libraries(tst_keel_timeformat PRIVATE Qt6::Core Qt6::Qml Qt6::Test)
add_test(NAME keel_silica_timeformat COMMAND tst_keel_timeformat)
set_tests_properties(keel_silica_timeformat PROPERTIES ENVIRONMENT "${_keel_test_env}" TIMEOUT 60)

# TimePickerDialog's clock follows the same setting while it is open, through
# Nemo.Configuration's host store in a file of the test's own.
add_test(NAME keel_silica_clocksetting
    COMMAND ${KEEL_QMLTESTRUNNER} -import "${KEEL_QML_OUTPUT_DIR}"
            -input "${CMAKE_CURRENT_SOURCE_DIR}/clocksetting")
set_tests_properties(keel_silica_clocksetting PROPERTIES
    ENVIRONMENT "${_keel_test_env};KEEL_DCONF_FILE=${CMAKE_CURRENT_BINARY_DIR}/runtime/clocksetting.json"
    TIMEOUT 60)

# The theme image provider (colour scheme variants, substitutes, monochrome
# tint) and theme icons in a light ambience, on icons the test writes.
qt_add_executable(tst_keel_themeicons themeicons/tst_themeicons.cpp ../plugin/cpp/themeimageprovider.cpp
    ../plugin/cpp/keeldconf.cpp ../plugin/cpp/keeldconf.h)
keel_use_dconf(tst_keel_themeicons)
target_include_directories(tst_keel_themeicons PRIVATE ../plugin/cpp)
target_compile_definitions(tst_keel_themeicons PRIVATE KEEL_QML_DIR="${KEEL_QML_OUTPUT_DIR}")
target_link_libraries(tst_keel_themeicons PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickPrivate Qt6::Test)
# Keel's glass pattern tile at the Silica plugin's resource path, for the
# graphic-shader-texture stand-in (the test links the provider, not the plugin).
set_source_files_properties(../ambience/glass-pattern.png PROPERTIES QT_RESOURCE_ALIAS "ambience/glass-pattern.png")
qt_add_resources(tst_keel_themeicons "keel_themeicons_tile" PREFIX "/qt/qml/Sailfish/Silica"
    FILES ../ambience/glass-pattern.png)
add_dependencies(tst_keel_themeicons silicaplugin keelplugin)
add_test(NAME keel_silica_themeicons COMMAND tst_keel_themeicons)
set_tests_properties(keel_silica_themeicons PROPERTIES ENVIRONMENT "${_keel_test_env}" TIMEOUT 60)

# PageStackBase's grab conflict (plugin/cpp/private/pagestackgesture.cpp): only
# a grabber that keeps the mouse grab cancels the stack's press.
qt_add_executable(tst_keel_pagestackgrab pagestackgrab/tst_pagestackgrab.cpp)
target_compile_definitions(tst_keel_pagestackgrab PRIVATE KEEL_QML_DIR="${KEEL_QML_OUTPUT_DIR}")
target_link_libraries(tst_keel_pagestackgrab PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::Test)
add_dependencies(tst_keel_pagestackgrab silicaplugin keelplugin)
add_test(NAME keel_silica_pagestackgrab COMMAND tst_keel_pagestackgrab)
set_tests_properties(keel_silica_pagestackgrab PROPERTIES ENVIRONMENT "${_keel_test_env}" TIMEOUT 60)

# Reference screenshots (keel/README.md, "Look (tier C)"): keel-silica-shot renders each
# scene offscreen with grabToImage(). The test renders every scene into the
# build tree and fails if a scene does not load; the committed PNGs are made
# with screenshots/render.sh.
qt_add_executable(keel-silica-shot screenshots/shot.cpp)
target_link_libraries(keel-silica-shot PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::Test)
add_dependencies(keel-silica-shot silicaplugin keelplugin)
file(GLOB _keel_scenes CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/screenshots/scenes/*.qml")
foreach(_scene IN LISTS _keel_scenes)
    get_filename_component(_name "${_scene}" NAME_WE)
    add_test(NAME keel_silica_screenshot_${_name}
        COMMAND keel-silica-shot "${_scene}" "${CMAKE_CURRENT_BINARY_DIR}/screenshot-${_name}.png")
    set_tests_properties(keel_silica_screenshot_${_name} PROPERTIES
        ENVIRONMENT "${_keel_test_env}" TIMEOUT 60 LABELS screenshots)
endforeach()
