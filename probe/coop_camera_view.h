#pragma once

#include <algorithm>

// Passed synchronously from the co-op plugin to the hosted game profile.
// Rows use world-space right, forward, up and position, respectively.
struct alignas(16) CoopCameraView {
    float pose[4][4];
    float fovDegrees;
    float velocity[3]{};
};

inline void extrapolate_coop_camera(CoopCameraView& view, float elapsedSeconds) {
    const float elapsed = std::clamp(elapsedSeconds, 0.0f, 0.05f);
    for (int axis = 0; axis < 3; ++axis)
        view.pose[3][axis] += view.velocity[axis] * elapsed;
}

// The invoker returns a zero-filled result when an engine call fails.
inline constexpr int kCoopViewApplied = 1;
