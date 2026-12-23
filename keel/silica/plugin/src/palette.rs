// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT

//! Colour arithmetic for the Keel Theme. Pure Rust, no Qt: parsing and
//! formatting of QML colour strings and the derivation of the secondary
//! ambience colours from a highlight colour.
//!
//! Provenance: clean-room. The derivation helpers (Theme.highlightFromColor,
//! secondaryHighlightFromColor, highlightBackgroundFromColor,
//! highlightDimmerFromColor) follow Silica's rules as described in
//! design/silica-spec/3-look.adoc, "Colour derivation formulas".

/// `Theme.LightOnDark` (0) or `Theme.DarkOnLight` (1), as in the Silica docs.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ColorScheme {
    LightOnDark = 0,
    DarkOnLight = 1,
}

impl ColorScheme {
    pub fn from_i32(v: i32) -> ColorScheme {
        if v == 1 {
            ColorScheme::DarkOnLight
        } else {
            ColorScheme::LightOnDark
        }
    }

    /// Accepts "0"/"1", "lightondark"/"darkonlight" in any case and with
    /// optional separators (`light-on-dark`, `dark_on_light`).
    pub fn parse(text: &str) -> Option<ColorScheme> {
        let t: String = text
            .trim()
            .trim_matches(|c| c == '\'' || c == '"')
            .chars()
            .filter(char::is_ascii_alphanumeric)
            .collect::<String>()
            .to_ascii_lowercase();
        match t.as_str() {
            "0" | "lightondark" | "dark" => Some(ColorScheme::LightOnDark),
            "1" | "darkonlight" | "light" => Some(ColorScheme::DarkOnLight),
            _ => None,
        }
    }
}

/// An 8-bit RGBA colour.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Rgba {
    pub r: u8,
    pub g: u8,
    pub b: u8,
    pub a: u8,
}

impl Rgba {
    pub const fn rgb(r: u8, g: u8, b: u8) -> Rgba {
        Rgba { r, g, b, a: 255 }
    }

    pub const fn from_rgba(r: u8, g: u8, b: u8, a: u8) -> Rgba {
        Rgba { r, g, b, a }
    }

    /// Parses the forms QML accepts for colour strings: `#RGB`, `#RRGGBB`,
    /// `#AARRGGBB`, plus a few named colours that ambience files use.
    /// Surrounding quotes (`GVariant` text from dconf) are stripped.
    pub fn parse(text: &str) -> Option<Rgba> {
        let t = text.trim().trim_matches(|c| c == '\'' || c == '"').trim();
        match t.to_ascii_lowercase().as_str() {
            "white" => return Some(Rgba::rgb(255, 255, 255)),
            "black" => return Some(Rgba::rgb(0, 0, 0)),
            "transparent" => return Some(Rgba::from_rgba(0, 0, 0, 0)),
            _ => {}
        }
        let hex = t.strip_prefix('#')?;
        if !hex.chars().all(|c| c.is_ascii_hexdigit()) {
            return None;
        }
        let byte = |s: &str| u8::from_str_radix(s, 16).ok();
        match hex.len() {
            3 => {
                let n = |i: usize| byte(&hex[i..=i]).map(|v| v * 17);
                Some(Rgba::rgb(n(0)?, n(1)?, n(2)?))
            }
            6 => Some(Rgba::rgb(
                byte(&hex[0..2])?,
                byte(&hex[2..4])?,
                byte(&hex[4..6])?,
            )),
            8 => Some(Rgba::from_rgba(
                byte(&hex[2..4])?,
                byte(&hex[4..6])?,
                byte(&hex[6..8])?,
                byte(&hex[0..2])?,
            )),
            _ => None,
        }
    }

    /// `#AARRGGBB`, the QML colour string form that keeps alpha.
    pub fn to_argb_string(self) -> String {
        format!("#{:02x}{:02x}{:02x}{:02x}", self.a, self.r, self.g, self.b)
    }

    #[must_use]
    pub fn with_alpha(self, alpha: f64) -> Rgba {
        Rgba {
            a: to_byte(alpha),
            ..self
        }
    }

