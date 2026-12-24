// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// The "theme" image provider and theme icons in a light ambience, on an icon
// directory the test writes (KEEL_THEME_ICON_DIRS):
//   - a name the theme has only as colour scheme variants
//     (icon-m-file-pdf-dark / -light) resolves to the ambience's variant;
//   - a missing icon falls back to a substitute (icon-l-video ->
//     icon-m-video, scaled to the icon-l size);
//   - icons from icons-monochrome are drawn in the primary colour, others
//     as they are; a primary colour change re-tints shown icons in place;
//   - icons-monochrome is searched before icons, and "?<color>&grayscale_only"
//     recolours only the icons found there;
//   - in a light ambience, IconTextSwitch's (HighlightImage's) white
//     monochrome icon is drawn in the primary colour, not white (by the
//     provider, followed from Keel.Ambience).

#include <QDir>
#include <QImage>
#include <QMetaMethod>
#include <QPainter>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickTextureFactory>
#include <QQuickWindow>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QtTest>

#include <memory>

#include "themeimageprovider.h"

namespace {

QImage glyph(const QColor &c, int size = 64)
{
    QImage img(size, size, QImage::Format_ARGB32_Premultiplied);
    img.fill(Qt::transparent);
    QPainter p(&img);
    p.fillRect(QRect(size / 4, size / 4, size / 2, size / 2), c);
    return img;
}

QMetaMethod signalNamed(const QObject *object, const char *name)
{
    const QMetaObject *mo = object->metaObject();
    for (int i = 0; i < mo->methodCount(); ++i) {
        const QMetaMethod m = mo->method(i);
        if (m.methodType() == QMetaMethod::Signal && m.name() == name)
            return m;
    }
    return QMetaMethod();
}

} // namespace

class tst_ThemeIcons : public QObject
{
    Q_OBJECT

private slots:
    // The primary colour is process-wide: each case starts from white (a
    // dark ambience's, the provider's default).
    void init() { KeelThemeImageProvider::setPrimaryColor(Qt::white); }

    void initTestCase()
    {
        QVERIFY(m_dir.isValid());
        const QString d = m_dir.path();
        QVERIFY(glyph(Qt::white).save(d + QStringLiteral("/icon-m-file-pdf-dark.png")));
        QVERIFY(glyph(QColor(40, 40, 40)).save(d + QStringLiteral("/icon-m-file-pdf-light.png")));
        QVERIFY(glyph(Qt::white).save(d + QStringLiteral("/icon-m-video.png")));
        QVERIFY(glyph(Qt::white).save(d + QStringLiteral("/icon-m-keeltest-mono.png")));
        QVERIFY(glyph(QColor(220, 30, 30)).save(d + QStringLiteral("/icon-m-keeltest-colour.png")));
        // One of the theme's monochrome icons: in an icons-monochrome directory.
        QVERIFY(QDir(d).mkpath(QStringLiteral("icons-monochrome")));
        QVERIFY(glyph(Qt::white).save(d + QStringLiteral("/icons-monochrome/icon-m-keeltest-glyph.png")));
        qputenv("KEEL_THEME_ICON_DIRS", (d + QStringLiteral(":") + d + QStringLiteral("/icons-monochrome")).toLocal8Bit());
    }

    void schemeVariants()
    {
        KeelThemeImageProvider provider;
        provider.setLightScheme(false);
        QCOMPARE(provider.resolveAlias(QStringLiteral("icon-m-file-pdf")), QStringLiteral("icon-m-file-pdf-dark"));
        provider.setLightScheme(true);
        QCOMPARE(provider.resolveAlias(QStringLiteral("icon-m-file-pdf")), QStringLiteral("icon-m-file-pdf-light"));
        QSize size;
        const QImage img = provider.requestImage(QStringLiteral("icon-m-file-pdf"), &size, QSize());
        QCOMPARE(size, QSize(64, 64));
        QCOMPARE(QColor(img.pixel(32, 32)), QColor(40, 40, 40));
        // An icon the theme has as it is is not replaced.
        QCOMPARE(provider.resolveAlias(QStringLiteral("icon-m-video")), QStringLiteral("icon-m-video"));
    }

