// Gives an app a slightly see-through background and asks KWin to blur what is behind it.
//
// The colours come from our own copy of the colour scheme, in which the window colours have an alpha value.
// Without our theme, or without KWin's blur, that copy is not used and the app looks the way it always does.
#include "tokens.h"

#include <QApplication>
#include <QDBusConnection>
#include <QEvent>
#include <QFile>
#include <QHash>
#include <QLibrary>
#include <QList>
#include <QPainter>
#include <QPointer>
#include <QStandardPaths>
#include <QSurfaceFormat>
#include <QTimer>
#include <QWidget>
#include <QWindow>
#include <algorithm>
#include <iterator>

// Looked up by name, so that building needs no more packages than the window frame does.
// A function that is missing leaves the app as it is.
template<typename Function>
static Function find(const char *library, const char *name)
{
    return reinterpret_cast<Function>(QLibrary::resolve(QString::fromLatin1(library), name));
}
constexpr const char *windowSystem = "libKF6WindowSystem.so.6";
constexpr const char *quick = "libQt6Quick.so.6";
constexpr const char *quickWidgets = "libQt6QuickWidgets.so.6";

// The value of a key in KDE's global settings; the first file that has it wins.
static QByteArray setting(const QByteArray &group, const QByteArray &key)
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

static bool isSeeThrough(const QPalette &palette)
{
    return palette.color(QPalette::Window).alpha() < 255;
}

class Blur : public QObject
{
    Q_OBJECT
public:
    explicit Blur(const QString &folder)
        : m_scheme(folder + QStringLiteral("/SantauraDark.colors"))
    {
        m_available = find<bool (*)(int)>(windowSystem, "_ZN14KWindowEffects17isEffectAvailableENS_6EffectE");
        m_enable = find<void (*)(QWindow *, bool, const QRegion &)>(windowSystem, "_ZN14KWindowEffects16enableBlurBehindEP7QWindowbRK7QRegion");
        if (!m_available || !m_enable || !QFile::exists(m_scheme)) {
            return;
        }
        QSurfaceFormat format = QSurfaceFormat::defaultFormat();
        format.setAlphaBufferSize(8);
        QSurfaceFormat::setDefaultFormat(format);
        refresh();
        if (m_on) {
            // Union reads this once, before the first window. Programs started from here must not get it.
            qputenv(styleName, "santaura-dark-blur"); // a name: with a path Union reads the files again and again
        }
        // KWin's answer about blur takes a moment, so expect a yes until then.
        QTimer::singleShot(1000, this, [this] {
            m_canAsk = true;
            refresh();
        });
        qApp->installEventFilter(this);
        QDBusConnection::sessionBus().connect(QString(), QStringLiteral("/KGlobalSettings"), QStringLiteral("org.kde.KGlobalSettings"),
                                              QStringLiteral("notifyChange"), this, SLOT(refresh()));
    }

    bool eventFilter(QObject *object, QEvent *event) override
    {
        if (event->type() == QEvent::ApplicationActivate) {
            refresh();
        } else if (object->isWidgetType()) {
            if (!m_ready) {
                m_ready = true; // the app object is complete as soon as it has widgets
                if (m_on && qApp->property(schemeProperty).toString() == m_scheme) {
                    applyPalette();
                }
            }
            if (m_on && event->type() == QEvent::Paint && object->inherits("CustomTitle")) {
                return true; // the strip behind a page's title in System Settings, which is the same background once more
            }
            widgetEvent(static_cast<QWidget *>(object), event->type());
        } else if (object->isWindowType() && event->type() == QEvent::Show) {
            windowShown(static_cast<QWindow *>(object));
        }
        return false;
    }

public Q_SLOTS:
    // Follows the user to another theme and back, and notices when KWin's blur is turned off.
    void refresh()
    {
        const bool on = setting("General", "ColorScheme") == "SantauraDark" && setting("KDE", "widgetStyle").toLower() == "union"
            && setting("KDE", "unionStyle") == "santaura-dark" && (!m_canAsk || m_available(blurBehind));
        if (on == m_on) {
            return;
        }
        m_on = on;
        // An app that has its own colours chosen in its menu keeps them.
        const QString now = qApp->property(schemeProperty).toString();
        if (now.isEmpty() || now == m_scheme) {
            qApp->setProperty(schemeProperty, on ? m_scheme : QString());
            applyPalette();
        }
    }

    // Runs before Qt Quick draws a frame.
    void checkItems()
    {
        static const auto content = find<QObject *(*)(const QObject *)>(quick, "_ZNK12QQuickWindow11contentItemEv");
        QObject *item = content ? content(sender()) : nullptr;
        if (!item) {
            return;
        }
        if (QWidget *widget = m_quickWidgets.value(sender())) {
            setClearColor(widget);
        }
        if (m_on) {
            findSpecialItems(item, sender()->property("color").value<QColor>().rgba() == tokens::blurWindow);
        }
        recolor(m_solidItems, m_on ? QColor(tokens::view) : qApp->palette().color(QPalette::Base));
        recolor(m_emptyItems, m_on ? QColor(Qt::transparent) : qApp->palette().color(QPalette::Window));
    }

private:
    static constexpr const char *styleName = "UNION_STYLE_NAME";
    static constexpr const char *schemeProperty = "KDE_COLOR_SCHEME_PATH";
    static constexpr int blurBehind = 7; // KWindowEffects::BlurBehind

