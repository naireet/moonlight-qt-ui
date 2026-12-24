#pragma once

#include <QStringList>
#include <QVector>

// A key as the host understands it
struct HostKey
{
    short vkCode = 0;       // Windows VK_* code
    char modifier = 0;      // MODIFIER_* bit this key contributes while held
    bool extended = false;  // Has the 0xE0 scancode prefix
};

namespace KeyChord
{
    constexpr int k_MaxKeys = 8;

    // Converts key names to host keys. The names are those of Nightjar's
    // shortcut export (see its KeyboardShortcuts.java), including the aliases
    // it accepts on import. Returns an empty list if any key is unknown or
    // repeated, or if there are none or more than k_MaxKeys.
    QVector<HostKey> parse(const QStringList& names);
}
