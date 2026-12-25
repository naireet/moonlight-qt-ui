#include "streamcontrol.h"
#include "backend/gamemode.h"
#include "functiontask.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileSystemWatcher>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QThread>
#include <QThreadPool>
#include <QTimer>
#include <QtDebug>

namespace {

#ifdef Q_OS_LINUX
QByteArray readComm(const QString& pid)
{
    QFile file("/proc/" + pid + "/comm");
    if (!file.open(QIODevice::ReadOnly)) {
        return QByteArray();
    }
    return file.readAll().trimmed();
}
#endif

// True if pid is a running process with the same executable name as us, so a
// recycled pid belonging to something else doesn't count
bool isMoonlightProcess(qint64 pid)
{
#ifdef Q_OS_LINUX
    if (pid <= 0) {
        return false;
    }
    QByteArray comm = readComm(QString::number(pid));
    return !comm.isEmpty() && comm == readComm("self");
#else
    Q_UNUSED(pid);
    return false;
#endif
}

}

StreamControl::StreamControl(const QString& dataDir, QObject* parent)
    : QObject(parent),
      m_DataDir(dataDir),
      m_Watcher(nullptr),
      m_StatsTimer(nullptr),
      m_Active(false),
      m_StatsVisible(false),
      m_HasStats(false),
      m_SessionId(0)
{
}

StreamControl* StreamControl::get()
{
    static StreamControl* s_Instance = [] {
        auto thread = new QThread();
        thread->setObjectName("StreamControl");

        auto control = new StreamControl(GameMode::dataDir());
        control->moveToThread(thread);
        connect(thread, &QThread::started, control, &StreamControl::start);
        connect(qApp, &QCoreApplication::aboutToQuit, thread, [thread] {
            thread->quit();
            thread->wait();
        });

        thread->start();
        return control;
    }();
    return s_Instance;
}

QString StreamControl::statePath() const
{
    return m_DataDir + "/stream-state.json";
}

QString StreamControl::statsPath() const
{
    return m_DataDir + "/stream-stats.json";
}

QString StreamControl::controlDir() const
{
    return m_DataDir + "/control";
}

void StreamControl::removeStaleState(const QString& dataDir)
{
    QString path = dataDir + "/stream-state.json";
    QString statsPath = dataDir + "/stream-stats.json";
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        QFile::remove(statsPath);
        return;
    }
    QJsonObject state = QJsonDocument::fromJson(file.readAll()).object();
    file.close();

    qint64 pid = (qint64)state.value("pid").toDouble();
    if (pid == QCoreApplication::applicationPid() || !isMoonlightProcess(pid)) {
        qInfo() << "Removing stale" << path << "from pid" << pid;
        QFile::remove(path);
        QFile::remove(statsPath);
    }
}

StreamControl::ParsedCommand StreamControl::parseCommand(const QByteArray& json, qint64 nowSecs)
{
    QJsonObject object = QJsonDocument::fromJson(json).object();
    ParsedCommand parsed;

    QJsonValue ts = object.value("ts");
    if (!ts.isDouble()) {
        return parsed;
    }
    qint64 age = nowSecs - (qint64)ts.toDouble();
    if (age > k_MaxCommandAgeSecs || age < -k_MaxCommandAgeSecs) {
        return parsed;
    }

    QString command = object.value("command").toString();
    if (command == "disconnect") {
        parsed.command = CommandDisconnect;
    }
    else if (command == "quit") {
        parsed.command = CommandQuit;
    }
    else if (command == "toggle-stats") {
        parsed.command = CommandToggleStats;
    }
    else if (command == "steam-overlay") {
        parsed.command = CommandSteamOverlay;
    }
    else if (command == "send-keys") {
        QStringList names;
        const QJsonArray keys = object.value("keys").toArray();
        for (const QJsonValue& key : keys) {
            names.append(key.toString());
        }
        parsed.keys = KeyChord::parse(names);
        if (!parsed.keys.isEmpty()) {
            parsed.command = CommandSendKeys;
        }
    }
    else if (command == "set-bitrate") {
        double kbps = object.value("bitrateKbps").toDouble();
        if (kbps > 0) {
            parsed.bitrateKbps = (int)qBound((double)RuntimeBitrate::k_MinKbps, kbps, (double)RuntimeBitrate::k_MaxKbps);
            parsed.command = CommandSetBitrate;
        }
    }
    return parsed;
}

