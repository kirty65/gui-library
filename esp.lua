--[[
    esp.lua — universal ESP add-on for gui-library (iOS 26 liquid glass UI).
    No game-specific offsets: reads Character, Humanoid, bounding box and camera,
    so it works in any Roblox place. Uses the executor's Drawing API when present
    and falls back to ScreenGui frames when it is not.

    Load:
        loadstring(game:HttpGet("https://raw.githubusercontent.com/kirty65/gui-library/main/esp.lua"))()

    Options live in the ESP tab: master toggle + keybind (default RightControl),
    team check, box / health bar / name / distance / tracer, max distance,
    health colouring, team colouring.
]]

local REPO = "https://raw.githubusercontent.com/kirty65/gui-library/main/"
local Library = loadstring(game:HttpGet(REPO .. "gui_library.lua"))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- Config mirrored from the UI ------------------------------------------------------------------------------------------
local Cfg = {
    Enabled = false,
    TeamCheck = true,
    Box = true,
    Health = true,
    Name = true,
    Distance = true,
    Tracer = false,
    MaxDistance = 1000,
    HealthColor = false,
    TeamColor = false,
}

-- UI -------------------------------------------------------------------------------------------------------------------
local Window = Library:CreateWindow({
    Title = "ESP",
    Author = "universal · any game",
    Icon = "◎",
    Footer = "RightShift to hide · RightControl toggles ESP",
    Size = UDim2.fromOffset(720, 520),
    AutoShow = true,
})

local Tab = Window:AddTab("ESP")
local Main = Tab:AddGroupbox({ Name = "ESP", Side = "Left" })
local Visuals = Tab:AddGroupbox({ Name = "Visuals", Side = "Right" })
local Extra = Tab:AddGroupbox({ Name = "Framing", Side = "Right" })

local enabledToggle
enabledToggle = Main:AddToggle("ESP_Enabled", { Text = "Enable ESP", Default = false })
enabledToggle:OnChanged(function(v) Cfg.Enabled = v == true end)

enabledToggle:AddKeyPicker("ESP_Key", { Default = "RightControl", Mode = "Toggle" }):OnClick(function(state)
    enabledToggle:SetValue(state == true)
end)

Main:AddToggle("ESP_TeamCheck", { Text = "Team check", Default = true }):OnChanged(function(v) Cfg.TeamCheck = v == true end)
Main:AddToggle("ESP_Box", { Text = "Box", Default = true }):OnChanged(function(v) Cfg.Box = v == true end)
Main:AddToggle("ESP_Health", { Text = "Health bar", Default = true }):OnChanged(function(v) Cfg.Health = v == true end)
Main:AddToggle("ESP_Name", { Text = "Name", Default = true }):OnChanged(function(v) Cfg.Name = v == true end)
Main:AddToggle("ESP_Distance", { Text = "Distance", Default = true }):OnChanged(function(v) Cfg.Distance = v == true end)
Main:AddToggle("ESP_Tracer", { Text = "Tracer", Default = false }):OnChanged(function(v) Cfg.Tracer = v == true end)

Visuals:AddToggle("ESP_HealthColor", { Text = "Health colouring", Default = false }):OnChanged(function(v) Cfg.HealthColor = v == true end)
Visuals:AddToggle("ESP_TeamColor", { Text = "Team colouring", Default = false }):OnChanged(function(v) Cfg.TeamColor = v == true end)

Extra:AddSlider("ESP_MaxDistance", { Text = "Max distance", Default = 1000, Min = 50, Max = 5000, Rounding = 0, Suffix = " studs" })
    :OnChanged(function(v) Cfg.MaxDistance = tonumber(v) or 1000 end)

-- Renderer backends ----------------------------------------------------------------------------------------------------
local viewport = 2 -- Enum.Font.Gotham

