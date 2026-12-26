#include "button.h"
#include "frame.h"
#include "tokens.h"

#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/DecorationSettings>
#include <QIcon>
#include <QPainter>
#include <QPainterPath>

#include <algorithm>

using KDecoration3::DecorationButtonType;

Button::Button(DecorationButtonType type, Frame *frame, QObject *parent)
    : KDecoration3::DecorationButton(type, frame, parent)
    , m_frame(frame)
{
    m_hover.setStartValue(0.0);
    m_hover.setEndValue(1.0);
    m_hover.setDuration(120);
    m_hover.setEasingCurve(QEasingCurve::OutCubic);
    connect(&m_hover, &QVariantAnimation::valueChanged, this, [this] {
        update();
    });
    connect(this, &DecorationButton::hoveredChanged, this, [this](bool hovered) {
        m_hover.setDirection(hovered ? QAbstractAnimation::Forward : QAbstractAnimation::Backward);
        if (m_hover.state() != QAbstractAnimation::Running) {
            m_hover.start();
        }
    });

    const auto *window = frame->window();
    switch (type) {
    case DecorationButtonType::Close:
        setVisible(window->isCloseable());
        connect(window, &KDecoration3::DecoratedWindow::closeableChanged, this, &Button::setVisible);
        break;
    case DecorationButtonType::Maximize:
        setVisible(window->isMaximizeable());
        connect(window, &KDecoration3::DecoratedWindow::maximizeableChanged, this, &Button::setVisible);
        break;
    case DecorationButtonType::Minimize:
        setVisible(window->isMinimizeable());
        connect(window, &KDecoration3::DecoratedWindow::minimizeableChanged, this, &Button::setVisible);
        break;
    case DecorationButtonType::Shade:
        setVisible(window->isShadeable());
        connect(window, &KDecoration3::DecoratedWindow::shadeableChanged, this, &Button::setVisible);
        break;
    case DecorationButtonType::ContextHelp:
        setVisible(window->providesContextHelp());
        connect(window, &KDecoration3::DecoratedWindow::providesContextHelpChanged, this, &Button::setVisible);
        break;
    case DecorationButtonType::OnAllDesktops: {
        // Pointless with a single virtual desktop.
        const auto settings = frame->settings();
        setVisible(settings->isOnAllDesktopsAvailable());
        connect(settings.get(), &KDecoration3::DecorationSettings::onAllDesktopsAvailableChanged, this, &Button::setVisible);
        break;
    }
    case DecorationButtonType::ExcludeFromCapture:
        // A reminder that the window is hidden from screen sharing, so only shown when it is.
        setVisible(window->isExcludedFromCapture());
        connect(window, &KDecoration3::DecoratedWindow::excludeFromCaptureChanged, this, &Button::setVisible);
        break;
    case DecorationButtonType::ApplicationMenu:
        setVisible(window->hasApplicationMenu());
        connect(window, &KDecoration3::DecoratedWindow::hasApplicationMenuChanged, this, &Button::setVisible);
        break;
    case DecorationButtonType::Menu:
        connect(window, &KDecoration3::DecoratedWindow::iconChanged, this, [this] {
            update();
        });
        break;
    default:
        break;
    }
    // A button that comes or goes changes the room left for the others and the title.
    connect(this, &DecorationButton::visibilityChanged, frame, &Frame::updateFrame, Qt::QueuedConnection);
}

static Frame *ownerOf(QObject *parent, const QVariantList &args)
{
    auto *frame = qobject_cast<Frame *>(args.value(1).value<KDecoration3::Decoration *>());
    return frame ? frame : qobject_cast<Frame *>(parent);
}

Button::Button(QObject *parent, const QVariantList &args)
    : Button(args.value(0).value<DecorationButtonType>(), ownerOf(parent, args), parent)
{
    m_alone = true;
    setVisible(true);
}

