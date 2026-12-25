-- ESP + Chat History Viewer — Rayfield UI + Drawing ESP
-- Insert: toggle Rayfield UI
-- F2: streamer mode (hides ESP, Rayfield UI, and chat viewer)
-- F3: toggle chat history window

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TextChatService = game:GetService("TextChatService")
local lp = Players.LocalPlayer
local cam = workspace.CurrentCamera

local C = {
    Master = true, Boxes = true, Names = true,
    Health = true, Skeleton = true, Distance = true,
    Tracers = false, MaxDist = 2000, SkelDist = 2000,
    Color = Color3.fromRGB(255, 255, 255),
    StreamerMode = false,
    AutoHideOnFocusLoss = true,
}

if not (Drawing and Drawing.new) then
    Rayfield:Notify({Title="ESP", Content="No Drawing API", Duration=5})
    return
end

local R15 = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
}
local R6 = {
    {"Head","Torso"},{"Torso","Left Arm"},{"Torso","Right Arm"},
    {"Torso","Left Leg"},{"Torso","Right Leg"},
}

local objs, conns = {}, {}
local running = true
local autoHidden = false
local chatGui = nil
local chatFrame = nil
local chatVisible = false
local chatConns = {}

local function new(class, props)
    local o = Drawing.new(class)
    for k,v in pairs(props) do
        pcall(function() o[k] = v end)
    end
    return o
end

local function make()
    local o = {
        shadow = new("Square",{Visible=false,Thickness=3,Filled=false,Color=Color3.new(0,0,0),Transparency=0.5}),
        box    = new("Square",{Visible=false,Thickness=1,Filled=false,Color=C.Color,Transparency=1}),
        name   = new("Text",{Visible=false,Size=13,Center=true,Outline=true,Color=C.Color,Transparency=1}),
        dist   = new("Text",{Visible=false,Size=12,Center=true,Outline=true,Color=C.Color,Transparency=1}),
        hpBack = new("Square",{Visible=false,Filled=true,Color=Color3.new(0,0,0),Transparency=0.6}),
        hpFill = new("Square",{Visible=false,Filled=true,Color=Color3.fromRGB(0,255,100),Transparency=1}),
        tracer = new("Line",{Visible=false,Thickness=1,Color=C.Color,Transparency=0.8}),
        bones  = {},
    }
    for i = 1, 14 do
        o.bones[i] = new("Line",{Visible=false,Thickness=1,Color=C.Color,Transparency=1})
    end
    return o
end

local function destroy(o)
    for k,v in pairs(o) do
        if k == "bones" then
            for _,l in ipairs(v) do pcall(function() l:Remove() end) end
        else
            pcall(function() v:Remove() end)
        end
    end
end

local function hide(o)
    o.shadow.Visible=false; o.box.Visible=false; o.name.Visible=false
    o.dist.Visible=false; o.hpBack.Visible=false; o.hpFill.Visible=false
    o.tracer.Visible=false
    for _,l in ipairs(o.bones) do l.Visible=false end
end

local function hideAllESP()
    for _, o in pairs(objs) do hide(o) end
end

local function effectiveHidden()
    return C.StreamerMode or autoHidden
end

