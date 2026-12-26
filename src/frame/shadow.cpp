#include "shadow.h"
#include "tokens.h"

#include <QImage>
#include <QPainter>
#include <algorithm>
#include <cmath>
#include <vector>

namespace
{
// Three box blurs in a row are very close to a real Gaussian blur.
void boxBlur(std::vector<float> &px, int size, int radius)
{
    if (radius < 1) {
        return;
    }
    std::vector<float> line(size);
    const float weight = 1.0f / (2 * radius + 1);
    const auto pass = [&](int start, int step) {
        float sum = 0;
        for (int i = 0; i <= std::min(radius, size - 1); ++i) {
            sum += px[start + i * step];
        }
        for (int i = 0; i < size; ++i) {
            line[i] = sum * weight;
            if (i + radius + 1 < size) {
                sum += px[start + (i + radius + 1) * step];
            }
            if (i - radius >= 0) {
                sum -= px[start + (i - radius) * step];
            }
        }
        for (int i = 0; i < size; ++i) {
            px[start + i * step] = line[i];
        }
    };
    for (int n = 0; n < 3; ++n) {
        for (int i = 0; i < size; ++i) {
            pass(i * size, 1);
        }
        for (int i = 0; i < size; ++i) {
            pass(i, size);
        }
    }
}

std::vector<float> layer(int size, const QRectF &box, qreal radius, const tokens::Shadow &s)
{
    QImage shape(size, size, QImage::Format_ARGB32_Premultiplied);
    shape.fill(Qt::transparent);
    QPainter p(&shape);
    p.setRenderHint(QPainter::Antialiasing);
    p.setPen(Qt::NoPen);
    p.setBrush(Qt::black);
    p.drawRoundedRect(box.translated(0, s.offset), radius, radius);
    p.end();

    std::vector<float> px(size_t(size) * size);
    for (int y = 0; y < size; ++y) {
        const auto *row = reinterpret_cast<const QRgb *>(shape.constScanLine(y));
        for (int x = 0; x < size; ++x) {
            px[size_t(y) * size + x] = qAlpha(row[x]) / 255.0f;
        }
    }
    boxBlur(px, size, s.blur / 3);
    return px;
}

std::shared_ptr<KDecoration3::DecorationShadow> create(qreal strength)
{
    const tokens::Shadow &key = tokens::windowShadow;
    const tokens::Shadow &edge = tokens::windowEdgeShadow;
    const int pad = key.blur + key.offset;
    const int box = 2 * (key.blur + int(tokens::windowRadius)) + 1;
    const int size = box + 2 * pad;
    const QRectF window(pad, pad, box, box);

    const std::vector<float> a = layer(size, window, tokens::windowRadius, key);
    const std::vector<float> b = layer(size, window, tokens::windowRadius, edge);
    QImage image(size, size, QImage::Format_ARGB32_Premultiplied);
    for (int y = 0; y < size; ++y) {
        auto *row = reinterpret_cast<QRgb *>(image.scanLine(y));
        for (int x = 0; x < size; ++x) {
            const size_t i = size_t(y) * size + x;
            const float alpha = 1 - (1 - a[i] * float(key.alpha * strength)) * (1 - b[i] * float(edge.alpha * strength));
            row[x] = qRgba(0, 0, 0, int(std::lround(alpha * 255)));
        }
    }

    // Nothing may show through see-through windows, so the area under the window is cut out.
    QPainter p(&image);
    p.setRenderHint(QPainter::Antialiasing);
    p.setCompositionMode(QPainter::CompositionMode_DestinationOut);
    p.setPen(Qt::NoPen);
    p.setBrush(Qt::black);
    p.drawRoundedRect(window.adjusted(1, 1, -1, -1), tokens::windowRadius - 1, tokens::windowRadius - 1);
    p.end();

    auto shadow = std::make_shared<KDecoration3::DecorationShadow>();
    shadow->setPadding(QMarginsF(pad, pad, pad, pad));
    shadow->setInnerShadowRect(QRectF(size / 2, size / 2, 1, 1));
    shadow->setShadow(image);
    return shadow;
}
}

std::shared_ptr<KDecoration3::DecorationShadow> windowShadow(bool active)
{
    // Weak, so nothing outlives the last window when KWin unloads the plugin.
    static std::weak_ptr<KDecoration3::DecorationShadow> cache[2];
    auto shadow = cache[active].lock();
    if (!shadow) {
        shadow = create(active ? 1.0 : tokens::inactiveShadowStrength);
        cache[active] = shadow;
    }
    return shadow;
}
