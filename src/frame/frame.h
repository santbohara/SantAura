#pragma once

#include <KDecoration3/Decoration>
#include <KDecoration3/DecorationButtonGroup>
#include <QColor>
#include <QVariantList>

class Frame : public KDecoration3::Decoration
{
    Q_OBJECT

public:
    explicit Frame(QObject *parent = nullptr, const QVariantList &args = QVariantList());

    bool init() override;
    void paint(QPainter *painter, const QRectF &repaintArea) override;

    void updateFrame();
    QColor background() const;
    QColor foreground() const;

private:
    void updateBlur();
    void updateButtons();
    void updateShadow();
    qreal titleBarHeight() const;
    Qt::Edges touchedEdges() const;

    KDecoration3::DecorationButtonGroup *m_left = nullptr;
    KDecoration3::DecorationButtonGroup *m_right = nullptr;
};
