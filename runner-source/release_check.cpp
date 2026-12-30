// SPDX-License-Identifier: GPL-3.0-or-later
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <objbase.h>
#include <winhttp.h>
#include <winrt/Windows.Data.Json.h>
#include <winrt/Windows.Foundation.Collections.h>

#include <charconv>
#include <cstdint>
#include <mutex>
#include <string>
#include <string_view>
#include <thread>
#include <utility>

#include "release_check.h"

namespace {

constexpr wchar_t statusVariable[] = L"VCC_UPDATE_STATUS";
constexpr wchar_t installedVariable[] = L"VCC_INSTALLED_VERSION";
constexpr std::size_t maxBodySize = 256 * 1024;
constexpr int operationTimeoutMs = 3000;
constexpr ULONGLONG responseBudgetMs = 12000;

class HttpHandle {
public:
    explicit HttpHandle(HINTERNET handle) : handle_(handle) {}
    ~HttpHandle() { if (handle_) WinHttpCloseHandle(handle_); }
    HttpHandle(const HttpHandle&) = delete;
    HttpHandle& operator=(const HttpHandle&) = delete;
    HINTERNET get() const { return handle_; }

private:
    HINTERNET handle_;
};

std::string fetch_release() {
    const auto started = GetTickCount64();
    HttpHandle session(WinHttpOpen(L"ViceCityCoopRunner", WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY,
                                   WINHTTP_NO_PROXY_NAME, WINHTTP_NO_PROXY_BYPASS, 0));
    if (!session.get() || !WinHttpSetTimeouts(session.get(), operationTimeoutMs, operationTimeoutMs,
                                             operationTimeoutMs, operationTimeoutMs)) return {};

    HttpHandle connection(WinHttpConnect(session.get(), L"api.github.com", INTERNET_DEFAULT_HTTPS_PORT, 0));
    if (!connection.get()) return {};
    HttpHandle request(WinHttpOpenRequest(connection.get(), L"GET",
        L"/repos/aydentristenadams-stack/ViceCityCoop/releases/latest", nullptr,
        WINHTTP_NO_REFERER, WINHTTP_DEFAULT_ACCEPT_TYPES, WINHTTP_FLAG_SECURE));
    if (!request.get()) return {};

    DWORD redirectPolicy = WINHTTP_OPTION_REDIRECT_POLICY_NEVER;
    DWORD headerTimeout = operationTimeoutMs;
    if (!WinHttpSetOption(request.get(), WINHTTP_OPTION_REDIRECT_POLICY, &redirectPolicy, sizeof(redirectPolicy)) ||
        !WinHttpSetOption(request.get(), WINHTTP_OPTION_RECEIVE_RESPONSE_TIMEOUT, &headerTimeout, sizeof(headerTimeout)) ||
        !WinHttpSendRequest(request.get(), L"Accept: application/vnd.github+json\r\n", DWORD(-1),
                            WINHTTP_NO_REQUEST_DATA, 0, 0, 0) ||
        !WinHttpReceiveResponse(request.get(), nullptr)) return {};

    DWORD status = 0;
    DWORD size = sizeof(status);
    if (!WinHttpQueryHeaders(request.get(), WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER,
                             WINHTTP_HEADER_NAME_BY_INDEX, &status, &size, WINHTTP_NO_HEADER_INDEX) ||
        status != HTTP_STATUS_OK) return {};

    std::string body;
    char buffer[8192];
    while (GetTickCount64() - started < responseBudgetMs) {
        DWORD received = 0;
        if (!WinHttpReadData(request.get(), buffer, sizeof(buffer), &received) ||
            received > maxBodySize - body.size()) return {};
        if (!received) {
            if (GetTickCount64() - started >= responseBudgetMs) return {};
            return body;
        }
        body.append(buffer, received);
    }
    return {};
}

class WinrtApartment {
public:
    WinrtApartment() { winrt::init_apartment(); }
    ~WinrtApartment() { winrt::uninit_apartment(); }
    WinrtApartment(const WinrtApartment&) = delete;
    WinrtApartment& operator=(const WinrtApartment&) = delete;
};

std::string release_version(std::string_view body) {
    if (body.empty() || body.find('\0') != body.npos) return {};
    const auto size = static_cast<int>(body.size());
    const int length = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, body.data(), size, nullptr, 0);
    if (!length) return {};
    std::wstring json(length, L'\0');
    if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, body.data(), size, json.data(), length) != length) return {};

    WinrtApartment apartment;
    winrt::Windows::Data::Json::JsonObject release{nullptr};
    winrt::Windows::Data::Json::IJsonValue tag{nullptr};
    using winrt::Windows::Data::Json::JsonValueType;
    if (!winrt::Windows::Data::Json::JsonObject::TryParse(winrt::hstring(json), release) ||
        !(tag = release.TryLookup(L"tag_name")) || tag.ValueType() != JsonValueType::String) return {};

    const auto version = winrt::to_string(tag.GetString());
    if (version.empty() || version.size() > 32 || version.front() != 'v') return {};

    std::string_view remaining(version.data() + 1, version.size() - 1);
    for (int components = 1; components <= 3; ++components) {
        const auto dot = remaining.find('.');
        const auto part = remaining.substr(0, dot);
        if (part.empty() || (part.size() > 1 && part.front() == '0')) return {};

        std::uint32_t value = 0;
        const auto end = part.data() + part.size();
        const auto parsed = std::from_chars(part.data(), end, value);
        if (parsed.ec != std::errc{} || parsed.ptr != end) return {};

        if (dot == remaining.npos) return components >= 2 ? version : std::string{};
        remaining.remove_prefix(dot + 1);
    }
    return {};
}

