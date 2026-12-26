#include "appmodel.h"

#include "backend/gamemode.h"
#include "settings/streamingprofilemanager.h"

#include <algorithm>
#include <utility>

AppModel::AppModel(QObject *parent)
    : QAbstractListModel(parent)
{
    connect(&m_BoxArtManager, &BoxArtManager::boxArtLoadComplete,
            this, &AppModel::handleBoxArtLoaded);
}

void AppModel::initialize(ComputerManager* computerManager, QString computerUuid, bool showHiddenGames)
{
    m_ComputerManager = computerManager;
    m_Computer.clear();
    m_CurrentGameId = 0;
    m_ShowHiddenGames = showHiddenGames;
    connect(m_ComputerManager, &ComputerManager::computerStateChanged,
            this, &AppModel::handleComputerStateChanged);

    const QVector<QSharedPointer<NvComputer>> computers = m_ComputerManager->getComputers();
    for (const QSharedPointer<NvComputer>& computer : computers) {
        if (computer->uuid == computerUuid) {
            m_Computer = computer;
            break;
        }
    }

    Q_ASSERT(!m_Computer.isNull());
    if (m_Computer.isNull()) {
        return;
    }

    QVector<NvApp> appList;
    {
        QReadLocker lock(&m_Computer->lock);
        m_CurrentGameId = m_Computer->currentGameId;
        appList = m_Computer->appList;
    }

    updateAppList(appList);
}

int AppModel::getRunningAppId()
{
    return m_CurrentGameId;
}

QString AppModel::getRunningAppName()
{
    if (m_CurrentGameId != 0) {
        for (int i = 0; i < m_AllApps.count(); i++) {
            if (m_AllApps[i].id == m_CurrentGameId) {
                return m_AllApps[i].name;
            }
        }
    }

    return nullptr;
}

Session* AppModel::createSessionForApp(int appId)
{
    for (const NvApp& candidate : std::as_const(m_AllApps)) {
        if (candidate.id == appId) {
            NvApp app = candidate;

            if (!app.preferredProfileId.isEmpty()) {
                // Build a standalone StreamingPreferences instance (NOT the global
                // singleton) so applying a pinned per-app profile here can never
                // touch the user's actual globally-active profile or its settings.
                // Its constructor loads current saved values as a baseline, then
                // applyProfileTo() overwrites the profile-controlled fields on top
                // -- no save() call, no signal emission, nothing persisted. Session
                // takes ownership (ownsPreferences=true) and will delete it when
                // the session ends, since nothing else references it.
                StreamingPreferences* overridePreferences = StreamingPreferences::createStandalone(nullptr);
                if (StreamingProfileManager::get()->applyProfileTo(app.preferredProfileId, overridePreferences)) {
                    return new Session(m_Computer, app, overridePreferences, /* ownsPreferences= */ true);
                }

                // The pinned profile no longer exists (e.g. it was deleted) --
                // fall back to the global default rather than leaking or using an
                // unapplied, half-baked preferences object.
                delete overridePreferences;
            }

            return new Session(m_Computer, app);
        }
    }

    return nullptr;
}

int AppModel::getDirectLaunchAppIndex()
{
    for (int i = 0; i < m_VisibleApps.count(); i++) {
        if (m_VisibleApps[i].directLaunch) {
            return i;
        }
    }

    return -1;
}

int AppModel::rowCount(const QModelIndex &parent) const
{
    // For list models only the root node (an invalid parent) should return the list's size. For all
    // other (valid) parents, rowCount() should return 0 so that it does not become a tree model.
    if (parent.isValid())
        return 0;

    return m_VisibleApps.count();
}

