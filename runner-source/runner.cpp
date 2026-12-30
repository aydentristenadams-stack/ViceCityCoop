// SPDX-License-Identifier: GPL-3.0-or-later
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <cstdio>
#include <filesystem>
#include <string>
#include <string_view>
#include "release_check.h"

namespace {

class Handle {
public:
    explicit Handle(HANDLE handle = nullptr) : handle_(handle) {}
    ~Handle() { if (handle_ && handle_ != INVALID_HANDLE_VALUE) CloseHandle(handle_); }
    Handle(const Handle&) = delete;
    Handle& operator=(const Handle&) = delete;
    HANDLE get() const { return handle_; }
private:
    HANDLE handle_;
};

std::wstring quote(std::wstring_view argument) {
    std::wstring quoted = L"\"";
    std::size_t slashes = 0;
    for (const wchar_t ch : argument) {
        if (ch == L'\\') {
            ++slashes;
        } else {
            quoted.append(ch == L'"' ? 2 * slashes + 1 : slashes, L'\\');
            quoted.push_back(ch);
            slashes = 0;
        }
    }
    quoted.append(2 * slashes, L'\\');
    return quoted + L'"';
}

int fail(const wchar_t* reason, DWORD code = 0) {
    std::fwprintf(stderr, L"ViceCityCoop: %ls (Windows error %lu)\n", reason, code);
    return 1;
}

HANDLE child_stream(DWORD type, DWORD access, bool& failed) {
    const HANDLE source = GetStdHandle(type);
    if (source && source != INVALID_HANDLE_VALUE) {
        HANDLE copy = nullptr;
        if (DuplicateHandle(GetCurrentProcess(), source, GetCurrentProcess(), &copy,
                            0, TRUE, DUPLICATE_SAME_ACCESS)) return copy;
        failed = true;
        return nullptr;
    }
    SECURITY_ATTRIBUTES attributes{sizeof(attributes), nullptr, TRUE};
    HANDLE file = CreateFileW(L"NUL", access, FILE_SHARE_READ | FILE_SHARE_WRITE,
                              &attributes, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE) failed = true;
    return file;
}

} // namespace

int wmain(int argc, wchar_t** argv) {
    std::wstring self(32768, L'\0');
    const DWORD length = GetModuleFileNameW(nullptr, self.data(), static_cast<DWORD>(self.size()));
    if (!length || length >= self.size()) return fail(L"Could not find the runner location", GetLastError());
    self.resize(length);
    const auto base = std::filesystem::path(self).parent_path();
    const auto host = base / L"ViceCityCoop.exe";
    const auto addon = base / L"ViceCityCoop";
    const auto runtime = addon / L"runtime";
    const auto shaders = addon / L"shader-replace-coop";

    bool execute = false;
    if (argc > 1 && std::wstring_view(argv[1]) == L"run") {
        for (int i = 2; i < argc && std::wstring_view(argv[i]) != L"--"; ++i) {
            if (std::wstring_view(argv[i]) == L"--execute") execute = true;
        }
    }
    if (execute && (!std::filesystem::is_regular_file(runtime / L"shvi" / L"shvi_core.dll") ||
                    !std::filesystem::is_regular_file(runtime / L"shvi" / L"plugins" / L"story_probe.asi"))) {
        return fail(L"Co-op files are missing. Run Repair in ViceCityCoop Manager");
    }
    if (!std::filesystem::is_directory(shaders)) return fail(L"Co-op shaders are missing. Run Repair in ViceCityCoop Manager");
    if (!SetEnvironmentVariableW(L"LARP_SHADER_REPLACE", shaders.c_str()) ||
        !SetEnvironmentVariableW(L"VICTORY_SCRIPTHOOK", execute ? L"1" : L"0") ||
        !SetEnvironmentVariableW(L"VICTORY_SCRIPTHOOK_DIR", runtime.c_str())) {
        return fail(L"Could not set the co-op launch environment", GetLastError());
    }

    std::wstring command = quote(host.native());
    for (int i = 1; i < argc; ++i) {
        command.push_back(L' ');
        command += quote(argv[i]);
    }
    // The built-in launcher may force-stop this runner. Closing its job then
    // also stops the game process, including any child processes in the job.
    Handle job(CreateJobObjectW(nullptr, nullptr));
    JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits{};
    limits.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    if (!job.get() || !SetInformationJobObject(job.get(), JobObjectExtendedLimitInformation, &limits, sizeof(limits))) {
        return fail(L"Could not create the game process job", GetLastError());
    }

    STARTUPINFOW startup{};
    startup.cb = sizeof(startup);
    startup.dwFlags = STARTF_USESTDHANDLES;
    bool streamFailed = false;
    Handle input(child_stream(STD_INPUT_HANDLE, GENERIC_READ, streamFailed));
    Handle output(child_stream(STD_OUTPUT_HANDLE, GENERIC_WRITE, streamFailed));
    Handle errors(child_stream(STD_ERROR_HANDLE, GENERIC_WRITE, streamFailed));
    if (streamFailed) return fail(L"Could not forward the launcher streams", GetLastError());
    startup.hStdInput = input.get();
    startup.hStdOutput = output.get();
    startup.hStdError = errors.get();

    ReleaseCheck releaseCheck;
    releaseCheck.prepare(execute, runtime);
    PROCESS_INFORMATION process{};
    if (!CreateProcessW(host.c_str(), command.data(), nullptr, nullptr, TRUE, CREATE_SUSPENDED | CREATE_NO_WINDOW,
                        nullptr, base.c_str(), &startup, &process)) {
        return fail(L"Could not start ViceCityCoop.exe", GetLastError());
    }
    Handle game(process.hProcess), thread(process.hThread);
    if (!AssignProcessToJobObject(job.get(), game.get()) || ResumeThread(thread.get()) == DWORD(-1)) {
        const DWORD error = GetLastError();
        TerminateProcess(game.get(), 1);
        return fail(L"Could not activate the game process", error);
    }
    releaseCheck.start();
    DWORD status = 1;
    if (WaitForSingleObject(game.get(), INFINITE) != WAIT_OBJECT_0 || !GetExitCodeProcess(game.get(), &status)) {
        return fail(L"Could not read the game exit status", GetLastError());
    }
    return static_cast<int>(status);
}