    void ratioDirectories()
    {
        // The Sailfish theme's z<ratio> directories follow the pixel ratio
        // (dconf's theme_pixel_ratio, through Keel.Ambience), and its
        // monochrome icons (icon-m-search, graphic-busyindicator-*) live in
        // icons-monochrome.
        KeelThemeImageProvider provider;
        provider.setPixelRatio(1.5);
        const QStringList dirs = provider.searchDirectories();
        QVERIFY(dirs.contains(QStringLiteral("/usr/share/themes/sailfish-default/silica/z1.5/icons")));
        QVERIFY(dirs.contains(QStringLiteral("/usr/share/themes/sailfish-default/silica/z1.5/icons-monochrome")));
        provider.setPixelRatio(2.0);
        QVERIFY(provider.searchDirectories().contains(
                QStringLiteral("/usr/share/themes/sailfish-default/silica/z2.0/icons-monochrome")));
        provider.setPixelRatio(1.75);
        QVERIFY(provider.searchDirectories().contains(
                QStringLiteral("/usr/share/themes/sailfish-default/silica/z1.75/icons")));
        // Stand-ins are drawn at the ratio too.
        QSize size;
        provider.setPixelRatio(1.5);
        QCOMPARE(provider.requestImage(QStringLiteral("icon-m-nothing-like-this"), &size, QSize()).size(),
                 QSize(96, 96));
    }

    void substitutes()
    {
        KeelThemeImageProvider provider;
        QCOMPARE(provider.resolveAlias(QStringLiteral("icon-l-video")), QStringLiteral("icon-m-video"));
        QSize size;
        const QImage img = provider.requestImage(QStringLiteral("icon-l-video"), &size, QSize());
        QCOMPARE(size, QSize(96, 96)); // the icon-l size class
        QCOMPARE(QColor(img.pixel(48, 48)), QColor(Qt::white));
        // A file type icon the theme lacks altogether ends at one it has
        // (icon-m-file-spreadsheet -> -document -> -other -> icon-m-document
        // here missing too, so the name is kept and the stand-in drawn).
        QCOMPARE(provider.resolveAlias(QStringLiteral("icon-m-file-image")), QStringLiteral("icon-m-file-image"));
        QCOMPARE(provider.resolveAlias(QStringLiteral("icon-m-nothing-like-this")), QStringLiteral("icon-m-nothing-like-this"));
    }

    void monochromeTint()
    {
        // As in Silica: without a colour, an icon from icons-monochrome is
        // drawn in the primary colour, any other (even a grey one) as it is.
        KeelThemeImageProvider provider;
        KeelThemeImageProvider::setPrimaryColor(QColor(QStringLiteral("#202020")));
        QSize size;
        QImage mono = provider.requestImage(QStringLiteral("icon-m-keeltest-glyph"), &size, QSize());
        QCOMPARE(QColor(mono.pixel(32, 32)).name(), QStringLiteral("#202020"));
        QImage grey = provider.requestImage(QStringLiteral("icon-m-keeltest-mono"), &size, QSize());
        QCOMPARE(QColor(grey.pixel(32, 32)), QColor(Qt::white));
        QImage colour = provider.requestImage(QStringLiteral("icon-m-keeltest-colour"), &size, QSize());
        QCOMPARE(QColor(colour.pixel(32, 32)), QColor(220, 30, 30));
        // A plain tint recolours any icon.
        colour = provider.requestImage(QStringLiteral("icon-m-keeltest-colour?#202020"), &size, QSize());
        QCOMPARE(QColor(colour.pixel(32, 32)).name(), QStringLiteral("#202020"));
    }

