#pragma once

#include <array>
#include <cstdint>
#include <optional>
#include <string_view>

namespace coop_phone {

enum class Mode { Overlay, Pause, Off };
inline constexpr std::array<const char*, 3> keys{"overlay", "pause", "off"};
inline constexpr std::array<const char*, 3> labels{"2D Overlay", "Pause Camera", "Off"};
inline constexpr auto setting = "phone_camera_mode";
inline constexpr std::int32_t kOpen = 1;
inline constexpr std::int32_t kFreshCapture = 2;
inline constexpr std::uint64_t kFallbackMs = 1000;
inline constexpr std::uint64_t kCaptureLifetimeMs = 1500;

inline Mode parse(std::string_view value) {
    for (std::size_t i = 0; i < keys.size(); ++i)
        if (value == keys[i]) return static_cast<Mode>(i);
    return Mode::Overlay;
}

inline Mode next(Mode mode) {
    return static_cast<Mode>((static_cast<unsigned>(mode) + 1) % keys.size());
}

enum class CameraView { Native, Aerial, VehicleChase };

struct CameraEligibility {
    bool ready;
    bool sharedVehicle;
    bool screenFadedIn;
    bool normalView;

    CameraView view(Mode mode, bool phoneOpen) const {
        if (!ready || !screenFadedIn) return CameraView::Native;
        const bool overlay = mode == Mode::Overlay && phoneOpen;
        if (sharedVehicle) return overlay ? CameraView::VehicleChase : CameraView::Native;
        return normalView || overlay ? CameraView::Aerial : CameraView::Native;
    }
};

struct Decision {
    bool overlay = false;
    bool pause = false;
};

class CameraPolicy {
public:
    Decision update(Mode mode, bool cameraEligible, bool phoneOpen, bool freshCapture, std::uint64_t now) {
        if (mode != Mode::Overlay || !cameraEligible || !phoneOpen) {
            missingSince_.reset();
            paused_ = false;
            return {false, mode == Mode::Pause && cameraEligible && phoneOpen};
        }
        // Once gameplay camera restores the phone, a new capture must not switch cameras
        // again in the same phone session.
        if (paused_) return {false, true};
        if (freshCapture) missingSince_.reset();
        else if (!missingSince_) missingSince_ = now;
        else if (now - *missingSince_ > kFallbackMs) paused_ = true;
        return {!paused_, paused_};
    }

private:
    std::optional<std::uint64_t> missingSince_;
    bool paused_ = false;
};

} // namespace coop_phone
