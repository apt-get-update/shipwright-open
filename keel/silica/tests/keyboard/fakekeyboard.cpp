// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A platform input context for tst_keyboard.qml (QT_IM_MODULE=keelfakekeyboard):
// a keyboard of any size. Qt.inputMethod.invokeAction(0, w * 10000 + h) puts
// one of w x h at the window's origin, 0 takes it away.
#include <QInputMethod>
#include <QRectF>
#include <qpa/qplatforminputcontext.h>
#include <qpa/qplatforminputcontextplugin_p.h>

class KeelFakeKeyboard : public QPlatformInputContext
{
    Q_OBJECT

public:
    bool isValid() const override { return true; }
    QRectF keyboardRect() const override { return m_rect; }
    bool isInputPanelVisible() const override { return !m_rect.isEmpty(); }

    void invokeAction(QInputMethod::Action, int size) override
    {
        m_rect = QRectF(0, 0, size / 10000, size % 10000);
        emitKeyboardRectChanged();
        emitInputPanelVisibleChanged();
    }

private:
    QRectF m_rect;
};

class KeelFakeKeyboardPlugin : public QPlatformInputContextPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QPlatformInputContextFactoryInterface_iid FILE "fakekeyboard.json")

public:
    QPlatformInputContext *create(const QString &key, const QStringList &) override
    {
        return key == QLatin1String("keelfakekeyboard") ? new KeelFakeKeyboard : nullptr;
    }
};

#include "fakekeyboard.moc"
