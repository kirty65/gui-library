--[[
    gui_library.lua — standalone iOS 26 "liquid glass" style GUI library for Roblox executor scripts.
    No HTTP, no telemetry, no external dependency. Returns the Library table.

    Usage:
        local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/kirty65/gui-library/main/gui_library.lua"))()
        Library:SetTheme("Dark")

        local Window = Library:CreateWindow({
            Title = "My Menu",
            Author = "by you",
            Icon = "◆",                       -- optional glyph; a diamond mark is drawn if omitted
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

    Themes (call before CreateWindow, or swap live from the built-in Settings tab):
        Library:SetTheme("Dark") -- "Dark" | "Midnight" | "Violet" | "Emerald" | "Rose" | "Amber" | "Sky"

    Every window gets a built-in Settings tab: live theme dropdown, menu toggle
    keybind picker, Center window, Hide window, and Destroy GUI (double click).

    Exports: Library.Options, Library.Toggles, Library:Notify, Library:CreateWindow,
    Library.ScreenGui, Library:Toggle, Library:OnUnload, Library:Unload, Library.ToggleKeybind,
    Library.Theme, Library:SetTheme, Library.Presets.
    Colours and sizes are in this file; edit freely.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")

if setthreadidentity then pcall(setthreadidentity, 8) end

-- Theme ------------------------------------------------------------------------------------------------------------------
local function darkTheme()
    return {
        Base = Color3.fromRGB(28, 30, 38),
        BaseTransparency = 0.32,
        Panel = Color3.fromRGB(255, 255, 255),
        PanelTransparency = 0.93,
        Element = Color3.fromRGB(255, 255, 255),
        ElementTransparency = 0.88,
        ElementHoverTransparency = 0.78,
        Outline = Color3.fromRGB(255, 255, 255),
        OutlineTop = 0.2,
        OutlineBottom = 0.82,
        Text = Color3.fromRGB(255, 255, 255),
        Placeholder = Color3.fromRGB(212, 214, 224),
        Icon = Color3.fromRGB(212, 214, 224),
        Primary = Color3.fromRGB(10, 132, 255),
        PrimaryAlt = Color3.fromRGB(90, 200, 250),
        Toggle = Color3.fromRGB(52, 199, 89),
        Slider = Color3.fromRGB(10, 132, 255),
        TrackOff = Color3.fromRGB(255, 255, 255),
        TrackOffTransparency = 0.72,
        Notify = Color3.fromRGB(30, 32, 40),
        NotifyTransparency = 0.25,
        Danger = Color3.fromRGB(255, 69, 58),
        Shadow = Color3.fromRGB(0, 0, 0),
    }
end

local R = darkTheme()

local PRESETS = {
    Dark = {},
    Midnight = {
        Base = Color3.fromRGB(10, 18, 38), Notify = Color3.fromRGB(12, 20, 42),
        Primary = Color3.fromRGB(10, 132, 255), PrimaryAlt = Color3.fromRGB(70, 190, 255), Slider = Color3.fromRGB(10, 132, 255),
    },
    Violet = {
        Base = Color3.fromRGB(32, 18, 56), Notify = Color3.fromRGB(34, 20, 60),
        Primary = Color3.fromRGB(175, 82, 222), PrimaryAlt = Color3.fromRGB(255, 120, 240), Slider = Color3.fromRGB(175, 82, 222),
        Toggle = Color3.fromRGB(191, 90, 242),
    },
    Emerald = {
        Base = Color3.fromRGB(8, 30, 24), Notify = Color3.fromRGB(10, 34, 28),
        Primary = Color3.fromRGB(48, 209, 88), PrimaryAlt = Color3.fromRGB(0, 220, 190), Slider = Color3.fromRGB(48, 209, 88),
        Toggle = Color3.fromRGB(52, 199, 89),
    },
    Rose = {
        Base = Color3.fromRGB(38, 14, 24), Notify = Color3.fromRGB(42, 16, 28),
        Primary = Color3.fromRGB(255, 55, 95), PrimaryAlt = Color3.fromRGB(255, 140, 180), Slider = Color3.fromRGB(255, 55, 95),
    },
    Amber = {
        Base = Color3.fromRGB(38, 26, 10), Notify = Color3.fromRGB(42, 28, 12),
        Primary = Color3.fromRGB(255, 159, 10), PrimaryAlt = Color3.fromRGB(255, 214, 10), Slider = Color3.fromRGB(255, 159, 10),
        Toggle = Color3.fromRGB(255, 159, 10),
    },
    Sky = {
        Base = Color3.fromRGB(8, 32, 46), Notify = Color3.fromRGB(10, 36, 50),
        Primary = Color3.fromRGB(50, 173, 230), PrimaryAlt = Color3.fromRGB(100, 230, 255), Slider = Color3.fromRGB(50, 173, 230),
        Toggle = Color3.fromRGB(0, 217, 217),
    },
}

local Library = {
    Options = {},
    Toggles = {},
    Windows = {},
    Connections = {},
    UnloadCallbacks = {},
    ToggleKeybind = Enum.KeyCode.RightShift,
    Unloaded = false,
    Theme = "Dark",
    Presets = PRESETS,
}

local keyPickers = {}
local capturing = nil

-- Live theme registry ---------------------------------------------------------------------------------------------------
-- Live palette bindings. A binding points an instance property at an R key (or a
-- function returning a value, for state-dependent colours). Repainters rerun
-- widget-specific paint() closures after R changes. SetTheme flips the palette
-- and repaints everything already on screen.
local bindings = {}
local repainters = {}

local function themeVal(key)
    if type(key) == "function" then return key() end
    return R[key]
end

local function bind(inst, prop, key)
    table.insert(bindings, { inst = inst, prop = prop, key = key })
    inst[prop] = themeVal(key)
    return inst
end

local function onTheme(fn)
    table.insert(repainters, fn)
    return fn
end

local function repaintAll()
    for _, b in ipairs(bindings) do
        if b.inst.Parent ~= nil then
            pcall(function() b.inst[b.prop] = themeVal(b.key) end)
        end
    end
    for _, fn in ipairs(repainters) do
        pcall(fn)
    end
end

function Library:SetTheme(name)
    local preset = PRESETS[name]
    if not preset then name = "Dark" preset = PRESETS.Dark end
    local base = darkTheme()
    for k, v in pairs(base) do
        R[k] = preset[k] or v
    end
    Library.Theme = name
    repaintAll()
    return name
end

local function safe(fn, ...)
    if not fn then return end
    local ok, err = pcall(fn, ...)
    if not ok then warn("[gui_library] " .. tostring(err)) end
end

local function track(conn)
    table.insert(Library.Connections, conn)
    return conn
end

local function new(class, props, children)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do inst[k] = v end
    for _, c in ipairs(children or {}) do c.Parent = inst end
    return inst
end

local function corner(radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    return c
end

local function stroke(color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or R.Outline
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    return s
end

-- Specular rim: white outline that fades from bright at the top to dim at the bottom.
local function rimStroke(target, thickness, topT, botT)
    local s = stroke(R.Outline, thickness or 1, 0)
    local g = new("UIGradient", { Rotation = 90 })
    g.Color = ColorSequence.new(R.Outline)
    g.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, topT or R.OutlineTop),
        NumberSequenceKeypoint.new(0.5, 0.6),
        NumberSequenceKeypoint.new(1, botT or R.OutlineBottom),
    })
    g.Parent = s
    s.Parent = target
    bind(s, "Color", "Outline")
    bind(g, "Color", function() return ColorSequence.new(R.Outline) end)
    bind(g, "Transparency", function()
        return NumberSequence.new({
            NumberSequenceKeypoint.new(0, topT or R.OutlineTop),
            NumberSequenceKeypoint.new(0.5, 0.6),
            NumberSequenceKeypoint.new(1, botT or R.OutlineBottom),
        })
    end)
    return s
end

-- Glass film: vertical gradient that brightens the top and lets more of the world through the bottom.
local function glassGradient(target, topTransparency, bottomTransparency, tint)
    local g = new("UIGradient", { Rotation = 90 })
    g.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), tint or Color3.fromRGB(160, 164, 180))
    g.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, topTransparency or 0),
        NumberSequenceKeypoint.new(1, bottomTransparency or 0.35),
    })
    g.Parent = target
    return g