local function createDrawingRenderer()
    local box = Drawing.new("Square")
    box.Thickness = 1.4
    box.Filled = false
    box.Color = Color3.fromRGB(255, 255, 255)
    box.Transparency = 1
    box.Visible = false

    local healthBg = Drawing.new("Square")
    healthBg.Thickness = 0
    healthBg.Filled = true
    healthBg.Color = Color3.fromRGB(0, 0, 0)
    healthBg.Transparency = 0.45
    healthBg.Visible = false

    local healthFill = Drawing.new("Square")
    healthFill.Thickness = 0
    healthFill.Filled = true
    healthFill.Color = Color3.fromRGB(52, 199, 89)
    healthFill.Transparency = 1
    healthFill.Visible = false

    local nameText = Drawing.new("Text")
    nameText.Size = 14
    nameText.Font = viewport
    nameText.Center = true
    nameText.Outline = true
    nameText.OutlineColor = Color3.fromRGB(0, 0, 0)
    nameText.Color = Color3.fromRGB(255, 255, 255)
    nameText.Transparency = 1
    nameText.Visible = false

    local distText = Drawing.new("Text")
    distText.Size = 13
    distText.Font = viewport
    distText.Center = true
    distText.Outline = true
    distText.OutlineColor = Color3.fromRGB(0, 0, 0)
    distText.Color = Color3.fromRGB(255, 255, 255)
    distText.Transparency = 1
    distText.Visible = false

    local tracer = Drawing.new("Line")
    tracer.Thickness = 1.4
    tracer.Color = Color3.fromRGB(255, 255, 255)
    tracer.Transparency = 1
    tracer.Visible = false

    return {
        kind = "drawing",
        setBox = function(color, x, y, w, h, visible)
            box.Color = color
            box.Position = Vector2.new(x, y)
            box.Size = Vector2.new(w, h)
            box.Visible = visible
        end,
        setHealth = function(color, x, y, w, h, frac, visible)
            healthBg.Position = Vector2.new(x, y)
            healthBg.Size = Vector2.new(w, h)
            healthBg.Visible = visible
            healthFill.Color = color
            healthFill.Position = Vector2.new(x, y + h * (1 - frac))
            healthFill.Size = Vector2.new(w, math.max(1, h * frac))
            healthFill.Visible = visible
        end,
        setName = function(text, x, y, color, visible)
            nameText.Text = text
            nameText.Position = Vector2.new(x, y)
            nameText.Color = color
            nameText.Visible = visible
        end,
        setDistance = function(text, x, y, color, visible)
            distText.Text = text
            distText.Position = Vector2.new(x, y)
            distText.Color = color
            distText.Visible = visible
        end,
        setTracer = function(from, to, color, visible)
            tracer.From = from
            tracer.To = to
            tracer.Color = color
            tracer.Visible = visible
        end,
        destroy = function()
            box:Remove()
            healthBg:Remove()
            healthFill:Remove()
            nameText:Remove()
            distText:Remove()
            tracer:Remove()
        end,
    }
end

local frameGui
local function getFrameGui()
    if frameGui and frameGui.Parent then return frameGui end
    frameGui = Instance.new("ScreenGui")
    frameGui.Name = "Library_ESP_Fallback"
    frameGui.IgnoreGuiInset = true
    frameGui.ResetOnSpawn = false
    frameGui.DisplayOrder = 999
    local ok = false
    if gethui then
        ok = pcall(function() frameGui.Parent = gethui() end)
    end
    if not ok or not frameGui.Parent then
        local ok2 = pcall(function() frameGui.Parent = LocalPlayer:WaitForChild("PlayerGui", 5) end)
        if not ok2 or not frameGui.Parent then
            frameGui.Parent = LocalPlayer:FindFirstChild("PlayerGui")
        end
    end
    return frameGui
end