    // As in Silica (look spec, B18): the URL carries no colour; a primary
    // colour change re-tints the icons already shown in place (no new
    // request, no source or status change) on the next frame, and a texture
    // factory made before the change gives the new colour when used after.
    void primaryTintAndRetint()
    {
        KeelThemeImageProvider::setPrimaryColor(QColor(QStringLiteral("#202020")));
        QQmlEngine engine;
        auto *provider = new KeelThemeImageProvider;
        engine.addImageProvider(QStringLiteral("theme"), provider);
        QQmlComponent component(&engine);
        component.setData(
            "import QtQuick\n"
            "Item {\n"
            "    width: 128; height: 64\n"
            "    Image { objectName: \"mono\"; cache: false; source: \"image://theme/icon-m-keeltest-glyph\" }\n"
            "    Image { objectName: \"colour\"; x: 64; cache: false; source: \"image://theme/icon-m-keeltest-colour\" }\n"
            "}\n",
            QUrl(QStringLiteral("file:///tst_themeicons_retint.qml")));
        QScopedPointer<QObject> obj(component.create());
        QVERIFY2(obj, qPrintable(component.errorString()));
        auto *root = qobject_cast<QQuickItem *>(obj.data());
        auto *mono = root->findChild<QQuickItem *>(QStringLiteral("mono"));
        QVERIFY(mono);
        QCOMPARE(mono->property("status").toInt(), 1 /* Image.Ready */);
        QSignalSpy statusSpy(mono, signalNamed(mono, "statusChanged"));
        QSignalSpy sourceSpy(mono, signalNamed(mono, "sourceChanged"));
        QVERIFY(statusSpy.isValid() && sourceSpy.isValid());

        QQuickWindow window;
        window.resize(128, 64);
        root->setParentItem(window.contentItem());
        window.show();
        QVERIFY(QTest::qWaitForWindowExposed(&window));
        QTRY_COMPARE(QColor(window.grabWindow().pixel(32, 32)).name(), QStringLiteral("#202020"));
        QCOMPARE(QColor(window.grabWindow().pixel(96, 32)), QColor(220, 30, 30));

        QSize size;
        std::unique_ptr<QQuickTextureFactory> before(
                provider->requestTexture(QStringLiteral("icon-m-keeltest-glyph"), &size, QSize()));
        QVERIFY(before);
        QCOMPARE(size, QSize(64, 64));
        QCOMPARE(QColor(before->image().pixel(32, 32)).name(), QStringLiteral("#202020"));

        KeelThemeImageProvider::setPrimaryColor(QColor(QStringLiteral("#e0e0e0")));
        QTRY_COMPARE(QColor(window.grabWindow().pixel(32, 32)).name(), QStringLiteral("#e0e0e0"));
        QCOMPARE(QColor(window.grabWindow().pixel(96, 32)), QColor(220, 30, 30));
        QCOMPARE(statusSpy.count(), 0);
        QCOMPARE(sourceSpy.count(), 0);
        QCOMPARE(QColor(before->image().pixel(32, 32)).name(), QStringLiteral("#e0e0e0"));
        root->setParentItem(nullptr);
    }

    // As in Silica (look spec, HighlightImageBase B16 Q4): the theme's
    // icons-monochrome directory is searched before icons, and
    // "?<colour>&grayscale_only" recolours a monochrome icon but leaves a
    // full-colour one as it is.
    void monochromeDirectoryFirst()
    {
        KeelThemeImageProvider provider;
        provider.setPixelRatio(1.0);
        const QStringList dirs = provider.searchDirectories();
        const int mono = dirs.indexOf(QStringLiteral("/usr/share/themes/sailfish-default/silica/z1.0/icons-monochrome"));
        const int plain = dirs.indexOf(QStringLiteral("/usr/share/themes/sailfish-default/silica/z1.0/icons"));
        QVERIFY(mono >= 0 && plain >= 0);
        QVERIFY2(mono < plain, "icons-monochrome first");
    }

    void grayscaleOnly()
    {
        KeelThemeImageProvider provider;
        QSize size;
        QImage img = provider.requestImage(QStringLiteral("icon-m-keeltest-glyph?#202020&grayscale_only"), &size,
                                           QSize());
        QCOMPARE(size, QSize(64, 64));
        QCOMPARE(QColor(img.pixel(32, 32)).name(), QStringLiteral("#202020"));
        img = provider.requestImage(QStringLiteral("icon-m-keeltest-colour?#202020&grayscale_only"), &size, QSize());
        QCOMPARE(QColor(img.pixel(32, 32)), QColor(220, 30, 30));
        // The folder alone decides (no pixel test): a grey icon outside
        // icons-monochrome is full colour and stays as it is.
        img = provider.requestImage(QStringLiteral("icon-m-keeltest-mono?#202020&grayscale_only"), &size, QSize());
        QCOMPARE(QColor(img.pixel(32, 32)), QColor(Qt::white));
        // Without the flag any icon takes the colour.
        img = provider.requestImage(QStringLiteral("icon-m-keeltest-colour?#202020"), &size, QSize());
        QCOMPARE(QColor(img.pixel(32, 32)).name(), QStringLiteral("#202020"));
    }

    // As in Silica (look spec, Theme.patternImage default; background spec,
    // Differences 24/12): image://theme/graphic-shader-texture, the glass
    // pattern tile, comes from the theme's unscaled silica/icons folder,
    // whatever the pixel ratio, as it is (a full-colour icon: no primary
    // tint).
    void patternTileFromUnscaledIcons()
    {
        QTemporaryDir root;
        QVERIFY(root.isValid());
        QVERIFY(QDir(root.path()).mkpath(QStringLiteral("silica/icons")));
        QImage tile(16, 16, QImage::Format_ARGB32);
        tile.fill(Qt::transparent);
        tile.setPixel(3, 5, qRgba(255, 255, 255, 255));
        QVERIFY(tile.save(root.path() + QStringLiteral("/silica/icons/graphic-shader-texture.png")));
        qputenv("KEEL_THEME_ROOT", root.path().toLocal8Bit());
        KeelThemeImageProvider provider;
        provider.setPixelRatio(1.5);
        KeelThemeImageProvider::setPrimaryColor(QColor(QStringLiteral("#202020")));
        QSize size;
        const QImage img = provider.requestImage(QStringLiteral("graphic-shader-texture"), &size, QSize())
                                   .convertToFormat(QImage::Format_ARGB32);
        qunsetenv("KEEL_THEME_ROOT");
        QCOMPARE(size, QSize(16, 16));
        QCOMPARE(QColor::fromRgba(img.pixel(3, 5)), QColor(255, 255, 255, 255));
        QCOMPARE(qAlpha(img.pixel(0, 0)), 0);
    }

