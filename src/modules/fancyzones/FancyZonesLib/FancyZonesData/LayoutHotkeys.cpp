#include "../pch.h"
#include "LayoutHotkeys.h"

#include <algorithm>

#include <common/logger/logger.h>

#include <FancyZonesLib/FancyZonesWinHookEventIDs.h>
#include <FancyZonesLib/JsonHelpers.h>
#include <FancyZonesLib/util.h>

namespace JsonUtils
{
    struct LayoutHotkeysJSON
    {
        GUID uuid;
        int key;

        static std::optional<LayoutHotkeysJSON> FromJson(const json::JsonObject& json)
        {
            try
            {
                LayoutHotkeysJSON result;

                std::wstring uuidStr = json.GetNamedString(NonLocalizable::LayoutHotkeysIds::LayoutUuidID).c_str();
                auto uuidOpt = FancyZonesUtils::GuidFromString(uuidStr);
                if (!uuidOpt)
                {
                    return std::nullopt;
                }

                result.uuid = uuidOpt.value();
                result.key = static_cast<int>(json.GetNamedNumber(NonLocalizable::LayoutHotkeysIds::KeyID));

                return result;
            }
            catch (const winrt::hresult_error&)
            {
                return std::nullopt;
            }
        }
    };

    LayoutHotkeys::THotkeyMap ParseJson(const json::JsonObject& json)
    {
        LayoutHotkeys::THotkeyMap map{};
        auto layoutHotkeys = json.GetNamedArray(NonLocalizable::LayoutHotkeysIds::LayoutHotkeysArrayID);

        for (uint32_t i = 0; i < layoutHotkeys.Size(); ++i)
        {
            if (auto obj = LayoutHotkeysJSON::FromJson(layoutHotkeys.GetObjectAt(i)); obj.has_value())
            {
                map[obj->key] = obj->uuid;
            }
        }

        return std::move(map);
    }

    std::optional<LayoutOption> LayoutOptionFromJson(const json::JsonObject& obj)
    {
        try
        {
            LayoutOption result{
                .layoutId = obj.GetNamedString(NonLocalizable::LayoutHotkeysIds::LayoutUuidID).c_str(),
                .favorite = obj.GetNamedBoolean(NonLocalizable::LayoutHotkeysIds::FavoriteID, false)
            };

            if (json::has(obj, NonLocalizable::LayoutHotkeysIds::ShortcutID))
            {
                auto shortcut = obj.GetNamedObject(NonLocalizable::LayoutHotkeysIds::ShortcutID);
                const auto code = shortcut.GetNamedNumber(L"code", 0);
                const bool win = shortcut.GetNamedBoolean(L"win", false);
                const bool ctrl = shortcut.GetNamedBoolean(L"ctrl", false);
                const bool alt = shortcut.GetNamedBoolean(L"alt", false);
                const bool shift = shortcut.GetNamedBoolean(L"shift", false);
                if (code >= 1 && code <= 254 && code == static_cast<UINT>(code) && (win || ctrl || alt || shift))
                {
                    result.shortcut = PowerToysSettings::HotkeyObject::from_settings(
                        win, ctrl, alt, shift, static_cast<UINT>(code));
                }
            }

            return result;
        }
        catch (const winrt::hresult_error&)
        {
            return std::nullopt;
        }
    }

    // Older files have no options array, which simply means no favorites or layout shortcuts.
    std::vector<LayoutOption> ParseLayoutOptions(const json::JsonObject& obj)
    {
        std::vector<LayoutOption> options{};
        if (!json::has(obj, NonLocalizable::LayoutHotkeysIds::LayoutOptionsArrayID, json::JsonValueType::Array))
        {
            return options;
        }

        auto array = obj.GetNamedArray(NonLocalizable::LayoutHotkeysIds::LayoutOptionsArrayID);
        for (uint32_t i = 0; i < array.Size(); ++i)
        {
            if (array.GetAt(i).ValueType() != json::JsonValueType::Object)
            {
                continue;
            }

            if (auto option = LayoutOptionFromJson(array.GetObjectAt(i)); option.has_value())
            {
                options.emplace_back(std::move(option.value()));
            }
        }

        return options;
    }
}


LayoutHotkeys::LayoutHotkeys()
{
    const std::wstring& settingsFileName = LayoutHotkeysFileName();
    m_fileWatcher = std::make_unique<FileWatcher>(settingsFileName, [&]() {
        PostMessageW(HWND_BROADCAST, WM_PRIV_LAYOUT_HOTKEYS_FILE_UPDATE, NULL, NULL);
    });
}

LayoutHotkeys& LayoutHotkeys::instance()
{
    static LayoutHotkeys self;
    return self;
}

void LayoutHotkeys::LoadData()
{
    auto data = json::from_file(LayoutHotkeysFileName());
    
    try
    {
        if (data)
        {
            auto hotkeyMap = JsonUtils::ParseJson(data.value());
            auto layoutOptions = JsonUtils::ParseLayoutOptions(data.value());
            m_hotkeyMap = std::move(hotkeyMap);
            m_layoutOptions = std::move(layoutOptions);
        }
        else
        {
            m_hotkeyMap.clear();
            m_layoutOptions.clear();
            Logger::info(L"layout-hotkeys.json file is missing or malformed");
        }
    }
    catch (const winrt::hresult_error& e)
    {
        Logger::error(L"Parsing layout-hotkeys error: {}", e.message());
    }
}

std::optional<GUID> LayoutHotkeys::GetLayoutId(int key) const noexcept
{
    auto iter = m_hotkeyMap.find(key);
    if (iter != m_hotkeyMap.end())
    {
        return iter->second;
    }

    return std::nullopt;
}

size_t LayoutHotkeys::GetHotkeysCount() const noexcept
{
    return m_hotkeyMap.size();
}

const std::vector<LayoutOption>& LayoutHotkeys::GetLayoutOptions() const noexcept
{
    return m_layoutOptions;
}

bool LayoutHotkeys::IsFavorite(const std::wstring& layoutId) const noexcept
{
    return std::any_of(m_layoutOptions.begin(), m_layoutOptions.end(), [&layoutId](const LayoutOption& option) {
        return option.favorite && _wcsicmp(option.layoutId.c_str(), layoutId.c_str()) == 0;
    });
}