bool publish_status(const std::filesystem::path& temp, const std::filesystem::path& status,
                    const std::string& line) {
    const HANDLE file = CreateFileW(temp.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_NEW,
                                   FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE) return false;

    DWORD written = 0;
    const auto size = static_cast<DWORD>(line.size());
    const bool complete = WriteFile(file, line.data(), size, &written, nullptr) && written == size;
    CloseHandle(file);
    // Rename within the same directory so the reader only sees a complete line.
    if (complete && MoveFileExW(temp.c_str(), status.c_str(), 0)) return true;
    DeleteFileW(temp.c_str());
    return false;
}

} // namespace

struct ReleaseCheck::Session {
    explicit Session(const std::filesystem::path& path) : status(path), temp(path.wstring() + L".tmp") {}

    const std::filesystem::path status;
    const std::filesystem::path temp;
    std::mutex fileMutex;
    bool finished = false;
    bool published = false;
};

void ReleaseCheck::prepare(bool play, const std::filesystem::path& runtime) noexcept {
    SetEnvironmentVariableW(statusVariable, nullptr);
    SetEnvironmentVariableW(installedVariable, nullptr);
    if (!play) return;

    try {
        GUID id{};
        wchar_t idText[39];
        if (FAILED(CoCreateGuid(&id)) || !StringFromGUID2(id, idText, 39)) return;
        const auto path = runtime / (std::wstring(L"vcc-update-") + idText + L".txt");
        auto session = std::make_shared<Session>(path);
        if (SetEnvironmentVariableW(installedVariable, L"v1.11") &&
            SetEnvironmentVariableW(statusVariable, session->status.c_str())) {
            session_ = std::move(session);
            return;
        }
    } catch (...) {
        // The check is optional even if its environment could not be prepared.
    }
    SetEnvironmentVariableW(installedVariable, nullptr);
    SetEnvironmentVariableW(statusVariable, nullptr);
}

void ReleaseCheck::start() noexcept {
    if (!session_) return;
    try {
        std::thread([session = session_] {
            try {
                auto version = release_version(fetch_release());
                if (version.empty()) return;
                version.push_back('\n');

                std::lock_guard lock(session->fileMutex);
                if (!session->finished) session->published = publish_status(session->temp, session->status, version);
            } catch (...) {
                // Network, parser and filesystem failures leave the game running normally.
            }
        }).detach();
    } catch (...) {
        // The game is already running if the background thread could not start.
    }
}

ReleaseCheck::~ReleaseCheck() {
    if (!session_) return;
    // Synchronize with publication only. The worker never holds this lock during the request.
    std::lock_guard lock(session_->fileMutex);
    session_->finished = true;
    if (session_->published) DeleteFileW(session_->status.c_str());
}