    /// Linear blend towards `other` by `t` (0 = self, 1 = other); alpha kept.
    #[must_use]
    pub fn mix(self, other: Rgba, t: f64) -> Rgba {
        let t = t.clamp(0.0, 1.0);
        let f = |a: u8, b: u8| to_byte((f64::from(a) * (1.0 - t) + f64::from(b) * t) / 255.0);
        Rgba {
            r: f(self.r, other.r),
            g: f(self.g, other.g),
            b: f(self.b, other.b),
            a: self.a,
        }
    }

    /// Relative luminance (sRGB, approximate), 0..1.
    pub fn luminance(self) -> f64 {
        (0.2126 * f64::from(self.r) + 0.7152 * f64::from(self.g) + 0.0722 * f64::from(self.b))
            / 255.0
    }
}

#[allow(
    clippy::cast_possible_truncation,
    clippy::cast_sign_loss,
    reason = "clamped to 0..=255 before the cast"
)]
fn to_byte(v: f64) -> u8 {
    (v.clamp(0.0, 1.0) * 255.0).round() as u8
}

const WHITE: Rgba = Rgba::rgb(255, 255, 255);
const BLACK: Rgba = Rgba::rgb(0, 0, 0);

/// Silica's `highlightFromColor` (design/silica-spec/3-look.adoc, "Colour
/// derivation formulas"): a `ColorLookup` remap of the colour's hue onto
/// the scheme's seed colours. Only the hue survives: a dark ambience gets
/// value 255 and saturation 127 (102 to 127 over hues 210 to 270), a light
/// one HSV(h, 255, 153); opaque. A grey (no hue) is returned unchanged.
pub fn highlight_from_color(color: Rgba, scheme: ColorScheme) -> Rgba {
    const DARK_ON_LIGHT: [Hsv; 1] = [Hsv { h: 210, s: 255, v: 153 }];
    const LIGHT_ON_DARK: [Hsv; 3] = [
        Hsv { h: 210, s: 127, v: 255 },
        Hsv { h: 210, s: 102, v: 255 },
        Hsv { h: 270, s: 127, v: 255 },
    ];
    match scheme {
        ColorScheme::DarkOnLight => remap(&DARK_ON_LIGHT, color),
        ColorScheme::LightOnDark => remap(&LIGHT_ON_DARK, color),
    }
}

/// Silica's `secondaryHighlightFromColor` (same section): the input's red,
/// green and blue times 197/255 (truncated), plus 58 on a light ambience,
/// with the alpha of `highlight_from_color` (opaque, or a grey's own).
/// Sailfish's stock dark ambiences store exactly this (water #7ff0fe ->
/// #62b9c4, sailfish5 #ffad80 -> #c58562).
pub fn secondary_highlight_from_color(color: Rgba, scheme: ColorScheme) -> Rgba {
    let lift = match scheme {
        ColorScheme::LightOnDark => 0,
        ColorScheme::DarkOnLight => 58,
    };
    #[allow(clippy::cast_possible_truncation, reason = "at most 197 + 58 = 255")]
    let f = |c: u8| (u32::from(c) * 197 / 255 + lift) as u8;
    Rgba {
        r: f(color.r),
        g: f(color.g),
        b: f(color.b),
        a: highlight_from_color(color, scheme).a,
    }
}

/// An HSV colour as `QColor::fromHsv` takes it: hue in degrees, saturation
/// and value 0..=255.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Hsv {
    h: i32,
    s: i32,
    v: i32,
}

/// `ColorLookup::remap` (3-look.adoc): the seeds, sorted by hue, padded with
/// the last in front and the first at the end; the colour's hue between the
/// two entries around it, saturation and value interpolated linearly and
/// truncated, alpha 255. A grey or an empty table: the colour unchanged.
fn remap(seeds: &[Hsv], color: Rgba) -> Rgba {
    let (Some(h), Some(first), Some(last)) = (hue_degrees(color), seeds.first(), seeds.last())
    else {
        return color;
    };
    let mut table = Vec::with_capacity(seeds.len() + 2);
    table.push(*last);
    table.extend_from_slice(seeds);
    table.push(*first);
    let mut i = 1;
    while i < table.len() - 1 && table[i].h <= h {
        i += 1;
    }
    let (mut lower, mut upper) = (table[i - 1], table[i]);
    if lower.h == upper.h {
        return from_hsv(h, upper.s, upper.v);
    }
    if h > upper.h {
        upper.h += 360;
    } else if h < lower.h {
        lower.h -= 360;
    }
    let t = f64::from(h - lower.h) / f64::from(upper.h - lower.h);
    #[allow(clippy::cast_possible_truncation, reason = "0..=255 by construction")]
    // Silica's float form (3-look.adoc, B16 Theme Q2): t U rounded first,
    // then (1 - t) L + t U as one fused multiply-add, truncated. An equal
    // pair is not always exact: 127/255 give 126/254 at some hues (3, 6, 20,
    // 224...), as on the phone.
    let mix = |a: i32, b: i32| (1.0 - t).mul_add(f64::from(a), t * f64::from(b)) as i32;
    from_hsv(h, mix(lower.s, upper.s), mix(lower.v, upper.v))
}

