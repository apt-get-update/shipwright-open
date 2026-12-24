// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// The names Sailfish.Silica.Background exports and their visibility, against
// design/silica-spec/6-background-gpu.adoc, section 1 (CORRECTED 24/12: the
// module's qmldir): the five filter files are public, empty wrappers of
// Sailfish.Silica.private's ...FilterPrivate types; ThemeWallpaper and
// PlatformFilters are public; CommonFilters, CommonKeyboardMaterials,
// GlassBlurDark, GlassBlurLight and PlatformKeyboardMaterials are internal
// (only the module's own files name them). ThemeWallpaper picks its filter
// as section 9, ANSWERED B17 Q6 says. Every new name is made with
// Qt.createQmlObject, so this file loads (and fails case by case) on a
// module without them.
import QtQuick
import QtTest
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as Private
import Sailfish.Silica.Background 1.0

Item {
    id: root
    width: 64
    height: 64

    function make(name, body) {
        try {
            return Qt.createQmlObject("import QtQuick; import Sailfish.Silica.Background 1.0; " + name
                                      + " { " + (body || "") + " }", root, "tst_backgroundnames_" + name)
        } catch (e) {
            return null
        }
    }

    TestCase {
        name: "BackgroundNames"

        function test_filter_types_public() {
            // Name in the module -> the C++ class behind its ...Private type.
            var rows = [
                [ "ConvolutionFilter", "KeelConvolutionFilter" ],
                [ "RepeatFilter", "KeelRepeatFilter" ],
                [ "ResizeFilter", "KeelResizeFilter" ],
                [ "SequenceFilter", "KeelSequenceFilter" ],
                [ "ShaderFilter", "KeelShaderFilter" ],
            ]
            for (var i = 0; i < rows.length; ++i) {
                var f = make(rows[i][0])
                verify(f, rows[i][0] + " is public")
                verify(Private.Util.instanceOf(f, rows[i][1]), rows[i][0] + " is a " + rows[i][1])
                f.destroy()
            }
            // Usable as a FilteredImage's filters, as the private types are.
            var img = make("FilteredImage", "filters: [ ResizeFilter { size: Qt.size(4, 4) } ]")
            verify(img, "FilteredImage with a ResizeFilter")
            compare(img.filters.length, 1)
            compare(img.filters[0].size.width, 4)
            img.destroy()
        }

        function test_public_types() {
            var names = [ "ThemeWallpaper", "PlatformFilters", "GlassBlur", "ImageWallpaper", "ThemeImageWallpaper" ]
            for (var i = 0; i < names.length; ++i) {
                var o = make(names[i])
                verify(o, names[i] + " is public")
                o.destroy()
            }
            // The PlatformFilters an app makes is the Filters singleton's kind.
            var p = make("PlatformFilters")
            verify(p)
            compare(p.filterNames.length, Filters.filterNames.length)
            p.destroy()
        }

        function test_internal_types() {
            var internal = [ "CommonFilters", "CommonKeyboardMaterials", "GlassBlurDark", "GlassBlurLight",
                             "PlatformKeyboardMaterials" ]
            for (var i = 0; i < internal.length; ++i)
                verify(make(internal[i]) === null, internal[i] + " is internal")
            // The singletons built on them still work.
            verify(KeyboardMaterials.glass, "KeyboardMaterials.glass")
            compare(Filters.glassBlurDark.size.width, 192)
        }

        function test_theme_wallpaper_filter() {
            var w = make("ThemeWallpaper")
            verify(w, "ThemeWallpaper")
            compare(w.filtering, true)
            // Dark scheme: f + "Dark".
            w.palette.colorScheme = Theme.LightOnDark
            compare(w.filters.length, 1)
            verify(w.filters[0] === Filters.glassBlurDark, "dark -> glassBlurDark")
            // Light scheme: f + "Light".
            w.palette.colorScheme = Theme.DarkOnLight
            verify(w.filters[0] === Filters.glassBlurLight, "light -> glassBlurLight")
            // A name without a variant: the name itself.
            w.wallpaperFilter = "glassBlurDark"
            verify(w.filters[0] === Filters.glassBlurDark, "glassBlurDark has no Light variant")
            // An unknown name: glassBlur.
            w.wallpaperFilter = "keelNoSuchFilter"
            verify(w.filters[0] === Filters.glassBlur, "unknown -> glassBlur")
            // A non-empty explicitFilters replaces the lookup.
            w.explicitFilters = [ Filters.glassBlurLight ]
            w.palette.colorScheme = Theme.LightOnDark
            compare(w.filters.length, 1)
            verify(w.filters[0] === Filters.glassBlurLight, "explicitFilters")
            w.explicitFilters = []
            w.wallpaperFilter = ""
            verify(w.filters[0] === Filters.glassBlurDark, "back to the lookup")
            w.destroy()
        }
    }
}
