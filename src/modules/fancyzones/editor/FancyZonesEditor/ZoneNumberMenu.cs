// Copyright (c) Microsoft Corporation
// The Microsoft Corporation licenses this file to you under the MIT license.
// See the LICENSE file in the project root for more information.

using System;
using System.Globalization;
using System.Windows.Controls;

namespace FancyZonesEditor
{
    /// <summary>
    /// Right-click menu shared by grid and canvas zones for choosing a zone's number.
    /// </summary>
    internal static class ZoneNumberMenu
    {
        // zoneCount and currentIndex are read each time the menu opens, since zones change.
        public static ContextMenu Create(Func<int> zoneCount, Func<int> currentIndex, Action<int> onSelect)
        {
            var root = new MenuItem { Header = Properties.Resources.Set_Zone_Number };
            var menu = new ContextMenu();
            menu.Items.Add(root);

            menu.Opened += (sender, e) =>
            {
                root.Items.Clear();
                int current = currentIndex();
                for (int i = 0; i < zoneCount(); i++)
                {
                    int target = i;
                    var item = new MenuItem
                    {
                        Header = (i + 1).ToString(CultureInfo.CurrentCulture),
                        IsChecked = i == current,
                    };
                    item.Click += (s, args) => onSelect(target);
                    root.Items.Add(item);
                }
            };

            return menu;
        }
    }
}