/// The hue in sixths of the circle (0..6), or None for a grey.
fn hue_sixths(color: Rgba) -> Option<f64> {
    let (r, g, b) = (f64::from(color.r), f64::from(color.g), f64::from(color.b));
    let max = r.max(g).max(b);
    let delta = max - r.min(g).min(b);
    if delta <= 0.0 {
        return None;
    }
    Some(if (max - r).abs() < f64::EPSILON {
        ((g - b) / delta).rem_euclid(6.0)
    } else if (max - g).abs() < f64::EPSILON {
        (b - r) / delta + 2.0
    } else {
        (r - g) / delta + 4.0
    })
}

/// `QColor::hsvHue()`: the hue in whole degrees (rounded hundredths,
/// truncated), or None for a grey.
#[allow(
    clippy::cast_possible_truncation,
    reason = "rounded hundredths of a degree, 0..=36000"
)]
fn hue_degrees(color: Rgba) -> Option<i32> {
    hue_sixths(color).map(|sixths| ((sixths * 6000.0).round() as i32).rem_euclid(36000) / 100)
}

/// `QColor::fromHsv(h, s, v)` (opaque) as RGB.
fn from_hsv(h: i32, s: i32, v: i32) -> Rgba {
    let (r, g, b) = hsv_to_rgb(
        f64::from(h.rem_euclid(360)) / 60.0,
        f64::from(s) / 255.0,
        f64::from(v) / 255.0,
    );
    Rgba::rgb(to_byte(r), to_byte(g), to_byte(b))
}

/// RGB (0..1) of a hue in sixths of the circle (0..6) and a saturation and
/// value (0..1).
fn hsv_to_rgb(hue: f64, saturation: f64, value: f64) -> (f64, f64, f64) {
    let chroma = value * saturation;
    let x = chroma * (1.0 - ((hue % 2.0) - 1.0).abs());
    let (r, g, b) = match hue {
        h if h < 1.0 => (chroma, x, 0.0),
        h if h < 2.0 => (x, chroma, 0.0),
        h if h < 3.0 => (0.0, chroma, x),
        h if h < 4.0 => (0.0, x, chroma),
        h if h < 5.0 => (x, 0.0, chroma),
        _ => (chroma, 0.0, x),
    };
    let m = value - chroma;
    (r + m, g + m, b + m)
}

/// Background behind highlighted content; drawn at
/// `Theme.highlightBackgroundOpacity` by the components. Silica's rule
/// (design/silica-spec/3-look.adoc, "Colour derivation formulas"): the
/// colour's hue at full saturation, value 0.9 in a dark ambience and 1.0 in
/// a light one. The stock "water" ambience (#7ff0fe) gives about #00cde7,
/// as its `ComboBox` menu measures (`tests/screenshots/reference/SOURCES.md`).
pub fn highlight_background_from_color(color: Rgba, scheme: ColorScheme) -> Rgba {
    match scheme {
        ColorScheme::LightOnDark => with_hue_of(color, 1.0, 0.9),
        ColorScheme::DarkOnLight => with_hue_of(color, 1.0, 1.0),
    }
}