QByteArray StreamControl::statsToJson(const Stats& stats)
{
    QJsonObject object;
    object["version"] = 1;
    object["ts"] = (double)stats.ts;

    if (stats.width > 0 && stats.height > 0) {
        object["width"] = stats.width;
        object["height"] = stats.height;
    }
    if (!stats.codec.isEmpty()) {
        object["codec"] = stats.codec;
    }

    // Rounded to 2 decimals to keep the file readable
    auto addValue = [&object](const char* key, double value) {
        if (value >= 0) {
            object[key] = qRound64(value * 100) / 100.0;
        }
    };
    addValue("fpsIncoming", stats.fpsIncoming);
    addValue("fpsRendered", stats.fpsRendered);
    addValue("bitrateMbps", stats.bitrateMbps);
    addValue("networkLatencyMs", stats.networkLatencyMs);
    addValue("networkLatencyVarianceMs", stats.networkLatencyVarianceMs);
    addValue("hostLatencyMs", stats.hostLatencyMs);
    addValue("decodeMs", stats.decodeMs);
    addValue("queueMs", stats.queueMs);
    addValue("renderMs", stats.renderMs);
    addValue("framesDroppedNetworkPct", stats.framesDroppedNetworkPct);
    addValue("framesDroppedJitterPct", stats.framesDroppedJitterPct);

    return QJsonDocument(object).toJson();
}

void StreamControl::start()
{
    if (!QDir().mkpath(controlDir())) {
        qWarning() << "Failed to create" << controlDir();
        return;
    }

    m_Watcher = new QFileSystemWatcher(this);
    connect(m_Watcher, &QFileSystemWatcher::directoryChanged, this, &StreamControl::scan);
    if (!m_Watcher->addPath(controlDir())) {
        qWarning() << "Failed to watch" << controlDir();
    }

    scan();
}

void StreamControl::scan()
{
    QDir dir(controlDir());
    const QFileInfoList files = dir.entryInfoList(QStringList("*.json"), QDir::Files,
                                                  QDir::Time | QDir::Reversed);
    for (const QFileInfo& info : files) {
        QFile file(info.absoluteFilePath());
        if (!file.open(QIODevice::ReadOnly)) {
            continue;
        }
        QByteArray json = file.readAll();
        file.close();

        // Never act on a file we couldn't consume, or we'd repeat it
        if (!file.remove()) {
            qWarning() << "Failed to delete" << info.absoluteFilePath();
            continue;
        }

        Dispatcher dispatcher;
        {
            QMutexLocker locker(&m_Lock);
            if (m_Active) {
                dispatcher = m_Dispatcher;
            }
        }

        ParsedCommand parsed = parseCommand(json, QDateTime::currentSecsSinceEpoch());
        if (!dispatcher || parsed.command == CommandNone) {
            qInfo() << "Ignoring stream control file" << info.fileName()
                    << (dispatcher ? "(invalid or too old)" : "(no active stream)");
            continue;
        }

        qInfo() << "Stream control command:" << parsed.command;
        if (parsed.command == CommandSetBitrate) {
            requestBitrate(parsed.bitrateKbps);
            continue;
        }
        if (parsed.command == CommandSendKeys) {
            QMutexLocker locker(&m_Lock);
            m_PendingKeys.enqueue(parsed.keys);
        }
        dispatcher(parsed.command);
    }
}

void StreamControl::sessionStarted(const StreamInfo& info, bool statsVisible, Dispatcher dispatcher)
{
    {
        QMutexLocker locker(&m_Lock);
        m_Active = true;
        m_Info = info;
        m_Started = QDateTime::currentDateTimeUtc().toString(Qt::ISODate);
        m_StatsVisible = statsVisible;
        m_Dispatcher = std::move(dispatcher);
        m_HasStats = false;
        m_SessionId++;
        m_PendingKeys.clear();
        m_Bitrate = BitrateState();
        m_Bitrate.configuredKbps = info.bitrateKbps;
        m_Bitrate.currentKbps = info.bitrateKbps;
    }

    // Write the state before picking up commands that arrived early
    QMetaObject::invokeMethod(this, "writeState", Qt::QueuedConnection);
    QMetaObject::invokeMethod(this, "scan", Qt::QueuedConnection);
    QMetaObject::invokeMethod(this, "startStatsTimer", Qt::QueuedConnection);
    QMetaObject::invokeMethod(this, "probeBitrate", Qt::QueuedConnection);
}

