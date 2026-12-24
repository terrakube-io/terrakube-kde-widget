#include <QDBusConnection>
#include <QDBusInterface>
#include <QDir>
#include <QFileInfo>
#include <QJsonDocument>
#include <QProcess>
#include <QQmlExtensionPlugin>
#include <QTimer>
#include <QUuid>
#include <QtQml/qqml.h>
#include <dlfcn.h>

// Keep network and wallet work in a separate process. Only display data crosses stdout.
static QString worker;
class WatchClient : public QObject {
    Q_OBJECT
  public:
    using QObject::QObject;
    Q_INVOKABLE QString newSession() const { return QUuid::createUuid().toString(QUuid::WithoutBraces); }
    Q_INVOKABLE void notify(const QString &text) {
        QDBusInterface notifications("org.freedesktop.Notifications", "/org/freedesktop/Notifications",
                                     "org.freedesktop.Notifications", QDBusConnection::sessionBus());
        notifications.asyncCall("Notify", QString("Terrakube Watch"), uint(0), QString("dialog-information"),
                                QString("Terrakube Watch"), text, QStringList(), QVariantMap(), int(-1));
    }
    Q_INVOKABLE void cancel() {
        if (!task)
            return;
        auto old = task;
        task = nullptr;
        old->disconnect(this);
        old->kill();
        old->deleteLater();
    }
    Q_INVOKABLE void request(const QVariantMap &params) {
        cancel();
        auto process = task = new QProcess(this);
        auto finish = [this, process]() {
            if (task != process)
                return;
            task = nullptr;
            auto result = QJsonDocument::fromJson(process->readAllStandardOutput()).toVariant().toMap();
            process->deleteLater();
            if (result.isEmpty())
                result.insert("error", "worker");
            Q_EMIT completed(result);
        };
        connect(process, &QProcess::finished, this, finish);
        connect(process, &QProcess::errorOccurred, this, [finish](QProcess::ProcessError e) {
            if (e == QProcess::FailedToStart)
                finish();
        });
        QTimer::singleShot(params.value("op") == "login" ? 650000 : 90000, process,
                           [process] { process->kill(); });
        process->start(worker, QStringList());
        process->write(QJsonDocument::fromVariant(params).toJson(QJsonDocument::Compact));
        process->closeWriteChannel();
    }
  Q_SIGNALS:
    void completed(QVariantMap result);

  private:
    QProcess *task = nullptr;
};

class Bridge : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
  public:
    void registerTypes(const char *uri) override {
        Dl_info info{};
        if (!dladdr(&worker, &info))
            return;
        worker = QFileInfo(info.dli_fname).absoluteDir().filePath("terrakube-watch");
        qmlRegisterType<WatchClient>(uri, 1, 0, "WatchClient");
    }
};
#include "bridge.moc"
