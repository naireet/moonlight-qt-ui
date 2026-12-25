import QtQuick 2.15

import StreamingPreferences 1.0
import SystemProperties 1.0

import "../components"

SettingsPane {
    id: pane

    readonly property string resolution: StreamingPreferences.width + "x" + StreamingPreferences.height
    readonly property int maximumBitrate: StreamingPreferences.unlockBitrate ? 500000 : 150000
    property var resolutions: []
    property var frameRates: []

    Component.onCompleted: {
        // Refresh display data before using it to build the lists
        SystemProperties.refreshDisplays()
        resolutions = findResolutions()
        frameRates = findFrameRates()
    }

    function findResolutions() {
        var found = [{text: qsTr("720p"), width: 1280, height: 720},
                     {text: qsTr("1080p"), width: 1920, height: 1080},
                     {text: qsTr("1440p"), width: 2560, height: 1440},
                     {text: qsTr("4K"), width: 3840, height: 2160}]

        function add(text, rect) {
            if (rect.width > 0 && !found.some((other) => other.width === rect.width && other.height === rect.height)) {
                found.push({text: text, width: rect.width, height: rect.height})
            }
        }

        // Native and safe area resolutions of all attached displays
        for (var i = 0; SystemProperties.getNativeResolution(i).width > 0; i++) {
            add(qsTr("This screen"), SystemProperties.getNativeResolution(i))
            add(qsTr("This screen without the notch"), SystemProperties.getSafeAreaResolution(i))
        }

        // Leave out what the decoder can't handle
        var maximum = Math.max(0, SystemProperties.maximumResolution.width) * Math.max(0, SystemProperties.maximumResolution.height)
        return found.filter((entry) => maximum === 0 || entry.width * entry.height <= maximum)
                    .sort((a, b) => a.width * a.height - b.width * b.height)
                    .map((entry) => ({text: entry.text, note: entry.width + " x " + entry.height, value: entry.width + "x" + entry.height}))
    }

    function findFrameRates() {
        var rates = [30, 60]
        for (var i = 0; SystemProperties.getRefreshRate(i) > 0; i++) {
            if (rates.indexOf(SystemProperties.getRefreshRate(i)) < 0) {
                rates.push(SystemProperties.getRefreshRate(i))
            }
        }
        return rates.sort((a, b) => a - b).map((rate) => ({text: qsTr("%1 FPS").arg(rate), value: rate}))
    }

    function defaultBitrate() {
        return Math.max(500, Math.min(maximumBitrate, StreamingPreferences.getDefaultBitrate(StreamingPreferences.width,
                                                                                            StreamingPreferences.height,
                                                                                            StreamingPreferences.fps,
                                                                                            StreamingPreferences.enableYUV444)))
    }

    function adjustBitrate() {
        if (StreamingPreferences.autoAdjustBitrate) {
            StreamingPreferences.bitrateKbps = defaultBitrate()
        }
    }

    function parseResolution(text) {
        var match = /^\s*(\d{3,4})\s*[x× ]\s*(\d{3,4})\s*$/i.exec(text)
        if (!match) {
            return null
        }
        var width = parseInt(match[1]), height = parseInt(match[2])
        return width >= 256 && width <= 8192 && height >= 256 && height <= 8192 ? {width: width, height: height} : null
    }

    function setResolution(text) {
        var size = parseResolution(text)
        if (size.width !== StreamingPreferences.width || size.height !== StreamingPreferences.height) {
            StreamingPreferences.width = size.width
            StreamingPreferences.height = size.height
            adjustBitrate()
        }
    }

    function setFrameRate(rate) {
        if (rate !== StreamingPreferences.fps) {
            StreamingPreferences.fps = rate
            adjustBitrate()
        }
    }

    function askResolution() {
        window.ask({
            title: qsTr("Custom resolution"),
            text: qsTr("Width x height. Your PC and this device both have to support it. With GeForce Experience you also have to set it in the game."),
            field: {
                value: resolution,
                digits: true,
                valid: (text) => parseResolution(text) !== null,
                accept: setResolution
            },
            buttons: [{text: qsTr("Cancel")}, {text: qsTr("Use"), primary: true, submits: true}]
        })
    }

    function askFrameRate() {
        window.ask({
            title: qsTr("Custom frame rate"),
            text: qsTr("Frames per second, from 10 to 9999"),
            field: {
                value: "" + StreamingPreferences.fps,
                digits: true,
                valid: (text) => /^\d{2,4}$/.test(text) && parseInt(text) >= 10,
                accept: (text) => setFrameRate(parseInt(text))
            },
            buttons: [{text: qsTr("Cancel")}, {text: qsTr("Use"), primary: true, submits: true}]
        })
    }

    SettingGroup {
        title: qsTr("Stream")
        scope: "profile"

        ChoiceRow {
            label: qsTr("Resolution")
            help: qsTr("Higher is sharper, but needs a faster network and PC")
            options: pane.resolutions.concat([{text: qsTr("Custom"), value: "custom"}])
            value: pane.resolution
            otherText: StreamingPreferences.width + " x " + StreamingPreferences.height
            onPicked: (value) => value === "custom" ? pane.askResolution() : pane.setResolution(value)
        }

        ChoiceRow {
            label: qsTr("Frame rate")
            options: pane.frameRates.concat([{text: qsTr("Custom"), value: "custom"}])
            value: StreamingPreferences.fps
            otherText: qsTr("%1 FPS").arg(StreamingPreferences.fps)
            onPicked: (value) => value === "custom" ? pane.askFrameRate() : pane.setFrameRate(value)
        }

        SwitchRow {
            label: qsTr("Automatic bitrate")
            help: qsTr("Follows the resolution and frame rate")
            checked: StreamingPreferences.autoAdjustBitrate
            onToggled: (checked) => {
                StreamingPreferences.autoAdjustBitrate = checked
                pane.adjustBitrate()
            }
        }

        SliderRow {
            label: qsTr("Bitrate")
            help: StreamingPreferences.autoAdjustBitrate ? qsTr("Changing it turns automatic off") : qsTr("Raise it for a better picture, lower it if the stream stutters")
            from: 500
            to: pane.maximumBitrate
            step: 500
            value: StreamingPreferences.bitrateKbps
            valueText: qsTr("%1 Mbps").arg(Math.round(StreamingPreferences.bitrateKbps / 100) / 10)
            onMoved: (value) => {
                StreamingPreferences.autoAdjustBitrate = false
                StreamingPreferences.bitrateKbps = value
            }
        }
    }

    SettingGroup {
        title: qsTr("Display")
        scope: "profile"

        SwitchRow {
            label: qsTr("HDR")
            help: enabled ? qsTr("Some games need an HDR display on the PC as well") : qsTr("This device can't show HDR streams")
            enabled: SystemProperties.supportsHdr
            checked: enabled && StreamingPreferences.enableHdr
            onToggled: (checked) => StreamingPreferences.enableHdr = checked
        }

        SwitchRow {
            label: qsTr("V-Sync")
            help: qsTr("Turning it off lowers latency, but the picture can tear")
            checked: StreamingPreferences.enableVsync
            onToggled: (checked) => StreamingPreferences.enableVsync = checked
        }

        SwitchRow {
            label: qsTr("Frame pacing")
            help: enabled ? qsTr("Smooths out small stutters by holding back frames that arrive early") : qsTr("Needs V-Sync")
            enabled: StreamingPreferences.enableVsync
            checked: enabled && StreamingPreferences.framePacing
            onToggled: (checked) => StreamingPreferences.framePacing = checked
        }

        ChoiceRow {
            visible: SystemProperties.hasDesktopEnvironment
            enabled: !SystemProperties.rendererAlwaysFullScreen
            label: qsTr("Stream window")
            help: enabled ? qsTr("Fullscreen is fastest. Borderless works better with Alt+Tab, overlays and screenshots.") : qsTr("This device always streams in fullscreen")
            options: [StreamingPreferences.WM_FULLSCREEN, StreamingPreferences.WM_FULLSCREEN_DESKTOP, StreamingPreferences.WM_WINDOWED].map((mode) => ({
                text: mode === StreamingPreferences.WM_FULLSCREEN ? qsTr("Fullscreen") : mode === StreamingPreferences.WM_WINDOWED ? qsTr("Windowed") : qsTr("Borderless"),
                note: mode === StreamingPreferences.recommendedFullScreenMode ? qsTr("Recommended") : "",
                value: mode
            }))
            value: StreamingPreferences.windowMode
            onPicked: (value) => StreamingPreferences.windowMode = value
        }
    }

    SettingGroup {
        title: qsTr("Advanced")
        scope: "profile"

        ChoiceRow {
            label: qsTr("Video codec")
            help: qsTr("Automatic picks the best one both sides support")
            options: [{text: qsTr("Automatic"), value: StreamingPreferences.VCC_AUTO, note: qsTr("Recommended")},
                      {text: qsTr("H.264"), value: StreamingPreferences.VCC_FORCE_H264},
                      {text: qsTr("HEVC (H.265)"), value: StreamingPreferences.VCC_FORCE_HEVC},
                      {text: qsTr("AV1"), value: StreamingPreferences.VCC_FORCE_AV1}]
            value: StreamingPreferences.videoCodecConfig
            onPicked: (value) => StreamingPreferences.videoCodecConfig = value
        }

        ChoiceRow {
            label: qsTr("Video decoder")
            options: [{text: qsTr("Automatic"), value: StreamingPreferences.VDS_AUTO, note: qsTr("Recommended")},
                      {text: qsTr("Hardware only"), value: StreamingPreferences.VDS_FORCE_HARDWARE},
                      {text: qsTr("Software only"), value: StreamingPreferences.VDS_FORCE_SOFTWARE, note: qsTr("Slower and uses more battery")}]
            value: StreamingPreferences.videoDecoderSelection
            onPicked: (value) => StreamingPreferences.videoDecoderSelection = value
        }

        SwitchRow {
            label: qsTr("Full color (YUV 4:4:4)")
            help: qsTr("Sharper text for desktops and text-heavy games. Not for fast games.")
            checked: StreamingPreferences.enableYUV444
            onToggled: (checked) => {
                StreamingPreferences.enableYUV444 = checked
                pane.adjustBitrate()
            }
        }

        SwitchRow {
            label: qsTr("Unlock bitrate limit")
            help: qsTr("Up to 500 Mbps, for Sunshine over a wired network. Experimental.")
            checked: StreamingPreferences.unlockBitrate
            onToggled: (checked) => {
                StreamingPreferences.unlockBitrate = checked
                StreamingPreferences.bitrateKbps = StreamingPreferences.autoAdjustBitrate ? pane.defaultBitrate()
                                                                                          : Math.min(StreamingPreferences.bitrateKbps, pane.maximumBitrate)
            }
        }
    }

    SettingGroup {
        visible: SystemProperties.isDarwin
        scope: "all"

        ChoiceRow {
            label: qsTr("Renderer")
            options: [{text: qsTr("Automatic"), value: StreamingPreferences.RS_AUTO, note: qsTr("Recommended")},
                      {text: "Vulkan", value: StreamingPreferences.RS_VULKAN},
                      {text: "Metal", value: StreamingPreferences.RS_METAL},
                      {text: "AVSampleBufferDisplayLayer", value: StreamingPreferences.RS_AVSBDL}]
            value: StreamingPreferences.rendererSelection
            onPicked: (value) => StreamingPreferences.rendererSelection = value
        }
    }
}
