#include <QDateTime>
#include <QDesktopServices>
#include <QFile>
#include <QGuiApplication>
#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QOAuth2AuthorizationCodeFlow>
#include <QOAuthHttpServerReplyHandler>
#include <QRegularExpression>
#include <QTimer>
#include <kwallet.h>
#include <memory>
#include <iostream>

using Object = QJsonObject;
static Object error(QString name) { return {{"error", name}}; }
static QByteArray encode(Object o) { return QJsonDocument(o).toJson(QJsonDocument::Compact); }
static qint64 now() { return QDateTime::currentSecsSinceEpoch(); }

static void sendResult(Object result) {
    puts(encode(result).constData());
    fflush(stdout);
}

static bool endpoint(const QString &s) {
    QUrl u(s, QUrl::StrictMode);
    return u.isValid() && s.startsWith("https://") && !u.host().isEmpty() &&
           !s.contains(QRegularExpression(R"([@%?#\s\\])")) && !u.path().split('/').contains("..") &&
           !u.path().split('/').contains(".");
}

class Transport : public QObject {
    Q_OBJECT
  public:
    QString api, token;
    QNetworkAccessManager network;
    Transport() {
        network.setRedirectPolicy(QNetworkRequest::ManualRedirectPolicy);
        network.setTransferTimeout(15000);
    }
    Object fetch(QString url, QString body, bool authenticated) {
        QNetworkRequest request{QUrl(url)};
        request.setRawHeader("Accept", "application/json");
        if (authenticated)
            request.setRawHeader("Authorization", "Bearer " + token.toUtf8());
        if (!body.isEmpty())
            request.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
        std::unique_ptr<QNetworkReply> reply(body.isEmpty() ? network.get(request)
                                                            : network.post(request, body.toUtf8()));
        QEventLoop loop;
        QObject::connect(reply.get(), &QNetworkReply::finished, &loop, &QEventLoop::quit);
        constexpr int limit = 8388608;
        QObject::connect(reply.get(), &QNetworkReply::readyRead, &loop, [&] {
            if (reply->bytesAvailable() > limit)
                reply->abort();
        });
        if (!reply->isFinished())
            loop.exec();
        int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        if (status < 200 || status >= 300)
            return error(status ? QString::number(status) : "network");
        if (reply->error() != QNetworkReply::NoError || reply->bytesAvailable() > limit)
            return error("network");
        return {{"data", QString::fromUtf8(reply->readAll())}};
    }
    Q_INVOKABLE QVariantMap read(QString path, QString body) {
        if (path != "/graphql/api/v1" && !path.startsWith("/context/v1/"))
            return error("url").toVariantMap();
        return fetch(api + path, body, true).toVariantMap();
    }
    Object login() {
        sendResult({{"stage", "discovery"}});
        const auto discovery = QStringLiteral("/.well-known/terraform.json");
        const auto origin = QUrl(api).adjusted(QUrl::RemovePath).toString();
        auto reply = fetch(origin + discovery, {}, false);
        if (reply.contains("error") && api != origin)
            reply = fetch(api + discovery, {}, false);
        if (reply.contains("error"))
            return error("network");
        auto login =
            QJsonDocument::fromJson(reply["data"].toString().toUtf8()).object()["login.v1"].toObject();
        auto ports = login["ports"].toArray();
        if (login["client"] != "terraform-cli" || !login["grant_types"].toArray().contains("authz_code") ||
            login["authz"] != api + "/oauth/authorize" || login["token"] != api + "/oauth/token" ||
            ports.size() != 2)
            return error("broker");
        QOAuthHttpServerReplyHandler callback(QHostAddress::LocalHost, 0);
        callback.close();
        callback.setCallbackPath("/login");
        callback.setCallbackText("Return to Terrakube Watch to check sign-in.");
        for (int port = 10000; port <= 10010; port++) {
            if (port >= ports.at(0).toInt(65535) && port <= ports.at(1).toInt() &&
                callback.listen(QHostAddress::LocalHost, port))
                break;
        }
        if (!callback.isListening())
            return error("ports");
        QOAuth2AuthorizationCodeFlow flow(&network);
        flow.setClientIdentifier("terraform-cli");
        flow.setAuthorizationUrl(QUrl(api + "/oauth/authorize"));
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
        flow.setTokenUrl(QUrl(api + "/oauth/token"));
#else
        flow.setAccessTokenUrl(QUrl(api + "/oauth/token"));
#endif
        flow.setPkceMethod(QOAuth2AuthorizationCodeFlow::PkceMethod::S256);
        flow.setReplyHandler(&callback);
        QEventLoop loop;
        bool failed = false;
        connect(&flow, &QAbstractOAuth::authorizeWithBrowser, &loop, [&](const QUrl &url) {
            failed = !QDesktopServices::openUrl(url);
            if (failed)
                loop.quit();
            else
                sendResult({{"stage", "browser"}});
        });
        connect(&flow, &QAbstractOAuth::granted, &loop, &QEventLoop::quit);
        connect(&flow, &QAbstractOAuth::requestFailed, &loop, &QEventLoop::quit);
        QTimer::singleShot(590000, &loop, &QEventLoop::quit);
        flow.grant();
        if (!failed)
            loop.exec();
        if (failed)
            return error("browser");
        auto expiry = flow.expirationAt().toSecsSinceEpoch();
        if (flow.token().isEmpty() || expiry <= now() || expiry > now() + 365 * 86400)
            return error("cancelled");
        return {{"token", flow.token()}, {"expires", expiry}};
    }
};

