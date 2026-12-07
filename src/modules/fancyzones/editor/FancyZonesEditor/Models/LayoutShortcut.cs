// Copyright (c) Microsoft Corporation
// The Microsoft Corporation licenses this file to you under the MIT license.
// See the LICENSE file in the project root for more information.

using System.Collections.Generic;
using System.Windows.Input;

namespace FancyZonesEditor.Models
{
    // Full key combination that applies one layout. Code is a Win32 virtual-key code.
    public sealed record LayoutShortcut(bool Win, bool Ctrl, bool Alt, bool Shift, int Code)
    {
        public override string ToString()
        {
            var parts = new List<string>(5);
            if (Win)
            {
                parts.Add("Win");
            }

            if (Ctrl)
            {
                parts.Add("Ctrl");
            }

            if (Alt)
            {
                parts.Add("Alt");
            }

            if (Shift)
            {
                parts.Add("Shift");
            }

            parts.Add(KeyName(KeyInterop.KeyFromVirtualKey(Code)));
            return string.Join(" + ", parts);
        }

        private static string KeyName(Key key)
        {
            return key switch
            {
                >= Key.D0 and <= Key.D9 => ((char)('0' + (key - Key.D0))).ToString(),
                >= Key.NumPad0 and <= Key.NumPad9 => "Num " + (key - Key.NumPad0),
                Key.Prior => "Page Up",
                Key.Next => "Page Down",
                Key.OemTilde => "`",
                Key.OemMinus => "-",
                Key.OemPlus => "=",
                Key.OemOpenBrackets => "[",
                Key.OemCloseBrackets => "]",
                Key.OemPipe => "\\",
                Key.OemSemicolon => ";",
                Key.OemQuotes => "'",
                Key.OemComma => ",",
                Key.OemPeriod => ".",
                Key.OemQuestion => "/",
                _ => key.ToString(),
            };
        }
    }
}
