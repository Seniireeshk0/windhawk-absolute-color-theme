# Absolute Color Theme for Windhawk (Windows 11)

Universal Windows 11 color theme mod for [Windhawk](https://windhawk.net/): pick **any HEX color** (`#RRGGBB`) to unify your entire desktop, Start Menu, UWP/Store/Settings icons, File Explorer, Taskbar buttons, and Windows selection/accent colors — without modifying signed Windows system files.

## Features

- **Any HEX Color (`#RRGGBB`):** Automatically derives a balanced 4-stop studio HSL palette (`shadow → mid → pastel → highlight`) so icons stay sharp and readable instead of neon glare.
- **Locked Selection & Accent Colors (Native C++):** Applies `Hilight`, `HotTrackingColor`, `MenuHilight`, and Windows 11's 8-shade `AccentPalette` live via `SetSysColors` and guards against Windows theme resets.
- **Safe UWP / Store / Settings Icon Redirection:** Hooks `CreateFileW` and `CreateFile2` in `StartMenuExperienceHost.exe`, `ShellExperienceHost.exe`, and `explorer.exe` to redirect read-only `.png` icon loads from `\WindowsApps\`, `\SystemApps\`, and `\ImmersiveControlPanel\` to a pre-recolored cache (`C:\ProgramData\LunarIcons\uwp_cache`) — **0 bytes modified in `WindowsApps`**.
- **Companion Recolor Script (`AbsoluteThemeEngine.ps1`):** Re-tints all `.ico` files, Taskbar button PNGs (`Start`, `Search`, `Task View`), and the UWP PNG cache automatically whenever you change `accentColor` in Windhawk **Settings**.

## Installation

1. Install [Windhawk](https://windhawk.net/).
2. Install **Absolute Color Theme** from Windhawk **Explore** (once merged into `ramensoftware/windhawk-mods`), or create a local mod and paste [`absolute-color-theme.wh.cpp`](absolute-color-theme.wh.cpp).
3. *(Optional for full Desktop/Explorer/UWP icon recoloring)* Place [`AbsoluteThemeEngine.ps1`](AbsoluteThemeEngine.ps1) in `%LOCALAPPDATA%\AbsoluteColorTheme\AbsoluteThemeEngine.ps1`.
4. Open the mod's **Settings** tab in Windhawk, enter any HEX color (e.g. `#886CC4`, `#E11D48`, `#10B981`, `#38BDF8`, `#F59E0B`), and click **Save settings**.

## License

MIT — see [LICENSE](LICENSE).