end

local function pad(top, right, bottom, left)
    local p = Instance.new("UIPadding")
    p.PaddingTop = UDim.new(0, top or 0)
    p.PaddingRight = UDim.new(0, right or top or 0)
    p.PaddingBottom = UDim.new(0, bottom or top or 0)
    p.PaddingLeft = UDim.new(0, left or right or top or 0)
    return p
end

local function list(padding, halign, valign)
    local l = Instance.new("UIListLayout")
    l.SortOrder = Enum.SortOrder.LayoutOrder
    l.Padding = UDim.new(0, padding or 0)
    l.FillDirection = Enum.FillDirection.Vertical
    l.HorizontalAlignment = halign or Enum.HorizontalAlignment.Left
    l.VerticalAlignment = valign or Enum.VerticalAlignment.Top
    return l
end

local function label(props)
    local base = {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        TextColor3 = R.Text,
        TextSize = 13,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    }
    for k, v in pairs(props or {}) do base[k] = v end
    local inst = new("TextLabel", base)
    local col = props and props.TextColor3
    if col == nil or col == R.Text then
        bind(inst, "TextColor3", "Text")
    elseif col == R.Placeholder then
        bind(inst, "TextColor3", "Placeholder")
    elseif col == R.Primary then
        bind(inst, "TextColor3", "Primary")
    end
    return inst
end

local function tween(inst, time, props)
    TweenService:Create(inst, TweenInfo.new(time or 0.12), props):Play()
end

local function keyName(v)
    if typeof(v) == "EnumItem" then return v.Name end
    if type(v) == "table" then return keyName(v[1]) end
    if type(v) == "string" then return v end
    return nil
end

-- ScreenGui, parented as protected as the executor allows ------------------------------------------------------------
local gui = new("ScreenGui", {
    Name = "Library_Gui",
    IgnoreGuiInset = true,
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 1000,
    Enabled = true,
})

local function mountGui()
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then
            local ok2 = pcall(function() gui.Parent = h end)
            if ok2 and gui.Parent then return end
        end
    end
    local ok = pcall(function() gui.Parent = game:GetService("CoreGui") end)
    if ok and gui.Parent then return end
    local ok2 = pcall(function() gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui", 5) end)
    if not ok2 or not gui.Parent then gui.Parent = Players.LocalPlayer:FindFirstChild("PlayerGui") end
end
mountGui()
Library.ScreenGui = gui

-- Floating menu button (always clickable, even when the toggle key is blocked) -----------------------------------------
local menuShadow = new("Frame", {
    Name = "Library_MenuShadow",
    Position = UDim2.new(0, 19, 0, 20),
    Size = UDim2.fromOffset(46, 46),
    BackgroundColor3 = R.Shadow,
    BackgroundTransparency = 0.7,
    BorderSizePixel = 0,
    ZIndex = 99,
    Parent = gui,
}, { corner(26) })
bind(menuShadow, "BackgroundColor3", "Shadow")

local menuBtn = new("TextButton", {
    Name = "Library_MenuButton",
    AutoButtonColor = false,
    Text = "",
    Position = UDim2.new(0, 16, 0, 16),
    Size = UDim2.fromOffset(46, 46),
    BackgroundColor3 = R.Base,
    BackgroundTransparency = R.BaseTransparency,
    BorderSizePixel = 0,
    ZIndex = 100,
    Parent = gui,
}, { corner(23) })
bind(menuBtn, "BackgroundColor3", "Base")
bind(menuBtn, "BackgroundTransparency", "BaseTransparency")
glassGradient(menuBtn, 0, 0.3)
rimStroke(menuBtn, 1.2, 0.2, 0.82)
label({
    Parent = menuBtn,
    Size = UDim2.fromScale(1, 1),
    Text = "◎",
    TextSize = 20,
    Font = Enum.Font.GothamBold,
    TextColor3 = R.Primary,
    TextXAlignment = Enum.TextXAlignment.Center,
    TextYAlignment = Enum.TextYAlignment.Center,
    ZIndex = 101,
})

local mbDragging, mbMoved, mbStart, mbStartPos = false, false, nil, nil
menuBtn.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        mbDragging = true
        mbMoved = false
        mbStart = input.Position
        mbStartPos = menuBtn.Position
    end
end)
track(UIS.InputChanged:Connect(function(input)
    if mbDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - mbStart
        if math.abs(d.X) + math.abs(d.Y) > 6 then mbMoved = true end
        if mbMoved then
            local pos = mbStartPos
            menuBtn.Position = UDim2.new(pos.X.Scale, pos.X.Offset + d.X, pos.Y.Scale, pos.Y.Offset + d.Y)
            menuShadow.Position = UDim2.new(pos.X.Scale, pos.X.Offset + d.X + 3, pos.Y.Scale, pos.Y.Offset + d.Y + 4)
        end
    end
end))
track(UIS.InputEnded:Connect(function(input)
    if mbDragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
        local moved = mbMoved
        mbDragging = false
        mbMoved = false
        if not moved then Library:Toggle() end
    end
end))
menuBtn.MouseEnter:Connect(function()
    tween(menuBtn, 0.12, { BackgroundTransparency = math.max(0, R.BaseTransparency - 0.12) })
end)
menuBtn.MouseLeave:Connect(function()
    tween(menuBtn, 0.12, { BackgroundTransparency = R.BaseTransparency })
end)

