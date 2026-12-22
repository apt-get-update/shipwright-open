// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Theme's values when no Keel.Ambience is found (an engine without Keel's
// import path): Silica's own defaults, design/silica-spec/3-look.adoc
// "Constants — fixed ctor values".

#include <QtTest>
#include <QQmlEngine>

#include "theme.h"

class tst_ThemeFallback : public QObject
{
    Q_OBJECT

private slots:
    // Silica's no-ambience highlightBackgroundOpacity is 0.3, not 0.
    void highlightBackgroundOpacity()
    {
        QQmlEngine engine;
        engine.setImportPathList({});
        KeelTheme theme(&engine);
        QCOMPARE(theme.highlightBackgroundOpacity(), 0.3);
    }
};

QTEST_MAIN(tst_ThemeFallback)
#include "tst_themefallback.moc"