local function step(p, o)
    if not C.Master then return hide(o) end
    local ch = p.Character
    if not ch or not ch.Parent then return hide(o) end
    local hum = ch:FindFirstChildOfClass("Humanoid")
    local root = ch:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health <= 0 then return hide(o) end

    local pos3 = root.Position
    local dist = (cam.CFrame.Position - pos3).Magnitude
    if dist > C.MaxDist then return hide(o) end
    local sp = cam:WorldToViewportPoint(pos3)
    if sp.Z <= 0 then return hide(o) end

    local vp = cam.ViewportSize
    if sp.X < -100 or sp.X > vp.X+100 or sp.Y < -100 or sp.Y > vp.Y+100 then
        return hide(o)
    end

    local top = cam:WorldToViewportPoint(pos3 + Vector3.new(0,2.7,0))
    local bot = cam:WorldToViewportPoint(pos3 - Vector3.new(0,3.1,0))
    local h = math.abs(bot.Y - top.Y)
    if h < 1 then return hide(o) end
    local w = h * 0.55
    local x, y = sp.X - w/2, top.Y

    o.shadow.Position = Vector2.new(x,y); o.shadow.Size = Vector2.new(w,h); o.shadow.Visible = C.Boxes
    o.box.Position = Vector2.new(x,y); o.box.Size = Vector2.new(w,h); o.box.Color = C.Color; o.box.Visible = C.Boxes

    local dn = p.DisplayName
    if dn ~= p.Name then dn = dn .. " (@" .. p.Name .. ")" end
    o.name.Text = dn; o.name.Position = Vector2.new(sp.X, y-17); o.name.Color = C.Color; o.name.Visible = C.Names

    o.dist.Text = math.floor(dist).."m"; o.dist.Position = Vector2.new(sp.X, y+h+2); o.dist.Color = C.Color; o.dist.Visible = C.Distance

    local frac = math.clamp(hum.Health / math.max(hum.MaxHealth,1), 0, 1)
    local fh = h * frac
    o.hpBack.Position = Vector2.new(x-7, y-1); o.hpBack.Size = Vector2.new(4, h+2); o.hpBack.Visible = C.Health
    o.hpFill.Position = Vector2.new(x-6, y+h-fh); o.hpFill.Size = Vector2.new(2, fh)
    o.hpFill.Color = Color3.fromHSV(frac*0.33, 0.85, 1); o.hpFill.Visible = C.Health

    o.tracer.From = Vector2.new(vp.X/2, vp.Y); o.tracer.To = Vector2.new(sp.X, y+h)
    o.tracer.Color = C.Color; o.tracer.Visible = C.Tracers

    local list
    if hum.RigType == Enum.HumanoidRigType.R15 then
        list = R15
    elseif hum.RigType == Enum.HumanoidRigType.R6 then
        list = R6
    else
        list = ch:FindFirstChild("UpperTorso") and R15 or (ch:FindFirstChild("Torso") and R6 or nil)
    end

    local drawSkel = C.Skeleton and dist <= C.SkelDist
    if list then
        local count = #list
        for i = 1, count do
            local line = o.bones[i]
            line.Color = C.Color
            if drawSkel then
                local a = ch:FindFirstChild(list[i][1])
                local b = ch:FindFirstChild(list[i][2])
                if a and b then
                    local pa = cam:WorldToViewportPoint(a.Position)
                    local pb = cam:WorldToViewportPoint(b.Position)
                    if pa.Z > 0 and pb.Z > 0 then
                        line.From = Vector2.new(pa.X, pa.Y)
                        line.To = Vector2.new(pb.X, pb.Y)
                        line.Visible = true
                    else
                        line.Visible = false
                    end
                else
                    line.Visible = false
                end
            else
                line.Visible = false
            end
        end
        for i = count + 1, #o.bones do o.bones[i].Visible = false end
    else
        local head = ch:FindFirstChild("Head")
        if drawSkel and head then
            local pa = cam:WorldToViewportPoint(head.Position)
            local pb = cam:WorldToViewportPoint(root.Position)
            if pa.Z > 0 and pb.Z > 0 then
                local line = o.bones[1]
                line.Color = C.Color
                line.From = Vector2.new(pa.X, pa.Y)
                line.To = Vector2.new(pb.X, pb.Y)
                line.Visible = true
            else
                o.bones[1].Visible = false
            end
        else
            o.bones[1].Visible = false
        end
        for i = 2, #o.bones do o.bones[i].Visible = false end
    end
end

local function add(p)
    if p ~= lp and not objs[p] then objs[p] = make() end
end
local function rem(p)
    if objs[p] then destroy(objs[p]); objs[p] = nil end
end

for _,p in ipairs(Players:GetPlayers()) do add(p) end
table.insert(conns, Players.PlayerAdded:Connect(add))
table.insert(conns, Players.PlayerRemoving:Connect(rem))

-- ================= Rayfield UI =================
local Window = Rayfield:CreateWindow({
    Name = "ESP",
    LoadingTitle = "Loading",
    LoadingSubtitle = "ESP",
    ToggleUIKeybind = Enum.KeyCode.Insert,
    ConfigurationSaving = {Enabled = true, FolderName = "ESP", FileName = "Config"},
    KeySystem = false,
})
local Tab = Window:CreateTab("ESP", 4483362458)

local streamerToggle

Tab:CreateToggle({Name="Enabled", CurrentValue=C.Master, Flag="Master", Callback=function(v) C.Master=v end})
Tab:CreateToggle({Name="Boxes", CurrentValue=C.Boxes, Flag="Boxes", Callback=function(v) C.Boxes=v end})
Tab:CreateToggle({Name="Names", CurrentValue=C.Names, Flag="Names", Callback=function(v) C.Names=v end})
Tab:CreateToggle({Name="Health", CurrentValue=C.Health, Flag="Health", Callback=function(v) C.Health=v end})
Tab:CreateToggle({Name="Skeleton", CurrentValue=C.Skeleton, Flag="Skeleton", Callback=function(v) C.Skeleton=v end})
Tab:CreateToggle({Name="Distance", CurrentValue=C.Distance, Flag="Distance", Callback=function(v) C.Distance=v end})
Tab:CreateToggle({Name="Tracers", CurrentValue=C.Tracers, Flag="Tracers", Callback=function(v) C.Tracers=v end})