local function createFrameRenderer()
    local parent = getFrameGui()

    local boxFrame = Instance.new("Frame")
    boxFrame.AnchorPoint = Vector2.new(0, 0)
    boxFrame.BackgroundTransparency = 1
    boxFrame.BorderSizePixel = 0
    boxFrame.Visible = false
    boxFrame.Parent = parent
    local boxStroke = Instance.new("UIStroke")
    boxStroke.Thickness = 1.4
    boxStroke.Color = Color3.fromRGB(255, 255, 255)
    boxStroke.Parent = boxFrame

    local healthBg = Instance.new("Frame")
    healthBg.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    healthBg.BackgroundTransparency = 0.45
    healthBg.BorderSizePixel = 0
    healthBg.Visible = false
    healthBg.Parent = parent

    local healthFill = Instance.new("Frame")
    healthFill.BackgroundColor3 = Color3.fromRGB(52, 199, 89)
    healthFill.BorderSizePixel = 0
    healthFill.Visible = false
    healthFill.Parent = parent

    local function makeLabel()
        local t = Instance.new("TextLabel")
        t.BackgroundTransparency = 1
        t.BorderSizePixel = 0
        t.Font = Enum.Font.GothamBold
        t.TextSize = 13
        t.TextColor3 = Color3.fromRGB(255, 255, 255)
        t.TextStrokeTransparency = 0
        t.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        t.Visible = false
        t.Parent = parent
        return t
    end
    local nameLabel = makeLabel()
    nameLabel.Size = UDim2.fromOffset(200, 16)
    nameLabel.TextXAlignment = Enum.TextXAlignment.Center
    local distLabel = makeLabel()
    distLabel.Size = UDim2.fromOffset(120, 16)
    distLabel.TextSize = 12
    distLabel.TextXAlignment = Enum.TextXAlignment.Center

    local tracer = Instance.new("Frame")
    tracer.AnchorPoint = Vector2.new(0.5, 0.5)
    tracer.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    tracer.BorderSizePixel = 0
    tracer.Visible = false
    tracer.ZIndex = 1
    tracer.Parent = parent

    return {
        kind = "frame",
        setBox = function(color, x, y, w, h, visible)
            boxFrame.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
            boxFrame.Size = UDim2.fromOffset(math.max(1, math.floor(w)), math.max(1, math.floor(h)))
            boxStroke.Color = color
            boxFrame.Visible = visible
        end,
        setHealth = function(color, x, y, w, h, frac, visible)
            healthBg.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
            healthBg.Size = UDim2.fromOffset(math.max(1, math.floor(w)), math.max(1, math.floor(h)))
            healthBg.Visible = visible
            healthFill.BackgroundColor3 = color
            healthFill.Position = UDim2.fromOffset(math.floor(x), math.floor(y + h * (1 - frac)))
            healthFill.Size = UDim2.fromOffset(math.max(1, math.floor(w)), math.max(1, math.floor(h * frac)))
            healthFill.Visible = visible
        end,
        setName = function(text, x, y, color, visible)
            nameLabel.Text = text
            nameLabel.Position = UDim2.fromOffset(math.floor(x - 100), math.floor(y))
            nameLabel.TextColor3 = color
            nameLabel.Visible = visible
        end,
        setDistance = function(text, x, y, color, visible)
            distLabel.Text = text
            distLabel.Position = UDim2.fromOffset(math.floor(x - 60), math.floor(y))
            distLabel.TextColor3 = color
            distLabel.Visible = visible
        end,
        setTracer = function(from, to, color, visible)
            local dx, dy = to.X - from.X, to.Y - from.Y
            local len = math.sqrt(dx * dx + dy * dy)
            if len < 1 then
                tracer.Visible = false
                return
            end
            tracer.Position = UDim2.fromOffset(math.floor((from.X + to.X) * 0.5), math.floor((from.Y + to.Y) * 0.5))
            tracer.Size = UDim2.fromOffset(math.floor(len), 2)
            tracer.Rotation = math.deg(math.atan2(dy, dx))
            tracer.BackgroundColor3 = color
            tracer.Visible = visible
        end,
        destroy = function()
            boxFrame:Destroy()
            healthBg:Destroy()
            healthFill:Destroy()
            nameLabel:Destroy()
            distLabel:Destroy()
            tracer:Destroy()
        end,
    }
end

local rendererKind = nil
local function createRenderer()
    if rendererKind == "frame" then return createFrameRenderer() end
    if rendererKind == "drawing" then return createDrawingRenderer() end
    if Drawing and Drawing.new then
        local ok, r = pcall(createDrawingRenderer)
        if ok and r then
            rendererKind = "drawing"
            return r
        end
    end
    rendererKind = "frame"
    return createFrameRenderer()
end

-- Per-player render state ----------------------------------------------------------------------------------------------
local states = {}

local function hideAll(st)
    if not st then return end
    st.r.setBox(st.r.color, 0, 0, 0, 0, false)
    st.r.setHealth(st.r.color, 0, 0, 0, 0, 1, false)
    st.r.setName("", 0, 0, st.r.color, false)
    st.r.setDistance("", 0, 0, st.r.color, false)
    st.r.setTracer(Vector2.new(), Vector2.new(), st.r.color, false)
end

local function destroyState(plr)
    local st = states[plr]
    if st then
        pcall(st.r.destroy)
        states[plr] = nil
    end
end

Players.PlayerRemoving:Connect(destroyState)

