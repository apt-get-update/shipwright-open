// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Plugin class for Sailfish.Silica.Background: registers the module's types
// (QML files) and installs the "silica-square" image provider on each engine
// that imports the module (squareimageprovider.h), as Silica's
// Background plugin does (design/silica-spec/6-background-gpu.adoc,
// sections 1 and 8).

#include "squareimageprovider.h"

#include <QQmlEngine>
#include <QQmlEngineExtensionPlugin>

extern void qml_register_types_Sailfish_Silica_Background();

class SailfishSilicaBackgroundPlugin : public QQmlEngineExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlEngineExtensionInterface_iid)

public:
    explicit SailfishSilicaBackgroundPlugin(QObject *parent = nullptr)
        : QQmlEngineExtensionPlugin(parent)
    {
        volatile auto registration = &qml_register_types_Sailfish_Silica_Background;
        Q_UNUSED(registration)
    }

    void initializeEngine(QQmlEngine *engine, const char *uri) override
    {
        Q_UNUSED(uri)
        if (!engine->imageProvider(QStringLiteral("silica-square")))
            engine->addImageProvider(QStringLiteral("silica-square"), new KeelSquareImageProvider);
    }
};

#include "backgroundplugin.moc"
