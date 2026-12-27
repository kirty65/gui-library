--[[
    gui_library.lua — standalone dark GUI library for Roblox executor scripts.
    No HTTP, no telemetry, no external dependency. Returns the Library table.

    Usage:
        local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/kirty65/gui-library/main/gui_library.lua"))()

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

    Exports: Library.Options, Library.Toggles, Library:Notify, Library:CreateWindow,
    Library.ScreenGui, Library:Toggle, Library:OnUnload, Library:Unload, Library.ToggleKeybind.
    Colours and sizes are in this file; edit freely.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")

if setthreadidentity then pcall(setthreadidentity, 8) end

-- Theme ------------------------------------------------------------------------------------------------------------------
local R = {
    Canvas = Color3.fromRGB(15, 15, 15),
    Panel = Color3.fromRGB(24, 24, 24),
    Card = Color3.fromRGB(29, 29, 29),
    Line = Color3.fromRGB(48, 48, 48),
    Ink = Color3.fromRGB(242, 242, 242),
    Secondary = Color3.fromRGB(205, 205, 205),
    Muted = Color3.fromRGB(148, 148, 148),
    Accent = Color3.fromRGB(120, 196, 255),
    AccentInk = Color3.fromRGB(12, 22, 32),
    Button = Color3.fromRGB(38, 38, 38),
    Hover = Color3.fromRGB(52, 52, 52),
    Track = Color3.fromRGB(62, 62, 62),
    Notify = Color3.fromRGB(26, 26, 26),
}

local Library = {
    Options = {},
    Toggles = {},
    Windows = {},
    Connections = {},
    UnloadCallbacks = {},
    ToggleKeybind = Enum.KeyCode.RightShift,
    Unloaded = false,
}

local keyPickers = {}
local capturing = nil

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

local function stroke(color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color or R.Line
    s.Thickness = thickness or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    return s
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
        TextColor3 = R.Ink,
        TextSize = 13,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    }
    for k, v in pairs(props or {}) do base[k] = v end
    return new("TextLabel", base)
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

-- Notifications (top right, stay visible when the window is hidden) ---------------------------------------------------
local notifyOrder = 0
local notifyHolder = new("Frame", {
    Name = "Notifications",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -14, 0, 14),
    Size = UDim2.new(0, 300, 0, 0),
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
        BorderSizePixel = 0,
        LayoutOrder = notifyOrder,
        Parent = notifyHolder,
    }, { corner(10), stroke(R.Line), pad(12, 14, 12, 14), list(4) })
    label({
        Parent = card,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Text = tostring(info.Title or "Notification"),
        TextSize = 13,
        Font = Enum.Font.GothamBold,
        TextColor3 = R.Ink,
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
            TextColor3 = R.Secondary,
            TextWrapped = true,
            LayoutOrder = 2,
        })
    end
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
        Position = UDim2.new(1, -(rightOffset or 0), 0, -2),
        Size = UDim2.fromOffset(98, 26),
        BackgroundColor3 = R.Button,
        BorderSizePixel = 0,
        Parent = row,
    }, { corner(7) })
    local cs = stroke(R.Line)
    cs.Parent = chip
    local txt = label({
        Parent = chip,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 1, 0),
        Text = kp.Value,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        TextColor3 = R.Secondary,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local function paint()
        txt.Text = tostring(kp.Value or "None")
        cs.Color = R.Line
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

    chip.MouseEnter:Connect(function() chip.BackgroundColor3 = R.Hover end)
    chip.MouseLeave:Connect(function() chip.BackgroundColor3 = R.Button end)
    chip.MouseButton1Click:Connect(function()
        if capturing or Library.Unloaded then return end
        capturing = kp
        txt.Text = "Press a key."
        cs.Color = R.Accent
        local conn
        local function stop()
            if conn then conn:Disconnect() conn = nil end
            cs.Color = R.Line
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
    local frame = new("Frame", {
        Name = "Library_Window",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = info.Size or UDim2.fromOffset(780, 540),
        BackgroundColor3 = R.Canvas,
        BorderSizePixel = 0,
        Visible = Window.Visible,
        Parent = gui,
        ClipsDescendants = true,
    }, { corner(14), stroke(R.Line) })
    Window.MainFrame = frame

    -- Header, drag handle
    local header = new("TextButton", {
        AutoButtonColor = false,
        Text = "",
        Size = UDim2.new(1, 0, 0, 44),
        BackgroundColor3 = R.Canvas,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 2,
        Parent = frame,
    })
    label({
        Parent = header,
        Position = UDim2.fromOffset(16, 0),
        Size = UDim2.new(1, -32, 1, 0),
        Text = tostring(info.Title or "Menu"),
        TextSize = 15,
        Font = Enum.Font.GothamBold,
        TextColor3 = R.Ink,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 2,
    })

    local dragging, dragStart, dragPos = false, nil, nil
    local resizing, resizeStart, resizePos = false, nil, nil
    header.InputBegan:Connect(function(input)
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
        elseif resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - resizeStart
            local v = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or view
            frame.Size = UDim2.fromOffset(
                math.clamp(resizePos.X + d.X, 520, math.max(520, v.X - 20)),
                math.clamp(resizePos.Y + d.Y, 340, math.max(340, v.Y - 20))
            )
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
            Size = UDim2.fromOffset(20, 20),
            BackgroundTransparency = 1,
            ZIndex = 4,
            Parent = frame,
        })
        local mark = new("Frame", {
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -5, 1, -5),
            Size = UDim2.fromOffset(8, 8),
            BackgroundColor3 = R.Line,
            BorderSizePixel = 0,
            ZIndex = 4,
            Parent = grip,
        }, { corner(2) })
        mark.Rotation = 0
        grip.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                resizing = true
                resizeStart = input.Position
                resizePos = frame.AbsoluteSize
            end
        end)
    end

    -- Sidebar
    local sidebar = new("Frame", {
        Position = UDim2.fromOffset(10, 50),
        Size = UDim2.new(0, 160, 1, -60),
        BackgroundColor3 = R.Panel,
        BorderSizePixel = 0,
        Parent = frame,
    }, { corner(12), stroke(R.Line) })
    local tabList = new("ScrollingFrame", {
        Position = UDim2.fromOffset(6, 6),
        Size = UDim2.new(1, -12, 1, -52),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = R.Line,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        Parent = sidebar,
    }, { list(4) })
    local footer = label({
        Parent = sidebar,
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 10, 1, -8),
        Size = UDim2.new(1, -20, 0, 38),
        Text = tostring(info.Footer or ""),
        TextSize = 11,
        Font = Enum.Font.Gotham,
        TextColor3 = R.Muted,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Bottom,
    })

    -- Pages
    local pages = new("Frame", {
        Position = UDim2.new(0, 178, 0, 50),
        Size = UDim2.new(1, -188, 1, -60),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        Parent = frame,
    })

    local activeTab = nil
    local function paintTab(tab)
        local on = tab == activeTab
        tab.Btn.BackgroundTransparency = on and 0 or 1
        tab.Bar.Visible = on
        tab.Lbl.TextColor3 = on and R.Ink or R.Secondary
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

    local sideOrder = 0
    function Window:AddTab(name, iconName)
        sideOrder += 1
        local Tab = { Name = name, Groupboxes = {} }
        local btn = new("TextButton", {
            AutoButtonColor = false,
            Text = "",
            Size = UDim2.new(1, 0, 0, 34),
            BackgroundColor3 = R.Button,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            LayoutOrder = sideOrder,
            Parent = tabList,
        }, { corner(8) })
        local bar = new("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 4, 0.5, 0),
            Size = UDim2.fromOffset(3, 16),
            BackgroundColor3 = R.Accent,
            BorderSizePixel = 0,
            Visible = false,
            Parent = btn,
        }, { corner(2) })
        local lbl = label({
            Parent = btn,
            Position = UDim2.fromOffset(14, 0),
            Size = UDim2.new(1, -20, 1, 0),
            Text = tostring(name),
            TextSize = 13,
            Font = Enum.Font.GothamBold,
            TextColor3 = R.Secondary,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        btn.MouseEnter:Connect(function()
            if activeTab ~= Tab then btn.BackgroundTransparency = 0.6 end
        end)
        btn.MouseLeave:Connect(function()
            if activeTab ~= Tab then btn.BackgroundTransparency = 1 end
        end)
        btn.MouseButton1Click:Connect(function() selectTab(Tab) end)

        local page = new("ScrollingFrame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = R.Line,
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            Visible = false,
            Parent = pages,
        }, { pad(2, 8, 10, 2) })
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

        Tab.Page, Tab.Btn, Tab.Bar, Tab.Lbl = page, btn, bar, lbl
        table.insert(Window.Tabs, Tab)
        if not activeTab then selectTab(Tab) end

        function Tab:AddGroupbox(gInfo)
            if type(gInfo) ~= "table" then gInfo = { Name = gInfo } end
            local side = gInfo.Side == "Right" and "Right" or "Left"
            colOrder[side] += 1
            local card = new("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = R.Panel,
                BorderSizePixel = 0,
                LayoutOrder = colOrder[side],
                Parent = cols[side],
            }, { corner(12), stroke(R.Line), pad(14, 14, 14, 14), list(8) })
            label({
                Parent = card,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                Text = tostring(gInfo.Name or ""),
                TextSize = 15,
                Font = Enum.Font.GothamBold,
                TextColor3 = R.Ink,
                TextWrapped = true,
                LayoutOrder = 0,
            })

            local order = 0
            local function newRow()
                order += 1
                return new("Frame", {
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    LayoutOrder = order,
                    Parent = card,
                })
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
                    TextColor3 = R.Ink,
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
                        TextSize = 12,
                        Font = Enum.Font.Gotham,
                        TextColor3 = R.Muted,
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
                    Position = UDim2.new(1, 0, 0, -1),
                    Size = UDim2.fromOffset(40, 22),
                    BackgroundColor3 = R.Track,
                    BorderSizePixel = 0,
                    Parent = row,
                }, { corner(11) })
                local knob = new("Frame", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 3, 0.5, 0),
                    Size = UDim2.fromOffset(16, 16),
                    BackgroundColor3 = R.Muted,
                    BorderSizePixel = 0,
                    Parent = ctrl,
                }, { corner(8) })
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
                    local bg = on and R.Accent or R.Track
                    local pos = on and UDim2.new(0, 21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
                    local kc = on and R.AccentInk or R.Muted
                    if animate then
                        TweenService:Create(ctrl, TweenInfo.new(0.12), { BackgroundColor3 = bg }):Play()
                        TweenService:Create(knob, TweenInfo.new(0.12), { Position = pos, BackgroundColor3 = kc }):Play()
                    else
                        ctrl.BackgroundColor3 = bg
                        knob.Position = pos
                        knob.BackgroundColor3 = kc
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
                    col.Size = UDim2.new(1, -(ctrlW + 14 + 104), 0, 0)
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
                    Padding = UDim.new(0, 5),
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
                    TextColor3 = R.Ink,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
                local valueLbl = label({
                    Parent = head,
                    AnchorPoint = Vector2.new(1, 0),
                    Position = UDim2.new(1, 0, 0, 0),
                    Size = UDim2.new(0, 72, 1, 0),
                    Text = "",
                    TextSize = 13,
                    Font = Enum.Font.GothamBold,
                    TextColor3 = R.Secondary,
                    TextXAlignment = Enum.TextXAlignment.Right,
                })
                local area = new("TextButton", {
                    AutoButtonColor = false,
                    Text = "",
                    Size = UDim2.new(1, 0, 0, 18),
                    BackgroundTransparency = 1,
                    LayoutOrder = 2,
                    Parent = row,
                })
                local rail = new("Frame", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 7, 0.5, 0),
                    Size = UDim2.new(1, -14, 0, 4),
                    BackgroundColor3 = R.Track,
                    BorderSizePixel = 0,
                    Parent = area,
                }, { corner(2) })
                local fill = new("Frame", {
                    Size = UDim2.fromScale(0, 1),
                    BackgroundColor3 = R.Accent,
                    BorderSizePixel = 0,
                    Parent = rail,
                }, { corner(2) })
                local knob = new("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.new(0, 0, 0.5, 0),
                    Size = UDim2.fromOffset(14, 14),
                    BackgroundColor3 = R.Ink,
                    BorderSizePixel = 0,
                    Parent = rail,
                }, { corner(7), stroke(R.Canvas) })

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
                local col, title = textColumn(row, wInfo.Text or tostring(idx), wInfo.Tooltip, 118)
                local btn = new("TextButton", {
                    AutoButtonColor = false,
                    Text = "",
                    AnchorPoint = Vector2.new(1, 0),
                    Position = UDim2.new(1, 0, 0, -2),
                    Size = UDim2.fromOffset(112, 26),
                    BackgroundColor3 = R.Button,
                    BorderSizePixel = 0,
                    Parent = row,
                }, { corner(7) })
                local bs = stroke(R.Line)
                bs.Parent = btn
                local txt = label({
                    Parent = btn,
                    Position = UDim2.fromOffset(8, 0),
                    Size = UDim2.new(1, -16, 1, 0),
                    Text = "",
                    TextSize = 12,
                    Font = Enum.Font.GothamBold,
                    TextColor3 = R.Secondary,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
                local hit = new("TextButton", {
                    Size = UDim2.new(1, -114, 1, 0),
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
                        txt.TextColor3 = R.Ink
                    else
                        txt.Text = tostring(wInfo.NullText or "None")
                        txt.TextColor3 = R.Muted
                    end
                end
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
                btn.MouseEnter:Connect(function() btn.BackgroundColor3 = R.Hover end)
                btn.MouseLeave:Connect(function() btn.BackgroundColor3 = R.Button end)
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
                local row = newRow()
                local dot = new("Frame", {
                    Position = UDim2.fromOffset(1, 5),
                    Size = UDim2.fromOffset(6, 6),
                    BackgroundColor3 = R.Accent,
                    BorderSizePixel = 0,
                    Parent = row,
                }, { corner(3) })
                local col = new("Frame", {
                    Position = UDim2.fromOffset(16, 0),
                    Size = UDim2.new(1, -16, 0, 0),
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
                    TextColor3 = R.Muted,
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
                    TextColor3 = R.Secondary,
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
                    TextColor3 = R.Ink,
                    Size = UDim2.new(1, 0, 0, 32),
                    BackgroundColor3 = R.Button,
                    BorderSizePixel = 0,
                    LayoutOrder = order,
                    Parent = card,
                }, { corner(8), stroke(R.Line) })
                local e = element("Button", nil, wInfo)
                function e:SetText(t) b.Text = tostring(t) end
                b.MouseEnter:Connect(function() b.BackgroundColor3 = R.Hover end)
                b.MouseLeave:Connect(function() b.BackgroundColor3 = R.Button end)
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
                local row = newRow()
                local lbl = label({
                    Parent = row,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Text = tostring(wInfo.Text or ""),
                    TextSize = 13,
                    Font = wraps and Enum.Font.Gotham or Enum.Font.GothamBold,
                    TextColor3 = wraps and R.Muted or R.Ink,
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
        if not on then dragging, resizing = false, false end
    end
    function Window:Center()
        frame.Position = UDim2.fromScale(0.5, 0.5)
    end
    function Window:SetFooter(t) footer.Text = tostring(t or "") end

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
function Library:SetTheme() end
function Library:SetLights() end
function Library:SetWatermark() end
function Library:UpdateColorsUsingRegistry() end

return Library
