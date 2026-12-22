// SPDX-FileCopyrightText: 2026 Patrick Quinn
// SPDX-License-Identifier: MIT
//
// Cover actions in direct mode (plugin/cpp/coveractions.h), on a private
// session bus: the bus name, object path and _APP_COVER_ACTION value are
// what Silica's Qt 5 covers give Lipstick (captured on a Jolla Phone,
// Sailfish OS 5.2.0.18), and only the owner of com.jolla.lipstick or a
// privileged or root caller can trigger an action.

#include "coveractions.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QLoggingCategory>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>

#include <sys/prctl.h>
#include <unistd.h>

Q_LOGGING_CATEGORY(lcKeelShell, "keel.shell")

using keel::CoverActions;

class tst_CoverActions : public QObject
{
    Q_OBJECT

private slots:
    void serviceName();
    void objectPath();
    void propertyValue();
    void onlyLipstickTriggers();
    void privilegedStatus();
    void privilegedCallersTrigger();
    void nonDumpableCallerRefused();
};

void tst_CoverActions::serviceName()
{
    // Jolla Notes, sandboxed (pid 32 in its namespace), as on the phone.
    QCOMPARE(CoverActions::serviceName(QStringLiteral("com.jolla"), QStringLiteral("notes"), 32, 1),
             QStringLiteral("org.sailfishos.coveraction.com.jolla.notes.pid32.id1"));
    // Keel apps' names have '-', which no bus name or path element may have.
    QCOMPARE(CoverActions::serviceName(QStringLiteral("org.shipwright"), QStringLiteral("shoal-keys"), 4023, 2),
             QStringLiteral("org.sailfishos.coveraction.org.shipwright.shoal_keys.pid4023.id2"));
    QCOMPARE(CoverActions::serviceName(QString(), QStringLiteral("9lives"), 7, 1),
             QStringLiteral("org.sailfishos.coveraction._9lives.pid7.id1"));
    QCOMPARE(CoverActions::serviceName(QString(), QString(), 7, 1),
             QStringLiteral("org.sailfishos.coveraction.app.pid7.id1"));
}

void tst_CoverActions::objectPath()
{
    QCOMPARE(CoverActions::objectPath(QStringLiteral("org.sailfishos.coveraction.com.jolla.notes.pid32.id1")),
             QStringLiteral("/org/sailfishos/coveraction/com/jolla/notes/pid32/id1"));
}

void tst_CoverActions::propertyValue()
{
    // Silica's, for a CoverActionList (iconBackground: true) of two actions.
    const QString service = QStringLiteral("org.sailfishos.coveraction.covertest.covertest.pid42333.id1");
    QCOMPARE(CoverActions::propertyValue(service,
                                         {QStringLiteral("image://theme/icon-cover-previous"),
                                          QStringLiteral("image://theme/icon-cover-next")},
                                         true),
             service + QStringLiteral("\ntrigger\n0\nimage://theme/icon-cover-previous\n")
                     + service + QStringLiteral("\ntrigger\n1\nimage://theme/icon-cover-next\n1"));
    // Jolla Notes: one action, no background.
    const QString notes = QStringLiteral("org.sailfishos.coveraction.com.jolla.notes.pid38892.id1");
    QCOMPARE(CoverActions::propertyValue(notes, {QStringLiteral("image://theme/icon-cover-new")}, false),
             notes + QStringLiteral("\ntrigger\n0\nimage://theme/icon-cover-new\n0"));
    QCOMPARE(CoverActions::propertyValue(notes, {}, true), QString());
}

// Asynchronous: the object answers on this thread's event loop.
static QDBusMessage callTrigger(QDBusConnection &bus, const QString &service, int index)
{
    QDBusMessage call = QDBusMessage::createMethodCall(service, CoverActions::objectPath(service),
                                                       QStringLiteral("org.sailfishos.silica.coveraction"),
                                                       QStringLiteral("trigger"));
    call << index;
    QDBusPendingCall pending = bus.asyncCall(call);
    for (int waited = 0; !pending.isFinished() && waited < 10000; waited += 10)
        QTest::qWait(10);
    return pending.reply();
}

