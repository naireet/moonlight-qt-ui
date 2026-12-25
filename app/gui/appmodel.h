#pragma once

#include "backend/boxartmanager.h"
#include "backend/computermanager.h"
#include "streaming/session.h"

#include <QAbstractListModel>
#include <QVector>

class AppModel : public QAbstractListModel
{
    Q_OBJECT

    enum Roles
    {
        NameRole = Qt::UserRole,
        RunningRole,
        BoxArtRole,
        HiddenRole,
        AppIdRole,
        DirectLaunchRole,
        FavoriteRole,
        FavoriteOrderRole,
        AppCollectorGameRole,
        PreferredProfileIdRole,
    };

public:
    explicit AppModel(QObject *parent = nullptr);

    // Must be called before any QAbstractListModel functions
    Q_INVOKABLE void initialize(ComputerManager* computerManager, QString computerUuid, bool showHiddenGames);

    Q_INVOKABLE Session* createSessionForApp(int appId);

    Q_INVOKABLE int getDirectLaunchAppIndex();

    Q_INVOKABLE int getRunningAppId();

    Q_INVOKABLE QString getRunningAppName();

    Q_INVOKABLE void quitRunningApp();

    Q_INVOKABLE void setAppHidden(int appIndex, bool hidden);

    Q_INVOKABLE void setAppDirectLaunch(int appIndex, bool directLaunch);

    Q_INVOKABLE void setAppFavorite(int appIndex, bool favorite);

    Q_INVOKABLE void setAppPreferredProfile(int appIndex, const QString& profileId);

    Q_INVOKABLE void moveFavorite(int appIndex, int direction);

    Q_INVOKABLE void commitFavoriteOrder();

    // Remembers the favorite order, so a move can be taken back
    Q_INVOKABLE void beginFavoriteMove();

    Q_INVOKABLE void cancelFavoriteMove();

    // The position of an app in this model, or -1
    Q_INVOKABLE int indexOfApp(int appId);

    // All roles of an app by name
    Q_INVOKABLE QVariantMap get(int appIndex);

    Q_INVOKABLE bool isGameModeAvailable();

    Q_INVOKABLE int addAppToGameMode(int appIndex);

    QVariant data(const QModelIndex &index, int role) const override;

    int rowCount(const QModelIndex &parent) const override;

    virtual QHash<int, QByteArray> roleNames() const override;

private slots:
    void handleComputerStateChanged(QSharedPointer<NvComputer> computer);

    void handleBoxArtLoaded(QSharedPointer<NvComputer> computer, NvApp app, QUrl image);

signals:
    void computerLost();

private:
    void updateAppList(QVector<NvApp> newList);

    QVector<NvApp> getVisibleApps(const QVector<NvApp>& appList);

    bool appDisplayOrderLessThan(const NvApp& app1, const NvApp& app2) const;

    bool isAppCurrentlyVisible(const NvApp& app);

    QSharedPointer<NvComputer> m_Computer;
    BoxArtManager m_BoxArtManager;
    ComputerManager* m_ComputerManager;
    QVector<NvApp> m_VisibleApps, m_AllApps;
    int m_CurrentGameId;
    bool m_ShowHiddenGames;
    QHash<int, int> m_SavedFavoriteOrder;
};
