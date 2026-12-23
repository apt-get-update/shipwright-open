// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// PageNavigation (Sailfish.Silica 1.0): Silica's enum holder for page
// navigation, a native type that QML cannot create.
// Clean-room, from Keel's Silica specification (page stack, enum holders).
//
//   Navigation  NoNavigation (also None) 0, Back 1, Forward 2
//   Direction   NoDirection 0, Up 1, Down 2, Left 3, Right 4
//   Style       Horizontal 0, Vertical 1
//
// PageStackBase's navigationStyle (pagestackgesture.h) is typed with Style,
// so this class's moc output goes into both plugins: Sailfish.Silica
// exports it as PageNavigation (silicaplugin.cpp) and Sailfish.Silica.private
// keeps it anonymous, as the type of that property (pagestackgesture.h).
// The header itself registers nothing.
#ifndef KEEL_PAGENAVIGATION_H
#define KEEL_PAGENAVIGATION_H

#include <QObject>

class KeelPageNavigation : public QObject
{
    Q_OBJECT
public:
    enum Navigation { NoNavigation = 0, None = NoNavigation, Back = 1, Forward = 2 };
    Q_ENUM(Navigation)
    enum Direction { NoDirection = 0, Up = 1, Down = 2, Left = 3, Right = 4 };
    Q_ENUM(Direction)
    enum Style { Horizontal = 0, Vertical = 1 };
    Q_ENUM(Style)

    explicit KeelPageNavigation(QObject *parent = nullptr) : QObject(parent) { }
};

#endif // KEEL_PAGENAVIGATION_H
