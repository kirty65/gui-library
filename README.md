# gui-library

Standalone GUI library for Roblox executor scripts, styled like iOS 26 Liquid Glass. No HTTP, no telemetry, no external dependency. Returns the `Library` table.

## Load

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/kirty65/gui-library/main/gui_library.lua"))()
```

## Quick start

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/kirty65/gui-library/main/gui_library.lua"))()
Library:SetTheme("Midnight") -- optional, call before CreateWindow

local Window = Library:CreateWindow({
    Title = "My Menu",
    Author = "by you",
    Icon = "◆", -- optional glyph; a diamond mark is drawn if omitted
    Footer = "RightShift to hide",
    Size = UDim2.fromOffset(700, 500), -- optional
    AutoShow = true,
})

local Tab = Window:AddTab("Main")
local G = Tab:AddGroupbox({ Name = "Engine", Side = "Left" })

G:AddToggle("AutoFire", { Text = "Auto fire", Default = false })
G:AddSlider("Range", { Text = "Range", Default = 120, Min = 10, Max = 500, Rounding = 0, Suffix = "m" })
G:AddDropdown("Mode", { Text = "Mode", Values = { "Legit", "Rage" }, Default = "Legit" })
G:AddButton({ Text = "Reset", Func = function() end })
```

## API

- `Library:CreateWindow(info)` → `Window:AddTab(name)`, `Window:SetVisible(bool)`, `Window:Center()`, `Window:SetFooter(text)`
- `Tab:AddGroupbox({ Name, Side = "Left" | "Right" })`
  - `G:AddToggle(idx, { Text, Default, Tooltip, Callback })`
  - `G:AddCheckbox(idx, info)`, `G:AddSwitch(idx, info)`
  - `G:AddSlider(idx, { Text, Default, Min, Max, Rounding, Suffix })`
  - `G:AddDropdown(idx, { Text, Values, Default, Multi, NullText })`
  - `G:AddInfo({ Title, Text })`
  - `G:AddButton({ Text, Func, DoubleClick })`
  - `G:AddLabel({ Text, DoesWrap })`
- Elements: `:SetValue`, `:SetText`, `:OnChanged(fn)`, `:AddKeyPicker(idx, { Default, Mode })`
  - Sliders: `:SetMin`, `:SetMax`
  - Dropdowns: `:SetValues`, `:AddValues`, `:GetActiveValues`
  - Key pickers: `:OnClick(fn)`, `:GetState()`
- `Library.Toggles[idx]`, `Library.Options[idx]`
- `Library.ToggleKeybind` (default `Enum.KeyCode.RightShift`)
- `Library:Toggle(show)`, `Library:Notify({ Title, Description, Time })`
- `Library:OnUnload(fn)`, `Library:Unload()`, `Library.ScreenGui`

## Settings tab (built in)

Every `CreateWindow` gets a **Settings** tab automatically (last in the sidebar, not selected over your first tab):

- **Appearance** — Theme dropdown (`Dark`, `Midnight`, `Violet`, `Emerald`, `Rose`, `Amber`, `Sky`) that swaps the palette live, repainting every open window, element and notification.
- **Window** — Center window, Hide window, Destroy GUI (double-click to confirm, calls `Library:Unload()`), Floating menu button toggle.
- **Controls** — Toggle menu keybind picker (updates `Library.ToggleKeybind`).
- **About** — library info.

## Floating menu button

A glass `◎` button sits top-left of the screen (in the library ScreenGui, `ZIndex` 100) and toggles the window on click, so the menu can still be opened when the RightShift keybind is blocked or captured by a game. Drag it to move it; a click without drag toggles. Hide it from Settings → Window → Floating menu button.

## Themes

`Library:SetTheme(name)` — `Dark`, `Midnight`, `Violet`, `Emerald`, `Rose`, `Amber`, `Sky`. Can be called before `CreateWindow` or live at any time (the Settings tab does this). Edit the palette in `darkTheme()` / `PRESETS` at the top of `gui_library.lua`. Theme fields: `Base`, `BaseTransparency`, `Panel`, `PanelTransparency`, `Element`, `ElementTransparency`, `ElementHoverTransparency`, `Outline`, `OutlineTop`, `OutlineBottom`, `Text`, `Placeholder`, `Icon`, `Primary`, `PrimaryAlt`, `Toggle`, `Slider`, `TrackOff`, `TrackOffTransparency`, `Notify`, `NotifyTransparency`, `Danger`, `Shadow`.

## Look

iOS 26 Liquid Glass emulation (Roblox has no real background blur): translucent tinted window with a white-to-grey top sheen gradient, gradient specular rim strokes on every glass surface, three-layer soft shadow under the window, capsule corners (window 28, cards 22, rows 14, buttons/dropdowns/key picker chips full capsule), topbar with frosted icon tile, title, author and close button, sidebar tabs with glass selected state and accent bar, frosted card groupboxes, animated capsule toggles, gradient-fill sliders with shadowed knob, and glass notifications with a pulsing accent dot.
