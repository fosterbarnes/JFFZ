// Copyright (c) Microsoft Corporation
// The Microsoft Corporation licenses this file to you under the MIT license.
// See the LICENSE file in the project root for more information.

using System.Collections.Generic;
using System.Text.Json.Serialization;

using static FancyZonesEditorCommon.Data.LayoutHotkeys;

namespace FancyZonesEditorCommon.Data
{
    public class LayoutHotkeys : EditorData<LayoutHotkeysWrapper>
    {
        public string File
        {
            get
            {
                return FancyZonesPaths.LayoutHotkeys;
            }
        }

        public struct LayoutHotkeyWrapper
        {
            public int Key { get; set; }

            public string LayoutId { get; set; }
        }

        // Full key combination for one layout; Code is a Win32 virtual-key code.
        public sealed class LayoutShortcutWrapper
        {
            public bool Win { get; set; }

            public bool Ctrl { get; set; }

            public bool Alt { get; set; }

            public bool Shift { get; set; }

            public int Code { get; set; }
        }

        // LayoutId is "{GUID}" for custom layouts and the template type tag (e.g. "columns") for templates.
        public struct LayoutOptionWrapper
        {
            public string LayoutId { get; set; }

            public bool Favorite { get; set; }

            [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
            public LayoutShortcutWrapper Shortcut { get; set; }
        }

        public struct LayoutHotkeysWrapper
        {
            public List<LayoutHotkeyWrapper> LayoutHotkeys { get; set; }

            [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
            public List<LayoutOptionWrapper> LayoutOptions { get; set; }
        }
    }
}