Tab:CreateSlider({Name="Max Distance", Range={100,5000}, Increment=50, Suffix=" studs", CurrentValue=C.MaxDist, Flag="MaxDist", Callback=function(v) C.MaxDist=v end})
Tab:CreateSlider({Name="Skeleton Distance", Range={50,5000}, Increment=50, Suffix=" studs", CurrentValue=C.SkelDist, Flag="SkelDist", Callback=function(v) C.SkelDist=v end})

Tab:CreateColorPicker({Name="ESP Color", Color=C.Color, Flag="Color", Callback=function(c) C.Color=c end})

Tab:CreateSection("Streamer Mode")
streamerToggle = Tab:CreateToggle({
    Name = "Streamer Mode (F2)",
    CurrentValue = C.StreamerMode,
    Flag = "StreamerMode",
    Callback = function(v)
        C.StreamerMode = v
        applyStreamerState()
    end,
})
Tab:CreateToggle({
    Name = "Auto Hide on Focus Loss",
    CurrentValue = C.AutoHideOnFocusLoss,
    Flag = "AutoHide",
    Callback = function(v) C.AutoHideOnFocusLoss = v end,
})

Tab:CreateSection("Utility")
Tab:CreateButton({
    Name = "Unload ESP",
    Callback = function()
        if getgenv and getgenv().__espUnload then
            getgenv().__espUnload()
        end
    end,
})

-- ================= Streamer Mode Internals =================
local rayfieldGuisCache = nil

local function findRayfieldGuis()
    local results = {}
    local function scan(parent)
        if not parent then return end
        for _, v in ipairs(parent:GetChildren()) do
            if v:IsA("ScreenGui") then
                local isRF = string.lower(v.Name):find("rayfield") ~= nil
                if not isRF then
                    local ok, desc = pcall(function() return v:GetDescendants() end)
                    if ok then
                        for _, d in ipairs(desc) do
                            if d:IsA("TextLabel") and d.Text and (d.Text == "Rayfield" or d.Text == "ESP") then
                                isRF = true
                                break
                            end
                        end
                    end
                end
                if isRF then table.insert(results, v) end
            end
        end
    end
    scan(game:GetService("CoreGui"))
    if gethui then pcall(function() scan(gethui()) end) end
    if lp:FindFirstChild("PlayerGui") then scan(lp.PlayerGui) end
    return results
end

local function getRayfieldGuis()
    if not rayfieldGuisCache then
        rayfieldGuisCache = findRayfieldGuis()
    end
    return rayfieldGuisCache
end

local function setRayfieldUIEnabled(enabled)
    local guis = getRayfieldGuis()
    if #guis == 0 then
        rayfieldGuisCache = findRayfieldGuis()
        guis = rayfieldGuisCache
    end
    for _, gui in ipairs(guis) do
        if gui and gui.Parent then
            gui.Enabled = enabled
        end
    end
end

local function applyStreamerState()
    local hidden = effectiveHidden()
    if hidden then
        hideAllESP()
        setRayfieldUIEnabled(false)
        if chatGui then chatGui.Enabled = false end
    else
        setRayfieldUIEnabled(true)
        if chatGui then chatGui.Enabled = true end
    end
end

-- ================= Chat History Viewer =================
local function buildChatGui()
    chatGui = Instance.new("ScreenGui")
    chatGui.Name = "ChatHistoryViewer"
    chatGui.ResetOnSpawn = false
    chatGui.IgnoreGuiInset = true
    chatGui.Parent = lp:WaitForChild("PlayerGui")

    chatFrame = Instance.new("Frame")
    chatFrame.Size = UDim2.fromOffset(420, 320)
    chatFrame.Position = UDim2.new(0, 20, 0, 80)
    chatFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
    chatFrame.BorderSizePixel = 0
    chatFrame.Visible = false
    chatFrame.Active = true
    chatFrame.Draggable = true
    chatFrame.Parent = chatGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = chatFrame

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 30)
    header.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
    header.BorderSizePixel = 0
    header.Parent = chatFrame

    local hCorner = Instance.new("UICorner")
    hCorner.CornerRadius = UDim.new(0, 8)
    hCorner.Parent = header

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -40, 1, 0)
    title.Position = UDim2.fromOffset(10, 0)
    title.BackgroundTransparency = 1
    title.Text = "CHAT HISTORY"
    title.TextColor3 = Color3.fromRGB(240, 240, 244)
    title.TextSize = 13
    title.Font = Enum.Font.GothamBold
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.fromOffset(26, 26)
    closeBtn.Position = UDim2.new(1, -30, 0, 2)
    closeBtn.BackgroundTransparency = 1
    closeBtn.Text = "x"
    closeBtn.TextColor3 = Color3.fromRGB(180, 180, 190)
    closeBtn.TextSize = 16
    closeBtn.Font = Enum.Font.GothamMedium
    closeBtn.Parent = header
    closeBtn.MouseButton1Click:Connect(function()
        chatVisible = false
        chatFrame.Visible = false
    end)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "ChatScroll"
    scroll.Size = UDim2.new(1, -16, 1, -44)
    scroll.Position = UDim2.fromOffset(8, 36)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4
    scroll.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 90)
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = chatFrame

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 2)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = scroll
end