void StreamControl::setStatsVisible(bool visible)
{
    {
        QMutexLocker locker(&m_Lock);
        if (!m_Active || m_StatsVisible == visible) {
            return;
        }
        m_StatsVisible = visible;
    }

    QMetaObject::invokeMethod(this, "writeState", Qt::QueuedConnection);
}

void StreamControl::updateStats(const Stats& stats)
{
    QMutexLocker locker(&m_Lock);
    if (m_Active) {
        m_Stats = stats;
        m_HasStats = true;
    }
}

void StreamControl::sessionEnded()
{
    // Done synchronously so the files are gone before the process can exit
    QMutexLocker locker(&m_Lock);
    m_Active = false;
    m_Dispatcher = nullptr;
    m_HasStats = false;
    m_Info.computer.clear();
    m_PendingKeys.clear();
    QFile::remove(statePath());
    QFile::remove(statsPath());
}

QVector<HostKey> StreamControl::takeKeys()
{
    QMutexLocker locker(&m_Lock);
    return m_PendingKeys.isEmpty() ? QVector<HostKey>() : m_PendingKeys.dequeue();
}

template<typename T>
void StreamControl::runForSession(std::function<T(NvComputer*)> task, std::function<void(T)> done)
{
    QSharedPointer<NvComputer> computer = m_Info.computer;
    quint64 sessionId = m_SessionId;

    // It's safe to use this from the worker, since the instance is never destroyed
    QThreadPool::globalInstance()->start(new FunctionTask([this, computer, sessionId, task, done]() {
        T result = task(computer.data());

        QMetaObject::invokeMethod(this, [this, sessionId, done, result]() {
            {
                QMutexLocker locker(&m_Lock);
                if (!m_Active || m_SessionId != sessionId) {
                    return;
                }
            }
            done(result);
        }, Qt::QueuedConnection);
    }));
}

void StreamControl::probeBitrate()
{
    QMutexLocker locker(&m_Lock);
    if (!m_Active || m_Info.computer.isNull() || m_Bitrate.support != RuntimeBitrate::Checking) {
        return;
    }

    m_Bitrate.probeAttempts++;
    runForSession<RuntimeBitrate::Support>(RuntimeBitrate::probe, [this](RuntimeBitrate::Support support) {
        handleBitrateProbed(support);
    });
}

void StreamControl::handleBitrateProbed(RuntimeBitrate::Support support)
{
    {
        QMutexLocker locker(&m_Lock);
        if (support == RuntimeBitrate::ProbeFailed && m_Bitrate.probeAttempts < k_MaxProbeAttempts) {
            QTimer::singleShot(k_ProbeRetryMs, this, &StreamControl::probeBitrate);
            return;
        }

        qInfo() << "Runtime bitrate support:" << support;
        m_Bitrate.support = support;

        // Handle a request that arrived while we were checking
        if (m_Bitrate.queuedKbps != 0) {
            if (support == RuntimeBitrate::Supported) {
                startNextBitrateRequest();
            }
            else {
                setBitrateResult(m_Bitrate.queuedKbps, "failed", "This host can't change the bitrate of a running stream");
                m_Bitrate.queuedKbps = 0;
            }
        }
    }

    writeState();
}

void StreamControl::requestBitrate(int kbps)
{
    {
        QMutexLocker locker(&m_Lock);
        if (m_Bitrate.support == RuntimeBitrate::Supported || m_Bitrate.support == RuntimeBitrate::Checking) {
            // Only the newest value matters if several arrive during a request
            m_Bitrate.queuedKbps = kbps;
            setBitrateResult(kbps, "pending");
            if (m_Bitrate.support == RuntimeBitrate::Supported && !m_Bitrate.requestInFlight) {
                startNextBitrateRequest();
            }
        }
        else {
            setBitrateResult(kbps, "failed", "This host can't change the bitrate of a running stream");
        }
    }

    writeState();
}

void StreamControl::startNextBitrateRequest()
{
    int kbps = m_Bitrate.queuedKbps;
    int encoderKbps = RuntimeBitrate::toEncoderKbps(kbps, m_Info.audioKbps);

    m_Bitrate.queuedKbps = 0;
    m_Bitrate.requestInFlight = true;
    runForSession<RuntimeBitrate::Result>([encoderKbps](NvComputer* computer) {
        return RuntimeBitrate::apply(computer, encoderKbps);
    }, [this, kbps, encoderKbps](RuntimeBitrate::Result result) {
        handleBitrateApplied(kbps, encoderKbps, result);
    });
}