void tst_CoverActions::onlyLipstickTriggers()
{
    QDBusConnection app = QDBusConnection::sessionBus();
    if (!app.isConnected())
        QSKIP("no session bus (run under dbus-run-session)");
    const QString service = CoverActions::serviceName(QStringLiteral("org.shipwright"),
                                                      QStringLiteral("keel-test"), 1, 1);
    CoverActions actions(app, service);
    QVERIFY(actions.registered());
    QSignalSpy triggered(&actions, &CoverActions::triggered);

    // Anyone else on the bus is refused.
    QDBusConnection other = QDBusConnection::connectToBus(QDBusConnection::SessionBus, QStringLiteral("other"));
    QVERIFY(other.isConnected());
    QDBusMessage reply = callTrigger(other, service, 0);
    QCOMPARE(reply.type(), QDBusMessage::ErrorMessage);
    QCOMPARE(reply.errorName(), QStringLiteral("org.freedesktop.DBus.Error.AccessDenied"));
    QCOMPARE(triggered.count(), 0);

    // Lipstick is heard.
    QDBusConnection lipstick = QDBusConnection::connectToBus(QDBusConnection::SessionBus, QStringLiteral("lipstick"));
    QVERIFY(lipstick.isConnected());
    QVERIFY(lipstick.registerService(QStringLiteral("com.jolla.lipstick")));
    reply = callTrigger(lipstick, service, 1);
    QCOMPARE(reply.type(), QDBusMessage::ReplyMessage);
    QTRY_COMPARE(triggered.count(), 1);
    QCOMPARE(triggered.at(0).at(0).toInt(), 1);

    // The name and object go with the cover.
    {
        CoverActions second(app, CoverActions::serviceName(QString(), QStringLiteral("second"), 1, 2));
        QVERIFY(second.registered());
        QVERIFY(app.interface()->isServiceRegistered(second.service()).value());
    }
    QVERIFY(!app.interface()->isServiceRegistered(
                    CoverActions::serviceName(QString(), QStringLiteral("second"), 1, 2)).value());

    QDBusConnection::disconnectFromBus(QStringLiteral("other"));
    QDBusConnection::disconnectFromBus(QStringLiteral("lipstick"));
}

void tst_CoverActions::privilegedStatus()
{
    // /proc/<pid>/status: real, effective, saved and filesystem ids.
    auto status = [](const char *uid, const char *gid) {
        return QByteArray("Name:\tcaller\nUmask:\t0022\nUid:\t") + uid + "\nGid:\t" + gid
                + "\nGroups:\t996 1000\n";
    };
    const qint64 privileged = 996;
    QVERIFY(CoverActions::privilegedStatus(status("0\t0\t0\t0", "0\t0\t0\t0"), privileged));
    // Effective root (a setuid program) is root; a real root that dropped to
    // a user is not.
    QVERIFY(CoverActions::privilegedStatus(status("100000\t0\t0\t0", "100000\t100000\t100000\t100000"), privileged));
    QVERIFY(!CoverActions::privilegedStatus(status("0\t100000\t100000\t100000", "100000\t100000\t100000\t100000"), privileged));
    // Group privileged: the effective group (a setgid program, as Sailfish's
    // privileged apps run), not a supplementary one.
    QVERIFY(CoverActions::privilegedStatus(status("100000\t100000\t100000\t100000", "100000\t996\t996\t996"), privileged));
    QVERIFY(!CoverActions::privilegedStatus(status("100000\t100000\t100000\t100000", "996\t100000\t100000\t100000"), privileged));
    QVERIFY(!CoverActions::privilegedStatus(status("100000\t100000\t100000\t100000", "100000\t100000\t100000\t100000"), privileged));
    // No privileged group on this system: only root.
    QVERIFY(!CoverActions::privilegedStatus(status("100000\t100000\t100000\t100000", "100000\t996\t996\t996"), -1));
    // Unreadable or malformed: refused.
    QVERIFY(!CoverActions::privilegedStatus(QByteArray(), privileged));
    QVERIFY(!CoverActions::privilegedStatus("Uid:\nGid:\n", privileged));
    QVERIFY(!CoverActions::privilegedStatus("Uid:\t100000\nGid:\t0\n", privileged));
}

// The callers' /proc entries are read from `root`: this process's says it
// runs with effective uid `uid`.
static void writeFakeProc(const QString &root, const QByteArray &uid)
{
    const QString dir = root + QStringLiteral("/%1").arg(QCoreApplication::applicationPid());
    QVERIFY(QDir().mkpath(dir));
    QFile status(dir + QStringLiteral("/status"));
    QVERIFY(status.open(QIODevice::WriteOnly | QIODevice::Truncate));
    status.write("Name:\tcaller\nUid:\t" + uid + "\t" + uid + "\t" + uid + "\t" + uid
                 + "\nGid:\t100000\t100000\t100000\t100000\n");
}

