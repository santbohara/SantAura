#pragma once

#include <KDecoration3/DecorationButton>
#include <QVariantAnimation>
#include <QVariantList>

class Frame;

// A thin line glyph on a round highlight that fades in under the pointer.
class Button : public KDecoration3::DecorationButton
{
    Q_OBJECT

public:
    Button(KDecoration3::DecorationButtonType type, Frame *frame, QObject *parent);
    // One button on its own: KDE asks for these to show them in Settings and to save pictures of them for GTK apps.
    Button(QObject *parent, const QVariantList &args);
    void paint(QPainter *painter, const QRectF &repaintArea) override;

private:
    void paintGlyph(QPainter *painter, const QColor &color) const;

    Frame *const m_frame;
    QVariantAnimation m_hover;
    bool m_alone = false;
};
