// What both parts of the helper need: when the blur is on, and how menus get it.
#pragma once
#include "tokens.h"

#include <QByteArray>
#include <QEvent>
#include <QFile>
#include <QLibrary>
#include <QMenu>
#include <QObject>
#include <QPainter>
#include <QPainterPath>
#include <QStandardPaths>
#include <QWindow>

// Looked up by name, so that building needs no more packages than the window frame does.
// A function that is missing leaves the app as it is.
template<typename Function>
Function find(const char *library, const char *name)
{
    return reinterpret_cast<Function>(QLibrary::resolve(QString::fromLatin1(library), name));
}
constexpr const char *styleName = "UNION_STYLE_NAME";
constexpr const char *windowSystem = "libKF6WindowSystem.so.6";
constexpr const char *quick = "libQt6Quick.so.6";
constexpr const char *quickWidgets = "libQt6QuickWidgets.so.6";

// The value of a key in KDE's global settings; the first file that has it wins.
inline QByteArray setting(const QByteArray &group, const QByteArray &key)
{
    const auto files = QStandardPaths::locateAll(QStandardPaths::GenericConfigLocation, QStringLiteral("kdeglobals"));
    for (const QString &path : files) {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly)) {
            continue;
        }
        bool inside = false;
        while (!file.atEnd()) {
            const QByteArray line = file.readLine().trimmed();
            if (line.startsWith('[')) {
                inside = line == '[' + group + ']';
            } else if (inside && line.startsWith(key + '=')) {
                return line.mid(key.size() + 1);
            }
        }
    }
    return {};
}

// Follows the user to another theme and back, and notices when KWin's blur is turned off.
class Follower : public QObject
{
    Q_OBJECT
public:
    Follower();

public Q_SLOTS:
    void refresh();

protected:
    virtual void changed()
    {
    }
    // Starts following; false if something it needs is missing.
    bool start();
    void enable(QWindow *window, const QRegion &region = {}) const
    {
        m_enable(window, true, region);
    }
    // Menus are windows of their own. Their see-through colour comes from the app style.
    void menuEvent(QMenu *menu, QEvent::Type type) const;

    static bool isNormalWindow(Qt::WindowType type)
    {
        return type == Qt::Window || type == Qt::Dialog;
    }

    static QObject *contentItem(const QObject *window)
    {
        static const auto content = find<QObject *(*)(const QObject *)>(quick, "_ZNK12QQuickWindow11contentItemEv");
        return content ? content(window) : nullptr;
    }

    static QList<QObject *> childItems(const QObject *item)
    {
        static const auto children = find<QList<QObject *> (*)(const QObject *)>(quick, "_ZNK10QQuickItem10childItemsEv");
        return children && item ? children(item) : QList<QObject *>();
    }

    // Menus inside a window have nothing blurred behind them either. The app style keeps what has this name solid.
    static void markInside(QObject *popupItem)
    {
        if (QObject *popup = popupItem->parent(); popup && popup->inherits("QQuickMenu")) {
            const auto parts = popup->children();
            for (QObject *part : parts) {
                if (part->inherits("Union::Quick::QuickElement") && part->property("elementId").toString().isEmpty()) {
                    part->setProperty("elementId", QStringLiteral("inside"));
                }
            }
        }
    }

    bool m_on = false;

private:
    bool (*m_available)(int) = nullptr;
    void (*m_enable)(QWindow *, bool, const QRegion &) = nullptr;
    bool m_union = false; // the app style that has our see-through menus
    bool m_canAsk = false;
};