QVariant AppModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid())
        return QVariant();

    Q_ASSERT(index.row() >= 0 && index.row() < m_VisibleApps.count());
    NvApp app = m_VisibleApps.at(index.row());

    switch (role)
    {
    case NameRole:
        return app.name;
    case RunningRole:
        return m_CurrentGameId == app.id;
    case BoxArtRole:
        // FIXME: const-correctness
        return const_cast<BoxArtManager&>(m_BoxArtManager).loadBoxArt(m_Computer, app);
    case HiddenRole:
        return app.hidden;
    case AppIdRole:
        return app.id;
    case DirectLaunchRole:
        return app.directLaunch;
    case FavoriteRole:
        return app.favorite;
    case FavoriteOrderRole:
        return app.favoriteOrder;
    case AppCollectorGameRole:
        return app.isAppCollectorGame;
    case PreferredProfileIdRole:
        return app.preferredProfileId;
    default:
        return QVariant();
    }
}

QHash<int, QByteArray> AppModel::roleNames() const
{
    QHash<int, QByteArray> names;

    names[NameRole] = "name";
    names[RunningRole] = "running";
    names[BoxArtRole] = "boxart";
    names[HiddenRole] = "hidden";
    names[AppIdRole] = "appid";
    names[DirectLaunchRole] = "directLaunch";
    names[FavoriteRole] = "favorite";
    names[FavoriteOrderRole] = "favoriteOrder";
    names[AppCollectorGameRole] = "appCollectorGame";
    names[PreferredProfileIdRole] = "preferredProfileId";

    return names;
}

void AppModel::quitRunningApp()
{
    m_ComputerManager->quitRunningApp(m_Computer);
}

bool AppModel::isAppCurrentlyVisible(const NvApp& app)
{
    for (const NvApp& visibleApp : std::as_const(m_VisibleApps)) {
        if (app.id == visibleApp.id) {
            return true;
        }
    }

    return false;
}

bool AppModel::appDisplayOrderLessThan(const NvApp& app1, const NvApp& app2) const
{
    if (app1.favorite != app2.favorite) {
        return app1.favorite && !app2.favorite;
    }

    if (app1.favorite) {
        const bool app1HasExplicitOrder = app1.favoriteOrder >= 0;
        const bool app2HasExplicitOrder = app2.favoriteOrder >= 0;

        if (app1HasExplicitOrder != app2HasExplicitOrder) {
            return app1HasExplicitOrder && !app2HasExplicitOrder;
        }

        if (app1HasExplicitOrder && app1.favoriteOrder != app2.favoriteOrder) {
            return app1.favoriteOrder < app2.favoriteOrder;
        }
    }

    return app1.name.toLower() < app2.name.toLower();
}

QVector<NvApp> AppModel::getVisibleApps(const QVector<NvApp>& appList)
{
    QVector<NvApp> visibleApps;

    for (const NvApp& app : appList) {
        // Don't immediately hide games that were previously visible. This
        // allows users to easily uncheck the "Hide App" checkbox if they
        // check it by mistake.
        if (m_ShowHiddenGames || !app.hidden || isAppCurrentlyVisible(app)) {
            visibleApps.append(app);
        }
    }

    std::stable_sort(visibleApps.begin(), visibleApps.end(),
                     [this](const NvApp& app1, const NvApp& app2) {
        return appDisplayOrderLessThan(app1, app2);
    });

    return visibleApps;
}

