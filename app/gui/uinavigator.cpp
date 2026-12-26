#include "uinavigator.h"

#include <QtMath>

void UiNavigator::collect(QQuickItem* item, QList<QQuickItem*>& targets) const
{
    if (!item->isVisible() || !item->isEnabled()) {
        return;
    }

    if (item->property("navTarget").toBool() && item->width() > 0 && item->height() > 0) {
        targets.append(item);
        return;
    }

    const auto children = item->childItems();
    for (QQuickItem* child : children) {
        collect(child, targets);
    }
}

static QRectF sceneRect(QQuickItem* item)
{
    return item->mapRectToScene(QRectF(0, 0, item->width(), item->height()));
}

QQuickItem* UiNavigator::next(QQuickItem* root, QQuickItem* from, int key) const
{
    if (root == nullptr) {
        return nullptr;
    }
    if (from == nullptr) {
        return first(root);
    }

    // The focus may be on something inside a target, like a text input
    QQuickItem* origin = from;
    for (QQuickItem* item = from; item != nullptr && item != root; item = item->parentItem()) {
        if (item->property("navTarget").toBool()) {
            origin = item;
            break;
        }
    }

    QList<QQuickItem*> targets;
    collect(root, targets);

    const QRectF a = sceneRect(origin);
    const bool horizontal = key == Qt::Key_Left || key == Qt::Key_Right;

    QQuickItem* best = nullptr;
    qreal bestScore = 0;
    for (QQuickItem* target : targets) {
        if (target == origin) {
            continue;
        }

        const QRectF b = sceneRect(target);
        qreal along;  // Distance from edge to edge in the direction of travel
        qreal ahead;  // Distance from center to center in the same direction
        switch (key) {
        case Qt::Key_Left:
            along = a.left() - b.right();
            ahead = a.center().x() - b.center().x();
            break;
        case Qt::Key_Right:
            along = b.left() - a.right();
            ahead = b.center().x() - a.center().x();
            break;
        case Qt::Key_Up:
            along = a.top() - b.bottom();
            ahead = a.center().y() - b.center().y();
            break;
        case Qt::Key_Down:
            along = b.top() - a.bottom();
            ahead = b.center().y() - a.center().y();
            break;
        default:
            return nullptr;
        }

        // It has to be past us, not merely offset
        qreal size = horizontal ? qMin(a.width(), b.width()) : qMin(a.height(), b.height());
        if (ahead <= 0 || along < -size / 2) {
            continue;
        }

        // How far it is off to the side, zero if the two overlap
        qreal aside = horizontal ? qMax(qreal(0), qMax(a.top() - b.bottom(), b.top() - a.bottom()))
                                 : qMax(qreal(0), qMax(a.left() - b.right(), b.left() - a.right()));

        // Left and right stay in the row
        if (horizontal && aside > 0) {
            continue;
        }

        qreal offCenter = horizontal ? qAbs(a.center().y() - b.center().y())
                                     : qAbs(a.center().x() - b.center().x());
        qreal score = qMax(qreal(0), along) + aside * 2 + offCenter * 0.1;
        if (best == nullptr || score < bestScore) {
            best = target;
            bestScore = score;
        }
    }

    return best;
}

QQuickItem* UiNavigator::first(QQuickItem* root) const
{
    if (root == nullptr) {
        return nullptr;
    }

    QList<QQuickItem*> targets;
    collect(root, targets);

    QQuickItem* best = nullptr;
    QRectF bestRect;
    for (QQuickItem* target : targets) {
        const QRectF rect = sceneRect(target);
        if (best == nullptr || rect.top() < bestRect.top() - 4 ||
                (rect.top() < bestRect.top() + 4 && rect.left() < bestRect.left())) {
            best = target;
            bestRect = rect;
        }
    }

    return best;
}
