-- Austerity ESP — Rayfield UI + Drawing ESP
-- Host this file, then run:
-- loadstring(game:HttpGet("https://raw.githubusercontent.com/YOU/REPO/main/esp.lua"))()

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local lp = Players.LocalPlayer
local cam = workspace.CurrentCamera

local C = {
    Master = true,
    Boxes = true,
    Names = true,
    Health = true,
    Skeleton = true,
    Distance = true,
    Tracers = false,
    MaxDist = 2000,
    SkelDist = 400,
    ESPColor = Color3.fromRGB(255, 255, 255),
}

local hasDraw = Drawing ~= nil and Drawing.new ~= nil
if not hasDraw then
    Rayfield:Notify({Title="ESP", Content="No Drawing API in this executor", Duration=6})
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

local espObjs = {}
local conns = {}

local function new(class, props)
    local o = Drawing.new(class)
    for k,v in pairs(props) do o[k]=v end
    return o
end

local function makeESP()
    return {
        shadow = new("Square",{Visible=false,Thickness=3,Filled=false,Color=Color3.new(0,0,0),Transparency=0.5}),
        box    = new("Square",{Visible=false,Thickness=1,Filled=false,Color=C.ESPColor,Transparency=1}),
        name   = new("Text",{Visible=false,Size=13,Center=true,Outline=true,Color=C.ESPColor,Transparency=1}),
        dist   = new("Text",{Visible=false,Size=12,Center=true,Outline=true,Color=C.ESPColor,Transparency=1}),
        hpBack = new("Square",{Visible=false,Filled=true,Color=Color3.new(0,0,0),Transparency=0.6}),
        hpFill = new("Square",{Visible=false,Filled=true,Color=Color3.fromRGB(0,255,100),Transparency=1}),
        tracer = new("Line",{Visible=false,Thickness=1,Color=C.ESPColor,Transparency=0.8}),
        bones  = {},
        lastPos = nil,
        still   = 0,
    }
end

local function destroyESP(o)
    for k,v in pairs(o) do
        if k=="bones" then
            for _,l in ipairs(v) do pcall(function() l:Remove() end) end
        elseif k~="lastPos" and k~="still" then
            pcall(function() v:Remove() end)
        end
    end
end

local function hideESP(o)
    o.shadow.Visible=false
    o.box.Visible=false
    o.name.Visible=false
    o.dist.Visible=false
    o.hpBack.Visible=false
    o.hpFill.Visible=false
    o.tracer.Visible=false
    for _,l in ipairs(o.bones) do l.Visible=false end
end

local function stepESP(p, o)
    if not C.Master then return hideESP(o) end

    local ch = p.Character
    if not ch or not ch.Parent then return hideESP(o) end
    local hum = ch:FindFirstChildOfClass("Humanoid")
    local root = ch:FindFirstChild("HumanoidRootPart")
    if not hum or not hum.Parent or hum.Health <= 0 then return hideESP(o) end
    if not root or not root.Parent then return hideESP(o) end

    -- dismount / frozen-character watchdog
    local pos3 = root.Position
    if hum.Sit then
        o.lastPos = pos3
        o.still = 0
    elseif o.lastPos and (pos3 - o.lastPos).Magnitude < 0.1 then
        o.still = (o.still or 0) + 1
        if o.still > 30 then
            if root.AssemblyLinearVelocity.Magnitude > 1 or hum.MoveDirection.Magnitude > 0.1 then
                return hideESP(o)
            end
        end
    else
        o.lastPos = pos3
        o.still = 0
    end

    local dist = (cam.CFrame.Position - pos3).Magnitude
    if dist > C.MaxDist then return hideESP(o) end
    local sp = cam:WorldToViewportPoint(pos3)
    if sp.Z <= 0 then return hideESP(o) end

    local vp = cam.ViewportSize
    if sp.X < -100 or sp.X > vp.X+100 or sp.Y < -100 or sp.Y > vp.Y+100 then
        return hideESP(o)
    end

    local top = cam:WorldToViewportPoint(pos3 + Vector3.new(0,2.7,0))
    local bot = cam:WorldToViewportPoint(pos3 - Vector3.new(0,3.1,0))
    local h = math.abs(bot.Y - top.Y)
    local w = h * 0.55
    local x, y = sp.X - w/2, top.Y
    local col = C.ESPColor

    o.shadow.Position = Vector2.new(x,y)
    o.shadow.Size = Vector2.new(w,h)
    o.shadow.Visible = C.Boxes
    o.box.Position = Vector2.new(x,y)
    o.box.Size = Vector2.new(w,h)
    o.box.Color = col
    o.box.Visible = C.Boxes

    local dn = p.DisplayName
    if dn ~= p.Name then dn = dn .. " (@" .. p.Name .. ")" end
    o.name.Text = dn
    o.name.Position = Vector2.new(sp.X, y-17)
    o.name.Color = col
    o.name.Visible = C.Names

    o.dist.Text = math.floor(dist).."m"
    o.dist.Position = Vector2.new(sp.X, y+h+2)
    o.dist.Color = col
    o.dist.Visible = C.Distance

    local frac = math.clamp(hum.Health / math.max(hum.MaxHealth,1), 0, 1)
    local fh = h * frac
    o.hpBack.Position = Vector2.new(x-7, y-1)
    o.hpBack.Size = Vector2.new(4, h+2)
    o.hpBack.Visible = C.Health
    o.hpFill.Position = Vector2.new(x-6, y+h-fh)
    o.hpFill.Size = Vector2.new(2, fh)
    o.hpFill.Color = Color3.fromHSV(frac*0.33, 0.85, 1)
    o.hpFill.Visible = C.Health

    o.tracer.From = Vector2.new(vp.X/2, vp.Y)
    o.tracer.To = Vector2.new(sp.X, y+h)
    o.tracer.Color = col
    o.tracer.Visible = C.Tracers

    local list = ch:FindFirstChild("UpperTorso") and R15 or R6
    local drawSkel = C.Skeleton and dist <= C.SkelDist
    for i,pair in ipairs(list) do
        local line = o.bones[i]
        if not line then
            line = new("Line",{Visible=false,Thickness=1,Color=col,Transparency=1})
            o.bones[i] = line
        end
        line.Color = col
        local a = drawSkel and ch:FindFirstChild(pair[1])
        local b = drawSkel and ch:FindFirstChild(pair[2])
        if a and b then
            local pa = cam:WorldToViewportPoint(a.Position)
            local pb = cam:WorldToViewportPoint(b.Position)
            if pa.Z > 0 and pb.Z > 0 then
                line.From = Vector2.new(pa.X,pa.Y)
                line.To   = Vector2.new(pb.X,pb.Y)
                line.Visible = true
            else
                line.Visible = false
            end
        else
            line.Visible = false
        end
    end
    for i=#list+1,#o.bones do o.bones[i].Visible=false end