void AppModel::updateAppList(QVector<NvApp> newList)
{
    m_AllApps = newList;

    QVector<NvApp> newVisibleList = getVisibleApps(newList);

    // Process removals and updates first
    for (int i = 0; i < m_VisibleApps.count(); i++) {
        const NvApp& existingApp = m_VisibleApps.at(i);

        bool found = false;
        for (const NvApp& newApp : std::as_const(newVisibleList)) {
            if (existingApp.id == newApp.id) {
                // If the data changed, update it in our list
                if (existingApp != newApp) {
                    m_VisibleApps.replace(i, newApp);
                    emit dataChanged(createIndex(i, 0), createIndex(i, 0));
                }

                found = true;
                break;
            }
        }

        if (!found) {
            beginRemoveRows(QModelIndex(), i, i);
            m_VisibleApps.removeAt(i);
            endRemoveRows();
            i--;
        }
    }

    // Process additions now
    for (const NvApp& newApp : std::as_const(newVisibleList)) {
        // First determine whether this app already exists in our list. This
        // must be a full scan for an ID match rather than bailing out early
        // on a sort-order comparison, because the "process removals and
        // updates" pass above may have already mutated an existing app's
        // sort key in place (e.g. toggling favorite) without moving it. If
        // we stopped at the first sort-order violation, we could conclude
        // an already-present app was "not found" before we ever reached its
        // (still stale) position, causing it to be inserted a second time.
        bool found = false;

        for (int i = 0; i < m_VisibleApps.count(); i++) {
            if (m_VisibleApps.at(i).id == newApp.id) {
                found = true;
                break;
            }
        }

        if (!found) {
            int insertionIndex = m_VisibleApps.size();

            for (int i = 0; i < m_VisibleApps.count(); i++) {
                if (appDisplayOrderLessThan(newApp, m_VisibleApps.at(i))) {
                    insertionIndex = i;
                    break;
                }
            }

            beginInsertRows(QModelIndex(), insertionIndex, insertionIndex);
            m_VisibleApps.insert(insertionIndex, newApp);
            endInsertRows();
        }
    }

    for (int i = 0; i < newVisibleList.count(); i++) {
        if (m_VisibleApps.at(i).id == newVisibleList.at(i).id) {
            continue;
        }

        int currentIndex = -1;
        for (int j = i + 1; j < m_VisibleApps.count(); j++) {
            if (m_VisibleApps.at(j).id == newVisibleList.at(i).id) {
                currentIndex = j;
                break;
            }
        }

        Q_ASSERT(currentIndex >= 0);
        beginMoveRows(QModelIndex(), currentIndex, currentIndex, QModelIndex(), i);
        m_VisibleApps.move(currentIndex, i);
        endMoveRows();
    }

    Q_ASSERT(newVisibleList == m_VisibleApps);
}

void AppModel::setAppHidden(int appIndex, bool hidden)
{
    Q_ASSERT(appIndex >= 0 && appIndex < m_VisibleApps.count());
    int appId = m_VisibleApps.at(appIndex).id;

    {
        QWriteLocker lock(&m_Computer->lock);

        for (NvApp& app : m_Computer->appList) {
            if (app.id == appId) {
                app.hidden = hidden;
                break;
            }
        }
    }

    m_ComputerManager->clientSideAttributeUpdated(m_Computer);
}

void AppModel::setAppDirectLaunch(int appIndex, bool directLaunch)
{
    Q_ASSERT(appIndex >= 0 && appIndex < m_VisibleApps.count());
    int appId = m_VisibleApps.at(appIndex).id;

    {
        QWriteLocker lock(&m_Computer->lock);

        for (NvApp& app : m_Computer->appList) {
            if (directLaunch) {
                // We must clear direct launch from all other apps
                // to set it on the new app.
                app.directLaunch = app.id == appId;
            }
            else if (app.id == appId) {
                // If we're clearing direct launch, we're done once we
                // find our matching app ID.
                app.directLaunch = false;
                break;
            }
        }
    }

    m_ComputerManager->clientSideAttributeUpdated(m_Computer);
}

void AppModel::setAppFavorite(int appIndex, bool favorite)
{
    Q_ASSERT(appIndex >= 0 && appIndex < m_VisibleApps.count());
    int appId = m_VisibleApps.at(appIndex).id;

    {
        QWriteLocker lock(&m_Computer->lock);

        for (NvApp& app : m_Computer->appList) {
            if (app.id == appId) {
                if (favorite) {
                    if (!app.favorite) {
                        app.favorite = true;
                        app.favoriteOrder = -1;
                    }
                }
                else {
                    app.favorite = false;
                    app.favoriteOrder = -1;
                }
                break;
            }
        }
    }

    m_ComputerManager->clientSideAttributeUpdated(m_Computer);
}

void AppModel::setAppPreferredProfile(int appIndex, const QString& profileId)
{
    Q_ASSERT(appIndex >= 0 && appIndex < m_VisibleApps.count());
    int appId = m_VisibleApps.at(appIndex).id;

    {
        QWriteLocker lock(&m_Computer->lock);

        for (NvApp& app : m_Computer->appList) {
            if (app.id == appId) {
                // An empty profileId clears the override, reverting this
                // app to always using whichever profile is globally active
                // at launch time -- the pre-existing default behavior.
                app.preferredProfileId = profileId;
                break;
            }
        }
    }

    m_ComputerManager->clientSideAttributeUpdated(m_Computer);
}

