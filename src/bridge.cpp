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
    explicit WatchClient(QObject *parent = nullptr) : QObject(parent) {
        timeout.setSingleShot(true);
        connect(&timeout, &QTimer::timeout, this, [this] {
            fail(stage == "wallet" ? "wallet" : "worker");
        });
    }
    ~WatchClient() override { cancel(); }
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
        timeout.stop();
        auto old = task;
        task = nullptr;
        old->disconnect(this);
        old->kill();
        old->deleteLater();
    }
    Q_INVOKABLE void request(const QVariantMap &params) {
        stage.clear();
        temporary = params.value("memoryOnly").toBool();
        login = params.value("op") == "login";
        if (!task) {
            task = new QProcess(this);
            connect(task, &QProcess::finished, this, [this] { fail("worker"); });
            connect(task, &QProcess::errorOccurred, this, [this](QProcess::ProcessError e) {
                if (e == QProcess::FailedToStart)
                    fail("worker");
            });
            connect(task, &QProcess::readyReadStandardOutput, this, &WatchClient::receive);
            task->start(worker, QStringList());
        }
        timeout.start(90000);
        task->write(QJsonDocument::fromVariant(params).toJson(QJsonDocument::Compact) + '\n');
    }
  Q_SIGNALS:
    void completed(QVariantMap result);
    void progress(QString stage);

  private:
    void fail(QString reason) {
        if (temporary && !login)
            reason = "expired";
        cancel();
        Q_EMIT completed({{"error", reason}});
    }
    void receive() {
        while (task && task->canReadLine()) {
            auto result = QJsonDocument::fromJson(task->readLine()).toVariant().toMap();
            if (result.isEmpty())
                return fail("worker");
            if (result.contains("stage")) {
                stage = result.value("stage").toString();
                timeout.start(stage == "browser" ? 610000 : stage == "wallet" ? 30000 : 90000);
                Q_EMIT progress(stage);
                continue;
            }
            timeout.stop();
            const auto error = result.value("error").toString();
            if (!temporary || result.contains("cleared") || (login && !error.isEmpty()) ||
                error == "401" || error == "expired") {
                auto done = task;
                task = nullptr;
                done->disconnect(this);
                done->closeWriteChannel();
                connect(done, &QProcess::finished, done, &QObject::deleteLater);
            }
            Q_EMIT completed(result);
        }
    }
    QTimer timeout;
    QString stage;
    bool temporary = false;
    bool login = false;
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