void StreamControl::handleBitrateApplied(int requestedKbps, int sentEncoderKbps, const RuntimeBitrate::Result& result)
{
    {
        QMutexLocker locker(&m_Lock);
        m_Bitrate.requestInFlight = false;

        if (result.error.isEmpty()) {
            // The host lowers values above its own limit
            m_Bitrate.currentKbps = result.appliedEncoderKbps == sentEncoderKbps ?
                        requestedKbps :
                        RuntimeBitrate::fromEncoderKbps(result.appliedEncoderKbps, m_Info.audioKbps);
            qInfo() << "Bitrate changed to" << m_Bitrate.currentKbps << "kbps, encoder" << result.appliedEncoderKbps << "kbps";
        }
        else {
            qWarning() << "Failed to change bitrate to" << requestedKbps << "kbps:" << result.error;
        }

        if (m_Bitrate.queuedKbps != 0) {
            // The status stays pending for the newer request
            startNextBitrateRequest();
        }
        else {
            setBitrateResult(requestedKbps, result.error.isEmpty() ? "applied" : "failed", result.error);
        }
    }

    writeState();
}

void StreamControl::setBitrateResult(int requestedKbps, const QString& status, const QString& error)
{
    m_Bitrate.requestedKbps = requestedKbps;
    m_Bitrate.status = status;
    m_Bitrate.error = error;
    m_Bitrate.resultTs = QDateTime::currentSecsSinceEpoch();
}

void StreamControl::startStatsTimer()
{
    if (m_StatsTimer == nullptr) {
        m_StatsTimer = new QTimer(this);
        m_StatsTimer->setInterval(k_StatsIntervalMs);
        connect(m_StatsTimer, &QTimer::timeout, this, &StreamControl::writeStats);
    }
    m_StatsTimer->start();
}

void StreamControl::writeStats()
{
    QMutexLocker locker(&m_Lock);
    if (!m_Active) {
        m_StatsTimer->stop();
        return;
    }
    if (!m_HasStats) {
        return;
    }

    QSaveFile file(statsPath());
    if (!file.open(QIODevice::WriteOnly) ||
            file.write(statsToJson(m_Stats)) < 0 ||
            !file.commit()) {
        qWarning() << "Failed to write" << statsPath();
    }
}

void StreamControl::writeState()
{
    QMutexLocker locker(&m_Lock);
    if (!m_Active) {
        return;
    }

    QJsonObject state;
    state["version"] = 1;
    state["pid"] = (double)QCoreApplication::applicationPid();
    state["hostUuid"] = m_Info.hostUuid;
    state["hostName"] = m_Info.hostName;
    state["appUuid"] = m_Info.appUuid;
    state["appName"] = m_Info.appName;
    state["started"] = m_Started;
    state["statsVisible"] = m_StatsVisible;

    QJsonArray capabilities;
    capabilities.append("send-keys");
    switch (m_Bitrate.support) {
    case RuntimeBitrate::Supported:
        capabilities.append("set-bitrate");
        break;
    case RuntimeBitrate::Checking:
        state["bitrateUnavailable"] = "checking";
        break;
    case RuntimeBitrate::Unsupported:
        state["bitrateUnavailable"] = "unsupported";
        break;
    case RuntimeBitrate::Denied:
        state["bitrateUnavailable"] = "denied";
        break;
    case RuntimeBitrate::ProbeFailed:
        state["bitrateUnavailable"] = "error";
        break;
    }
    state["capabilities"] = capabilities;
    state["bitrateConfiguredKbps"] = m_Bitrate.configuredKbps;
    state["bitrateKbps"] = m_Bitrate.currentKbps;
    if (!m_Bitrate.status.isEmpty()) {
        QJsonObject result;
        result["requestedKbps"] = m_Bitrate.requestedKbps;
        result["status"] = m_Bitrate.status;
        if (!m_Bitrate.error.isEmpty()) {
            result["error"] = m_Bitrate.error;
        }
        result["ts"] = (double)m_Bitrate.resultTs;
        state["bitrateResult"] = result;
    }

    QDir().mkpath(m_DataDir);
    QSaveFile file(statePath());
    if (!file.open(QIODevice::WriteOnly) ||
            file.write(QJsonDocument(state).toJson()) < 0 ||
            !file.commit()) {
        qWarning() << "Failed to write" << statePath();
    }
}
