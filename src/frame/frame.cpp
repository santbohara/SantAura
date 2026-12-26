#include "frame.h"
#include "button.h"
#include "shadow.h"
#include "tokens.h"

#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/DecorationSettings>
#include <KDecoration3/ScaleHelpers>
#include <KPluginFactory>
#include <QFontMetricsF>
#include <QPainter>
#include <QPainterPath>
#include <QRegion>
#include <QTimer>

using namespace KDecoration3;

K_PLUGIN_FACTORY_WITH_JSON(FrameFactory, "org.santaura.frame.json", registerPlugin<Frame>(); registerPlugin<Button>();)

Frame::Frame(QObject *parent, const QVariantList &args)
    : Decoration(parent, args)
{
}

bool Frame::init()
{
    const auto create = [this](DecorationButtonType type, Decoration *, QObject *parent) -> DecorationButton * {
        return new Button(type, this, parent);
    };
    m_left = new DecorationButtonGroup(DecorationButtonGroup::Position::Left, this, create);
    m_right = new DecorationButtonGroup(DecorationButtonGroup::Position::Right, this, create);

    const auto *w = window();
    connect(w, &DecoratedWindow::widthChanged, this, &Frame::updateFrame);
    connect(w, &DecoratedWindow::maximizedChanged, this, &Frame::updateFrame);
    connect(w, &DecoratedWindow::maximizedHorizontallyChanged, this, &Frame::updateFrame);
    connect(w, &DecoratedWindow::maximizedVerticallyChanged, this, &Frame::updateFrame);
    connect(w, &DecoratedWindow::adjacentScreenEdgesChanged, this, &Frame::updateFrame);
    connect(w, &DecoratedWindow::shadedChanged, this, &Frame::updateFrame);
    connect(w, &DecoratedWindow::nextScaleChanged, this, &Frame::updateFrame);
    connect(w, &DecoratedWindow::captionChanged, this, [this] {
        update(titleBar());
    });
    connect(w, &DecoratedWindow::paletteChanged, this, [this] {
        updateBlur();
        update();
    });
    connect(w, &DecoratedWindow::activeChanged, this, [this] {
        updateShadow();
        update();
    });

    const auto s = settings();
    connect(s.get(), &DecorationSettings::reconfigured, this, &Frame::updateFrame);
    connect(s.get(), &DecorationSettings::fontChanged, this, &Frame::updateFrame);
    // The groups make their buttons again on this signal, so place them after that.
    const auto later = [this] {
        QTimer::singleShot(0, this, &Frame::updateFrame);
    };
    connect(s.get(), &DecorationSettings::decorationButtonsLeftChanged, this, later);
    connect(s.get(), &DecorationSettings::decorationButtonsRightChanged, this, later);

    updateFrame();
    updateShadow();
    return true;
}

QColor Frame::background() const
{
    return window()->color(window()->isActive() ? ColorGroup::Active : ColorGroup::Inactive, ColorRole::TitleBar);
}

QColor Frame::foreground() const
{
    return window()->color(window()->isActive() ? ColorGroup::Active : ColorGroup::Inactive, ColorRole::Foreground);
}

Qt::Edges Frame::touchedEdges() const
{
    const auto *w = window();
    Qt::Edges edges = w->adjacentScreenEdges();
    if (w->isMaximizedHorizontally()) {
        edges |= Qt::LeftEdge | Qt::RightEdge;
    }
    if (w->isMaximizedVertically()) {
        edges |= Qt::TopEdge | Qt::BottomEdge;
    }
    return edges;
}

qreal Frame::titleBarHeight() const
{
    // Grows with a large title font instead of cutting it off.
    const qreal text = QFontMetricsF(settings()->font()).height() + 12;
    return snapToPixelGrid(std::max(tokens::titleBar, text), window()->nextScale());
}

