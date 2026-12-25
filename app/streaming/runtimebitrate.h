#pragma once

#include "backend/nvcomputer.h"

// Changes the bitrate of a running stream on hosts that support it (Vibepollo).
// probe() and apply() block on the network, so never call them on the stream's
// main or decoder threads.
namespace RuntimeBitrate
{
    enum Support {
        Checking,
        Supported,
        Unsupported, // No such endpoint on this host
        Denied,      // This client lacks the host's permission for it
        ProbeFailed
    };

    struct Result {
        int appliedEncoderKbps = 0;
        QString error; // Empty on success
    };

    constexpr int k_MinKbps = 500;
    constexpr int k_MaxKbps = 500000;

    Support probe(NvComputer* computer);

    Result apply(NvComputer* computer, int encoderKbps);

    // When a stream starts, the host takes FEC, audio and packet overhead out
    // of the bitrate setting before configuring the encoder. The runtime
    // endpoint doesn't, so these convert between the two to keep the meaning
    // of the bitrate setting.
    int toEncoderKbps(int settingKbps, int audioKbps);
    int fromEncoderKbps(int encoderKbps, int audioKbps);
}
