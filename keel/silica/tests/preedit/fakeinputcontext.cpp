// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT
//
// A platform input context for tst_preeditcontext.qml (QT_IM_MODULE=keelfake):
// its `preedit` property is what a platform input method holds while the
// user composes, here the value of KEEL_FAKE_PREEDIT. The test's
// Qt.inputMethod.invokeAction() switches it (see invokeAction) and emits
// preeditChanged().
#include <QInputMethod>
#include <qpa/qplatforminputcontext.h>
#include <qpa/qplatforminputcontextplugin_p.h>

class KeelFakeInputContext : public QPlatformInputContext
{
    Q_OBJECT
    Q_PROPERTY(QString preedit READ preedit NOTIFY preeditChanged)

public:
    KeelFakeInputContext()
        : m_preedit(qEnvironmentVariable("KEEL_FAKE_PREEDIT"))
    {
    }

    bool isValid() const override { return true; }
    QString preedit() const { return m_preedit; }

    // Test hooks (QInputMethod::invokeAction): ContextMenu switches to the
    // later value and announces it, Click goes back to the first one.
    void invokeAction(QInputMethod::Action action, int) override
    {
        m_preedit = qEnvironmentVariable(action == QInputMethod::ContextMenu ? "KEEL_FAKE_PREEDIT_LATER"
                                                                             : "KEEL_FAKE_PREEDIT");
        emit preeditChanged();
    }

signals:
    void preeditChanged();

private:
    QString m_preedit;
};

class KeelFakeInputContextPlugin : public QPlatformInputContextPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QPlatformInputContextFactoryInterface_iid FILE "fakeinputcontext.json")

public:
    QPlatformInputContext *create(const QString &key, const QStringList &) override
    {
        return key == QLatin1String("keelfake") ? new KeelFakeInputContext : nullptr;
    }
};

#include "fakeinputcontext.moc"
