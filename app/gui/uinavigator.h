#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickItem>

// Finds the control to focus when a direction is pressed, going by where the
// controls are on screen. Items take part by declaring "navTarget: true".
class UiNavigator : public QObject
{
    Q_OBJECT

public:
    explicit UiNavigator(QObject* parent = nullptr) : QObject(parent) {}

    // The best target inside root in the direction of an arrow key as seen
    // from an item, or null if there is nothing that way
    Q_INVOKABLE QQuickItem* next(QQuickItem* root, QQuickItem* from, int key) const;

    // The first target inside root in reading order
    Q_INVOKABLE QQuickItem* first(QQuickItem* root) const;

private:
    void collect(QQuickItem* item, QList<QQuickItem*>& targets) const;
};
