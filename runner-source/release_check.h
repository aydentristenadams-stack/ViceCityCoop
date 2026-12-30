// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <filesystem>
#include <memory>

class ReleaseCheck {
public:
    ReleaseCheck() = default;
    ~ReleaseCheck();
    ReleaseCheck(const ReleaseCheck&) = delete;
    ReleaseCheck& operator=(const ReleaseCheck&) = delete;

    void prepare(bool play, const std::filesystem::path& runtime) noexcept;
    void start() noexcept;

private:
    struct Session;
    std::shared_ptr<Session> session_;
};