struct Session {
    QString key;
    Object credential;
};

static Object run(QJSEngine &engine, Object args, Session &memory) {
    Transport transport;
    transport.api = args["api"].toString();
    const auto session = args["session"].toString();
    const auto op = args["op"].toString();
    if (!endpoint(transport.api) || !QRegularExpression("^[a-fA-F0-9-]{36}$").match(session).hasMatch())
        return error("url");
    const auto key = transport.api + "#" + session;
    const bool temporary = args["memoryOnly"].toBool();
    std::unique_ptr<KWallet::Wallet> wallet;
    if (!memory.key.isEmpty() && (!temporary || memory.key != key || op == "login"))
        return error("expired");
    if (!temporary) {
        sendResult({{"stage", "wallet"}});
        wallet.reset(KWallet::Wallet::openWallet(KWallet::Wallet::NetworkWallet(), 0));
        const QString folder = "Terrakube Watch";
        if (!wallet || (!wallet->hasFolder(folder) && !wallet->createFolder(folder)) ||
            !wallet->setFolder(folder))
            return error("wallet");
    }
    auto clear = [&]() {
        memory = {};
        return !wallet || !wallet->hasEntry(key) || wallet->removeEntry(key) == 0;
    };
    if (op == "logout")
        return clear() ? Object{{"cleared", true}} : error("wallet");
    if (op == "login") {
        const auto credential = transport.login();
        if (credential.contains("error"))
            return credential;
        if (temporary)
            memory = {key, credential};
        else if (wallet->writePassword(key, QString::fromUtf8(encode(credential))) != 0)
            return error("wallet");
        return {{"expires", credential["expires"]}};
    }
    Object credential = memory.credential;
    if (wallet) {
        QString raw;
        if (wallet->readPassword(key, raw) != 0)
            return error("wallet");
        credential = QJsonDocument::fromJson(raw.toUtf8()).object();
    }
    transport.token = credential["token"].toString();
    if (credential["expires"].toInteger() <= now() || transport.token.isEmpty()) {
        clear();
        return error("expired");
    }
    QJSEngine::setObjectOwnership(&transport, QJSEngine::CppOwnership);
    engine.globalObject().setProperty("transport", engine.newQObject(&transport));
    const auto data =
        engine.globalObject().property("perform").call({engine.toScriptValue(args.toVariantMap())});
    if (data.isError())
        return error("response");
    const auto result = Object::fromVariantMap(data.toVariant().toMap());
    if (result["error"] == "401")
        clear();
    return result;
}

int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    app.setApplicationName("Terrakube Watch");
    QJSEngine engine;
    QFile file(":/api.js");
    if (!file.open(QIODevice::ReadOnly))
        return 2;
    auto source = QString::fromUtf8(file.readAll());
    if (argc == 3 && app.arguments()[1] == "--test") {
        QFile test(app.arguments()[2]);
        if (!test.open(QIODevice::ReadOnly))
            return 2;
        auto val = engine.evaluate(source + "\n" + QString::fromUtf8(test.readAll()));
        if (val.isError() || !val.toBool()) {
            qWarning() << val.toString() << val.property("lineNumber").toInt();
            return 1;
        }
        return 0;
    }
    if (engine.evaluate(source).isError())
        return 2;
    Session memory;
    std::string line;
    while (std::getline(std::cin, line)) {
        auto args = QJsonDocument::fromJson(QByteArray::fromStdString(line)).object();
        sendResult(run(engine, args, memory));
        if (memory.key.isEmpty())
            break;
    }
}
#include "worker.moc"
