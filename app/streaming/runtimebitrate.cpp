#include "runtimebitrate.h"
#include "backend/nvhttp.h"

// The host doesn't tell us its FEC percentage. This is the default of Sunshine
// and its forks.
#define ASSUMED_FEC_PERCENTAGE 20

RuntimeBitrate::Support RuntimeBitrate::probe(NvComputer* computer)
{
    {
        QReadLocker lock(&computer->lock);
        if (computer->isNvidiaServerSoftware) {
            return Unsupported;
        }
    }

    try {
        NvHTTP http(computer);
        return http.supportsRuntimeBitrate() ? Supported : Unsupported;
    } catch (const QtNetworkReplyException& e) {
        switch (e.getError()) {
        case QNetworkReply::AuthenticationRequiredError:
        case QNetworkReply::ContentAccessDenied:
            return Denied;
        case QNetworkReply::ContentNotFoundError:
        case QNetworkReply::ContentOperationNotPermittedError:
        case QNetworkReply::OperationNotImplementedError:
        case QNetworkReply::ProtocolInvalidOperationError:
            return Unsupported;
        default:
            return ProbeFailed;
        }
    }
}

RuntimeBitrate::Result RuntimeBitrate::apply(NvComputer* computer, int encoderKbps)
{
    Result result;
    try {
        NvHTTP http(computer);
        result.appliedEncoderKbps = http.setRuntimeBitrate(encoderKbps);
        if (result.appliedEncoderKbps <= 0) {
            result.error = "The host didn't report the bitrate it applied";
        }
    } catch (const GfeHttpResponseException& e) {
        result.error = e.toQString();
    } catch (const QtNetworkReplyException& e) {
        result.error = e.toQString();
    }
    return result;
}

int RuntimeBitrate::toEncoderKbps(int settingKbps, int audioKbps)
{
    // Mirrors the calculation in the ANNOUNCE handler of the host's rtsp.cpp
    int kbps = (int)((qint64)settingKbps * (100 - ASSUMED_FEC_PERCENTAGE) / 100);
    kbps -= qMin(audioKbps, kbps / 5);
    kbps -= qMin(500, kbps / 10);
    return kbps;
}

int RuntimeBitrate::fromEncoderKbps(int encoderKbps, int audioKbps)
{
    // toEncoderKbps() never decreases, so search for the lowest match. Even
    // with every cap reached, it keeps more than half of the setting.
    int low = encoderKbps;
    int high = encoderKbps * 2;
    while (low < high) {
        int mid = low + (high - low) / 2;
        if (toEncoderKbps(mid, audioKbps) < encoderKbps) {
            low = mid + 1;
        }
        else {
            high = mid;
        }
    }
    return low;
}