end

local function addPlayer(p)
    if p ~= lp and not espObjs[p] then
        espObjs[p] = makeESP()
        table.insert(conns, p.CharacterAdded:Connect(function()
            local o = espObjs[p]
            if o then o.lastPos=nil; o.still=0 end
        end))
    end
end

local function removePlayer(p)
    if espObjs[p] then
        destroyESP(espObjs[p])
        espObjs[p] = nil
    end
end

for _,p in ipairs(Players:GetPlayers()) do addPlayer(p) end
table.insert(conns, Players.PlayerAdded:Connect(addPlayer))
table.insert(conns, Players.PlayerRemoving:Connect(removePlayer))

table.insert(conns, RunService.RenderStepped:Connect(function()
    cam = workspace.CurrentCamera
    for p,o in pairs(espObjs) do stepESP(p,o) end
end))

-- ================= Rayfield UI =================
local Window = Rayfield:CreateWindow({
    Name = "Austerity ESP",
    LoadingTitle = "Loading ESP...",
    LoadingSubtitle = "Rayfield",
    ToggleUIKeybind = Enum.KeyCode.Insert,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "AusterityESP",
        FileName = "ESPConfig",
    },
    KeySystem = false,
})

local Tab = Window:CreateTab("ESP", 4483362458)

Tab:CreateSection("Player ESP")
Tab:CreateToggle({
    Name = "Master Enabled",
    CurrentValue = C.Master,
    Flag = "Master",
    Callback = function(v) C.Master = v end,
})
Tab:CreateToggle({
    Name = "Boxes",
    CurrentValue = C.Boxes,
    Flag = "Boxes",
    Callback = function(v) C.Boxes = v end,
})
Tab:CreateToggle({
    Name = "Display Names",
    CurrentValue = C.Names,
    Flag = "Names",
    Callback = function(v) C.Names = v end,
})
Tab:CreateToggle({
    Name = "Health Bar",
    CurrentValue = C.Health,
    Flag = "Health",
    Callback = function(v) C.Health = v end,
})
Tab:CreateToggle({
    Name = "Skeleton",
    CurrentValue = C.Skeleton,
    Flag = "Skeleton",
    Callback = function(v) C.Skeleton = v end,
})
Tab:CreateToggle({
    Name = "Distance",
    CurrentValue = C.Distance,
    Flag = "Distance",
    Callback = function(v) C.Distance = v end,
})
Tab:CreateToggle({
    Name = "Tracers",
    CurrentValue = C.Tracers,
    Flag = "Tracers",
    Callback = function(v) C.Tracers = v end,
})

Tab:CreateSection("Ranges")
Tab:CreateSlider({
    Name = "Max Distance",
    Range = {100, 5000},
    Increment = 50,
    Suffix = " studs",
    CurrentValue = C.MaxDist,
    Flag = "MaxDist",
    Callback = function(v) C.MaxDist = v end,
})
Tab:CreateSlider({
    Name = "Skeleton Distance",
    Range = {50, 1000},
    Increment = 25,
    Suffix = " studs",
    CurrentValue = C.SkelDist,
    Flag = "SkelDist",
    Callback = function(v) C.SkelDist = v end,
})

Tab:CreateSection("Colors")
Tab:CreateColorPicker({
    Name = "ESP Color",
    Color = C.ESPColor,
    Flag = "ESPColor",
    Callback = function(color) C.ESPColor = color end,
})

Tab:CreateSection("Utility")
Tab:CreateButton({
    Name = "Unload ESP",
    Callback = function()
        for _,c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        for p,o in pairs(espObjs) do destroyESP(o); espObjs[p]=nil end
        pcall(function() Rayfield:Destroy() end)
    end,
})

Rayfield:LoadConfiguration()
Rayfield:Notify({Title="ESP Loaded", Content="Insert toggles the menu", Duration=5})