void Frame::updateFrame()
{
    const auto *w = window();
    const qreal bar = titleBarHeight();
    setBorders(QMarginsF(0, bar, 0, 0));
    setTitleBar(QRectF(0, 0, w->width(), bar));

    // The frame has no visible sides, so give the pointer a few pixels outside the window for resizing.
    const Qt::Edges edges = touchedEdges();
    const auto grip = [&](Qt::Edge edge) {
        return edges.testFlag(edge) ? 0.0 : 8.0;
    };
    setResizeOnlyBorders(QMarginsF(grip(Qt::LeftEdge), 0, grip(Qt::RightEdge), grip(Qt::BottomEdge)));

    // A corner that touches the screen edge is square, so no wallpaper shows through there.
    const auto corner = [&](Qt::Edges sides) {
        return edges & sides ? 0.0 : tokens::windowRadius;
    };
    const BorderRadius radius(corner(Qt::TopEdge | Qt::LeftEdge),
                              corner(Qt::TopEdge | Qt::RightEdge),
                              corner(Qt::BottomEdge | Qt::RightEdge),
                              corner(Qt::BottomEdge | Qt::LeftEdge));
    setBorderRadius(radius);

    QColor line(Qt::white);
    line.setAlphaF(float(tokens::outline));
    setBorderOutline(w->isMaximized() ? BorderOutline() : BorderOutline(pixelSize(w->nextScale()), line, radius));
    setOpaque(false);

    updateBlur();
    updateButtons();
    update();
}

void Frame::updateBlur()
{
    // Only the apps with a blurred background have a see-through title bar.
    setBlurRegion(background().alpha() < 255 ? QRegion(titleBar().toAlignedRect()) : QRegion());
}

void Frame::updateButtons()
{
    constexpr qreal width = 34;
    const qreal bar = titleBarHeight();
    // In a maximised window the corner buttons reach the very edge, where the pointer lands.
    const qreal margin = window()->isMaximized() ? 0 : 6;
    for (auto *group : {m_left, m_right}) {
        const auto buttons = group->buttons();
        for (auto *button : buttons) {
            button->setGeometry(QRectF(button->geometry().topLeft(), QSizeF(width, bar)));
        }
        group->setSpacing(0);
    }
    m_left->setPos(QPointF(margin, 0));
    m_right->setPos(QPointF(size().width() - margin - m_right->geometry().width(), 0));
}

void Frame::updateShadow()
{
    setShadow(windowShadow(window()->isActive()));
}

void Frame::paint(QPainter *painter, const QRectF &repaintArea)
{
    const QRectF bar = titleBar();
    if (!bar.intersects(repaintArea)) {
        return;
    }
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    painter->setPen(Qt::NoPen);
    painter->setBrush(background());

    // KWin clips the window to the same corners; drawing them here too keeps the edge smooth.
    const BorderRadius radius = borderRadius();
    const qreal left = radius.topLeft();
    const qreal right = radius.topRight();
    QPainterPath path(QPointF(bar.left(), bar.bottom()));
    path.lineTo(bar.left(), bar.top() + left);
    path.arcTo(QRectF(bar.left(), bar.top(), 2 * left, 2 * left), 180, -90);
    path.lineTo(bar.right() - right, bar.top());
    path.arcTo(QRectF(bar.right() - 2 * right, bar.top(), 2 * right, 2 * right), 90, -90);
    path.lineTo(bar.bottomRight());
    path.closeSubpath();
    painter->drawPath(path);
    painter->restore();

    // Centred on the window; moved aside only when the buttons leave no room.
    painter->save();
    const qreal from = m_left->geometry().right() + 8;
    const qreal to = m_right->geometry().left() - 8;
    if (to > from) {
        const QFont font = settings()->font();
        const QFontMetricsF metrics(font);
        const QString caption = metrics.elidedText(window()->caption(), Qt::ElideMiddle, to - from);
        const qreal width = std::min(metrics.horizontalAdvance(caption) + 2, to - from);
        const qreal x = std::clamp(bar.center().x() - width / 2, from, to - width);
        painter->setFont(font);
        painter->setPen(foreground());
        painter->drawText(QRectF(x, bar.top(), width, bar.height()), Qt::AlignCenter | Qt::TextSingleLine, caption);
    }
    painter->restore();

    m_left->paint(painter, repaintArea);
    m_right->paint(painter, repaintArea);
}

#include "frame.moc"
