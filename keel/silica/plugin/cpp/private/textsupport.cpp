// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Clean-room; see textsupport.h.

#include "textsupport.h"

#include <QGuiApplication>
#include <QInputMethod>
#include <QQmlInfo>
#if defined(KEEL_HAVE_QPA)
#include <QtGui/private/qguiapplication_p.h>
#include <qpa/qplatformintegration.h>
#include <qpa/qplatforminputcontext.h>
#endif

// --- ProxyValidator ----------------------------------------------------------

KeelProxyValidator::KeelProxyValidator(QObject *parent)
    : QValidator(parent)
{
}

void KeelProxyValidator::setValidator(QValidator *validator)
{
    if (validator == m_validator)
        return;
    m_validator = validator;
    emit validatorChanged();
}

void KeelProxyValidator::setStrictValidation(bool strict)
{
    if (strict == m_strict)
        return;
    m_strict = strict;
    emit strictValidationChanged();
}

QValidator::State KeelProxyValidator::validate(QString &input, int &pos) const
{
    if (!m_validator)
        return Acceptable;
    const State state = m_validator->validate(input, pos);
    if (state == Invalid && !m_strict)
        return Intermediate;
    return state;
}

// --- PreeditText -------------------------------------------------------------

KeelPreeditText::KeelPreeditText(QObject *parent)
    : QObject(parent)
{
}

// The editor is the parent.
void KeelPreeditText::classBegin()
{
    ensureConnected();
}

void KeelPreeditText::componentComplete()
{
    // Not connected before: bindings may have read a stale text.
    if (ensureConnected())
        emit textChanged();
}

// Returns true when it connected now.
bool KeelPreeditText::ensureConnected()
{
    QObject *e = editor();
    if (!e || m_connected == e)
        return false;
    if (m_connected)
        QObject::disconnect(m_connected, nullptr, this, nullptr);
    m_connected = e;
    m_last = text();
    const char *const signalNames[] = { SIGNAL(textChanged()), SIGNAL(preeditTextChanged()),
                                        SIGNAL(cursorPositionChanged()) };
    for (const char *signal : signalNames) {
        if (e->metaObject()->indexOfSignal(QMetaObject::normalizedSignature(signal + 1)) >= 0)
            QObject::connect(e, signal, this, SLOT(editorChanged()));
    }
    if (e->metaObject()->indexOfSignal("activeFocusChanged(bool)") >= 0)
        QObject::connect(e, SIGNAL(activeFocusChanged(bool)), this, SLOT(handleFocusChanged(bool)));
    handleFocusChanged(e->property("activeFocus").toBool());
    return true;
}

QString KeelPreeditText::text() const
{
    QObject *e = editor();
    if (!e)
        return QString();
    QString t = e->property("text").toString();
    // Only the focused editor has the input method's preedit.
    if (!e->property("activeFocus").toBool())
        return t;
    const QString preedit = preeditString(e);
    if (!preedit.isEmpty()) {
        const int cursor = qBound(0, e->property("cursorPosition").toInt(), static_cast<int>(t.size()));
        t.insert(cursor, preedit);
    }
    return t;
}

// Commits the input method's preedit before replacing the editor's text.
void KeelPreeditText::setText(const QString &text)
{
    QObject *e = editor();
    if (!e) {
        qmlWarning(this) << "setting text property without target editor";
        return;
    }
    ensureConnected();
    if (text == this->text())
        return;
    QGuiApplication::inputMethod()->commit();
    e->setProperty("text", text);
}

void KeelPreeditText::editorChanged()
{
    const QString t = text();
    if (t == m_last)
        return;
    m_last = t;
    emit textChanged();
}

// The platform input context: the input method's own object (Maliit's on
// Sailfish), reached through Qt's platform integration (private API); null
// without one.
static QObject *platformInputContext()
{
#if defined(KEEL_HAVE_QPA)
    QPlatformIntegration *integration = QGuiApplicationPrivate::platformIntegration();
    return integration ? integration->inputContext() : nullptr;
#else
    return nullptr;
#endif
}

// The uncommitted text: the platform input context's `preedit` property
// when it has one, else the editor's preeditText (Qt's own record of the
// preedit the input method sent to it).
QString KeelPreeditText::preeditString(QObject *editor)
{
    if (QObject *context = platformInputContext()) {
        const QVariant preedit = context->property("preedit");
        if (preedit.isValid())
            return preedit.toString();
    }
    return editor->property("preeditText").toString();
}

// The focused editor listens to the input context's preeditChanged(), when
// it has one; unfocused, it does not.
void KeelPreeditText::handleFocusChanged(bool focus)
{
    QObject *context = platformInputContext();
    if (context) {
        const bool hasSignal = context->metaObject()->indexOfSignal("preeditChanged()") >= 0;
        if (focus && editor() && hasSignal)
            QObject::connect(context, SIGNAL(preeditChanged()), this, SLOT(contextPreeditChanged()),
                             Qt::UniqueConnection);
        else
            QObject::disconnect(context, nullptr, this, nullptr);
    }
    editorChanged();
}

void KeelPreeditText::contextPreeditChanged()
{
    m_last = text();
    emit textChanged();
}