-- Notifications (top right, stay visible when the window is hidden) ---------------------------------------------------
local notifyOrder = 0
local notifyHolder = new("Frame", {
    Name = "Notifications",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -16, 0, 16),
    Size = UDim2.new(0, 320, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    ZIndex = 10,
    Parent = gui,
}, { list(8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Top) })

function Library:Notify(info, time)
    if Library.Unloaded then return end
    if type(info) ~= "table" then info = { Description = tostring(info), Time = time } end
    notifyOrder += 1
    local card = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = R.Notify,
        BackgroundTransparency = R.NotifyTransparency,
        BorderSizePixel = 0,
        LayoutOrder = notifyOrder,
        Parent = notifyHolder,
    }, { corner(20), pad(12, 16, 12, 16), list(4) })
    bind(card, "BackgroundColor3", "Notify")
    bind(card, "BackgroundTransparency", "NotifyTransparency")
    glassGradient(card, 0, 0.25)
    rimStroke(card, 1, 0.2, 0.75)

    local dot = new("Frame", {
        Position = UDim2.fromOffset(0, 5),
        Size = UDim2.fromOffset(7, 7),
        BackgroundColor3 = R.Primary,
        BorderSizePixel = 0,
        Parent = card,
    }, { corner(4) })
    bind(dot, "BackgroundColor3", function() return R.PrimaryAlt or R.Primary end)
    local title = label({
        Parent = card,
        Position = UDim2.fromOffset(15, 0),
        Size = UDim2.new(1, -15, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Text = tostring(info.Title or "Notification"),
        TextSize = 13,
        Font = Enum.Font.GothamBold,
        TextColor3 = R.Text,
        TextWrapped = true,
        LayoutOrder = 1,
    })
    local desc = tostring(info.Description or info.Text or "")
    if desc ~= "" then
        label({
            Parent = card,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            Text = desc,
            TextSize = 12,
            Font = Enum.Font.Gotham,
            TextColor3 = R.Placeholder,
            TextWrapped = true,
            LayoutOrder = 2,
        })
    end
    task.delay(0.15, function()
        if dot and dot.Parent then tween(dot, 0.3, { BackgroundColor3 = R.PrimaryAlt or R.Primary }) end
    end)
    local hold = math.max(1, tonumber(info.Time or time) or 5)
    task.delay(hold, function()
        if card and card.Parent then card:Destroy() end
    end)
end

-- Shared element plumbing ---------------------------------------------------------------------------------------------
local function element(kind, idx, info)
    info = info or {}
    local e = { Type = kind, Idx = idx, Info = info, Changed = nil, Callback = info.Callback }
    function e:OnChanged(fn) e.Changed = fn end
    function e:_fire()
        safe(e.Changed, e.Value)
        safe(e.Callback, e.Value)
    end
    return e
end

-- Key picker chip. Returns the KeyPicker element ---------------------------------------------------------------
local function makeKeyPicker(row, rightOffset, idx, kInfo)
    kInfo = kInfo or {}
    local kp = element("KeyPicker", idx, kInfo)
    kp.Mode = kInfo.Mode or "Toggle"
    kp.Value = keyName(kInfo.Default) or "None"

    local chip = new("TextButton", {
        AutoButtonColor = false,
        Text = "",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -(rightOffset or 0), 0, -3),
        Size = UDim2.fromOffset(100, 28),
        BackgroundColor3 = R.Element,
        BackgroundTransparency = R.ElementTransparency,
        BorderSizePixel = 0,
        Parent = row,
    }, { corner(14) })
    local cs = rimStroke(chip, 1)
    local txt = label({
        Parent = chip,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 1, 0),
        Text = kp.Value,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        TextColor3 = R.Placeholder,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local function paint()
        txt.Text = tostring(kp.Value or "None")
        txt.TextColor3 = (kp.Value ~= nil and kp.Value ~= "None") and R.Text or R.Placeholder
        cs.Color = R.Outline
        cs.Enabled = true
    end

    function kp:SetValue(v)
        if type(v) == "table" then
            kp.Mode = v[2] or kp.Mode
            v = v[1]
        end
        kp.Value = keyName(v) or "None"
        paint()
        kp:_fire()
    end
    function kp:OnClick(fn) kp.Clicked = fn end
    function kp:GetState() return kp.Toggled == true end

    chip.MouseEnter:Connect(function()
        if capturing ~= kp then tween(chip, 0.12, { BackgroundTransparency = R.ElementHoverTransparency }) end
    end)
    chip.MouseLeave:Connect(function()
        if capturing ~= kp then tween(chip, 0.12, { BackgroundTransparency = R.ElementTransparency }) end
    end)
    bind(chip, "BackgroundColor3", "Element")
    bind(chip, "BackgroundTransparency", function()
        if capturing == kp then return 0 end
        return R.ElementTransparency
    end)
    onTheme(paint)

    chip.MouseButton1Click:Connect(function()
        if capturing or Library.Unloaded then return end
        capturing = kp
        txt.Text = "Press a key."
        cs.Color = R.Primary
        cs.Transparency = 0
        local conn
        local function stop()
            if conn then conn:Disconnect() conn = nil end
            cs.Transparency = 0
            paint()
            task.defer(function() if capturing == kp then capturing = nil end end)
        end
        conn = UIS.InputBegan:Connect(function(input, processed)
            if processed then return end
            local key
            if input.UserInputType == Enum.UserInputType.Keyboard then
                key = input.KeyCode.Name
            elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
                key = "MB2"
            else
                return
            end
            if key == "Escape" then
                if conn then conn:Disconnect() conn = nil end
                stop()
            elseif key == "Backspace" then
                if conn then conn:Disconnect() conn = nil end
                kp:SetValue("None")
                stop()
            else
                if conn then conn:Disconnect() conn = nil end
                kp:SetValue(key)
                stop()
            end
        end)
        task.delay(8, function()
            if capturing == kp then
                if conn then conn:Disconnect() conn = nil end
                stop()
            end
        end)
    end)

    table.insert(keyPickers, kp)
    paint()
    if idx then Library.Options[idx] = kp end
    return kp
end

-- Window --------------------------------------------------------------------------------------------------------------
function Library:CreateWindow(info)
    info = info or {}
    local Window = { Tabs = {}, Visible = info.AutoShow ~= false }
    table.insert(Library.Windows, Window)

    local view = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
    local initSize = info.Size or UDim2.fromOffset(700, 500)

    -- Layered soft shadows under the glass.
    local SHADOWS = {
        { dx = 6, dy = 8, trans = 0.72, radius = 26 },
        { dx = 18, dy = 24, trans = 0.84, radius = 34 },
        { dx = 34, dy = 44, trans = 0.93, radius = 44 },
    }
    local shadows = {}
    for i, s in ipairs(SHADOWS) do
        local sf = new("Frame", {
            Name = "Library_Shadow_" .. i,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = initSize + UDim2.fromOffset(s.dx, s.dy),
            BackgroundColor3 = R.Shadow,
            BackgroundTransparency = s.trans,
            BorderSizePixel = 0,
            Visible = Window.Visible,
            Parent = gui,
        }, { corner(s.radius) })
        bind(sf, "BackgroundColor3", "Shadow")
        shadows[i] = sf
    end

    local frame = new("Frame", {
        Name = "Library_Window",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = initSize,
        BackgroundColor3 = R.Base,
        BackgroundTransparency = R.BaseTransparency,
        BorderSizePixel = 0,
        Visible = Window.Visible,
        Parent = gui,
        ClipsDescendants = true,
        ZIndex = 5,
    }, { corner(28) })
    bind(frame, "BackgroundColor3", "Base")
    bind(frame, "BackgroundTransparency", "BaseTransparency")
    glassGradient(frame, 0, 0.3)
    rimStroke(frame, 1.4, 0.2, 0.82)
    Window.MainFrame = frame
    Window.Shadows = shadows

    local function syncShadow()
        for i, sf in ipairs(shadows) do
            local s = SHADOWS[i]
            sf.Position = frame.Position
            sf.Size = frame.Size + UDim2.fromOffset(s.dx, s.dy)
        end
    end

    -- Topbar, drag handle --------------------------------------------------------------------------------------------
    local topbar = new("TextButton", {
        AutoButtonColor = false,
        Text = "",
        Size = UDim2.new(1, 0, 0, 54),
        BackgroundColor3 = R.Base,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 3,
        Parent = frame,
    })

    local tile = new("Frame", {
        Position = UDim2.fromOffset(16, 13),
        Size = UDim2.fromOffset(28, 28),
        BackgroundColor3 = R.Element,
        BackgroundTransparency = R.ElementTransparency,
        BorderSizePixel = 0,
        ZIndex = 3,
        Parent = topbar,
    }, { corner(9) })
    bind(topbar, "BackgroundColor3", "Base")
    bind(tile, "BackgroundColor3", "Element")
    bind(tile, "BackgroundTransparency", "ElementTransparency")
    rimStroke(tile, 1)
    if type(info.Icon) == "string" and info.Icon ~= "" then
        label({
            Parent = tile,
            Position = UDim2.fromOffset(0, 0),
            Size = UDim2.new(1, 0, 1, 0),
            Text = info.Icon,
            TextSize = 14,
            Font = Enum.Font.GothamBold,
            TextColor3 = R.Primary,
            TextXAlignment = Enum.TextXAlignment.Center,
            ZIndex = 3,
        })
    else
        new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(11, 11),
            BackgroundColor3 = R.Primary,
            BorderSizePixel = 0,
            Rotation = 45,
            ZIndex = 3,
            Parent = tile,
        }, { corner(3) })
        bind(tile:FindFirstChildOfClass("Frame"), "BackgroundColor3", "Primary")
    end

    label({
        Parent = topbar,
        Position = UDim2.fromOffset(54, 9),
        Size = UDim2.new(1, -112, 0, 18),
        Text = tostring(info.Title or "Menu"),
        TextSize = 15,
        Font = Enum.Font.GothamBold,
        TextColor3 = R.Text,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 3,
    })
    label({
        Parent = topbar,
        Position = UDim2.fromOffset(54, 27),
        Size = UDim2.new(1, -112, 0, 14),
        Text = tostring(info.Author or ""),
        TextSize = 11,
        Font = Enum.Font.Gotham,
        TextColor3 = R.Placeholder,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Visible = info.Author ~= nil and tostring(info.Author) ~= "",
        ZIndex = 3,
    })

    local closeBtn = new("TextButton", {
        AutoButtonColor = false,
        Text = "X",
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        TextColor3 = R.Placeholder,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -16, 0, 27),
        Size = UDim2.fromOffset(28, 28),
        BackgroundColor3 = R.Element,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 6,
        Parent = frame,
    }, { corner(14) })
    local closeHover = false
    bind(closeBtn, "BackgroundColor3", function() return closeHover and R.Danger or R.Element end)
    bind(closeBtn, "BackgroundTransparency", function() return closeHover and 0.15 or 1 end)
    bind(closeBtn, "TextColor3", function() return closeHover and R.Text or R.Placeholder end)
    closeBtn.MouseEnter:Connect(function()
        closeHover = true
        closeBtn.BackgroundTransparency = 0.15
        closeBtn.BackgroundColor3 = R.Danger
        closeBtn.TextColor3 = R.Text
    end)
    closeBtn.MouseLeave:Connect(function()
        closeHover = false
        closeBtn.BackgroundTransparency = 1
        closeBtn.TextColor3 = R.Placeholder
    end)
    closeBtn.MouseButton1Click:Connect(function()
        Window:SetVisible(false)
    end)

    local divider = new("Frame", {
        Position = UDim2.fromOffset(16, 54),
        Size = UDim2.new(1, -32, 0, 1),
        BackgroundColor3 = R.Outline,
        BackgroundTransparency = 0.86,
        BorderSizePixel = 0,
        ZIndex = 3,
        Parent = frame,
    })
    bind(divider, "BackgroundColor3", "Outline")

    local dragging, dragStart, dragPos = false, nil, nil
    local resizing, resizeStart, resizePos = false, nil, nil
    topbar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            dragPos = frame.Position
        end
    end)
    track(UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - dragStart
            frame.Position = UDim2.new(dragPos.X.Scale, dragPos.X.Offset + d.X, dragPos.Y.Scale, dragPos.Y.Offset + d.Y)
            syncShadow()
        elseif resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - resizeStart
            local v = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or view
            frame.Size = UDim2.fromOffset(
                math.clamp(resizePos.X + d.X, 540, math.max(540, v.X - 20)),
                math.clamp(resizePos.Y + d.Y, 360, math.max(360, v.Y - 20))
            )
            syncShadow()
        end
    end))
    track(UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, resizing = false, false
        end
    end))

    if info.Resizable ~= false then
        local grip = new("TextButton", {
            AutoButtonColor = false,
            Text = "",
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, 0, 1, 0),
            Size = UDim2.fromOffset(24, 24),
            BackgroundTransparency = 1,
            ZIndex = 5,
            Parent = frame,
        })
        local mark = new("Frame", {
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -8, 1, -8),
            Size = UDim2.fromOffset(8, 8),
            BackgroundColor3 = R.Outline,
            BackgroundTransparency = 0.45,
            BorderSizePixel = 0,
            ZIndex = 5,
            Parent = grip,
        }, { corner(4) })
        bind(mark, "BackgroundColor3", "Outline")
        grip.MouseEnter:Connect(function() tween(mark, 0.12, { BackgroundColor3 = R.Primary, BackgroundTransparency = 0 }) end)
        grip.MouseLeave:Connect(function() tween(mark, 0.12, { BackgroundColor3 = R.Outline, BackgroundTransparency = 0.45 }) end)
        grip.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                resizing = true
                resizeStart = input.Position
                resizePos = frame.AbsoluteSize
            end
        end)
    end

    -- Sidebar ---------------------------------------------------------------------------------------------------------
    local sidebar = new("Frame", {
        Position = UDim2.fromOffset(12, 64),
        Size = UDim2.new(0, 160, 1, -76),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = frame,
    })
    local tabList = new("ScrollingFrame", {
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 1, -46),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = R.Outline,
        ScrollBarImageTransparency = 0.6,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        Parent = sidebar,
    }, { list(4) })
    bind(tabList, "ScrollBarImageColor3", "Outline")
    local footer = label({
        Parent = sidebar,
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 10, 1, -6),
        Size = UDim2.new(1, -20, 0, 38),
        Text = tostring(info.Footer or ""),
        TextSize = 11,
        Font = Enum.Font.Gotham,
        TextColor3 = R.Placeholder,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Bottom,
    })

    -- Pages -----------------------------------------------------------------------------------------------------------
    local pages = new("Frame", {
        Position = UDim2.new(0, 184, 0, 64),
        Size = UDim2.new(1, -196, 1, -76),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        Parent = frame,
    })

    local activeTab = nil
    local function paintTab(tab)
        local on = tab == activeTab
        tab.Btn.BackgroundTransparency = on and R.ElementTransparency or 1
        tab.Btn.BackgroundColor3 = R.Element
        tab.Stroke.Enabled = on
        tab.Bar.Visible = on
        tab.Lbl.TextColor3 = on and R.Text or R.Placeholder
        tab.Lbl.Font = on and Enum.Font.GothamBold or Enum.Font.Gotham
        tab.Stroke.Color = R.Outline
    end
    local function selectTab(tab)
        if activeTab == tab then return end
        local prev = activeTab
        activeTab = tab
        if prev then
            prev.Page.Visible = false
            paintTab(prev)
        end
        tab.Page.Visible = true
        paintTab(tab)
    end
    onTheme(function()
        for _, tb in ipairs(Window.Tabs) do
            if tb.Page and tb.Page.Parent then paintTab(tb) end
        end
    end)

    local sideOrder = 0
    function Window:AddTab(name, iconName, isSettings)
        sideOrder += 1
        local Tab = { Name = name, Groupboxes = {}, IsSettings = isSettings == true }
        local btn = new("TextButton", {
            AutoButtonColor = false,
            Text = "",
            Size = UDim2.new(1, 0, 0, 38),
            BackgroundColor3 = R.Element,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            LayoutOrder = sideOrder,
            Parent = tabList,
        }, { corner(14) })
        local btnStroke = rimStroke(btn, 1, 0.35, 0.8)
        btnStroke.Enabled = false
        bind(btn, "BackgroundColor3", "Element")
        local bar = new("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 10, 0.5, 0),
            Size = UDim2.fromOffset(3, 16),
            BackgroundColor3 = R.Primary,
            BorderSizePixel = 0,
            Visible = false,
            Parent = btn,
        }, { corner(2) })
        bind(bar, "BackgroundColor3", "Primary")
        local lbl = label({
            Parent = btn,
            Position = UDim2.fromOffset(22, 0),
            Size = UDim2.new(1, -28, 1, 0),
            Text = tostring(name),
            TextSize = 13,
            Font = Enum.Font.Gotham,
            TextColor3 = R.Placeholder,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        btn.MouseEnter:Connect(function()
            if activeTab ~= Tab then btn.BackgroundTransparency = 0.92 end
        end)
        btn.MouseLeave:Connect(function()
            if activeTab ~= Tab then btn.BackgroundTransparency = 1 end
        end)
        btn.MouseButton1Click:Connect(function() selectTab(Tab) end)

        local page = new("ScrollingFrame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 2,
            ScrollBarImageColor3 = R.Outline,
            ScrollBarImageTransparency = 0.6,
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            Visible = false,
            Parent = pages,
        }, { pad(2, 8, 12, 2) })
        bind(page, "ScrollBarImageColor3", "Outline")
        local cols = {
            Left = new("Frame", {
                Position = UDim2.new(0, 0, 0, 0),
                Size = UDim2.new(0.5, -6, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                Parent = page,
            }, { list(10) }),
            Right = new("Frame", {
                Position = UDim2.new(0.5, 6, 0, 0),
                Size = UDim2.new(0.5, -6, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                Parent = page,
            }, { list(10) }),
        }
        local colOrder = { Left = 0, Right = 0 }

        Tab.Page, Tab.Btn, Tab.Bar, Tab.Lbl, Tab.Stroke = page, btn, bar, lbl, btnStroke
        table.insert(Window.Tabs, Tab)
        if not activeTab or (activeTab.IsSettings and not Tab.IsSettings) then
            selectTab(Tab)
        end

        function Tab:AddGroupbox(gInfo)
            if type(gInfo) ~= "table" then gInfo = { Name = gInfo } end
            local side = gInfo.Side == "Right" and "Right" or "Left"
            colOrder[side] += 1
            local card = new("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = R.Panel,
                BackgroundTransparency = R.PanelTransparency,
                BorderSizePixel = 0,
                LayoutOrder = colOrder[side],
                Parent = cols[side],
            }, { corner(22), pad(12, 12, 12, 12), list(8) })
            bind(card, "BackgroundColor3", "Panel")
            bind(card, "BackgroundTransparency", "PanelTransparency")
            rimStroke(card, 1, 0.3, 0.85)
            label({
                Parent = card,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                Text = tostring(gInfo.Name or ""),
                TextSize = 14,
                Font = Enum.Font.GothamBold,
                TextColor3 = R.Text,
                TextWrapped = true,
                LayoutOrder = 0,
            })

            local order = 0
            local function newRow(plain)
                order += 1
                local isPlain = plain == true
                local row = new("Frame", {
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundColor3 = R.Element,
                    BackgroundTransparency = isPlain and 1 or R.ElementTransparency,
                    BorderSizePixel = 0,
                    LayoutOrder = order,
                    Parent = card,
                })
                bind(row, "BackgroundColor3", "Element")
                if not isPlain then
                    bind(row, "BackgroundTransparency", "ElementTransparency")
                    corner(14).Parent = row
                    rimStroke(row, 1, 0.35, 0.86)
                    pad(8, 10, 8, 10).Parent = row
                end
                return row
            end

            local function textColumn(row, title, sub, rightWidth)
                local col = new("Frame", {
                    Size = UDim2.new(1, -(rightWidth or 0), 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundTransparency = 1,
                    Parent = row,
                }, { list(2) })
                local t = label({
                    Parent = col,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Text = tostring(title or ""),
                    TextSize = 13,
                    Font = Enum.Font.GothamBold,
                    TextColor3 = R.Text,
                    TextWrapped = true,
                    LayoutOrder = 1,
                })
                local s
                if sub and sub ~= "" then
                    s = label({
                        Parent = col,
                        Size = UDim2.new(1, 0, 0, 0),
                        AutomaticSize = Enum.AutomaticSize.Y,
                        Text = tostring(sub),
                        TextSize = 11,
                        Font = Enum.Font.Gotham,
                        TextColor3 = R.Placeholder,
                        TextWrapped = true,
                        LayoutOrder = 2,
                    })
                end
                return col, t, s
            end

            local G = {}

            -- Toggle ---------------------------------------------------------------------------------------------
            function G:AddToggle(idx, wInfo)
                wInfo = wInfo or {}
                local row = newRow()
                local ctrlW = 40
                local col, title = textColumn(row, wInfo.Text or tostring(idx), wInfo.Tooltip, ctrlW + 10)
                local t = element("Toggle", idx, wInfo)
                t.Value = wInfo.Default == true

                local ctrl = new("Frame", {
                    AnchorPoint = Vector2.new(1, 0),
                    Position = UDim2.new(1, 0, 0, 0),
                    Size = UDim2.fromOffset(40, 22),
                    BackgroundColor3 = R.TrackOff,
                    BackgroundTransparency = R.TrackOffTransparency,
                    BorderSizePixel = 0,
                    Parent = row,
                }, { corner(11) })
                bind(ctrl, "BackgroundColor3", function() return t.Value and R.Toggle or R.TrackOff end)
                bind(ctrl, "BackgroundTransparency", function() return t.Value and 0 or R.TrackOffTransparency end)
                local knob = new("Frame", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 3, 0.5, 0),
                    Size = UDim2.fromOffset(16, 16),
                    BackgroundColor3 = R.Text,
                    BorderSizePixel = 0,
                    Parent = ctrl,
                }, { corner(8), stroke(R.Shadow, 1, 0.85) })
                bind(knob, "BackgroundColor3", "Text")
                local hit = new("TextButton", {
                    Size = UDim2.fromScale(1, 1),
                    BackgroundTransparency = 1,
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 2,
                    Parent = row,
                })
                local function paint(animate)
                    local on = t.Value == true
                    local bg = on and R.Toggle or R.TrackOff
                    local bt = on and 0 or R.TrackOffTransparency
                    local pos = on and UDim2.new(0, 21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
                    if animate then
                        tween(ctrl, 0.14, { BackgroundColor3 = bg, BackgroundTransparency = bt })
                        tween(knob, 0.14, { Position = pos })
                    else
                        ctrl.BackgroundColor3 = bg
                        ctrl.BackgroundTransparency = bt
                        knob.Position = pos
                    end
                end
                function t:SetValue(v)
                    v = v == true
                    if t.Value == v then paint(false) return end
                    t.Value = v
                    paint(true)
                    t:_fire()
                end
                function t:SetText(s) title.Text = tostring(s) end
                function t:AddKeyPicker(kidx, kInfo)
                    col.Size = UDim2.new(1, -(ctrlW + 16 + 104), 0, 0)
                    return makeKeyPicker(row, ctrlW + 10, kidx, kInfo)
                end
                hit.MouseButton1Click:Connect(function() t:SetValue(not t.Value) end)
                paint(false)
                if idx then Library.Toggles[idx] = t end
                return t
            end

            function G:AddCheckbox(idx, wInfo) return G:AddToggle(idx, wInfo) end
            function G:AddSwitch(idx, wInfo) return G:AddToggle(idx, wInfo) end

            -- Slider ---------------------------------------------------------------------------------------------
            function G:AddSlider(idx, wInfo)
                wInfo = wInfo or {}
                local row = newRow()
                new("UIListLayout", {
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 6),
                    FillDirection = Enum.FillDirection.Vertical,
                    Parent = row,
                })
                local s = element("Slider", idx, wInfo)
                local min, max, rounding = tonumber(wInfo.Min) or 0, tonumber(wInfo.Max) or 100, tonumber(wInfo.Rounding) or 0
                local head = new("Frame", {
                    Size = UDim2.new(1, 0, 0, 16),
                    BackgroundTransparency = 1,
                    LayoutOrder = 1,
                    Parent = row,
                })
                local title = label({
                    Parent = head,
                    Size = UDim2.new(1, -72, 1, 0),
                    Text = tostring(wInfo.Text or idx),
                    TextSize = 13,
                    Font = Enum.Font.GothamBold,
                    TextColor3 = R.Text,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
                local valueLbl = label({
                    Parent = head,
                    AnchorPoint = Vector2.new(1, 0),
                    Position = UDim2.new(1, 0, 0, 0),
                    Size = UDim2.new(0, 72, 1, 0),
                    Text = "",
                    TextSize = 12,
                    Font = Enum.Font.GothamBold,
                    TextColor3 = R.Placeholder,
                    TextXAlignment = Enum.TextXAlignment.Right,
                })
                local area = new("TextButton", {
                    AutoButtonColor = false,
                    Text = "",
                    Size = UDim2.new(1, 0, 0, 20),
                    BackgroundTransparency = 1,
                    LayoutOrder = 2,
                    Parent = row,
                })
                local rail = new("Frame", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 8, 0.5, 0),
                    Size = UDim2.new(1, -16, 0, 6),
                    BackgroundColor3 = R.TrackOff,
                    BackgroundTransparency = R.TrackOffTransparency,
                    BorderSizePixel = 0,
                    Parent = area,
                }, { corner(3) })
                bind(rail, "BackgroundColor3", "TrackOff")
                bind(rail, "BackgroundTransparency", "TrackOffTransparency")
                local fill = new("Frame", {
                    Size = UDim2.fromScale(0, 1),
                    BackgroundColor3 = R.Slider,
                    BorderSizePixel = 0,
                    Parent = rail,
                }, { corner(3) })
                bind(fill, "BackgroundColor3", "Slider")
                local fg = new("UIGradient", { Rotation = 0 })
                fg.Color = ColorSequence.new(R.Slider, R.PrimaryAlt or R.Slider)
                fg.Parent = fill
                bind(fg, "Color", function() return ColorSequence.new(R.Slider, R.PrimaryAlt or R.Slider) end)
                local knob = new("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.new(0, 0, 0.5, 0),
                    Size = UDim2.fromOffset(16, 16),
                    BackgroundColor3 = R.Text,
                    BorderSizePixel = 0,
                    Parent = rail,
                }, { corner(8), stroke(R.Shadow, 1.5, 0.75) })
                bind(knob, "BackgroundColor3", "Text")

                local function fmt(v)
                    local str
                    if rounding > 0 then
                        str = string.format("%." .. tostring(math.floor(rounding)) .. "f", v)
                    else
                        str = tostring(math.floor(v + 0.5))
                    end
                    return str .. tostring(wInfo.Suffix or "")
                end
                local function round(v)
                    local m = 10 ^ rounding
                    return math.clamp(math.floor(v * m + 0.5) / m, min, max)
                end
                local function paint()
                    local a = max > min and (s.Value - min) / (max - min) or 0
                    fill.Size = UDim2.fromScale(a, 1)
                    knob.Position = UDim2.new(a, 0, 0.5, 0)
                    valueLbl.Text = fmt(s.Value)
                end
                s.Value = round(tonumber(wInfo.Default) or min)
                s.Min, s.Max = min, max
                function s:SetValue(v)
                    v = round(tonumber(v) or min)
                    if v == s.Value then paint() return end
                    s.Value = v
                    paint()
                    s:_fire()
                end
                function s:SetMin(v) min = tonumber(v) or min s.Min = min s:SetValue(s.Value) end
                function s:SetMax(v) max = tonumber(v) or max s.Max = max s:SetValue(s.Value) end
                function s:SetText(t) title.Text = tostring(t) end

                local dragBar = false
                local function setFrom(x)
                    local a = math.clamp((x - rail.AbsolutePosition.X) / math.max(1, rail.AbsoluteSize.X), 0, 1)
                    s:SetValue(min + (max - min) * a)
                end
                area.InputBegan:Connect(function(input)
                    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                        dragBar = true
                        setFrom(input.Position.X)
                    end
                end)
                track(UIS.InputChanged:Connect(function(input)
                    if dragBar and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                        setFrom(input.Position.X)
                    end
                end))
                track(UIS.InputEnded:Connect(function(input)
                    if dragBar and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
                        dragBar = false
                    end
                end))
                paint()
                if idx then Library.Options[idx] = s end
                return s
            end

            -- Dropdown (click to step through Values; use :SetValue to set one) --------------------------------
            function G:AddDropdown(idx, wInfo)
                wInfo = wInfo or {}
                local row = newRow()
                local d = element("Dropdown", idx, wInfo)
                d.Multi = wInfo.Multi == true
                d.Values = table.clone(wInfo.Values or {})
                local col, title = textColumn(row, wInfo.Text or tostring(idx), wInfo.Tooltip, 126)
                local btn = new("TextButton", {
                    AutoButtonColor = false,
                    Text = "",
                    AnchorPoint = Vector2.new(1, 0),
                    Position = UDim2.new(1, 0, 0, 0),
                    Size = UDim2.fromOffset(118, 30),
                    BackgroundColor3 = R.Element,
                    BackgroundTransparency = R.ElementTransparency,
                    BorderSizePixel = 0,
                    Parent = row,
                }, { corner(15) })
                bind(btn, "BackgroundColor3", "Element")
                bind(btn, "BackgroundTransparency", "ElementTransparency")
                rimStroke(btn, 1)
                local txt = label({
                    Parent = btn,
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(1, -24, 1, 0),
                    Text = "",
                    TextSize = 12,
                    Font = Enum.Font.GothamBold,
                    TextColor3 = R.Placeholder,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
                local hit = new("TextButton", {
                    Size = UDim2.new(1, -118, 1, 0),
                    BackgroundTransparency = 1,
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 2,
                    Parent = row,
                })
                local function exists(v)
                    for _, x in ipairs(d.Values) do if x == v then return true end end
                    return false
                end
                local function paint()
                    if d.Value ~= nil and exists(d.Value) then
                        txt.Text = tostring(d.Value)
                        txt.TextColor3 = R.Text
                    else
                        txt.Text = tostring(wInfo.NullText or "None")
                        txt.TextColor3 = R.Placeholder
                    end
                end
                onTheme(paint)
                function d:SetValue(v)
                    if not exists(v) then return end
                    if d.Value == v then paint() return end
                    d.Value = v
                    paint()
                    d:_fire()
                end
                function d:SetValues(values)
                    d.Values = table.clone(values or {})
                    paint()
                end
                function d:AddValues(values)
                    for _, v in ipairs(values or {}) do table.insert(d.Values, v) end
                    paint()
                end
                function d:GetActiveValues() return d.Value end
                function d:SetText(t) title.Text = tostring(t) end
                local function step()
                    if #d.Values == 0 or Library.Unloaded then return end
                    local at = 1
                    for k, v in ipairs(d.Values) do
                        if v == d.Value then at = k + 1 break end
                    end
                    if at > #d.Values then at = 1 end
                    d:SetValue(d.Values[at])
                end
                btn.MouseEnter:Connect(function() tween(btn, 0.12, { BackgroundTransparency = R.ElementHoverTransparency }) end)
                btn.MouseLeave:Connect(function() tween(btn, 0.12, { BackgroundTransparency = R.ElementTransparency }) end)
                btn.MouseButton1Click:Connect(step)
                hit.MouseButton1Click:Connect(step)
                if wInfo.Default ~= nil and exists(wInfo.Default) then d.Value = wInfo.Default end
                paint()
                if idx then Library.Options[idx] = d end
                return d
            end

            -- Info card ---------------------------------------------------------------------------------------------
            function G:AddInfo(wInfo)
                wInfo = wInfo or {}
                local row = newRow(true)
                local dot = new("Frame", {
                    Position = UDim2.fromOffset(2, 5),
                    Size = UDim2.fromOffset(7, 7),
                    BackgroundColor3 = R.Primary,
                    BorderSizePixel = 0,
                    Parent = row,
                }, { corner(4) })
                bind(dot, "BackgroundColor3", "Primary")
                local col = new("Frame", {
                    Position = UDim2.fromOffset(17, 0),
                    Size = UDim2.new(1, -17, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundTransparency = 1,
                    Parent = row,
                }, { list(2) })
                local t = label({
                    Parent = col,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Text = tostring(wInfo.Title or ""),
                    TextSize = 11,
                    Font = Enum.Font.GothamBold,
                    TextColor3 = R.Placeholder,
                    TextWrapped = true,
                    LayoutOrder = 1,
                })
                local d = label({
                    Parent = col,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Text = tostring(wInfo.Text or ""),
                    TextSize = 13,
                    Font = Enum.Font.Gotham,
                    TextColor3 = R.Text,
                    TextWrapped = true,
                    LayoutOrder = 2,
                })
                local e = element("Info", nil, wInfo)
                function e:SetText(x) d.Text = tostring(x) end
                function e:SetTitle(x) t.Text = tostring(x) end
                return e
            end

            -- Button ---------------------------------------------------------------------------------------------
            function G:AddButton(wInfo, func)
                if type(wInfo) ~= "table" then wInfo = { Text = wInfo, Func = func } end
                order += 1
                local b = new("TextButton", {
                    AutoButtonColor = false,
                    Text = tostring(wInfo.Text or "Button"),
                    TextSize = 13,
                    Font = Enum.Font.GothamBold,
                    TextColor3 = R.Text,
                    Size = UDim2.new(1, 0, 0, 36),
                    BackgroundColor3 = R.Element,
                    BackgroundTransparency = R.ElementTransparency,
                    BorderSizePixel = 0,
                    LayoutOrder = order,
                    Parent = card,
                }, { corner(18) })
                bind(b, "BackgroundColor3", "Element")
                bind(b, "BackgroundTransparency", "ElementTransparency")
                rimStroke(b, 1)
                local e = element("Button", nil, wInfo)
                function e:SetText(t) b.Text = tostring(t) end
                b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundTransparency = R.ElementHoverTransparency }) end)
                b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundTransparency = R.ElementTransparency }) end)
                b.MouseButton1Click:Connect(function()
                    if wInfo.DoubleClick then
                        if e.Armed and os.clock() - e.Armed < 1.5 then
                            e.Armed = nil
                            b.Text = tostring(wInfo.Text or "Button")
                            safe(wInfo.Func)
                            return
                        end
                        e.Armed = os.clock()
                        b.Text = "Click again to confirm"
                        task.delay(1.5, function()
                            if e.Armed then
                                e.Armed = nil
                                b.Text = tostring(wInfo.Text or "Button")
                            end
                        end)
                        return
                    end
                    safe(wInfo.Func)
                end)
                return e
            end

            -- Label (+ key picker) ---------------------------------------------------------------------------------
            function G:AddLabel(wInfo, wrap)
                if type(wInfo) ~= "table" then wInfo = { Text = wInfo, DoesWrap = wrap } end
                local wraps = wInfo.DoesWrap == true or wrap == true
                local row = newRow(true)
                local lbl = label({
                    Parent = row,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Text = tostring(wInfo.Text or ""),
                    TextSize = 13,
                    Font = wraps and Enum.Font.Gotham or Enum.Font.GothamBold,
                    TextColor3 = wraps and R.Placeholder or R.Text,
                    TextWrapped = true,
                    LayoutOrder = 1,
                })
                local e = element("Label", nil, wInfo)
                e.Text = lbl.Text
                function e:SetText(t)
                    e.Text = tostring(t)
                    lbl.Text = e.Text
                end
                function e:AddKeyPicker(kidx, kInfo)
                    lbl.Size = UDim2.new(1, -104, 0, 0)
                    return makeKeyPicker(row, 0, kidx, kInfo)
                end
                return e
            end

            table.insert(Tab.Groupboxes, G)
            return G
        end

        return Tab
    end

    function Window:SetVisible(on)
        on = on == true
        Window.Visible = on
        frame.Visible = on
        for _, sf in ipairs(shadows) do sf.Visible = on end
        if not on then dragging, resizing = false, false end
    end
    function Window:Center()
        frame.Position = UDim2.fromScale(0.5, 0.5)
        syncShadow()
    end
    function Window:SetFooter(t) footer.Text = tostring(t or "") end

    -- Built-in Settings tab -------------------------------------------------------------------------------------------
    local ST = Window:AddTab("Settings", nil, true)
    ST.Btn.LayoutOrder = 100000

    local themeNames = {}
    for themeName in pairs(PRESETS) do table.insert(themeNames, themeName) end
    table.sort(themeNames, function(a, b)
        if a == "Dark" then return b ~= "Dark" end
        if b == "Dark" then return false end
        return a < b
    end)

    local appearance = ST:AddGroupbox({ Name = "Appearance", Side = "Left" })
    local themeDrop = appearance:AddDropdown("_Library_Theme", {
        Text = "Theme",
        Values = themeNames,
        Default = Library.Theme,
        Tooltip = "Liquid glass palette",
    })
    local themeInfo = appearance:AddInfo({ Title = "Active theme", Text = Library.Theme })
    themeDrop:OnChanged(function(v)
        if v ~= Library.Theme then Library:SetTheme(v) end
    end)
    onTheme(function() themeInfo:SetText(Library.Theme) end)
    appearance:AddLabel({ Text = "Theme swaps live. Window, elements and notifications repaint.", DoesWrap = true })

    local windowBox = ST:AddGroupbox({ Name = "Window", Side = "Left" })
    windowBox:AddButton({ Text = "Center window", Func = function() Window:Center() end })
    windowBox:AddButton({ Text = "Hide window", Func = function() Window:SetVisible(false) end })
    windowBox:AddButton({ Text = "Destroy GUI", DoubleClick = true, Func = function() Library:Unload() end })
    windowBox:AddToggle("_Library_FloatButton", { Text = "Floating menu button", Default = true }):OnChanged(function(v)
        menuBtn.Visible = v == true
        menuShadow.Visible = v == true
    end)

    local controls = ST:AddGroupbox({ Name = "Controls", Side = "Right" })
    local keyRow = controls:AddLabel({ Text = "Toggle menu key" })
    keyRow:AddKeyPicker("_Library_ToggleKey", { Default = Library.ToggleKeybind, Mode = "Toggle" }):OnChanged(function(v)
        if v ~= nil and v ~= "None" then Library.ToggleKeybind = v end
    end)
    controls:AddInfo({ Title = "Keybind", Text = "Click the chip, press a key. Backspace clears, Escape cancels." })

    local about = ST:AddGroupbox({ Name = "About", Side = "Right" })
    about:AddLabel({ Text = "gui-library · iOS 26 liquid glass", DoesWrap = true })
    about:AddLabel({ Text = "Single-file Luau library, no external dependencies.", DoesWrap = true })

    return Window
