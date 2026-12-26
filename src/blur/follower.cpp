#include "follower.h"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QTimer>

static constexpr int blurBehind = 7; // KWindowEffects::BlurBehind

Follower::Follower()
    : m_available(find<bool (*)(int)>(windowSystem, "_ZN14KWindowEffects17isEffectAvailableENS_6EffectE"))
    , m_enable(find<void (*)(QWindow *, bool, const QRegion &)>(windowSystem, "_ZN14KWindowEffects16enableBlurBehindEP7QWindowbRK7QRegion"))
{
}

bool Follower::start()
{
    if (!m_available || !m_enable) {
        return false;
    }
    refresh();
    // KWin's answer about blur takes a moment, so expect a yes until then.
    QTimer::singleShot(1000, this, [this] {
        m_canAsk = true;
        refresh();
    });
    qApp->installEventFilter(this);
    QDBusConnection::sessionBus().connect(QString(), QStringLiteral("/KGlobalSettings"), QStringLiteral("org.kde.KGlobalSettings"),
                                          QStringLiteral("notifyChange"), this, SLOT(refresh()));
    return true;
}

void Follower::refresh()
{
    m_union = setting("KDE", "widgetStyle").toLower() == "union";
    const bool on = m_union && setting("KDE", "unionStyle") == "santaura-dark" && setting("General", "ColorScheme") == "SantauraDark"
        && (!m_canAsk || m_available(blurBehind));
    if (on != m_on) {
        m_on = on;
        changed();
    }
}

void Follower::menuEvent(QMenu *menu, QEvent::Type type) const
{
    if (!m_union) {
        return;
    }
    QPainterPath shape;
    shape.addRoundedRect(menu->rect(), tokens::menuRadius, tokens::menuRadius);
    if ((type == QEvent::Show || type == QEvent::Resize) && menu->windowHandle()) {
        // Not behind the thin border: that has no dark background and would light up.
        QPainterPath inside;
        inside.addRoundedRect(menu->rect().adjusted(1, 1, -1, -1), tokens::menuRadius - 1, tokens::menuRadius - 1);
        m_enable(menu->windowHandle(), m_on, QRegion(inside.toFillPolygon().toPolygon()));
    } else if (type == QEvent::Paint && !m_on) {
        // Nothing is blurred behind it, so it needs a solid background.
        QPainter painter(menu);
        painter.setRenderHint(QPainter::Antialiasing);
        QColor solid = menu->palette().color(QPalette::Window);
        solid.setAlpha(255);
        painter.fillPath(shape, solid);
    }
}