/// A strongly dimmed shade, used for dimming overlays. Silica's rule (same
/// section): the colour's hue at saturation 1.0 and value 0.2 in a dark
/// ambience (highlight #80d9ff gives #002333, as measured on a Silica phone
/// by Onyx, codeberg.org/decon/onyx src/onyxsettings.cpp), saturation 0.6
/// and value 0.9 in a light one.
pub fn highlight_dimmer_from_color(color: Rgba, scheme: ColorScheme) -> Rgba {
    match scheme {
        ColorScheme::LightOnDark => with_hue_of(color, 1.0, 0.2),
        ColorScheme::DarkOnLight => with_hue_of(color, 0.6, 0.9),
    }
}

/// The HSV colour with `color`'s hue and the given saturation and value
/// (0..1), opaque: Silica's helpers drop the input's alpha (3-look.adoc,
/// B12). A grey has no hue: it gives the opaque grey of that value, as
/// `QColor::setHsvF` does for hue -1.
fn with_hue_of(color: Rgba, saturation: f64, value: f64) -> Rgba {
    let Some(hue) = hue_sixths(color) else {
        let v = to_byte(value);
        return Rgba::rgb(v, v, v);
    };
    let (r, g, b) = hsv_to_rgb(hue, saturation, value);
    Rgba::rgb(to_byte(r), to_byte(g), to_byte(b))
}

/// Keel's default ambience ("Harbour", keel/silica/ambience/): a dark
/// ambience with a light cyan highlight, in the range of Sailfish's stock
/// dark ambiences.
pub const DEFAULT_HIGHLIGHT: Rgba = Rgba::rgb(0x7f, 0xd8, 0xff);

/// The highlight of Keel's light default ambience ("Harbour light").
pub const DEFAULT_LIGHT_HIGHLIGHT: Rgba = Rgba::rgb(0x00, 0x5c, 0xa3);

pub fn primary_for(scheme: ColorScheme) -> Rgba {
    match scheme {
        ColorScheme::LightOnDark => WHITE,
        ColorScheme::DarkOnLight => BLACK,
    }
}

/// Opaque, as in Sailfish's stock ambience files: #ffbababa in every dark
/// ambience, #ff454545 in the light ones.
pub fn secondary_for(scheme: ColorScheme) -> Rgba {
    match scheme {
        ColorScheme::LightOnDark => Rgba::rgb(0xba, 0xba, 0xba),
        ColorScheme::DarkOnLight => Rgba::rgb(0x45, 0x45, 0x45),
    }
}

/// Silica's per-scheme defaults (3-look.adoc, B18): opaque black on a dark
/// ambience (measured on the phone), opaque #eeeeee on a light one.
pub fn overlay_background_for(scheme: ColorScheme) -> Rgba {
    match scheme {
        ColorScheme::LightOnDark => BLACK,
        ColorScheme::DarkOnLight => Rgba::rgb(0xee, 0xee, 0xee),
    }
}

/// Silica's backgroundGlowColor default (3-look.adoc, B18): transparent
/// black on a dark ambience (measured on the phone), the highlight itself
/// on a light one.
pub fn background_glow_for(scheme: ColorScheme, highlight: Rgba) -> Rgba {
    match scheme {
        ColorScheme::LightOnDark => Rgba::from_rgba(0, 0, 0, 0),
        ColorScheme::DarkOnLight => highlight,
    }
}