end

-- Global keys: menu toggle + key pickers --------------------------------------------------------------------------------
track(UIS.InputBegan:Connect(function(input, processed)
    if Library.Unloaded or capturing or processed or UIS:GetFocusedTextBox() then return end
    local code = input.KeyCode and input.KeyCode.Name
    if not code or code == "Unknown" then return end
    local toggle = keyName(Library.ToggleKeybind)
    if toggle and code == toggle then Library:Toggle() end
    for _, kp in ipairs(keyPickers) do
        if kp.Value == code and not kp.Disabled then
            kp.Toggled = not kp.Toggled
            safe(kp.Clicked, kp.Toggled)
        end
    end
end))

-- Library control -------------------------------------------------------------------------------------------------------
function Library:Toggle(show)
    for _, w in ipairs(Library.Windows) do
        if show == nil then
            w:SetVisible(not w.Visible)
        else
            w:SetVisible(show == true)
        end
    end
end

function Library:OnUnload(fn)
    table.insert(Library.UnloadCallbacks, fn)
end

function Library:Unload()
    if Library.Unloaded then return end
    Library.Unloaded = true
    capturing = nil
    for _, fn in ipairs(Library.UnloadCallbacks) do safe(fn) end
    for _, conn in ipairs(Library.Connections) do pcall(function() conn:Disconnect() end) end
    table.clear(Library.Connections)
    if gui then pcall(function() gui:Destroy() end) end
end

-- Compatibility no-ops for the old UI library's optional hooks ---------------------------------------------------------
function Library:SetLights() end
function Library:SetWatermark() end
function Library:UpdateColorsUsingRegistry() end

return Library
