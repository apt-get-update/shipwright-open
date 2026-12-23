// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Plugin class for Sailfish.Silica. Registers the module's declarative types
// (QML files, Clipboard, EnterKey; Theme is Keel.SilicaCore's, which this
// module re-exports: coreplugin.cpp) and installs the "theme" image provider on
// each engine that imports the module, the "keelambience" image provider
// (ambienceimageprovider.h), the `screen` context property and the
// translations of Silica's BSD QML strings (translator.h). It also sets the
// press-and-hold interval of the app (Qt.styleHints) to the phone's 600 ms:
// Qt's default is 800, so every pressAndHold (a list item's context menu)
// came 200 ms late. And it sets Qt's start drag distance to Theme's at once,
// before any item reads it (themerules.h).

#include "ambienceimageprovider.h"
#include "keeldconf.h"
#include "screen.h"
#include "themerules.h"
#include "themeimageprovider.h"
#include "translator.h"
#include "windowdefaults.h"

#include <QGuiApplication>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQmlEngineExtensionPlugin>
#include <QPointer>
#include <QStyleHints>
#include <QTimer>

extern void qml_register_types_Sailfish_Silica();

// Keeps the provider's colour scheme (it picks <name>-light / <name>-dark
// icon variants), primary colour (the tint of monochrome icons) and pixel
// ratio (z<ratio> icon directories) in step with the engine's Keel.Ambience
// singleton.
class KeelThemeSchemeFollower : public QObject
{
    Q_OBJECT
public:
    KeelThemeSchemeFollower(QObject *ambience, KeelThemeImageProvider *provider)
        : QObject(ambience), m_ambience(ambience), m_provider(provider)
    {
        update();
        connect(ambience, SIGNAL(ambienceChanged()), this, SLOT(update()));
    }

public slots:
    // Theme.ColorScheme: 0 LightOnDark, 1 DarkOnLight. The provider is owned
    // by the engine, which outlives its singletons (and so this object).
    void update()
    {
        m_provider->setLightScheme(m_ambience->property("colorScheme").toInt() == 1);
        // As in Silica: monochrome icons are drawn in the primary colour;
        // a change re-tints the icons already shown.
        const QColor primary = QColor::fromString(m_ambience->property("primaryColor").toString());
        if (primary.isValid())
            KeelThemeImageProvider::setPrimaryColor(primary);
        // The theme's z<ratio> icons (dconf's theme_pixel_ratio on a phone).
        const double ratio = m_ambience->property("pixelRatio").toDouble();
        if (ratio > 0)
            m_provider->setPixelRatio(ratio);
    }

private:
    QObject *m_ambience;
    KeelThemeImageProvider *m_provider;
};

// Keel's Ambience on this engine, or null while Keel cannot be loaded:
// through the engine's own import paths (qmlTypeId() resolves a type no
// document has loaded yet with a temporary engine, which misses an -import
// or addImportPath() one).
static QObject *keelAmbience(QQmlEngine *engine)
{
#if QT_VERSION >= QT_VERSION_CHECK(6, 5, 0)
    return engine->singletonInstance<QObject *>("Keel", "Ambience");
#else
    const int id = qmlTypeId("Keel", 1, 0, "Ambience");
    return id >= 0 ? engine->singletonInstance<QObject *>(id) : nullptr;
#endif
}

static void followAmbience(QQmlEngine *engine, KeelThemeImageProvider *provider, int attempt = 0)
{
    // Not on the first call, from initializeEngine(): a lookup through the
    // engine's type loader while it imports this module re-enters it.
    if (QObject *ambience = attempt > 0 ? keelAmbience(engine) : nullptr) {
        new KeelThemeSchemeFollower(ambience, provider);
        return;
    }
    // Keel (a dependency of this module) may register its types only after
    // this plugin: try again once the event loop runs.
    if (attempt < 50) {
        QPointer<QQmlEngine> e(engine);
        QTimer::singleShot(attempt ? 20 : 0, engine, [e, provider, attempt] {
            if (e)
                followAmbience(e, provider, attempt + 1);
        });
    }
}

// The pixel ratio Theme will have, from the sources it reads (Keel.Ambience
// at its start, then the screen; plugin/src/config.rs for the order): a
// KEEL_THEME_ override, else direct mode's dconf, else the ambience
// keel-shell forwarded, else on a phone the screen width, else 1. A later
// ambience (keel-shell's D-Bus) reaches Theme, which sets the hint again.
static qreal startPixelRatio()
{
    using namespace keel::theme;
    qreal ratio = overridePixelRatio();
    const bool underShell = qEnvironmentVariable("KEEL_SHELL") == QLatin1String("1");
    const bool direct = !underShell && qEnvironmentVariable("KEEL_DIRECT") == QLatin1String("1");
    if (ratio <= 0 && direct && keel::dconf::available())
        ratio = parsePixelRatio(keel::dconf::read(QStringLiteral("/desktop/sailfish/silica/theme_pixel_ratio")));
    if (ratio <= 0)
        ratio = forwardedPixelRatio();
    if (ratio <= 0 && (underShell || direct))
        ratio = screenPixelRatio(screenWidth(QGuiApplication::primaryScreen()));
    return ratio > 0 ? ratio : 1.0;
}

class SailfishSilicaPlugin : public QQmlEngineExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlEngineExtensionInterface_iid)

public:
    explicit SailfishSilicaPlugin(QObject *parent = nullptr)
        : QQmlEngineExtensionPlugin(parent)
    {
        volatile auto registration = &qml_register_types_Sailfish_Silica;
        Q_UNUSED(registration)
    }

    void initializeEngine(QQmlEngine *engine, const char *uri) override
    {
        Q_UNUSED(uri)
        if (!engine->imageProvider(QStringLiteral("theme"))) {
            auto *provider = new KeelThemeImageProvider;
            engine->addImageProvider(QStringLiteral("theme"), provider);
            followAmbience(engine, provider);
        }
        if (!engine->imageProvider(QStringLiteral("keelambience")))
            engine->addImageProvider(QStringLiteral("keelambience"), new KeelAmbienceImageProvider);
        // Silica's BSD QML reads `screen.sizeCategory` (lower case): the
        // Screen singleton as a context property of the engine.
        if (!engine->rootContext()->contextProperty(QStringLiteral("screen")).isValid())
            engine->rootContext()->setContextProperty(QStringLiteral("screen"), new KeelScreen(engine));
        if (!engine->rootContext()->contextProperty(QStringLiteral("__silica_applicationwindow_instance")).isValid())
            engine->rootContext()->setContextProperty(QStringLiteral("__silica_applicationwindow_instance"),
                                                      new KeelWindowDefaults(engine));
        keel::installSilicaTranslations();
        // Measured on the phone (Qt.styleHints.mousePressAndHoldInterval).
        QGuiApplication::styleHints()->setMousePressAndHoldInterval(600);
        // Qt's start drag distance is Theme's (Silica's platform reports it
        // to Qt at start), set while the module is imported, before any item
        // reads it: Theme itself needs Keel.Ambience, not registered yet
        // here. Once per process: after that Theme keeps it.
        static bool distanceSet = false;
        if (!distanceSet) {
            distanceSet = true;
            QGuiApplication::styleHints()->setStartDragDistance(keel::theme::startDragDistance(startPixelRatio()));
        }
    }
};

#include "silicaplugin.moc"