    static bool isNormalWindow(Qt::WindowType type)
    {
        return type == Qt::Window || type == Qt::Dialog;
    }

    // Qt Widgets got their colours before this helper started, so they are set here with the same values as in the file.
    void applyPalette()
    {
        if (!m_ready) {
            return;
        }
        QPalette palette;
        if (m_on) {
            palette.setColor(QPalette::Window, QColor::fromRgba(tokens::blurWindow));
            palette.setColor(QPalette::Base, QColor::fromRgba(tokens::blurView));
            palette.setColor(QPalette::Button, QColor::fromRgba(tokens::blurControl));
            palette.setColor(QPalette::AlternateBase, QColor::fromRgba(tokens::blurRaised));
        }
        QApplication::setPalette(palette);
        if (!m_on) {
            const auto widgets = QApplication::allWidgets();
            for (QWidget *widget : widgets) {
                if (widget->property(emptied).toBool()) {
                    widget->setProperty(emptied, false);
                    widget->setAutoFillBackground(true);
                }
            }
        }
    }

    // Dolphin's information panel fills itself with the window's colour, and twice the same see-through colour looks solid.
    void emptyBackground(QWidget *widget)
    {
        if (!m_on || !widget->autoFillBackground() || widget->palette().color(widget->backgroundRole()).rgb() != QColor::fromRgba(tokens::blurWindow).rgb()) {
            return;
        }
        for (const QWidget *part = widget; part && !part->isWindow(); part = part->parentWidget()) {
            if (part->inherits("InformationPanel")) {
                widget->setAutoFillBackground(false);
                widget->setProperty(emptied, true);
                return;
            }
        }
    }

    void windowShown(QWindow *window)
    {
        qunsetenv(styleName);
        if (isNormalWindow(window->type())) {
            m_enable(window, true, QRegion());
        }
        if (window->inherits("QQuickWindow")) {
            connect(window, SIGNAL(afterAnimating()), this, SLOT(checkItems()), Qt::UniqueConnection);
        }
    }

    void widgetEvent(QWidget *widget, QEvent::Type type)
    {
        if (widget->isWindow()) {
            if (!isNormalWindow(widget->windowType())) {
                if (type == QEvent::Show) {
                    keepPopupSolid(widget);
                }
                return;
            }
            if (!widget->testAttribute(Qt::WA_WState_Created) && !widget->testAttribute(Qt::WA_TranslucentBackground)) {
                widget->setAttribute(Qt::WA_TranslucentBackground);
                widget->setProperty(ours, true);
            }
            if (type == QEvent::Paint && widget->property(ours).toBool()) {
                paintBackground(widget);
            }
        } else if (type == QEvent::ParentChange && widget->property(ours).toBool()) {
            // Made on its own first, so it looked like a window until now.
            widget->setProperty(ours, false);
            widget->setAttribute(Qt::WA_TranslucentBackground, false);
            widget->setAttribute(Qt::WA_NoSystemBackground, false);
        } else if (type == QEvent::Show && !widget->property(ours).toBool() && widget->inherits("QQuickWidget")) {
            widget->setProperty(ours, true);
            showThrough(widget);
        } else if (type == QEvent::Paint) {
            emptyBackground(widget);
        }
    }

    // Lists that drop down from a text field have nothing blurred behind them.
    void keepPopupSolid(QWidget *widget)
    {
        QPalette palette = qApp->palette();
        if (isSeeThrough(palette)) {
            for (const auto role : {QPalette::Window, QPalette::Base, QPalette::AlternateBase, QPalette::Button}) {
                palette.setColor(role, QColor(tokens::view));
            }
            widget->setPalette(palette);
            widget->setProperty(ours, true);
        } else if (widget->property(ours).toBool()) {
            widget->setPalette(QPalette());
        }
    }

    void paintBackground(QWidget *window)
    {
        QPainter painter(window);
        painter.setCompositionMode(QPainter::CompositionMode_Source);
        const QColor color = window->palette().color(QPalette::Window);
        painter.fillRect(window->rect(), color);
        if (color.alpha() == 255) {
            return;
        }
        // Qt Quick parts have this background in themselves, and two of them would look solid.
        for (const auto &part : std::as_const(m_quickWidgets)) {
            if (part && part->isVisible() && part->window() == window) {
                painter.fillRect(QRect(part->mapTo(window, QPoint()), part->size()), Qt::transparent);
            }
        }
    }

