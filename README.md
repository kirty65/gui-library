# gui-library

Standalone dark GUI library for Roblox executor scripts. No HTTP, no telemetry, no external dependency. Returns the `Library` table.

## Load

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/kirty65/gui-library/main/gui_library.lua"))()
```

## Quick start

```lua
local Window = Library:CreateWindow({
    Title = "My Menu",
    Footer = "RightShift to hide",
    Size = UDim2.fromOffset(780, 540), -- optional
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

## Theme

Edit the `R` table at the top of `gui_library.lua`. Colours and sizes live there.
