// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// PageNavigation in Sailfish.Silica 1.0: the enum holder of
// private/pagenavigation.h under its Silica name, uncreatable as in Silica.
// Clean-room, from Keel's Silica specification (page stack, enum holders).
#ifndef KEEL_PAGENAVIGATIONTYPE_H
#define KEEL_PAGENAVIGATIONTYPE_H

#include "pagenavigation.h"

#include <QtQml/qqmlregistration.h>

struct KeelPageNavigationForeign
{
    Q_GADGET
    QML_FOREIGN(KeelPageNavigation)
    QML_NAMED_ELEMENT(PageNavigation)
    QML_UNCREATABLE("PageNavigation is an enum holder")
};

#endif // KEEL_PAGENAVIGATIONTYPE_H