buildChatGui()

local MAX_CHAT = 300
local chatMessages = {}
local lastPush = {speaker = "", text = "", time = 0}

local function addChatLine(speaker, text)
    local scroll = chatFrame and chatFrame:FindFirstChild("ChatScroll")
    if not scroll then return end
    local line = Instance.new("TextLabel")
    line.Size = UDim2.new(1, -4, 0, 18)
    line.BackgroundTransparency = 1
    line.Text = speaker .. ": " .. text
    line.TextColor3 = Color3.fromRGB(220, 220, 230)
    line.TextSize = 12
    line.Font = Enum.Font.Code
    line.TextXAlignment = Enum.TextXAlignment.Left
    line.TextWrapped = true
    line.LayoutOrder = #chatMessages
    line.Parent = scroll
    scroll.CanvasPosition = Vector2.new(0, scroll.AbsoluteCanvasSize.Y)
end

local function pushChatMessage(speaker, text)
    local now = os.clock()
    if lastPush.speaker == speaker and lastPush.text == text and (now - lastPush.time) < 0.1 then
        return
    end
    lastPush = {speaker = speaker, text = text, time = now}
    table.insert(chatMessages, {speaker = speaker, text = text})
    if #chatMessages > MAX_CHAT then
        table.remove(chatMessages, 1)
        local scroll = chatFrame and chatFrame:FindFirstChild("ChatScroll")
        if scroll then
            local first = scroll:FindFirstChildOfClass("TextLabel")
            if first then first:Destroy() end
        end
    end
    addChatLine(speaker, text)
end

local function onChatMessage(message)
    local speaker = message.TextSource and message.TextSource.Name or "?"
    local text = message.Text or ""
    if text == "" then return end
    pushChatMessage(speaker, text)
end

pcall(function()
    TextChatService.OnIncomingMessage = function(message)
        onChatMessage(message)
        return nil
    end
end)

pcall(function()
    table.insert(chatConns, TextChatService.MessageReceived:Connect(onChatMessage))
end)

-- ================= Input =================
table.insert(conns, UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.F2 then
        C.StreamerMode = not C.StreamerMode
        if streamerToggle then pcall(function() streamerToggle:Set(C.StreamerMode) end) end
        applyStreamerState()
    elseif input.KeyCode == Enum.KeyCode.Insert and effectiveHidden() then
        task.defer(function()
            setRayfieldUIEnabled(false)
        end)
    elseif input.KeyCode == Enum.KeyCode.F3 and not effectiveHidden() then
        chatVisible = not chatVisible
        if chatFrame then chatFrame.Visible = chatVisible end
    end
end))

table.insert(conns, UIS.WindowFocusReleased:Connect(function()
    if C.AutoHideOnFocusLoss then
        autoHidden = true
        applyStreamerState()
    end
end))
table.insert(conns, UIS.WindowFocused:Connect(function()
    if autoHidden then
        autoHidden = false
        applyStreamerState()
    end
end))

-- ================= Render =================
table.insert(conns, RunService.RenderStepped:Connect(function()
    cam = workspace.CurrentCamera
    if not running then return end
    if effectiveHidden() then return end
    for p,o in pairs(objs) do step(p, o) end
end))

-- ================= Init & Unload =================
task.wait(0.1)
rayfieldGuisCache = findRayfieldGuis()
setRayfieldUIEnabled(not effectiveHidden())
Rayfield:LoadConfiguration()
Rayfield:Notify({Title="ESP", Content="Insert UI | F2 streamer | F3 chat", Duration=5})

local function doUnload()
    if not running then return end
    running = false
    for _,c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    for _,c in ipairs(chatConns) do pcall(function() c:Disconnect() end) end
    for p,o in pairs(objs) do destroy(o) end
    objs = {}
    if chatGui then pcall(function() chatGui:Destroy() end) end
    chatGui = nil
    chatFrame = nil
    pcall(function() Rayfield:Destroy() end)
    if getgenv then getgenv().__espUnload = nil end
end

if getgenv then getgenv().__espUnload = doUnload end
