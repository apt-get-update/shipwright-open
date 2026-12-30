// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// RoundedCorner in Sailfish.Silica 1.0: the type of Screen's four corners
// (screen.h). Its own header, because Keel.SilicaScreen builds screen.h too
// and is not to export the name: Qt Quick 2.x shims re-export that module.
#ifndef KEEL_ROUNDEDCORNERTYPE_H
#define KEEL_ROUNDEDCORNERTYPE_H

#include "screen.h"

#include <QtQml/qqmlregistration.h>

struct KeelRoundedCornerForeign
{
    Q_GADGET
    QML_FOREIGN(KeelRoundedCorner)
    QML_NAMED_ELEMENT(RoundedCorner)
    QML_UNCREATABLE("RoundedCorner is the type of Screen's corners")
};

#endif // KEEL_ROUNDEDCORNERTYPE_H
