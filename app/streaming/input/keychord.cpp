#include "keychord.h"

#include <Limelight.h>

#include <QHash>

#include <initializer_list>

static HostKey makeKey(int vkCode, bool extended = false, char modifier = 0)
{
    HostKey key;
    key.vkCode = (short)vkCode;
    key.extended = extended;
    key.modifier = modifier;
    return key;
}

static QHash<QString, HostKey> buildKeyTable()
{
    QHash<QString, HostKey> keys;
    auto add = [&keys](std::initializer_list<const char*> names, int vkCode, bool extended = false, char modifier = 0) {
        for (const char* name : names) {
            keys.insert(QString::fromLatin1(name), makeKey(vkCode, extended, modifier));
        }
    };

    // Extended flags match SdlInputHandler::handleKeyEvent()
    add({"CTRL", "CTRL_LEFT", "CONTROL", "LCONTROL"}, 0xA2, false, MODIFIER_CTRL);
    add({"CTRL_RIGHT", "RCONTROL"}, 0xA3, true, MODIFIER_CTRL);
    add({"SHIFT", "SHIFT_LEFT", "LSHIFT"}, 0xA0, false, MODIFIER_SHIFT);
    add({"SHIFT_RIGHT", "RSHIFT"}, 0xA1, false, MODIFIER_SHIFT);
    add({"ALT", "ALT_LEFT", "LMENU"}, 0xA4, false, MODIFIER_ALT);
    add({"ALT_RIGHT", "RMENU"}, 0xA5, true, MODIFIER_ALT);
    add({"WIN", "META_LEFT", "LWIN"}, 0x5B, true, MODIFIER_META);
    add({"META_RIGHT", "RWIN"}, 0x5C, true, MODIFIER_META);

    add({"ESC", "ESCAPE"}, 0x1B);
    add({"TAB"}, 0x09);
    add({"ENTER", "RETURN"}, 0x0D);
    add({"SPACE"}, 0x20);
    add({"BACKSPACE", "BACK", "DEL"}, 0x08);
    add({"DELETE", "FORWARD_DEL"}, 0x2E, true);
    add({"INSERT"}, 0x2D, true);
    add({"HOME", "MOVE_HOME"}, 0x24, true);
    add({"END", "MOVE_END"}, 0x23, true);
    add({"PAGE_UP", "PRIOR"}, 0x21, true);
    add({"PAGE_DOWN", "NEXT"}, 0x22, true);
    add({"DPAD_UP", "UP"}, 0x26, true);
    add({"DPAD_DOWN", "DOWN"}, 0x28, true);
    add({"DPAD_LEFT", "LEFT"}, 0x25, true);
    add({"DPAD_RIGHT", "RIGHT"}, 0x27, true);
    add({"CAPS_LOCK", "CAPITAL"}, 0x14);
    add({"NUM_LOCK", "NUMLOCK"}, 0x90);
    add({"SCROLL_LOCK", "SCROLL"}, 0x91);
    add({"SYSRQ", "SNAPSHOT"}, 0x2C, true);
    add({"BREAK", "PAUSE"}, 0x13);
    add({"MENU"}, 0x5D, true);

    add({"NUMPAD_ADD"}, 0x6B);
    add({"NUMPAD_SUBTRACT"}, 0x6D);
    add({"NUMPAD_MULTIPLY"}, 0x6A);
    add({"NUMPAD_DIVIDE"}, 0x6F, true);
    add({"NUMPAD_DOT"}, 0x6E);
    add({"NUMPAD_ENTER"}, 0x0D, true);

    add({"GRAVE"}, 0xC0);
    add({"MINUS"}, 0xBD);
    add({"EQUALS"}, 0xBB);
    add({"LEFT_BRACKET"}, 0xDB);
    add({"RIGHT_BRACKET"}, 0xDD);
    add({"BACKSLASH"}, 0xDC);
    add({"SEMICOLON"}, 0xBA);
    add({"APOSTROPHE"}, 0xDE);
    add({"COMMA"}, 0xBC);
    add({"PERIOD"}, 0xBE);
    add({"SLASH"}, 0xBF);

    for (char c = 'A'; c <= 'Z'; c++) {
        keys.insert(QString(QLatin1Char(c)), makeKey(c));
    }
    for (int i = 0; i <= 9; i++) {
        keys.insert(QString::number(i), makeKey(0x30 + i));
        keys.insert("NUMPAD_" + QString::number(i), makeKey(0x60 + i));
    }
    for (int i = 1; i <= 24; i++) {
        keys.insert("F" + QString::number(i), makeKey(0x70 + i - 1));
    }
    return keys;
}

QVector<HostKey> KeyChord::parse(const QStringList& names)
{
    static const QHash<QString, HostKey> s_Keys = buildKeyTable();

    if (names.isEmpty() || names.size() > k_MaxKeys) {
        return {};
    }

    QVector<HostKey> chord;
    for (const QString& rawName : names) {
        QString name = rawName.trimmed().toUpper();
        if (name.startsWith("VK_")) {
            // VK_MENU is Alt, while Android's MENU is the context menu key
            name = name == "VK_MENU" ? QString("ALT") : name.mid(3);
        }

        auto it = s_Keys.constFind(name);
        if (it == s_Keys.constEnd()) {
            return {};
        }
        for (const HostKey& key : chord) {
            if (key.vkCode == it->vkCode && key.extended == it->extended) {
                return {};
            }
        }
        chord.append(*it);
    }
    return chord;
}