void AppModel::moveFavorite(int appIndex, int direction)
{
    Q_ASSERT(appIndex >= 0 && appIndex < m_VisibleApps.count());

    if (direction != -1 && direction != 1) {
        return;
    }

    NvApp app = m_VisibleApps.at(appIndex);
    if (!app.favorite) {
        return;
    }

    {
        QWriteLocker lock(&m_Computer->lock);
        QVector<NvApp> favoriteApps;

        for (const NvApp& existingApp : std::as_const(m_Computer->appList)) {
            if (existingApp.favorite) {
                favoriteApps.append(existingApp);
            }
        }

        if (favoriteApps.count() < 2) {
            return;
        }

        std::stable_sort(favoriteApps.begin(), favoriteApps.end(),
                         [this](const NvApp& app1, const NvApp& app2) {
            return appDisplayOrderLessThan(app1, app2);
        });

        int currentFavoriteIndex = -1;
        for (int i = 0; i < favoriteApps.count(); i++) {
            if (favoriteApps.at(i).id == app.id) {
                currentFavoriteIndex = i;
                break;
            }
        }

        if (currentFavoriteIndex < 0) {
            return;
        }

        // Skip over any favorites that aren't currently visible in this grid
        // (e.g. hidden games when "show hidden" isn't enabled here), so a
        // reorder always swaps with the next visible neighbor rather than
        // silently swapping against a favorite the user can't see.
        int swapIndex = currentFavoriteIndex + direction;
        while (swapIndex >= 0 && swapIndex < favoriteApps.count() &&
               !isAppCurrentlyVisible(favoriteApps.at(swapIndex))) {
            swapIndex += direction;
        }

        if (swapIndex < 0 || swapIndex >= favoriteApps.count()) {
            return;
        }

        for (int i = 0; i < favoriteApps.count(); i++) {
            favoriteApps[i].favoriteOrder = i;
        }

        std::swap(favoriteApps[currentFavoriteIndex].favoriteOrder,
                  favoriteApps[swapIndex].favoriteOrder);

        for (NvApp& existingApp : m_Computer->appList) {
            for (const NvApp& favoriteApp : std::as_const(favoriteApps)) {
                if (existingApp.id == favoriteApp.id) {
                    existingApp.favoriteOrder = favoriteApp.favoriteOrder;
                    break;
                }
            }
        }
    }

    updateAppList(m_Computer->appList);
}

void AppModel::commitFavoriteOrder()
{
    {
        QWriteLocker lock(&m_Computer->lock);
        QVector<NvApp> favoriteApps;

        for (const NvApp& app : std::as_const(m_Computer->appList)) {
            if (app.favorite) {
                favoriteApps.append(app);
            }
        }

        std::stable_sort(favoriteApps.begin(), favoriteApps.end(),
                         [this](const NvApp& app1, const NvApp& app2) {
            return appDisplayOrderLessThan(app1, app2);
        });

        for (int i = 0; i < favoriteApps.count(); i++) {
            favoriteApps[i].favoriteOrder = i;
        }

        for (NvApp& app : m_Computer->appList) {
            if (!app.favorite) {
                continue;
            }

            for (const NvApp& favoriteApp : std::as_const(favoriteApps)) {
                if (app.id == favoriteApp.id) {
                    app.favoriteOrder = favoriteApp.favoriteOrder;
                    break;
                }
            }
        }
    }

    m_ComputerManager->clientSideAttributeUpdated(m_Computer);
}

void AppModel::beginFavoriteMove()
{
    QReadLocker lock(&m_Computer->lock);
    m_SavedFavoriteOrder.clear();
    for (const NvApp& app : std::as_const(m_Computer->appList)) {
        if (app.favorite) {
            m_SavedFavoriteOrder.insert(app.id, app.favoriteOrder);
        }
    }
}

