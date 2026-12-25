#pragma once

#include <QRunnable>

#include <functional>
#include <utility>

// QRunnable::create() needs Qt 5.15, which the Steam Link build lacks
class FunctionTask : public QRunnable
{
public:
    explicit FunctionTask(std::function<void()> fn) : m_Fn(std::move(fn)) {}

    void run() override
    {
        m_Fn();
    }

private:
    std::function<void()> m_Fn;
};
