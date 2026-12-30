// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Native helpers of Silica's BSD text editors (TextField.qml, TextArea.qml,
// private/TextBase.qml); names inferred from that QML. Clean-room.
//
// ProxyValidator: `validator`, `strictValidation`. Validates with
//   `validator`; unless strictValidation, input the validator rejects is
//   still accepted as intermediate, so it can be typed and is shown as an
//   error (acceptableInput false) rather than refused. fixup() does nothing;
//   neither setter emits changed().
// PreeditText: a child of a TextInput/TextEdit; `text` is the editor's text
//   with the input method's uncommitted pre-edit text at the cursor while
//   the editor has active focus (the platform input context's `preedit`
//   property, else the editor's preeditText), and writing it commits the
//   input method and sets the editor's text.
#ifndef KEEL_TEXTSUPPORT_H
#define KEEL_TEXTSUPPORT_H

#include <QPointer>
#include <QQmlParserStatus>
#include <QValidator>
#include <QVariant>
#include <QtQml/qqmlregistration.h>

class KeelProxyValidator : public QValidator
{
    Q_OBJECT
    QML_NAMED_ELEMENT(ProxyValidator)
    Q_PROPERTY(QValidator *validator READ validator WRITE setValidator NOTIFY validatorChanged)
    Q_PROPERTY(bool strictValidation READ strictValidation WRITE setStrictValidation NOTIFY strictValidationChanged)

public:
    explicit KeelProxyValidator(QObject *parent = nullptr);

    QValidator *validator() const { return m_validator; }
    void setValidator(QValidator *validator);
    bool strictValidation() const { return m_strict; }
    void setStrictValidation(bool strict);

    State validate(QString &input, int &pos) const override;

signals:
    void validatorChanged();
    void strictValidationChanged();

private:
    QPointer<QValidator> m_validator;
    bool m_strict = false;
};

class KeelPreeditText : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    Q_INTERFACES(QQmlParserStatus)
    QML_NAMED_ELEMENT(PreeditText)
    Q_PROPERTY(QString text READ text WRITE setText NOTIFY textChanged)

public:
    explicit KeelPreeditText(QObject *parent = nullptr);

    QString text() const;
    void setText(const QString &text);

    void classBegin() override;
    void componentComplete() override;

signals:
    void textChanged();

private slots:
    void editorChanged();
    void handleFocusChanged(bool focus);
    void contextPreeditChanged();

private:
    QObject *editor() const { return parent(); }
    static QString preeditString(QObject *editor);
    // Connects to the editor as soon as it is known (the QML engine sets the
    // parent before classBegin()): bindings read `text` before
    // componentComplete(), and must be told about every later change.
    bool ensureConnected();
    QPointer<QObject> m_connected;
    QString m_last;
};

#endif // KEEL_TEXTSUPPORT_H
