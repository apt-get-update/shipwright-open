// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// Clean-room; see windowbackground.h.

#include "windowbackground.h"
#include "keeltheme.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickWindow>

static const char defaultFilter[] = "glassBlur";
static const char defaultMaterial[] = "glass";

KeelWindowBackground::KeelWindowBackground(QObject *parent)
    : QObject(parent)
    , m_followedFilter(QLatin1String(defaultFilter))
    , m_followedMaterial(QLatin1String(defaultMaterial))
{
}

KeelWindowBackground::~KeelWindowBackground()
{
    delete m_window.data();
}

void KeelWindowBackground::classBegin()
{
    m_complete = false;
}

void KeelWindowBackground::componentComplete()
{
    m_complete = true;
    if (QObject *theme = keel::theme(this)) {
        m_theme = theme;
        connect(theme, SIGNAL(wallpaperFilterChanged()), this, SLOT(themeChanged()));
        connect(theme, SIGNAL(backgroundMaterialChanged()), this, SLOT(themeChanged()));
        connect(theme, SIGNAL(wallpaperOverlayColorChanged()), this, SLOT(themeChanged()));
        themeChanged();
    }
    maybeCreateWindow();
}

QString KeelWindowBackground::themeString(const char *name, const QString &fallback) const
{
    const QString value = m_theme ? m_theme->property(name).toString() : QString();
    return value.isEmpty() ? fallback : value;
}

void KeelWindowBackground::themeChanged()
{
    const QString filter = themeString("_wallpaperFilter", QLatin1String(defaultFilter));
    if (filter != m_followedFilter) {
        m_followedFilter = filter;
        if (!m_filterSet)
            emit filterChanged();
    }
    const QString material = themeString("_backgroundMaterial", QLatin1String(defaultMaterial));
    if (material != m_followedMaterial) {
        m_followedMaterial = material;
        if (!m_materialSet)
            emit materialChanged();
    }
    const QVariant overlay = m_theme ? m_theme->property("_wallpaperOverlayColor") : QVariant();
    if (overlay.isValid()) {
        const QColor color = overlay.value<QColor>();
        if (color != m_followedColor) {
            m_followedColor = color;
            if (!m_colorSet)
                emit colorChanged();
        }
    }
}

void KeelWindowBackground::setWallpaper(const QJSValue &wallpaper)
{
    if (m_wallpaper.strictlyEquals(wallpaper))
        return;
    m_wallpaper = wallpaper;
    emit wallpaperChanged();
    maybeCreateWindow();
}

void KeelWindowBackground::setImage(const QUrl &image)
{
    if (m_image == image)
        return;
    m_image = image;
    emit imageChanged();
}

QString KeelWindowBackground::filter() const
{
    return m_filterSet ? m_filter : m_followedFilter;
}

void KeelWindowBackground::setFilter(const QString &filter)
{
    const QString before = this->filter();
    m_filterSet = true;
    m_filter = filter;
    if (before != filter)
        emit filterChanged();
}

void KeelWindowBackground::resetFilter()
{
    if (!m_filterSet)
        return;
    const QString before = filter();
    m_filterSet = false;
    if (before != filter())
        emit filterChanged();
}

QColor KeelWindowBackground::color() const
{
    return m_colorSet ? m_color : m_followedColor;
}

void KeelWindowBackground::setColor(const QColor &color)
{
    const bool wasSet = m_colorSet;
    const QColor before = this->color();
    m_colorSet = true;
    m_color = color;
    if (before != color)
        emit colorChanged();
    if (!wasSet || before != color)
        emit attributesChanged();
}

void KeelWindowBackground::resetColor()
{
    if (!m_colorSet)
        return;
    const QColor before = color();
    m_colorSet = false;
    if (before != color())
        emit colorChanged();
    emit attributesChanged();
}

QString KeelWindowBackground::material() const
{
    return m_materialSet ? m_material : m_followedMaterial;
}

void KeelWindowBackground::setMaterial(const QString &material)
{
    const bool wasSet = m_materialSet;
    const QString before = this->material();
    m_materialSet = true;
    m_material = material;
    if (before != material)
        emit materialChanged();
    if (!wasSet || before != material)
        emit attributesChanged();
}

