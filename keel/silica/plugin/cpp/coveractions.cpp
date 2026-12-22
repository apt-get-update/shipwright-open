// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT

#include "coveractions.h"

#include <QDBusConnectionInterface>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusReply>
#include <QFile>
#include <QLoggingCategory>

#include <grp.h>
#include <unistd.h>

#include <utility>
#include <vector>

Q_DECLARE_LOGGING_CATEGORY(lcKeelShell)

namespace keel {

static const char *const kLipstick = "com.jolla.lipstick";

CoverActions::CoverActions(QDBusConnection bus, QString service, QObject *parent)
    : QObject(parent)
    , m_bus(std::move(bus))
    , m_service(std::move(service))
    , m_path(objectPath(m_service))
{
    if (!m_bus.isConnected()) {
        qCWarning(lcKeelShell) << "cover actions: no session bus";
        return;
    }
    if (!m_bus.registerObject(m_path, this, QDBusConnection::ExportScriptableSlots)) {
        qCWarning(lcKeelShell) << "cover actions: cannot serve" << m_path << m_bus.lastError().message();
        return;
    }
    if (!m_bus.registerService(m_service)) {
        qCWarning(lcKeelShell) << "cover actions: cannot own" << m_service << m_bus.lastError().message();
        m_bus.unregisterObject(m_path);
        return;
    }
    m_registered = true;
}

CoverActions::~CoverActions()
{
    if (m_registered) {
        m_bus.unregisterService(m_service);
        m_bus.unregisterObject(m_path);
    }
}

// A D-Bus name element: [A-Za-z0-9_], not starting with a digit, not empty.
static QString nameElement(const QString &text)
{
    QString out;
    out.reserve(text.size());
    for (const QChar c : text) {
        const ushort u = c.unicode();
        const bool ok = (u >= 'a' && u <= 'z') || (u >= 'A' && u <= 'Z') || (u >= '0' && u <= '9') || u == '_';
        out.append(ok ? c : QLatin1Char('_'));
    }
    if (out.isEmpty() || out.front().isDigit())
        out.prepend(QLatin1Char('_'));
    return out;
}

QString CoverActions::serviceName(const QString &organization, const QString &application,
                                  qint64 pid, uint windowId)
{
    QStringList parts{QStringLiteral("org"), QStringLiteral("sailfishos"), QStringLiteral("coveraction")};
    const QStringList org = organization.split(QLatin1Char('.'), Qt::SkipEmptyParts);
    for (const QString &p : org)
        parts << nameElement(p);
    parts << nameElement(application.isEmpty() ? QStringLiteral("app") : application);
    parts << QStringLiteral("pid%1").arg(pid) << QStringLiteral("id%1").arg(windowId);
    return parts.join(QLatin1Char('.'));
}

QString CoverActions::objectPath(const QString &service)
{
    return QLatin1Char('/') + QString(service).replace(QLatin1Char('.'), QLatin1Char('/'));
}

QString CoverActions::propertyValue(const QString &service, const QStringList &icons, bool iconBackground)
{
    if (icons.isEmpty())
        return QString();
    QStringList fields;
    for (int i = 0; i < icons.size(); ++i)
        fields << service << QStringLiteral("trigger") << QString::number(i) << icons.at(i);
    fields << QLatin1String(iconBackground ? "1" : "0");
    return fields.join(QLatin1Char('\n'));
}

// The second field of the status line `key` ("Uid:\t<real>\t<effective>\t
// <saved>\t<fs>"), or -1.
static qint64 effectiveId(const QByteArray &status, const QByteArray &key)
{
    for (const QByteArray &line : status.split('\n')) {
        if (!line.startsWith(key))
            continue;
        const QList<QByteArray> fields = line.mid(key.size()).simplified().split(' ');
        bool ok = false;
        const qint64 id = fields.size() >= 2 ? fields.at(1).toLongLong(&ok) : -1;
        return ok && id >= 0 ? id : -1;
    }
    return -1;
}

bool CoverActions::privilegedStatus(const QByteArray &status, qint64 privilegedGid)
{
    if (effectiveId(status, QByteArrayLiteral("Uid:")) == 0)
        return true;
    return privilegedGid >= 0 && effectiveId(status, QByteArrayLiteral("Gid:")) == privilegedGid;
}

static qint64 privilegedGroup()
{
    struct group grp;
    struct group *found = nullptr;
    long size = sysconf(_SC_GETGR_R_SIZE_MAX);
    std::vector<char> buffer(size > 0 ? size_t(size) : 4096);
    if (getgrnam_r("privileged", &grp, buffer.data(), buffer.size(), &found) != 0 || !found)
        return -1;
    return found->gr_gid;
}

bool CoverActions::privilegedCaller(uint pid) const
{
    if (pid == 0)
        return false;
    QFile status(m_procRoot + QStringLiteral("/%1/status").arg(pid));
    if (!status.open(QIODevice::ReadOnly))
        return false;
    return privilegedStatus(status.readAll(), privilegedGroup());
}

void CoverActions::trigger(int index)
{
    // Lipstick taps covers; privileged and root callers may too (Silica).
    const QString sender = calledFromDBus() ? message().service() : QString();
    QDBusConnectionInterface *bus = m_bus.interface();
    const QDBusReply<QString> owner = bus->serviceOwner(QString::fromLatin1(kLipstick));
    bool allowed = !sender.isEmpty() && owner.isValid() && owner.value() == sender;
    uint pid = 0;
    if (!allowed && !sender.isEmpty()) {
        const QDBusReply<uint> callerPid = bus->servicePid(sender);
        pid = callerPid.isValid() ? callerPid.value() : 0;
        allowed = privilegedCaller(pid);
    }
    if (!allowed) {
        qCWarning(lcKeelShell) << "cover actions: trigger from" << sender << "pid" << pid
                               << "refused (not" << kLipstick << "nor privileged)";
        if (calledFromDBus())
            sendErrorReply(QDBusError::AccessDenied,
                           QStringLiteral("PID %1 is not the owner of '%2' or in privileged group")
                                   .arg(pid).arg(QString::fromLatin1(kLipstick)));
        return;
    }
    emit triggered(index);
}

} // namespace keel