void tst_CoverActions::privilegedCallersTrigger()
{
    QDBusConnection app = QDBusConnection::sessionBus();
    if (!app.isConnected())
        QSKIP("no session bus (run under dbus-run-session)");
    if (geteuid() == 0)
        QSKIP("runs as root: every caller is privileged");
    QTemporaryDir proc;
    QVERIFY(proc.isValid());
    const QString service = CoverActions::serviceName(QStringLiteral("org.shipwright"),
                                                      QStringLiteral("keel-test"), 1, 3);
    CoverActions actions(app, service);
    QVERIFY(actions.registered());
    actions.setProcRoot(proc.path());
    QSignalSpy triggered(&actions, &CoverActions::triggered);
    QDBusConnection caller = QDBusConnection::connectToBus(QDBusConnection::SessionBus, QStringLiteral("caller"));
    QVERIFY(caller.isConnected());

    // An unprivileged caller, not Lipstick: refused, with Silica's message.
    writeFakeProc(proc.path(), "100000");
    QDBusMessage reply = callTrigger(caller, service, 0);
    QCOMPARE(reply.type(), QDBusMessage::ErrorMessage);
    QCOMPARE(reply.errorName(), QStringLiteral("org.freedesktop.DBus.Error.AccessDenied"));
    QCOMPARE(reply.errorMessage(),
             QStringLiteral("PID %1 is not the owner of 'com.jolla.lipstick' or in privileged group")
                     .arg(QCoreApplication::applicationPid()));
    QCOMPARE(triggered.count(), 0);

    // No /proc entry (another pid namespace): refused.
    QVERIFY(QDir(proc.path()).removeRecursively());
    reply = callTrigger(caller, service, 0);
    QCOMPARE(reply.errorName(), QStringLiteral("org.freedesktop.DBus.Error.AccessDenied"));
    QCOMPARE(triggered.count(), 0);

    // A root caller is heard.
    writeFakeProc(proc.path(), "0");
    reply = callTrigger(caller, service, 2);
    QCOMPARE(reply.type(), QDBusMessage::ReplyMessage);
    QTRY_COMPARE(triggered.count(), 1);
    QCOMPARE(triggered.at(0).at(0).toInt(), 2);

    QDBusConnection::disconnectFromBus(QStringLiteral("caller"));
}

void tst_CoverActions::nonDumpableCallerRefused()
{
    // A process that only made itself non-dumpable has a /proc entry owned
    // by root; it is still an unprivileged caller.
    QDBusConnection app = QDBusConnection::sessionBus();
    if (!app.isConnected())
        QSKIP("no session bus (run under dbus-run-session)");
    if (geteuid() == 0)
        QSKIP("runs as root: every caller is privileged");
    const QString service = CoverActions::serviceName(QStringLiteral("org.shipwright"),
                                                      QStringLiteral("keel-test"), 1, 4);
    CoverActions actions(app, service);
    QVERIFY(actions.registered());
    QSignalSpy triggered(&actions, &CoverActions::triggered);
    QDBusConnection caller = QDBusConnection::connectToBus(QDBusConnection::SessionBus, QStringLiteral("nodump"));
    QVERIFY(caller.isConnected());

    QCOMPARE(prctl(PR_SET_DUMPABLE, 0, 0, 0, 0), 0);
    const QString self = QStringLiteral("/proc/%1").arg(QCoreApplication::applicationPid());
    const uint owner = QFileInfo(self).ownerId();
    QDBusMessage reply = callTrigger(caller, service, 0);
    prctl(PR_SET_DUMPABLE, 1, 0, 0, 0);
    if (owner != 0)
        qInfo("this kernel keeps a non-dumpable process's /proc entry its own (owner %u)", owner);
    QCOMPARE(reply.type(), QDBusMessage::ErrorMessage);
    QCOMPARE(reply.errorName(), QStringLiteral("org.freedesktop.DBus.Error.AccessDenied"));
    QCOMPARE(triggered.count(), 0);

    QDBusConnection::disconnectFromBus(QStringLiteral("nodump"));
}

QTEST_GUILESS_MAIN(tst_CoverActions)
#include "tst_coveractions.moc"