    // Without the Sailfish theme: Keel's own tile of the same statistics
    // (16 x 16, white, mean alpha ~0.166), not a 1 x 1 blank.
    void patternTileStandIn()
    {
        QTemporaryDir root; // a theme folder without the tile
        QVERIFY(root.isValid());
        qputenv("KEEL_THEME_ROOT", root.path().toLocal8Bit());
        KeelThemeImageProvider provider;
        KeelThemeImageProvider::setPrimaryColor(QColor(QStringLiteral("#202020")));
        QSize size;
        const QImage img = provider.requestImage(QStringLiteral("graphic-shader-texture"), &size, QSize())
                                   .convertToFormat(QImage::Format_ARGB32);
        qunsetenv("KEEL_THEME_ROOT");
        QCOMPARE(size, QSize(16, 16));
        double alpha = 0;
        int lit = 0;
        for (int y = 0; y < img.height(); ++y) {
            for (int x = 0; x < img.width(); ++x) {
                const QRgb p = img.pixel(x, y);
                alpha += qAlpha(p) / 255.0;
                if (qAlpha(p) > 0) {
                    ++lit;
                    // White, not the primary colour.
                    QVERIFY2(qRed(p) > 250 && qGreen(p) > 250 && qBlue(p) > 250,
                             qPrintable(QColor::fromRgba(p).name(QColor::HexArgb)));
                }
            }
        }
        alpha /= img.width() * img.height();
        QVERIFY2(alpha > 0.15 && alpha < 0.18, qPrintable(QString::number(alpha)));
        QVERIFY(lit > 0);
    }

    void iconTextSwitchInLightAmbience()
    {
        QQmlEngine engine;
        engine.addImportPath(QStringLiteral(KEEL_QML_DIR));
        QQmlComponent component(&engine);
        component.setData(
            "import QtQuick\n"
            "import Sailfish.Silica 1.0\n"
            "import Keel 1.0\n"
            "Item {\n"
            "    width: 540; height: 200\n"
            "    property bool light: false\n"
            "    Component.onCompleted: {\n"
            "        Ambience.applyForwarded(\"/desktop/jolla/theme/color_scheme=darkonlight\\n/desktop/jolla/theme/color/highlight=#0060a8\\n\")\n"
            "        light = Theme.colorScheme === Theme.DarkOnLight\n"
            "    }\n"
            "    Rectangle { anchors.fill: parent; color: \"#d8dee4\" }\n"
            "    IconTextSwitch {\n"
            "        objectName: \"switch\"\n"
            "        width: parent.width\n"
            "        text: \"Wi-Fi\"\n"
            "        icon.source: \"image://theme/icon-m-keeltest-glyph\"\n"
            "    }\n"
            "}\n",
            QUrl(QStringLiteral("file:///tst_themeicons.qml")));
        QScopedPointer<QObject> obj(component.create());
        QVERIFY2(obj, qPrintable(component.errorString()));
        QVERIFY(obj->property("light").toBool());
        QQuickWindow window;
        window.resize(540, 200);
        auto *root = qobject_cast<QQuickItem *>(obj.data());
        root->setParentItem(window.contentItem());
        window.show();
        QVERIFY(QTest::qWaitForWindowExposed(&window));
        auto *sw = root->findChild<QQuickItem *>(QStringLiteral("switch"));
        QVERIFY(sw);
        auto *icon = qvariant_cast<QQuickItem *>(sw->property("icon"));
        QVERIFY(icon);
        QTRY_COMPARE(icon->property("status").toInt(), 1 /* Image.Ready */);
        // The glyph's centre, in window coordinates.
        const QPointF c = icon->mapToScene(QPointF(icon->width() / 2, icon->height() / 2));
        QTRY_VERIFY_WITH_TIMEOUT(qGray(window.grabWindow().pixel(c.toPoint())) < 100, 5000);
    }

private:
    QTemporaryDir m_dir;
};

QTEST_MAIN(tst_ThemeIcons)
#include "tst_themeicons.moc"
