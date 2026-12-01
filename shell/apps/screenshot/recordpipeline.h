#pragma once

#include <QRect>
#include <QSize>
#include <QString>
#include <QStringList>

// Enregistrement de l'écran (ADR 0060) : arguments de gst-launch-1.0 pour un flux PipeWire
// donné par le portail (descripteur hérité en 3), recadré pour une zone, son en option.
// WebM (VP8 + Opus) : greffons « good » et « base » de GStreamer, sans brevet.
// Testé dans tests/tst_screenshot.cpp.
namespace record {

// Zone (pixels du flux) → marges de videocrop, arrondies à un nombre pair (exigé par l'encodeur).
struct Crop { int left = 0, top = 0, right = 0, bottom = 0; bool any() const { return left || top || right || bottom; } };
inline Crop cropFor(const QSize &stream, const QRect &area)
{
    if (!area.isValid() || stream.isEmpty())
        return {};
    auto even = [](int v) { return qMax(0, v - (v % 2)); };
    const QRect a = area.intersected(QRect(QPoint(0, 0), stream));
    return {even(a.left()), even(a.top()), even(stream.width() - a.right() - 1), even(stream.height() - a.bottom() - 1)};
}

inline QStringList gstArguments(uint node, const Crop &crop, bool microphone, bool desktopAudio, const QString &output)
{
    QStringList a{QStringLiteral("-e"), QStringLiteral("pipewiresrc"), QStringLiteral("fd=3"), QStringLiteral("path=%1").arg(node),
                  QStringLiteral("do-timestamp=true"), QStringLiteral("keepalive-time=1000"), QStringLiteral("!"),
                  QStringLiteral("videoconvert"), QStringLiteral("!")};
    if (crop.any())
        a << QStringLiteral("videocrop") << QStringLiteral("left=%1").arg(crop.left) << QStringLiteral("top=%1").arg(crop.top)
          << QStringLiteral("right=%1").arg(crop.right) << QStringLiteral("bottom=%1").arg(crop.bottom) << QStringLiteral("!");
    a << QStringLiteral("videorate") << QStringLiteral("!") << QStringLiteral("video/x-raw,framerate=30/1") << QStringLiteral("!")
      << QStringLiteral("queue") << QStringLiteral("!")
      << QStringLiteral("vp8enc") << QStringLiteral("deadline=1") << QStringLiteral("cpu-used=8") << QStringLiteral("threads=4")
      << QStringLiteral("end-usage=cq") << QStringLiteral("cq-level=12") << QStringLiteral("target-bitrate=8000000")
      << QStringLiteral("!") << QStringLiteral("queue") << QStringLiteral("!")
      << QStringLiteral("webmmux") << QStringLiteral("name=mux") << QStringLiteral("!")
      << QStringLiteral("filesink") << QStringLiteral("location=%1").arg(output);
    const auto audioTail = QStringList{QStringLiteral("audioconvert"), QStringLiteral("!"), QStringLiteral("audioresample"), QStringLiteral("!"),
                                       QStringLiteral("opusenc"), QStringLiteral("!"), QStringLiteral("queue"), QStringLiteral("!"), QStringLiteral("mux.")};
    if (microphone && desktopAudio) {
        a << QStringLiteral("audiomixer") << QStringLiteral("name=mix") << QStringLiteral("!") << audioTail
          << QStringLiteral("pulsesrc") << QStringLiteral("!") << QStringLiteral("queue") << QStringLiteral("!") << QStringLiteral("mix.")
          << QStringLiteral("pulsesrc") << QStringLiteral("device=@DEFAULT_MONITOR@") << QStringLiteral("!") << QStringLiteral("queue")
          << QStringLiteral("!") << QStringLiteral("mix.");
    } else if (microphone || desktopAudio) {
        a << QStringLiteral("pulsesrc");
        if (desktopAudio)
            a << QStringLiteral("device=@DEFAULT_MONITOR@");
        a << QStringLiteral("!") << audioTail;
    }
    return a;
}

} // namespace record