local function healthColor(frac)
    -- red at 0 -> green at 1
    return Color3.fromRGB(math.floor(255 * (1 - frac)), math.floor(200 * frac) + 55, 60)
end

local function render()
    local cam = Workspace.CurrentCamera
    if not cam then return end

    if not Cfg.Enabled or Library.Unloaded then
        for _, st in pairs(states) do hideAll(st) end
        return
    end

    local vp = cam.ViewportSize
    local camPos = cam.CFrame.Position
    local seen = {}

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local char = plr.Character
            local hidden = false

            if char and Cfg.TeamCheck and plr.Team ~= nil and plr.Team == LocalPlayer.Team then
                hidden = true
            end

            local hum, root, bbCF, bbSize, dist
            if not hidden and char then
                hum = char:FindFirstChildOfClass("Humanoid")
                root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
                if hum and root and hum.Health > 0 then
                    local ok, cf, size = pcall(char.GetBoundingBox, char)
                    if ok and cf and size then
                        bbCF, bbSize = cf, size
                        dist = (root.Position - camPos).Magnitude
                        if dist > Cfg.MaxDistance then
                            hidden = true
                        end
                    else
                        hidden = true
                    end
                else
                    hidden = true
                end
            else
                hidden = true
            end

            local st = states[plr]
            if hidden or not bbCF then
                if st then hideAll(st) end
            else
                local hx, hy, hz = bbSize.X * 0.5, bbSize.Y * 0.5, bbSize.Z * 0.5
                local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
                local behind = false
                for ix = -1, 1, 2 do
                    for iy = -1, 1, 2 do
                        for iz = -1, 1, 2 do
                            local world = (bbCF * CFrame.new(hx * ix, hy * iy, hz * iz)).Position
                            local rel = cam.CFrame:PointToObjectSpace(world)
                            if rel.Z >= 0 then
                                behind = true
                            else
                                local sp = cam:WorldToViewportPoint(world)
                                if sp.X < minX then minX = sp.X end
                                if sp.Y < minY then minY = sp.Y end
                                if sp.X > maxX then maxX = sp.X end
                                if sp.Y > maxY then maxY = sp.Y end
                            end
                        end
                    end
                end

                local w, h = maxX - minX, maxY - minY
                if behind or w <= 0 or h <= 0 or w > vp.X * 2 or h > vp.Y * 2 then
                    if st then hideAll(st) end
                else
                    if not st then
                        st = { r = createRenderer() }
                        states[plr] = st
                    end
                    seen[plr] = true

                    local frac = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
                    local color = Color3.fromRGB(255, 255, 255)
                    if Cfg.TeamColor and plr.Team and plr.Team.TeamColor then
                        color = plr.Team.TeamColor.Color
                    elseif Cfg.HealthColor then
                        color = healthColor(frac)
                    end
                    st.r.color = color

                    local r = st.r
                    if Cfg.Box then
                        r.setBox(color, minX, minY, w, h, true)
                    else
                        r.setBox(color, 0, 0, 0, 0, false)
                    end

                    if Cfg.Health then
                        local barW = 3
                        local barX = minX - 6
                        r.setHealth(healthColor(frac), barX, minY, barW, h, frac, true)
                    else
                        r.setHealth(color, 0, 0, 0, 0, 1, false)
                    end

                    if Cfg.Name then
                        r.setName(plr.DisplayName, minX + w * 0.5, minY - 18, color, true)
                    else
                        r.setName("", 0, 0, color, false)
                    end

                    if Cfg.Distance then
                        r.setDistance(string.format("%d studs", math.floor(dist + 0.5)), minX + w * 0.5, maxY + 3, color, true)
                    else
                        r.setDistance("", 0, 0, color, false)
                    end

                    if Cfg.Tracer then
                        r.setTracer(Vector2.new(vp.X * 0.5, vp.Y), Vector2.new(minX + w * 0.5, maxY), color, true)
                    else
                        r.setTracer(Vector2.new(), Vector2.new(), color, false)
                    end
                end
            end
        end
    end

    for plr, st in pairs(states) do
        if not seen[plr] then
            hideAll(st)
        end
    end
end

RunService.RenderStepped:Connect(render)

Library:OnUnload(function()
    for plr in pairs(states) do
        destroyState(plr)
    end
    if frameGui then
        pcall(function() frameGui:Destroy() end)
        frameGui = nil
    end
end)