void KeelWindowBackground::resetMaterial()
{
    if (!m_materialSet)
        return;
    const QString before = material();
    m_materialSet = false;
    if (before != material())
        emit materialChanged();
    emit attributesChanged();
}

void KeelWindowBackground::setWindowComponent(QQmlComponent *component)
{
    if (m_windowComponent == component)
        return;
    m_windowComponent = component;
    emit windowComponentChanged();
    maybeCreateWindow();
}

QWindow *KeelWindowBackground::appWindow() const
{
    for (QObject *o = parent(); o; o = o->parent()) {
        if (auto *item = qobject_cast<QQuickItem *>(o))
            return item->window();
        if (auto *window = qobject_cast<QWindow *>(o))
            return window;
    }
    return nullptr;
}

void KeelWindowBackground::updateParentWindow()
{
    if (m_window)
        m_window->setProperty("parentWindow", QVariant::fromValue<QWindow *>(appWindow()));
}

void KeelWindowBackground::maybeCreateWindow()
{
    if (!m_complete || m_windowCreated || !m_windowComponent || m_wallpaper.isUndefined())
        return;
    QQmlComponent *component = m_windowComponent;
    QQmlContext *outer = component->creationContext() ? component->creationContext() : qmlContext(this);
    if (!outer)
        return;
    m_windowCreated = true;
    // "Instantiated in its own context" (6-background-gpu.adoc section 9):
    // a child of the component's creation context. A component from a QML
    // file with `pragma ComponentBehavior: Bound` (Keel's
    // ApplicationWindow.qml) can only be instantiated in its creation
    // context itself (Qt 6 refuses any other: "Cannot instantiate bound
    // component outside its creation context", no object), so it is made
    // there: that is the context its ids and bindings already belong to.
    // Qt 5 had no bound components.
    bool bound = false;
#if QT_VERSION >= QT_VERSION_CHECK(6, 5, 0)
    bound = component->isBound() && component->creationContext();
#endif
    QQmlContext *context = bound ? outer : new QQmlContext(outer, this);
    auto dropContext = [&]() {
        if (context != outer)
            delete context;
    };
    QObject *object = component->beginCreate(context);
    if (!object) {
        // A failed beginCreate leaves the creation pending: complete it, so
        // the component stays usable and is not destroyed mid-creation.
        component->completeCreate();
        dropContext();
        return;
    }
    if (!object->inherits("KeelWallpaperWindow")) {
        // Not a WallpaperWindow: deleted (completed first, so the component
        // is left in a clean state).
        component->completeCreate();
        delete object;
        dropContext();
        return;
    }
    m_window = object;
    // Owned here (deleted with this object), never by the JS heap that
    // _wallpaperWindow() hands it to.
    QQmlEngine::setObjectOwnership(object, QQmlEngine::CppOwnership);
    // Keel's ApplicationWindow is an item: the window it is in is followed.
    for (QObject *o = parent(); o; o = o->parent()) {
        if (auto *item = qobject_cast<QQuickItem *>(o)) {
            m_item = item;
            connect(item, &QQuickItem::windowChanged, this, &KeelWindowBackground::updateParentWindow);
            break;
        }
        if (qobject_cast<QWindow *>(o))
            break;
    }
    updateParentWindow();
    component->completeCreate();
}

QVariant KeelWindowBackground::_attributes(bool colorSchemeExplicit, int colorScheme) const
{
    QJsonObject attributes;
    if (colorSchemeExplicit)
        attributes.insert(QStringLiteral("colorScheme"), colorScheme);
    if (m_colorSet)
        attributes.insert(QStringLiteral("color"), m_color.name(QColor::HexArgb));
    if (m_materialSet)
        attributes.insert(QStringLiteral("backgroundMaterial"), m_material);
    if (attributes.isEmpty())
        return QVariant();
    return QString::fromUtf8(QJsonDocument(attributes).toJson(QJsonDocument::Compact));
}
