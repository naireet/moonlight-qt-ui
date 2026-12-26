#include "uiimageprovider.h"

#include <QCache>
#include <QFile>
#include <QImageReader>
#include <QMutex>
#include <QPainter>
#include <QPainterPath>
#include <QRunnable>
#include <QStringList>
#include <QSvgRenderer>
#include <QUrl>
#include <QVector>

#include <cmath>

// Same as Theme.canvas
#define CANVAS_R 9
#define CANVAS_G 10
#define CANVAS_B 13

QImage IconProvider::requestImage(const QString& id, QSize* size, const QSize&)
{
    QStringList parts = id.split('/');
    if (parts.size() != 3) {
        return QImage();
    }

    QFile file(":/res/ui/" + parts[0] + ".svg");
    if (!file.open(QIODevice::ReadOnly)) {
        qWarning("No such icon: %s", qPrintable(parts[0]));
        return QImage();
    }

    QByteArray svg = file.readAll().replace("currentColor", "#" + parts[1].toLatin1());
    int pixels = qBound(1, parts[2].toInt(), 1024);

    QImage image(pixels, pixels, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    QPainter painter(&image);
    painter.setRenderHint(QPainter::Antialiasing);
    QSvgRenderer(svg).render(&painter);

    if (size != nullptr) {
        *size = image.size();
    }
    return image;
}

namespace {

struct Rgb {
    float r, g, b;
};

// A cheap repeatable noise source. Dithering with it hides the steps that
// 8-bit color would show in large dark gradients.
class Dither
{
public:
    explicit Dither(quint32 seed) : m_State(seed * 2654435761u + 1) {}

    // Triangular noise between -1 and 1
    float next() { return uniform() - uniform(); }

private:
    float uniform()
    {
        m_State ^= m_State << 13;
        m_State ^= m_State >> 17;
        m_State ^= m_State << 5;
        return (m_State >> 8) * (1.0f / 16777216.0f);
    }

    quint32 m_State;
};

int toByte(float value)
{
    return qBound(0, static_cast<int>(value + 0.5f), 255);
}

QImage noArt()
{
    QImage image(1, 1, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    return image;
}

QImage readArt(const QString& encodedUrl, bool collectorGame)
{
    QUrl url(QUrl::fromPercentEncoding(encodedUrl.toUtf8()));
    if (!url.isLocalFile()) {
        // Only the stock "no image" picture comes from our resources
        return QImage();
    }

    QImageReader reader(url.toLocalFile());
    QSize size = reader.size();

    if (!collectorGame && ArtProvider::isPlaceholder(size)) {
        return QImage();
    }

    return reader.read();
}

// Scales an image so it covers the size, cropping what sticks out
QImage cover(const QImage& source, const QSize& size)
{
    QSize scaled = source.size().scaled(size, Qt::KeepAspectRatioByExpanding);
    QImage image = source.scaled(scaled, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    return image.copy((scaled.width() - size.width()) / 2, (scaled.height() - size.height()) / 2,
                      size.width(), size.height());
}

void boxBlur(QVector<Rgb>& pixels, int width, int height, int radius, bool horizontal)
{
    const QVector<Rgb> source = pixels;
    const int length = horizontal ? width : height;
    const int lines = horizontal ? height : width;
    const int step = horizontal ? 1 : width;
    const float scale = 1.0f / (2 * radius + 1);

    for (int line = 0; line < lines; line++) {
        const Rgb* in = source.constData() + (horizontal ? line * width : line);
        Rgb* out = pixels.data() + (horizontal ? line * width : line);
        Rgb sum = { 0, 0, 0 };
        for (int i = -radius; i <= radius; i++) {
            const Rgb& p = in[qBound(0, i, length - 1) * step];
            sum.r += p.r; sum.g += p.g; sum.b += p.b;
        }
        for (int i = 0; i < length; i++) {
            out[i * step] = { sum.r * scale, sum.g * scale, sum.b * scale };
            const Rgb& add = in[qMin(i + radius + 1, length - 1) * step];
            const Rgb& sub = in[qMax(i - radius, 0) * step];
            sum.r += add.r - sub.r; sum.g += add.g - sub.g; sum.b += add.b - sub.b;
        }
    }
}

// Covers the size and blurs until no detail is left
QVector<Rgb> blurred(const QImage& art, int width, int height, int radius)
{
    // Transparent art is blurred on the canvas color
    QImage small(width, height, QImage::Format_RGB32);
    small.fill(qRgb(CANVAS_R, CANVAS_G, CANVAS_B));
    {
        QPainter painter(&small);
        painter.drawImage(0, 0, cover(art, QSize(width, height)));
    }

    QVector<Rgb> pixels(width * height);
    for (int y = 0; y < height; y++) {
        const QRgb* line = reinterpret_cast<const QRgb*>(small.constScanLine(y));
        for (int x = 0; x < width; x++) {
            pixels[y * width + x] = { float(qRed(line[x])), float(qGreen(line[x])), float(qBlue(line[x])) };
        }
    }
    for (int pass = 0; pass < 3; pass++) {
        boxBlur(pixels, width, height, radius, true);
        boxBlur(pixels, width, height, radius, false);
    }
    return pixels;
}

// A small dark blurred copy in the shape of a tile
QImage blurredCopy(const QImage& art)
{
    const int width = 48, height = 64;
    const QVector<Rgb> pixels = blurred(art, width, height, 5);
    QImage image(width, height, QImage::Format_RGB32);
    for (int y = 0; y < height; y++) {
        QRgb* line = reinterpret_cast<QRgb*>(image.scanLine(y));
        for (int x = 0; x < width; x++) {
            const Rgb& p = pixels[y * width + x];
            line[x] = qRgb(toByte(p.r * 0.6f), toByte(p.g * 0.6f), toByte(p.b * 0.6f));
        }
    }
    return image;
}

QImage makeTile(const QStringList& parts)
{
    QSize size(parts[1].toInt(), parts[2].toInt());
    qreal radius = parts[3].toDouble();
    if (size.isEmpty() || size.width() > 4096 || size.height() > 4096) {
        return noArt();
    }

    QImage art = readArt(parts[5], parts[4] == "1");
    if (art.isNull()) {
        return noArt();
    }

    // Cropping suits art that is roughly the right shape. Banners, squares and
    // logos would lose too much, so those are shown whole on a blurred copy.
    QImage face;
    const qreal shape = (qreal(art.width()) / art.height()) / (qreal(size.width()) / size.height());
    if (shape < 1.25 && shape > 0.8) {
        face = QImage(size, QImage::Format_RGB32);
        face.fill(qRgb(CANVAS_R, CANVAS_G, CANVAS_B));
        QPainter(&face).drawImage(0, 0, cover(art, size));
    }
    else {
        face = blurredCopy(art).scaled(size, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
        QImage whole = art.scaled(size, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        QPainter facePainter(&face);
        facePainter.drawImage((size.width() - whole.width()) / 2, (size.height() - whole.height()) / 2, whole);
    }

    QImage tile(size, QImage::Format_ARGB32_Premultiplied);
    tile.fill(Qt::transparent);
    QPainter painter(&tile);
    painter.setRenderHint(QPainter::Antialiasing);
    painter.setPen(Qt::NoPen);
    painter.setBrush(QBrush(face));
    painter.drawRoundedRect(QRectF(QPointF(0, 0), size), radius, radius);
    return tile;
}

// Makes the middle of a backdrop transparent, see ArtProvider
QImage withEdges(const QImage& image, const QString& edges)
{
    const QStringList lengths = edges.split(',');
    if (lengths.size() != 4) {
        return image;
    }

    const float topSolid = lengths[0].toInt(), topFade = qMax(1, lengths[1].toInt());
    const float bottomSolid = lengths[2].toInt(), bottomFade = qMax(1, lengths[3].toInt());

    QImage result = image.convertToFormat(QImage::Format_ARGB32_Premultiplied);
    for (int y = 0; y < result.height(); y++) {
        const float top = 1.0f - (y + 0.5f - topSolid) / topFade;
        const float bottom = 1.0f - (result.height() - y - 0.5f - bottomSolid) / bottomFade;
        const float linear = qBound(0.0f, qMax(top, bottom), 1.0f);
        const float alpha = linear * linear * (3 - 2 * linear);
        if (alpha >= 1) {
            continue;
        }
        QRgb* line = reinterpret_cast<QRgb*>(result.scanLine(y));
        for (int x = 0; x < result.width(); x++) {
            line[x] = qPremultiply(qRgba(qRed(line[x]), qGreen(line[x]), qBlue(line[x]), toByte(alpha * 255)));
        }
    }
    return result;
}

QImage makePlain(const QStringList& parts)
{
    QSize size(parts[1].toInt(), parts[2].toInt());
    if (size.isEmpty() || size.width() > 4096 || size.height() > 4096) {
        return noArt();
    }

    QImage image(size, QImage::Format_RGB32);
    image.fill(qRgb(CANVAS_R, CANVAS_G, CANVAS_B));
    return withEdges(image, parts[3]);
}

QImage makeBackdrop(const QStringList& parts)
{
    QSize size(parts[1].toInt(), parts[2].toInt());
    if (size.isEmpty() || size.width() > 4096 || size.height() > 4096) {
        return noArt();
    }

    QImage art = readArt(parts[4], false);
    if (art.isNull() || art.width() < 16) {
        return noArt();
    }

    // Blur a small copy. The result has no detail left, so scaling it back
    // up afterwards can't be seen.
    const int w = 96, h = 60;
    QVector<Rgb> pixels = blurred(art, w, h, 9);
    float peak = 0;
    for (Rgb& p : pixels) {
        // Push the colors a little further apart, since blurring dulls them
        float luma = p.r * 0.2126f + p.g * 0.7152f + p.b * 0.0722f;
        p.r = qMax(0.0f, luma + (p.r - luma) * 1.35f);
        p.g = qMax(0.0f, luma + (p.g - luma) * 1.35f);
        p.b = qMax(0.0f, luma + (p.b - luma) * 1.35f);
        peak = qMax(peak, luma);
    }

    // Keep bright covers dark enough for white text on top
    const float strength = qMin(0.42f, 74.0f / qMax(peak, 1.0f));

    QImage image(size, QImage::Format_RGB32);
    Dither dither(size.width());
    for (int y = 0; y < size.height(); y++) {
        QRgb* line = reinterpret_cast<QRgb*>(image.scanLine(y));
        const float fy = float(y) * (h - 1) / size.height();
        const int y0 = int(fy);
        const float ty = fy - y0;
        const Rgb* top = pixels.constData() + y0 * w;
        const Rgb* bottom = top + w;
        // Darker towards the bottom, where the hint bar is
        const float fade = strength * (1.0f - 0.35f * y / size.height());
        for (int x = 0; x < size.width(); x++) {
            const float fx = float(x) * (w - 1) / size.width();
            const int x0 = int(fx);
            const float tx = fx - x0;
            const float w00 = (1 - tx) * (1 - ty), w10 = tx * (1 - ty), w01 = (1 - tx) * ty, w11 = tx * ty;
            const float noise = dither.next();
            line[x] = qRgb(toByte(CANVAS_R + fade * (top[x0].r * w00 + top[x0 + 1].r * w10 + bottom[x0].r * w01 + bottom[x0 + 1].r * w11) + noise),
                           toByte(CANVAS_G + fade * (top[x0].g * w00 + top[x0 + 1].g * w10 + bottom[x0].g * w01 + bottom[x0 + 1].g * w11) + noise),
                           toByte(CANVAS_B + fade * (top[x0].b * w00 + top[x0 + 1].b * w10 + bottom[x0].b * w01 + bottom[x0 + 1].b * w11) + noise));
        }
    }
    return withEdges(image, parts[3]);
}

struct Glow {
    float x, y;     // Center, as a fraction of the size
    float rx, ry;   // Reach, as a fraction of the size
    float r, g, b;  // Light added at the center
};

QImage makeAurora(const QStringList& parts)
{
    QSize size(parts[2].toInt(), parts[3].toInt());
    if (size.isEmpty() || size.width() > 4096 || size.height() > 4096) {
        return noArt();
    }

    static const Glow s_Back[] = {
        { 0.18f, 0.12f, 0.36f, 0.46f, 46, 26, 100 },
        { 0.84f, 0.20f, 0.34f, 0.44f, 8, 56, 78 },
        { 0.52f, 0.98f, 0.40f, 0.30f, 20, 18, 54 },
    };
    static const Glow s_Front[] = {
        { 0.40f, 0.94f, 0.28f, 0.34f, 84, 18, 58 },
        { 0.62f, 0.06f, 0.24f, 0.34f, 20, 40, 88 },
    };

    const bool front = parts[1] == "front";
    const Glow* glows = front ? s_Front : s_Back;
    const int count = front ? 2 : 3;

    QImage image(size, front ? QImage::Format_ARGB32_Premultiplied : QImage::Format_RGB32);
    Dither dither(front ? 7 : 3);

    // The falloff is separable, so work out each axis once
    QVector<float> columns(size.width() * count);
    for (int i = 0; i < count; i++) {
        for (int x = 0; x < size.width(); x++) {
            float d = (float(x) / size.width() - glows[i].x) / glows[i].rx;
            columns[i * size.width() + x] = std::exp(-d * d * 1.6f);
        }
    }

    for (int y = 0; y < size.height(); y++) {
        QRgb* line = reinterpret_cast<QRgb*>(image.scanLine(y));
        float rows[3];
        for (int i = 0; i < count; i++) {
            float d = (float(y) / size.height() - glows[i].y) / glows[i].ry;
            rows[i] = std::exp(-d * d * 1.6f);
        }
        for (int x = 0; x < size.width(); x++) {
            float r = 0, g = 0, b = 0;
            for (int i = 0; i < count; i++) {
                float light = columns[i * size.width() + x] * rows[i];
                r += glows[i].r * light;
                g += glows[i].g * light;
                b += glows[i].b * light;
            }
            const float noise = dither.next();
            if (front) {
                // The alpha follows the light, so black is fully transparent
                int ir = toByte(r + noise), ig = toByte(g + noise), ib = toByte(b + noise);
                line[x] = qRgba(ir, ig, ib, qMax(ir, qMax(ig, ib)));
            }
            else {
                line[x] = qRgb(toByte(CANVAS_R + r + noise), toByte(CANVAS_G + g + noise), toByte(CANVAS_B + b + noise));
            }
        }
    }
    return image;
}

// Both layers as they are laid out at rest in Backdrop.qml
QImage makeColors(const QStringList& parts)
{
    QSize size(parts[1].toInt(), parts[2].toInt());
    QStringList layer = { "aurora", "back", parts[1], parts[2] };
    QImage back = makeAurora(layer);
    layer[1] = "front";
    QImage front = makeAurora(layer);
    if (back.width() <= 1) {
        return noArt();
    }

    QImage image(size, QImage::Format_RGB32);
    {
        const qreal w = size.width(), h = size.height();
        QPainter painter(&image);
        painter.setRenderHint(QPainter::SmoothPixmapTransform);
        painter.drawImage(QRectF(-w * 0.1, -h * 0.1, w * 1.2, h * 1.2), back);
        painter.drawImage(QRectF(-w * 0.15, -h * 0.1, w * 1.3, h * 1.2), front);
    }
    return withEdges(image, parts[3]);
}

QImage makeImage(const QString& id)
{
    static QMutex s_Lock;
    static QCache<QString, QImage> s_Cache(96 * 1024);

    {
        QMutexLocker lock(&s_Lock);
        if (QImage* cached = s_Cache.object(id)) {
            return *cached;
        }
    }

    QStringList parts = id.split('/');
    QImage image;
    if (parts.size() == 6 && parts[0] == "tile") {
        image = makeTile(parts);
    }
    else if (parts.size() == 5 && parts[0] == "backdrop") {
        image = makeBackdrop(parts);
    }
    else if (parts.size() == 5 && parts[0] == "colors") {
        image = makeColors(parts);
    }
    else if (parts.size() == 5 && parts[0] == "plain") {
        image = makePlain(parts);
    }
    else if (parts.size() == 4 && parts[0] == "aurora") {
        image = makeAurora(parts);
    }
    else {
        qWarning("Bad art request: %s", qPrintable(id));
        return noArt();
    }

    // Art that is missing now may be downloaded later
    if (image.width() > 1) {
        QMutexLocker lock(&s_Lock);
        s_Cache.insert(id, new QImage(image), qMax(1, image.bytesPerLine() * image.height() / 1024));
    }
    return image;
}

class ArtResponse : public QQuickImageResponse, public QRunnable
{
public:
    explicit ArtResponse(const QString& id) : m_Id(id)
    {
        // The QML engine deletes the response
        setAutoDelete(false);
    }

    void run() override
    {
        m_Image = makeImage(m_Id);
        emit finished();
    }

    QQuickTextureFactory* textureFactory() const override
    {
        return QQuickTextureFactory::textureFactoryForImage(m_Image);
    }

private:
    QString m_Id;
    QImage m_Image;
};

}

bool ArtProvider::isPlaceholder(const QSize& size)
{
    return size == QSize(130, 180) || size == QSize(628, 888) || size == QSize(200, 266);
}

ArtProvider::ArtProvider()
{
    // Leave cores for rendering and the network while a library fills in
    m_ThreadPool.setMaxThreadCount(3);
}

ArtProvider::~ArtProvider()
{
    m_ThreadPool.waitForDone();
}

QQuickImageResponse* ArtProvider::requestImageResponse(const QString& id, const QSize&)
{
    ArtResponse* response = new ArtResponse(id);
    m_ThreadPool.start(response);
    return response;
}
