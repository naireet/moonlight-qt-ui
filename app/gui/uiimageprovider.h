#pragma once

#include <QQuickAsyncImageProvider>
#include <QQuickImageProvider>
#include <QThreadPool>

// Draws the icons in :/res/ui in any color and size.
//   image://icon/<name>/<rrggbb>/<pixels>
class IconProvider : public QQuickImageProvider
{
public:
    IconProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}

    QImage requestImage(const QString& id, QSize* size, const QSize& requestedSize) override;
};

// Prepares box art and backdrops on worker threads, so the scene only has to
// draw finished textures: no masks, blurs or shader effects at runtime.
//   image://art/tile/<width>/<height>/<radius>/<collector game>/<encoded URL>
//       Box art cropped to fill the size, with rounded corners. Missing or
//       placeholder art gives a 1x1 image, so the UI can draw its own tile.
//   image://art/backdrop/<width>/<height>/<edges>/<encoded URL>
//       Box art blurred and darkened to sit behind text
//   image://art/colors/<width>/<height>/<edges>/-
//       The host page's colors, standing still
//   image://art/plain/<width>/<height>/<edges>/-
//       Just the canvas color
//       For these three, edges is "none" or four lengths in pixels: covered and
//       fading at the top, covered and fading at the bottom. What is between
//       them is transparent.
//   image://art/aurora/<layer>/<width>/<height>
//       The two layers of the host page backdrop
class ArtProvider : public QQuickAsyncImageProvider
{
public:
    // True for the sizes of the stock covers that hosts send for apps without
    // art. Real art of some GeForce Experience games has these sizes too.
    static bool isPlaceholder(const QSize& size);

    ArtProvider();

    ~ArtProvider() override;

    QQuickImageResponse* requestImageResponse(const QString& id, const QSize& requestedSize) override;

private:
    QThreadPool m_ThreadPool;
};
