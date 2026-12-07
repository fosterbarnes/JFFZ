#include "pch.h"
#include "auto_start_helper.h"

#include <filesystem>
#include <shlobj.h>
#include <Lmcons.h>

#include <common/logger/logger.h>

#ifdef FANCY_ZONES_STANDALONE
constexpr const wchar_t* RUN_VALUE_NAME = L"FancyZones";
#else
constexpr const wchar_t* RUN_VALUE_NAME = L"PowerToys";
#endif
constexpr const wchar_t* RUN_KEY = L"SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Run";

// Remove legacy Scheduled Task created by previous versions and manual shell:startup shortcut.
static void cleanup_legacy_startup_entries()
{
    // Best-effort delete old Task Scheduler entry: \FancyZones\FancyZones autorun for <user> or \PowerToys\Autorun for <user>
    // We intentionally do not fail if COM/task not present - this is migration only.
    try
    {
        WCHAR username[UNLEN + 1]{};
        DWORD len = UNLEN + 1;
        if (GetUserNameW(username, &len) && len > 0)
        {
            // Trim trailing null from GetUserName
            std::wstring taskName;
#ifdef FANCY_ZONES_STANDALONE
            taskName = L"FancyZones autorun for ";
#else
            taskName = L"Autorun for ";
#endif
            taskName += username;
            // Remove trailing nulls/spaces
            while (!taskName.empty() && (taskName.back() == L'\0' || taskName.back() == L' '))
                taskName.pop_back();

            std::wstring taskPath;
#ifdef FANCY_ZONES_STANDALONE
            taskPath = L"\\FancyZones\\";
#else
            taskPath = L"\\PowerToys\\";
#endif
            taskPath += taskName;

            // Use schtasks /Delete as simplest dependency-free way (no COM needed here)
            std::wstring cmd = L"/Delete /TN \"" + taskPath + L"\" /F";
            SHELLEXECUTEINFO sei{ sizeof(sei) };
            sei.fMask = SEE_MASK_NOCLOSEPROCESS | SEE_MASK_FLAG_NO_UI;
            sei.lpFile = L"schtasks.exe";
            sei.lpParameters = cmd.c_str();
            sei.nShow = SW_HIDE;
            if (ShellExecuteExW(&sei) && sei.hProcess)
            {
                WaitForSingleObject(sei.hProcess, 3000);
                CloseHandle(sei.hProcess);
            }
        }
    }
    catch (...)
    {
    }

    // Delete manual shell:startup shortcut if user previously used workaround
    try
    {
        PWSTR startupPath = nullptr;
        if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_Startup, 0, nullptr, &startupPath)) && startupPath)
        {
            std::filesystem::path p = startupPath;
            CoTaskMemFree(startupPath);
#ifdef FANCY_ZONES_STANDALONE
            p /= L"FancyZones.lnk";
#else
            p /= L"PowerToys.lnk";
#endif
            std::error_code ec;
            std::filesystem::remove(p, ec);
        }
    }
    catch (...)
    {
    }
}

static std::wstring get_current_executable_quoted()
{
    WCHAR path[MAX_PATH]{};
    GetModuleFileNameW(nullptr, path, MAX_PATH);
    std::wstring quoted = L"\"";
    quoted += path;
    quoted += L"\"";
    return quoted;
}

bool is_auto_start_task_active_for_this_user()
{
    HKEY hKey = nullptr;
    if (RegOpenKeyExW(HKEY_CURRENT_USER, RUN_KEY, 0, KEY_READ, &hKey) != ERROR_SUCCESS)
        return false;

    DWORD type = 0;
    WCHAR buf[MAX_PATH * 2]{};
    DWORD cb = sizeof(buf);
    LONG res = RegQueryValueExW(hKey, RUN_VALUE_NAME, nullptr, &type, reinterpret_cast<BYTE*>(buf), &cb);
    RegCloseKey(hKey);
    return res == ERROR_SUCCESS && type == REG_SZ;
}

bool create_auto_start_task_for_this_user(bool /*runElevated*/)
{
    // runElevated is ignored for Run key - startup always runs as current user (no UAC prompt).
    // This is the correct simple behavior for a tray app.
    cleanup_legacy_startup_entries();

    std::wstring quoted = get_current_executable_quoted();

    HKEY hKey = nullptr;
    LONG res = RegCreateKeyExW(HKEY_CURRENT_USER, RUN_KEY, 0, nullptr, 0, KEY_WRITE, nullptr, &hKey, nullptr);
    if (res != ERROR_SUCCESS)
    {
        Logger::error(L"create_auto_start_task: RegCreateKeyEx failed {}", res);
        return false;
    }

    // Include null terminator in REG_SZ
    DWORD cb = static_cast<DWORD>((quoted.size() + 1) * sizeof(wchar_t));
    res = RegSetValueExW(hKey, RUN_VALUE_NAME, 0, REG_SZ, reinterpret_cast<const BYTE*>(quoted.c_str()), cb);
    RegCloseKey(hKey);

    if (res != ERROR_SUCCESS)
    {
        Logger::error(L"create_auto_start_task: RegSetValueEx failed {}", res);
        return false;
    }

    Logger::info(L"Auto-start enabled via HKCU\\{}\\{}", RUN_KEY, RUN_VALUE_NAME);
    return true;
}

bool delete_auto_start_task_for_this_user()
{
    cleanup_legacy_startup_entries();

    HKEY hKey = nullptr;
    if (RegOpenKeyExW(HKEY_CURRENT_USER, RUN_KEY, 0, KEY_WRITE, &hKey) != ERROR_SUCCESS)
        return true; // already gone

    LONG res = RegDeleteValueW(hKey, RUN_VALUE_NAME);
    RegCloseKey(hKey);

    if (res == ERROR_SUCCESS || res == ERROR_FILE_NOT_FOUND)
    {
        Logger::info(L"Auto-start disabled via HKCU\\{}\\{}", RUN_KEY, RUN_VALUE_NAME);
        return true;
    }

    Logger::error(L"delete_auto_start_task: RegDeleteValue failed {}", res);
    return false;
}