pub fn error_for(scheme: ColorScheme) -> Rgba {
    match scheme {
        ColorScheme::LightOnDark => Rgba::rgb(0xff, 0x4d, 0x4d),
        ColorScheme::DarkOnLight => Rgba::rgb(0xc4, 0x00, 0x1a),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_qml_colour_forms() {
        assert_eq!(Rgba::parse("#fff"), Some(WHITE));
        assert_eq!(Rgba::parse("#123456"), Some(Rgba::rgb(0x12, 0x34, 0x56)));
        assert_eq!(
            Rgba::parse("#80123456"),
            Some(Rgba::from_rgba(0x12, 0x34, 0x56, 0x80))
        );
        assert_eq!(Rgba::parse("'#ff0000'"), Some(Rgba::rgb(255, 0, 0)));
        assert_eq!(Rgba::parse("white"), Some(WHITE));
        assert_eq!(Rgba::parse("#12345"), None);
        assert_eq!(Rgba::parse("#gggggg"), None);
        assert_eq!(Rgba::parse("red-ish"), None);
    }

    #[test]
    fn dark_overlay_background_is_opaque_black() {
        assert_eq!(overlay_background_for(ColorScheme::LightOnDark), BLACK);
        assert_eq!(
            overlay_background_for(ColorScheme::LightOnDark).to_argb_string(),
            "#ff000000"
        );
    }

    #[test]
    fn light_overlay_background_is_opaque_eeeeee() {
        assert_eq!(
            overlay_background_for(ColorScheme::DarkOnLight).to_argb_string(),
            "#ffeeeeee"
        );
    }

    #[test]
    fn background_glow_defaults_by_scheme() {
        let h = Rgba::rgb(0x00, 0x5c, 0xa3);
        assert_eq!(
            background_glow_for(ColorScheme::LightOnDark, h).to_argb_string(),
            "#00000000"
        );
        assert_eq!(background_glow_for(ColorScheme::DarkOnLight, h), h);
    }

    #[test]
    fn formats_with_alpha_first() {
        assert_eq!(Rgba::rgb(1, 2, 3).to_argb_string(), "#ff010203");
        assert_eq!(WHITE.with_alpha(0.6).to_argb_string(), "#99ffffff");
        assert_eq!(
            secondary_for(ColorScheme::LightOnDark).to_argb_string(),
            "#ffbababa"
        );
    }

    #[test]
    fn scheme_parsing() {
        assert_eq!(
            ColorScheme::parse("'darkonlight'"),
            Some(ColorScheme::DarkOnLight)
        );
        assert_eq!(
            ColorScheme::parse("light-on-dark"),
            Some(ColorScheme::LightOnDark)
        );
        assert_eq!(ColorScheme::parse("1"), Some(ColorScheme::DarkOnLight));
        assert_eq!(ColorScheme::parse("sepia"), None);
    }

    #[test]
    fn highlight_is_readable_on_its_scheme() {
        let dark_blue = Rgba::rgb(0, 0, 0x60);
        assert!(highlight_from_color(dark_blue, ColorScheme::LightOnDark).luminance() > 0.3);
        let pale = Rgba::rgb(0xee, 0xee, 0xff);
        assert!(highlight_from_color(pale, ColorScheme::DarkOnLight).luminance() < 0.6);
    }

    // Silica's ColorLookup remap (3-look.adoc, B12 Theme Q1): only the hue
    // survives; LightOnDark value 255, saturation 127 below hue 210 and from
    // 270, trunc(102 + 25 (h - 210) / 60) between; DarkOnLight HSV(h, 255,
    // 153); opaque; a grey unchanged.
    #[test]
    fn highlight_from_color_keeps_only_the_hue() {
        let lod = ColorScheme::LightOnDark;
        let dol = ColorScheme::DarkOnLight;
        // Red (hue 0): HSV(0, 127, 255) and HSV(0, 255, 153), opaque.
        let red = Rgba::from_rgba(0x80, 0, 0, 0x40);
        assert_eq!(highlight_from_color(red, lod), Rgba::rgb(255, 128, 128));
        assert_eq!(highlight_from_color(red, dol), Rgba::rgb(153, 0, 0));
        // The input's saturation and value do not count.
        assert_eq!(
            highlight_from_color(Rgba::rgb(0xff, 0xc0, 0xc0), lod),
            Rgba::rgb(255, 128, 128)
        );
        // Blue (hue 240): saturation trunc(102 + 12.5) = 114.
        assert_eq!(
            highlight_from_color(Rgba::rgb(0, 0, 0xff), lod),
            Rgba::rgb(141, 141, 255)
        );
        // A grey is returned as it is, alpha included.
        let grey = Rgba::from_rgba(0x80, 0x80, 0x80, 0x80);
        assert_eq!(highlight_from_color(grey, lod), grey);
        assert_eq!(highlight_from_color(grey, dol), grey);
    }

    // Silica's remap float form (3-look.adoc, B16 Theme Q2): per segment
    // t = (h - L.h) / (U.h - L.h), then trunc(fma(1 - t, L, t U)). Dark
    // seeds 210/127/255, 210/102/255, 270/127/255: below 210 the segment
    // runs from 270 - 360 to 210, from 270 it runs to 210 + 360.
    #[allow(clippy::cast_possible_truncation)]
    fn native_light_on_dark(h: i32) -> (i32, i32) {
        let (lh, ls, uh, us) = if h < 210 {
            (-90, 127, 210, 127)
        } else if h < 270 {
            (210, 102, 270, 127)
        } else {
            (270, 127, 570, 127)
        };
        let t = f64::from(h - lh) / f64::from(uh - lh);
        let mix = |a: i32, b: i32| (1.0 - t).mul_add(f64::from(a), t * f64::from(b)) as i32;
        (mix(ls, us), mix(255, 255))
    }

    #[test]
    fn highlight_saturation_follows_the_seeds_at_every_hue() {
        for degrees in 0..360 {
            // The hue the 8-bit colour has (a degree or so off at some hues).
            let c = from_hsv(degrees, 255, 255);
            let h = hue_degrees(c).unwrap();
            let (s, v) = native_light_on_dark(h);
            assert_eq!(
                highlight_from_color(c, ColorScheme::LightOnDark),
                from_hsv(h, s, v),
                "hue {h}"
            );
            assert_eq!(
                highlight_from_color(c, ColorScheme::DarkOnLight),
                from_hsv(h, 255, 153),
                "hue {h}"
            );
        }
    }

    // The fused form is one below the seed at some hues where L + t (U - L)
    // keeps it: the spec's examples h 3 -> 126/254, 6 and 20 -> 126/255,
    // 224 -> 107/254; 21 of the 360 hues in all.
    #[test]
    fn remap_rounds_once_like_silica() {
        // Inputs whose 8-bit hue is exactly h (from_hsv(6, 255, 255) is
        // #ff1900, hue 5.88: whole degree 5).
        for (c, h, s, v) in [
            (Rgba::rgb(0xff, 0x0d, 0), 3, 126, 254),
            (Rgba::rgb(0xff, 0x1a, 0), 6, 126, 255),
            (Rgba::rgb(0xff, 0x55, 0), 20, 126, 255),
            (Rgba::rgb(0, 0x44, 0xff), 224, 107, 254),
        ] {
            assert_eq!(hue_degrees(c), Some(h));
            assert_eq!(
                highlight_from_color(c, ColorScheme::LightOnDark),
                from_hsv(h, s, v),
                "hue {h}"
            );
        }
        // #ff5500 is hue 20 exactly: #ffab81 (L + t (U - L) gave #ffaa80).
        assert_eq!(
            highlight_from_color(Rgba::rgb(0xff, 0x55, 0), ColorScheme::LightOnDark),
            Rgba::rgb(0xff, 0xab, 0x81)
        );
        let below = (0..360)
            .filter(|&h| native_light_on_dark(h) != if (210..270).contains(&h) {
                (102 + 25 * (h - 210) / 60, 255)
            } else {
                (127, 255)
            })
            .count();
        assert_eq!(below, 21);
    }

    // Silica's secondaryHighlightFromColor: the input x 197/255, truncated,
    // + 58 on a light ambience; alpha the highlight's.
    #[test]
    fn secondary_highlight_scales_the_input() {
        let water = Rgba::rgb(0x7f, 0xf0, 0xfe);
        assert_eq!(
            secondary_highlight_from_color(water, ColorScheme::LightOnDark),
            Rgba::rgb(0x62, 0xb9, 0xc4)
        );
        let sailfish5 = Rgba::rgb(0xff, 0xad, 0x80);
        assert_eq!(
            secondary_highlight_from_color(sailfish5, ColorScheme::LightOnDark),
            Rgba::rgb(0xc5, 0x85, 0x62)
        );
        assert_eq!(
            secondary_highlight_from_color(Rgba::rgb(0, 0x55, 0xaa), ColorScheme::DarkOnLight),
            Rgba::rgb(58, 58 + 65, 58 + 131)
        );
        // Translucent input: the highlight's alpha (opaque); a grey keeps its own.
        let red = Rgba::from_rgba(0xff, 0, 0, 0x40);
        let s = secondary_highlight_from_color(red, ColorScheme::LightOnDark);
        assert_eq!(s, Rgba::rgb(197, 0, 0));
        let white = Rgba::from_rgba(0xff, 0xff, 0xff, 0x40);
        let g = secondary_highlight_from_color(white, ColorScheme::DarkOnLight);
        assert_eq!(g, white);
    }

    // Silica's HSV helpers drop the input's alpha (B12 Theme Q1).
    #[test]
    fn hsv_helpers_are_opaque() {
        let translucent = Rgba::from_rgba(0x7f, 0xf0, 0xfe, 0x40);
        for scheme in [ColorScheme::LightOnDark, ColorScheme::DarkOnLight] {
            assert_eq!(highlight_background_from_color(translucent, scheme).a, 255);
            assert_eq!(highlight_dimmer_from_color(translucent, scheme).a, 255);
        }
        let grey = Rgba::from_rgba(200, 200, 200, 0);
        assert_eq!(
            highlight_background_from_color(grey, ColorScheme::LightOnDark),
            Rgba::rgb(230, 230, 230)
        );
        assert_eq!(
            highlight_dimmer_from_color(grey, ColorScheme::LightOnDark),
            Rgba::rgb(51, 51, 51)
        );
    }

    #[test]
    fn highlight_background_is_the_saturated_hue() {
        let water =
            highlight_background_from_color(Rgba::rgb(0x7f, 0xf0, 0xfe), ColorScheme::LightOnDark);
        assert_eq!((water.r, water.g, water.b), (0, 204, 230));
        // Silica's: a grey has no hue, so the grey of value 0.9.
        let grey =
            highlight_background_from_color(Rgba::rgb(200, 200, 200), ColorScheme::LightOnDark);
        assert_eq!((grey.r, grey.g, grey.b), (230, 230, 230));
        // Light ambiences: full value; the dimmer at saturation 0.6, value 0.9.
        let red = Rgba::rgb(0xff, 0, 0);
        let bg = highlight_background_from_color(red, ColorScheme::DarkOnLight);
        assert_eq!((bg.r, bg.g, bg.b), (255, 0, 0));
        let dim = highlight_dimmer_from_color(red, ColorScheme::DarkOnLight);
        assert_eq!((dim.r, dim.g, dim.b), (230, 92, 92));
        // A dark highlight keeps the same value: no lightening first.
        let dark = highlight_background_from_color(Rgba::rgb(0x33, 0x66, 0x99), ColorScheme::LightOnDark);
        assert_eq!((dark.r, dark.g, dark.b), (0, 115, 230));
    }

    #[test]
    fn derived_colours_match_a_silica_phone() {
        // Highlight #80d9ff and what Silica derives from it on a phone,
        // as measured by Onyx (src/onyxsettings.cpp): background #00a1e6,
        // secondary #62a7c5, dimmer #002333. Within one step per channel.
        let h = Rgba::rgb(0x80, 0xd9, 0xff);
        let near = |c: Rgba, (r, g, b): (u8, u8, u8)| {
            c.r.abs_diff(r) <= 1 && c.g.abs_diff(g) <= 1 && c.b.abs_diff(b) <= 1
        };
        let bg = highlight_background_from_color(h, ColorScheme::LightOnDark);
        assert!(near(bg, (0x00, 0xa1, 0xe6)), "{bg:?}");
        let dim = highlight_dimmer_from_color(h, ColorScheme::LightOnDark);
        assert!(near(dim, (0x00, 0x23, 0x33)), "{dim:?}");
        let sec = secondary_highlight_from_color(h, ColorScheme::LightOnDark);
        assert!(near(sec, (0x62, 0xa7, 0xc5)), "{sec:?}");
    }

    #[test]
    fn derived_colours_move_towards_background() {
        let h = DEFAULT_HIGHLIGHT;
        let s = secondary_highlight_from_color(h, ColorScheme::LightOnDark);
        let d = highlight_dimmer_from_color(h, ColorScheme::LightOnDark);
        assert!(s.luminance() < h.luminance());
        assert!(d.luminance() < s.luminance());
        // Sailfish's water ambience: #7ff0fe -> #62b9c4.
        let w =
            secondary_highlight_from_color(Rgba::rgb(0x7f, 0xf0, 0xfe), ColorScheme::LightOnDark);
        assert!(w.r.abs_diff(0x62) <= 2 && w.g.abs_diff(0xb9) <= 2 && w.b.abs_diff(0xc4) <= 2);
    }
}
