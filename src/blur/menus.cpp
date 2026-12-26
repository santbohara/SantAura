// For the desktop and the taskbar, which are one program: blurs what is behind their menus and leaves everything else alone.
#include "follower.h"

#include <QStyle>
#include <algorithm>

class Menus : public Follower
{
    Q_OBJECT
public:
    Menus()
    {
        if (start() && m_on) {
            qputenv(styleName, "santaura-dark-menus");
        }
    }

    bool eventFilter(QObject *object, QEvent *event) override
    {
        if (event->type() == QEvent::Show && !m_loaded && object->isWindowType()) {
            // Union reads the name once, when it is first needed. Programs started from the desktop must not get it, so that is now.
            m_loaded = true;
            const QMenu menu;
            menu.style()->pixelMetric(QStyle::PM_MenuPanelWidth, nullptr, &menu);
            qunsetenv(styleName);
        }
        if (event->type() == QEvent::Show && object->inherits("QQuickWindow") && isNormalWindow(static_cast<QWindow *>(object)->type())) {
            connect(object, SIGNAL(afterAnimating()), this, SLOT(checkMenus()), Qt::UniqueConnection);
        }
        if (object->isWidgetType()) {
            if (auto menu = qobject_cast<QMenu *>(object)) {
                if (event->type() == QEvent::Show) {
                    refresh(); // the desktop isn't told when KWin's blur is turned on or off
                }
                menuEvent(menu, event->type());
            }
        }
        return false;
    }

private Q_SLOTS:
    // Runs before a settings window draws a frame. What is open on top of its page is in the overlay.
    void checkMenus()
    {
        const auto layers = childItems(contentItem(sender()));
        for (QObject *layer : layers) {
            if (layer->inherits("QQuickOverlay")) {
                const auto popupItems = childItems(layer);
                std::for_each(popupItems.begin(), popupItems.end(), markInside);
            }
        }
    }

private:
    bool m_loaded = false;
};

extern "C" Q_DECL_EXPORT QObject *santaura_menus(const QString &)
{
    return new Menus;
}

#include "menus.moc"