void AppModel::cancelFavoriteMove()
{
    {
        QWriteLocker lock(&m_Computer->lock);
        for (NvApp& app : m_Computer->appList) {
            auto it = m_SavedFavoriteOrder.constFind(app.id);
            if (app.favorite && it != m_SavedFavoriteOrder.constEnd()) {
                app.favoriteOrder = it.value();
            }
        }
    }

    m_ComputerManager->clientSideAttributeUpdated(m_Computer);
}

int AppModel::indexOfApp(int appId)
{
    for (int i = 0; i < m_VisibleApps.count(); i++) {
        if (m_VisibleApps[i].id == appId) {
            return i;
        }
    }

    return -1;
}

QVariantMap AppModel::get(int appIndex)
{
    QVariantMap app;
    if (appIndex >= 0 && appIndex < m_VisibleApps.count()) {
        const QHash<int, QByteArray> roles = roleNames();
        for (auto it = roles.constBegin(); it != roles.constEnd(); ++it) {
            app.insert(QString::fromLatin1(it.value()), data(createIndex(appIndex, 0), it.key()));
        }
    }

    return app;
}

bool AppModel::isGameModeAvailable()
{
    return GameMode::isAvailable();
}

int AppModel::addAppToGameMode(int appIndex)
{
    Q_ASSERT(appIndex >= 0 && appIndex < m_VisibleApps.count());
    return GameMode::requestAdd(m_Computer.data(), { m_VisibleApps.at(appIndex) }, false);
}

void AppModel::handleComputerStateChanged(QSharedPointer<NvComputer> computer)
{
    // Ignore updates for computers that aren't ours
    if (computer != m_Computer) {
        return;
    }

    NvComputer::ComputerState state;
    NvComputer::PairState pairState;
    QVector<NvApp> appList;
    int currentGameId;
    {
        QReadLocker lock(&m_Computer->lock);
        state = m_Computer->state;
        pairState = m_Computer->pairState;
        appList = m_Computer->appList;
        currentGameId = m_Computer->currentGameId;
    }

    // If the computer has gone offline or we've been unpaired,
    // signal the UI so we can go back to the PC view.
    if (state == NvComputer::CS_OFFLINE ||
            pairState == NvComputer::PS_NOT_PAIRED) {
        emit computerLost();
        return;
    }

    // First, process additions/removals from the app list. This
    // is required because the new game may now be running, so
    // we can't check that first.
    if (appList != m_AllApps) {
        updateAppList(appList);
    }

    // Finally, process changes to the active app
    if (currentGameId != m_CurrentGameId) {
        int oldGameId = m_CurrentGameId;
        m_CurrentGameId = currentGameId;

        // First, invalidate the running state of newly running game
        for (int i = 0; i < m_VisibleApps.count(); i++) {
            if (m_VisibleApps[i].id == m_CurrentGameId) {
                emit dataChanged(createIndex(i, 0),
                                 createIndex(i, 0),
                                 QVector<int>() << RunningRole);
                break;
            }
        }

        // Next, invalidate the running state of the old game (if it exists)
        if (oldGameId != 0) {
            for (int i = 0; i < m_VisibleApps.count(); i++) {
                if (m_VisibleApps[i].id == oldGameId) {
                    emit dataChanged(createIndex(i, 0),
                                     createIndex(i, 0),
                                     QVector<int>() << RunningRole);
                    break;
                }
            }
        }
    }
}

void AppModel::handleBoxArtLoaded(QSharedPointer<NvComputer> computer, NvApp app, QUrl /* image */)
{
    Q_ASSERT(computer == m_Computer);

    int index = -1;
    for (int i = 0; i < m_VisibleApps.count(); i++) {
        if (m_VisibleApps.at(i).id == app.id) {
            index = i;
            break;
        }
    }

    // Make sure we're not delivering a callback to an app that's already been removed
    if (index >= 0) {
        // Let our view know the box art data has changed for this app
        emit dataChanged(createIndex(index, 0),
                         createIndex(index, 0),
                         QVector<int>() << BoxArtRole);
    }
    else {
        qWarning() << "App not found for box art callback:" << app.name;
    }
}
