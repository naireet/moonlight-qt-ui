#pragma once

#include "backend/nvcomputer.h"

#include <QObject>
#include <QVariant>

class ComputerManager;
class Session;
class StreamingPreferences;

namespace CliStartStream
{

class Event;
class LauncherPrivate;

class Launcher : public QObject
{
    Q_OBJECT
    Q_DECLARE_PRIVATE_D(m_DPtr, Launcher)

public:
    explicit Launcher(QString computer, QString app, QString appUuid,
                      StreamingPreferences* preferences,
                      QObject *parent = nullptr);
    ~Launcher();
    Q_INVOKABLE void execute(ComputerManager *manager);
    Q_INVOKABLE void quitRunningApp();
    Q_INVOKABLE bool isExecuted() const;

    // What to show while launching: "computer", "app" and "boxArt" (a URL, or
    // empty if it isn't cached). Known PCs are described before they answer.
    Q_INVOKABLE QVariantMap target() const;

signals:
    void searchingComputer();
    void searchingApp();
    void sessionCreated(QString appName, Session *session);
    void failed(QString text);
    void appQuitRequired(QString appName);

private slots:
    void onComputerFound(QSharedPointer<NvComputer> computer);
    void onComputerUpdated(QSharedPointer<NvComputer> computer);
    void onTimeout();
    void onQuitAppCompleted(QVariant error);

private:
    QScopedPointer<LauncherPrivate> m_DPtr;
};

}