    static QObject *quickWindow(const QWidget *quickWidget)
    {
        static const auto get = find<QObject *(*)(const QWidget *)>(quickWidgets, "_ZNK12QQuickWidget11quickWindowEv");
        return get ? get(quickWidget) : nullptr;
    }

    void setClearColor(QWidget *quickWidget)
    {
        static const auto set = find<void (*)(QWidget *, const QColor &)>(quickWidgets, "_ZN12QQuickWidget13setClearColorERK6QColor");
        const QColor color = m_on ? QColor::fromRgba(tokens::blurWindow) : qApp->palette().color(QPalette::Window);
        if (set && quickWidget->property(background).value<QColor>() != color) {
            quickWidget->setProperty(background, color);
            set(quickWidget, color);
        }
    }

    // The window has a hole where a Qt Quick part is, so the background has to be in the part itself.
    void showThrough(QWidget *quickWidget)
    {
        QObject *window = quickWindow(quickWidget);
        if (!window) {
            return;
        }
        quickWidget->setAttribute(Qt::WA_TranslucentBackground);
        m_quickWidgets.insert(window, quickWidget);
        connect(quickWidget, &QObject::destroyed, this, [this, window] {
            m_quickWidgets.remove(window);
        });
        connect(window, SIGNAL(afterAnimating()), this, SLOT(checkItems()), Qt::UniqueConnection);
        setClearColor(quickWidget);
    }

    static QList<QObject *> childItems(const QObject *item)
    {
        static const auto children = find<QList<QObject *> (*)(const QObject *)>(quick, "_ZNK10QQuickItem10childItemsEv");
        return children ? children(item) : QList<QObject *>();
    }

    // Two kinds of items must not be see-through: the preview cards in System Settings, which show their blue outline
    // through it, and what opens on top of a page, which shows the page. And in a window that is
    // filled already, whatever repeats the window's colour must be empty, because twice the same see-through colour looks solid.
    void findSpecialItems(QObject *item, bool filled)
    {
        enum Kind { Other, Card, Popup, Rectangle, Header };
        auto known = m_kinds.constFind(item->metaObject());
        if (known == m_kinds.constEnd()) {
            int kind = Other;
            for (auto type = item->metaObject(); type && kind == Other; type = type->superClass()) {
                const QByteArray name(type->className());
                kind = name.startsWith("GridDelegate_") ? Card : name == "QQuickPopupItem" ? Popup : name == "QQuickRectangle" ? Rectangle
                    : name.startsWith("ToolBarPageHeader_") ? Header : Other;
            }
            known = m_kinds.insert(item->metaObject(), kind);
        }
        const int kind = *known;
        if (kind == Rectangle && filled && item->property("color").value<QColor>().rgba() == tokens::blurWindow && !m_emptyItems.contains(item)) {
            m_emptyItems.append(item);
        }
        const auto items = childItems(item);
        for (QObject *child : items) {
            if (kind == Card) {
                const auto areas = childItems(child); // the card, and the picture area inside it
                for (QObject *area : areas) {
                    remember(area, m_solidItems);
                }
                continue;
            }
            if (kind == Popup) {
                remember(child, m_solidItems);
            } else if (kind == Header && filled && QByteArrayView(child->metaObject()->className()).startsWith("Separator_")) {
                // A line that the solid background of a page's heading normally hides
                const auto lines = childItems(child);
                std::copy_if(lines.begin(), lines.end(), std::back_inserter(m_emptyItems), [this](QObject *line) {
                    return !m_emptyItems.contains(line);
                });
            }
            findSpecialItems(child, filled && kind != Popup);
        }
    }

    static void remember(QObject *item, QList<QPointer<QObject>> &list)
    {
        if (list.contains(item)) {
            return;
        }
        const QRgb color = item->property("color").value<QColor>().rgba();
        if (color == tokens::blurView || color == tokens::blurWindow) {
            list.append(item);
        }
    }

    static void recolor(QList<QPointer<QObject>> &list, const QColor &color)
    {
        list.removeIf([&](const QPointer<QObject> &item) {
            if (item && item->property("color").value<QColor>() != color) {
                item->setProperty("color", color);
            }
            return !item;
        });
    }

    static constexpr const char *ours = "_santaura_blur";
    static constexpr const char *emptied = "_santaura_blur_emptied";
    static constexpr const char *background = "_santaura_blur_background";
    const QString m_scheme;
    bool (*m_available)(int) = nullptr;
    void (*m_enable)(QWindow *, bool, const QRegion &) = nullptr;
    QHash<const QMetaObject *, int> m_kinds;
    QList<QPointer<QObject>> m_solidItems;
    QList<QPointer<QObject>> m_emptyItems;
    QHash<QObject *, QPointer<QWidget>> m_quickWidgets;
    bool m_on = false;
    bool m_canAsk = false;
    bool m_ready = false;
};

extern "C" Q_DECL_EXPORT QObject *santaura_blur(const QString &folder)
{
    return new Blur(folder);
}

#include "blur.moc"