void Button::paint(QPainter *painter, const QRectF &repaintArea)
{
    // A button on its own is drawn once, at any size, and without an area to repaint.
    if (type() == DecorationButtonType::Spacer || (!m_alone && (!isVisible() || !geometry().intersects(repaintArea)))) {
        return;
    }
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    if (m_alone) {
        const qreal zoom = std::min(geometry().width(), geometry().height()) / tokens::button;
        painter->translate(geometry().center());
        painter->scale(zoom, zoom);
        painter->translate(-geometry().center());
    }
    const QPointF centre = geometry().center();

    if (type() == DecorationButtonType::Menu) {
        constexpr qreal side = 16;
        const QRectF box(centre.x() - side / 2, centre.y() - side / 2, side, side);
        m_frame->window()->icon().paint(painter, box.toAlignedRect());
        painter->restore();
        return;
    }

    const bool close = type() == DecorationButtonType::Close;
    qreal strength = !m_alone && m_hover.state() == QAbstractAnimation::Running ? m_hover.currentValue().toReal() : (isHovered() ? 1.0 : 0.0);
    QColor glyph = m_frame->foreground();
    QColor disc = close ? QColor::fromRgb(tokens::negative) : glyph;
    qreal alpha = close ? 1.0 : 0.12;
    if (isPressed()) {
        strength = 1.0;
        alpha = close ? 0.8 : 0.2;
    } else if (isChecked() && type() != DecorationButtonType::Maximize) {
        strength = 1.0;
    }
    if (strength > 0) {
        disc.setAlphaF(float(alpha * strength));
        painter->setPen(Qt::NoPen);
        painter->setBrush(disc);
        painter->drawEllipse(centre, tokens::button / 2, tokens::button / 2);
        if (close && strength > 0.5) {
            glyph = QColor(0x1A, 0x1A, 0x1C);
        }
    }
    painter->translate(centre);
    paintGlyph(painter, glyph);
    painter->restore();
}

void Button::paintGlyph(QPainter *painter, const QColor &color) const
{
    painter->setPen(QPen(color, 1.3, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    painter->setBrush(Qt::NoBrush);
    switch (type()) {
    case DecorationButtonType::Close:
        painter->drawLine(QPointF(-4, -4), QPointF(4, 4));
        painter->drawLine(QPointF(4, -4), QPointF(-4, 4));
        break;
    case DecorationButtonType::Maximize:
        if (isChecked()) {
            painter->drawRoundedRect(QRectF(-4.5, -2.5, 7, 7), 1.8, 1.8);
            QPainterPath behind(QPointF(-2, -4.5));
            behind.lineTo(2.7, -4.5);
            behind.quadTo(4.5, -4.5, 4.5, -2.7);
            behind.lineTo(4.5, 2);
            painter->drawPath(behind);
        } else {
            painter->drawRoundedRect(QRectF(-4.5, -4.5, 9, 9), 2.2, 2.2);
        }
        break;
    case DecorationButtonType::Minimize:
        painter->drawLine(QPointF(-4.5, 0), QPointF(4.5, 0));
        break;
    case DecorationButtonType::OnAllDesktops:
        painter->setBrush(color);
        painter->drawEllipse(QPointF(0, 0), isChecked() ? 3 : 1.6, isChecked() ? 3 : 1.6);
        break;
    case DecorationButtonType::Shade: {
        const qreal way = isChecked() ? 1 : -1;
        painter->drawLine(QPointF(-4.5, -3.5), QPointF(4.5, -3.5));
        painter->drawPolyline(QPolygonF{QPointF(-3.5, 2 - 1.5 * way), QPointF(0, 2 + 1.5 * way), QPointF(3.5, 2 - 1.5 * way)});
        break;
    }
    case DecorationButtonType::KeepAbove:
        painter->drawPolyline(QPolygonF{QPointF(-4, 0), QPointF(0, -4), QPointF(4, 0)});
        painter->drawPolyline(QPolygonF{QPointF(-4, 4), QPointF(0, 0), QPointF(4, 4)});
        break;
    case DecorationButtonType::KeepBelow:
        painter->drawPolyline(QPolygonF{QPointF(-4, -4), QPointF(0, 0), QPointF(4, -4)});
        painter->drawPolyline(QPolygonF{QPointF(-4, 0), QPointF(0, 4), QPointF(4, 0)});
        break;
    case DecorationButtonType::ApplicationMenu:
        for (const qreal y : {-3.5, 0.0, 3.5}) {
            painter->drawLine(QPointF(-4.5, y), QPointF(4.5, y));
        }
        break;
    case DecorationButtonType::ExcludeFromCapture:
        painter->drawEllipse(QPointF(0, 0), 4.5, 4.5);
        painter->drawLine(QPointF(-3.2, 3.2), QPointF(3.2, -3.2));
        break;
    case DecorationButtonType::ContextHelp: {
        QFont font = painter->font();
        font.setPixelSize(13);
        painter->setFont(font);
        painter->drawText(QRectF(-8, -8, 16, 16), Qt::AlignCenter, QStringLiteral("?"));
        break;
    }
    default:
        break;
    }
}
