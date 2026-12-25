-- Festive ESP — Rayfield UI + Drawing ESP + Aimbot + Printer ESP + Chat History
-- RightShift: toggle menu | F3: chat history | Auto streamer hide on focus loss
-- ESP, Aimbot, Configs tabs

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TextChatService = game:GetService("TextChatService")
local HttpService = game:GetService("HttpService")
local lp = Players.LocalPlayer
local cam = workspace.CurrentCamera

if not (Drawing and Drawing.new) then
    warn("ESP: no Drawing API")
    return
end

local DEFAULTS = {
    Master = true, Boxes = true, Names = true, Health = true,
    Skeleton = true, Distance = true, Tracers = false,
    MaxDist = 2000, SkelDist = 2000,
    Color = Color3.fromRGB(255, 255, 255),
    Printers = true, PrinterKey = "printer", PrinterAmount = true,
    Aimbot = false, AimFOV = 120, AimSmooth = 1, AimPart = "Head",
    AimWall = false, AimShowFOV = true,
}
local C = {}
for k,v in pairs(DEFAULTS) do C[k] = v end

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

local objs, printers, conns = {}, {}, {}
local running = true
local autoHidden = false
local Rayfield, rayfieldGui, streamerToggle
local snowGui, chatGui, chatFrame, chatVisible = nil, nil, nil, false
local chatHistory, MAX_CHAT = {}, 300
local aimCircle
local bindName = "FestiveESP_Aim"
local resolveCooldown = 0

-- ================= HELPERS =================
local function dnew(class, props)
    local o = Drawing.new(class)
    if props then for k,v in pairs(props) do pcall(function() o[k]=v end) end end
    return o
end

local function hiddenNow()
    return autoHidden
end

-- ================= ESP =================
local function makeESP()
    return {
        shadow = dnew("Square", {Visible=false, Thickness=3, Filled=false, Color=Color3.new(0,0,0), Transparency=0.5}),
        box    = dnew("Square", {Visible=false, Thickness=1, Filled=false, Color=C.Color, Transparency=1}),
        name   = dnew("Text", {Visible=false, Size=13, Center=true, Outline=true, Color=C.Color, Transparency=1}),
        dist   = dnew("Text", {Visible=false, Size=12, Center=true, Outline=true, Color=C.Color, Transparency=1}),
        hpBack = dnew("Square", {Visible=false, Filled=true, Color=Color3.new(0,0,0), Transparency=0.6}),
        hpFill = dnew("Square", {Visible=false, Filled=true, Color=Color3.fromRGB(0,255,100), Transparency=1}),
        tracer = dnew("Line", {Visible=false, Thickness=1, Color=C.Color, Transparency=0.8}),
        bones  = {},
    }
end

local function destroyESP(o)
    for k,v in pairs(o) do
        if k == "bones" then
            for _,l in ipairs(v) do pcall(l.Remove, l) end
        else
            pcall(v.Remove, v)
        end
    end
end

local function hideESP(o)
    o.shadow.Visible=false; o.box.Visible=false; o.name.Visible=false
    o.dist.Visible=false; o.hpBack.Visible=false; o.hpFill.Visible=false
    o.tracer.Visible=false
    for _,l in ipairs(o.bones) do l.Visible=false end
end

local function getRigList(ch, hum)
    if hum.RigType == Enum.HumanoidRigType.R15 then return R15 end
    if hum.RigType == Enum.HumanoidRigType.R6 then return R6 end
    if ch:FindFirstChild("UpperTorso") then return R15 end
    if ch:FindFirstChild("Torso") then return R6 end
    return nil
end

local function drawPlayer(p)
    local o = objs[p]
    if not C.Master or not running or hiddenNow() then
        if o then hideESP(o) end
        return
    end
    local ch = p.Character
    if not ch or not ch.Parent then
        if o then hideESP(o) end
        return
    end
    local hum = ch:FindFirstChildOfClass("Humanoid")
    local root = ch:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health <= 0 then
        if o then hideESP(o) end
        return
    end
    local pos = root.Position
    local dist = (cam.CFrame.Position - pos).Magnitude
    if dist > C.MaxDist then
        if o then hideESP(o) end
        return
    end
    local sp = cam:WorldToViewportPoint(pos)
    if sp.Z <= 0 then
        if o then hideESP(o) end
        return
    end
    local vp = cam.ViewportSize
    if sp.X < -100 or sp.X > vp.X+100 or sp.Y < -100 or sp.Y > vp.Y+100 then
        if o then hideESP(o) end
        return
    end

    if not o then
        o = makeESP()
        objs[p] = o
    end

    local top = cam:WorldToViewportPoint(pos + Vector3.new(0, 2.7, 0))
    local bot = cam:WorldToViewportPoint(pos - Vector3.new(0, 3.1, 0))
    local h = math.abs(bot.Y - top.Y)
    if h < 1 then return hideESP(o) end
    local w = h * 0.55
    local x, y = sp.X - w/2, top.Y
    local col = C.Color

    o.shadow.Position = Vector2.new(x,y); o.shadow.Size = Vector2.new(w,h); o.shadow.Visible = C.Boxes
    o.box.Position = Vector2.new(x,y); o.box.Size = Vector2.new(w,h); o.box.Color = col; o.box.Visible = C.Boxes

    local dn = p.DisplayName ~= p.Name and (p.DisplayName .. " (@" .. p.Name .. ")") or p.Name
    o.name.Text = dn; o.name.Position = Vector2.new(sp.X, y-17); o.name.Color = col; o.name.Visible = C.Names

    o.dist.Text = math.floor(dist).."m"; o.dist.Position = Vector2.new(sp.X, y+h+2); o.dist.Color = col; o.dist.Visible = C.Distance

    local frac = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
    local fh = h * frac
    o.hpBack.Position = Vector2.new(x-7, y-1); o.hpBack.Size = Vector2.new(4, h+2); o.hpBack.Visible = C.Health
    o.hpFill.Position = Vector2.new(x-6, y+h-fh); o.hpFill.Size = Vector2.new(2, fh)
    o.hpFill.Color = Color3.fromHSV(frac*0.33, 0.85, 1); o.hpFill.Visible = C.Health

    o.tracer.From = Vector2.new(vp.X/2, vp.Y); o.tracer.To = Vector2.new(sp.X, y+h)
    o.tracer.Color = col; o.tracer.Visible = C.Tracers

    local list = getRigList(ch, hum)
    local drawSkel = C.Skeleton and dist <= C.SkelDist and list ~= nil
    local count = list and #list or 0

    if drawSkel then
        for i = 1, count do
            local line = o.bones[i]
            if not line then
                line = dnew("Line", {Visible=false, Thickness=1, Color=col, Transparency=1})
                o.bones[i] = line
            end
            local a = ch:FindFirstChild(list[i][1])
            local b = ch:FindFirstChild(list[i][2])
            if a and b then
                local pa, pb = cam:WorldToViewportPoint(a.Position), cam:WorldToViewportPoint(b.Position)
                if pa.Z > 0 and pb.Z > 0 then
                    line.From = Vector2.new(pa.X, pa.Y)
                    line.To = Vector2.new(pb.X, pb.Y)
                    line.Color = col
                    line.Visible = true
                else line.Visible = false end
            else line.Visible = false end
        end
        for i = count + 1, #o.bones do o.bones[i].Visible = false end
    elseif list == nil and C.Skeleton and dist <= C.SkelDist then
        local head = ch:FindFirstChild("Head")
        local line = o.bones[1]
        if head then
            if not line then
                line = dnew("Line", {Visible=false, Thickness=1, Color=col, Transparency=1})
                o.bones[1] = line
            end
            local pa, pb = cam:WorldToViewportPoint(head.Position), cam:WorldToViewportPoint(pos)
            if pa.Z > 0 and pb.Z > 0 then
                line.From = Vector2.new(pa.X, pa.Y); line.To = Vector2.new(pb.X, pb.Y)
                line.Color = col; line.Visible = true
            else line.Visible = false end
        end
        for i = 2, #o.bones do o.bones[i].Visible = false end
    else
        for _,l in ipairs(o.bones) do l.Visible = false end
    end
end

-- ================= PRINTER ESP =================
local function parseNumber(s)
    if type(s) == "number" then return s end
    if type(s) ~= "string" then return nil end
    local clean = s:gsub("[%$,%s]", "")
    local num, suffix = clean:match("([%d%.]+)([KkMmBb]?)")
    if not num then return nil end
    local n = tonumber(num)
    if not n then return nil end
    if suffix == "K" or suffix == "k" then n = n * 1e3
    elseif suffix == "M" or suffix == "m" then n = n * 1e6
    elseif suffix == "B" or suffix == "b" then n = n * 1e9 end
    return n
end

local NEG_KEYS = {"max","capacity","limit","rate","speed","multiplier","interval","cooldown","level","upgrade","tier","cost","price","min","goal","target","time","duration","delay","cap","maximum","storage","completion"}
local POS_STRONG = {"amount","money","cash","stored","balance","current","pending","printed","earned","collected","bank","profit","income","value","total","revenue","funds","credits","coins","dollars","wealth"}
local POS_WEAK = {"count","num","int"}
local PRIORITY = {"money","cash","stored","current","amount","balance","bank","value","total","revenue","funds","credits","coins","dollars","profit","income","earned","collected","pending","printed"}

local function scoreName(name, txt)
    local s = string.lower((name or "") .. " " .. (txt or ""))
    for _, k in ipairs(NEG_KEYS) do if string.find(s, k, 1, true) then return -10 end end
    for _, k in ipairs(POS_STRONG) do if string.find(s, k, 1, true) then return 10 end end
    for _, k in ipairs(POS_WEAK) do if string.find(s, k, 1, true) then return 3 end end
    return 0
end
local function priorityScore(name)
    local s = string.lower(name or "")
    for i,k in ipairs(PRIORITY) do if string.find(s, k, 1, true) then return (#PRIORITY-i+1)*1000 end end
    return 0
end
local function looksLikeMoney(txt)
    if not txt then return false end
    local lower = string.lower(txt)
    if string.find(lower, "$", 1, true) then return true end
    local n = parseNumber(txt)
    if not n then return false end
    local stripped = lower:gsub("[%d,%.%s]", ""):gsub("[kmb]", "")
    return #stripped == 0 and n >= 50
end

local function resolveAmountSource(inst)
    local bestGui, bestGuiScore, bestGuiVal = nil, -math.huge, nil
    local bestOther, bestOtherScore, bestOtherVal = nil, -math.huge, nil
    local function consider(src, n, name, txt, isGui)
        if n == nil or n < 0 then return end
        local sc = scoreName(name, txt) + priorityScore(name)
        if txt then
            local lt = string.lower(txt)
            if string.find(lt, "$", 1, true) then sc = sc + 10 end
            if string.find(lt, "/s", 1, true) or string.find(lt, "per ", 1, true) or string.find(lt, "rate", 1, true) then sc = sc - 20 end
        end
        if isGui then
            if looksLikeMoney(txt) then sc = sc + 15 else return end
            if sc > bestGuiScore or (sc == bestGuiScore and (bestGuiVal == nil or n > bestGuiVal)) then
                bestGui, bestGuiScore, bestGuiVal = src, sc, n
            end
        else
            if sc > bestOtherScore or (sc == bestOtherScore and (bestOtherVal == nil or n > bestOtherVal)) then
                bestOther, bestOtherScore, bestOtherVal = src, sc, n
            end
        end
    end
    local function checkAttrs(obj)
        if not obj or not obj.GetAttributes then return end
        local ok, attrs = pcall(function() return obj:GetAttributes() end)
        if ok and attrs then
            for k,val in pairs(attrs) do
                local n = parseNumber(val)
                if n then consider({kind="attr",obj=obj,key=k}, n, k, tostring(val), false) end
            end
        end
    end
    checkAttrs(inst)
    for _, v in ipairs(inst:GetDescendants()) do
        local class = v.ClassName
        if class == "TextLabel" and v.Text then
            local anc = v.Parent
            while anc and anc ~= inst do
                if anc:IsA("SurfaceGui") or anc:IsA("BillboardGui") then
                    local n = parseNumber(v.Text)
                    if n then consider({kind="gui",obj=v}, n, v.Name or "", v.Text, true) end
                    break
                end
                anc = anc.Parent
            end
        elseif class == "NumberValue" or class == "IntValue" or class == "StringValue" then
            local n = parseNumber(v.Value)
            if n then consider({kind="value",obj=v}, n, v.Name or "", tostring(v.Value), false) end
        end
        checkAttrs(v)
    end
    if (bestGui == nil or bestGuiScore < 10) and (bestOther == nil or bestOtherScore < 10) then
        local pg = lp and lp:FindFirstChild("PlayerGui")
        if pg then
            for _, gui in ipairs(pg:GetDescendants()) do
                if gui:IsA("BillboardGui") and gui.Adornee and gui.Adornee:IsDescendantOf(inst) then
                    for _, l in ipairs(gui:GetDescendants()) do
                        if l:IsA("TextLabel") and l.Text then
                            local n = parseNumber(l.Text)
                            if n then consider({kind="gui",obj=l}, n, l.Name or "", l.Text, true) end
                        end
                    end
                end
            end
        end
    end
    if (bestGui == nil or bestGuiScore < 10) and (bestOther == nil or bestOtherScore < 10) and inst.Parent and inst.Parent ~= workspace then
        local inn = string.lower(inst.Name)
        for _, v in ipairs(inst.Parent:GetChildren()) do
            if v ~= inst and (v:IsA("NumberValue") or v:IsA("IntValue") or v:IsA("StringValue")) then
                if string.find(string.lower(v.Name), inn, 1, true) then
                    local n = parseNumber(v.Value)
                    if n then consider({kind="value",obj=v}, n, v.Name or "", tostring(v.Value), false) end
                end
            end
        end
    end
    if bestGui and bestGuiScore >= 10 then return bestGui end
    if bestOther and bestOtherScore >= 10 then return bestOther end
    return nil
end

local function readAmount(src)
    if not src or src == false then return nil end
    if src.kind == "value" then
        if not src.obj or not src.obj.Parent then return nil end
        return parseNumber(src.obj.Value)
    elseif src.kind == "attr" then
        if not src.obj or not src.obj.Parent then return nil end
        local ok, v = pcall(function() return src.obj:GetAttribute(src.key) end)
        if ok then return parseNumber(v) end
    elseif src.kind == "gui" then
        if not src.obj or not src.obj.Parent then return nil end
        return parseNumber(src.obj.Text)
    end
    return nil
end

local function pMatch(v)
    if not (v:IsA("Model") or v:IsA("BasePart")) then return false end
    if v:IsA("Model") and Players:GetPlayerFromCharacter(v) then return false end
    local key = string.lower(C.PrinterKey)
    if string.find(string.lower(v.Name), key, 1, true) then return true end
    if v:IsA("Model") then
        for _, c in ipairs(v:GetChildren()) do
            if c:IsA("BasePart") and string.find(string.lower(c.Name), key, 1, true) then return true end
        end
    end
    return false
end

local function hasTrackedPrinterAncestor(v)
    local a = v.Parent
    while a and a ~= workspace do
        if printers[a] then return true end
        a = a.Parent
    end
    return false
end

local function makePrinter()
    return {
        shadow = dnew("Square", {Visible=false, Thickness=3, Filled=false, Color=Color3.new(0,0,0), Transparency=0.5}),
        box    = dnew("Square", {Visible=false, Thickness=1, Filled=false, Color=Color3.fromRGB(46,230,110), Transparency=1}),
        name   = dnew("Text", {Visible=false, Size=13, Center=true, Outline=true, Color=Color3.fromRGB(46,230,110), Transparency=1}),
        amount = dnew("Text", {Visible=false, Size=20, Center=true, Outline=true, Color=Color3.fromRGB(46,230,110), Transparency=1}),
        dist   = dnew("Text", {Visible=false, Size=12, Center=true, Outline=true, Color=Color3.fromRGB(46,230,110), Transparency=1}),
        amountSrc = nil, cachedSize = nil, cachedPivot = nil,
    }
end

local function destroyPrinter(o)
    for k,v in pairs(o) do
        if k ~= "amountSrc" and k ~= "cachedSize" and k ~= "cachedPivot" then pcall(v.Remove, v) end
    end
end

local function hidePrinter(o)
    o.shadow.Visible=false; o.box.Visible=false; o.name.Visible=false
    o.amount.Visible=false; o.dist.Visible=false
end

local function quickPos(inst)
    if inst:IsA("Model") then
        local pp = inst.PrimaryPart
        if pp then return pp.Position end
        local ok, p = pcall(function() return inst:GetPivot().Position end)
        return ok and p or nil
    elseif inst:IsA("BasePart") then
        return inst.Position
    end
    return nil
end

local function printerCFrameSize(inst, o)
    if inst:IsA("Model") then
        local pp = inst.PrimaryPart
        if pp and o.cachedSize then return pp.CFrame, o.cachedSize end
        local ok, c, s = pcall(inst.GetBoundingBox, inst)
        if ok and c and s then
            o.cachedSize = s; o.cachedPivot = pp
            if pp then return pp.CFrame, s end
            return c, s
        end
        return nil
    elseif inst:IsA("BasePart") then
        return inst.CFrame, inst.Size
    end
    return nil
end

local function trackPrinter(v)
    if printers[v] or not pMatch(v) then return end
    if hasTrackedPrinterAncestor(v) then return end
    for inst,o in pairs(printers) do
        if inst:IsDescendantOf(v) then destroyPrinter(o); printers[inst]=nil end
    end
    printers[v] = makePrinter()
end

local function stepPrinter(inst, o)
    if not (C.Master and C.Printers) or not running or hiddenNow() or not inst.Parent then
        return hidePrinter(o)
    end
    local qpos = quickPos(inst)
    if not qpos then return hidePrinter(o) end
    local dist = (cam.CFrame.Position - qpos).Magnitude
    if dist > C.MaxDist then return hidePrinter(o) end
    local cf, size = printerCFrameSize(inst, o)
    if not cf then return hidePrinter(o) end
    local center = cam:WorldToViewportPoint(cf.Position)
    if center.Z <= 0 then return hidePrinter(o) end
    local vp = cam.ViewportSize
    if center.X < -100 or center.X > vp.X+100 or center.Y < -100 or center.Y > vp.Y+100 then return hidePrinter(o) end

    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    local hx, hy, hz = size.X/2, size.Y/2, size.Z/2
    for _, sx in ipairs({-1,1}) do
        for _, sy in ipairs({-1,1}) do
            for _, sz in ipairs({-1,1}) do
                local p = cam:WorldToViewportPoint(cf:PointToWorldSpace(Vector3.new(hx*sx, hy*sy, hz*sz)))
                if p.Z > 0 then
                    if p.X < minX then minX = p.X end
                    if p.Y < minY then minY = p.Y end
                    if p.X > maxX then maxX = p.X end
                    if p.Y > maxY then maxY = p.Y end
                end
            end
        end
    end
    if minX == math.huge then return hidePrinter(o) end
    local w, h = maxX - minX, maxY - minY

    o.shadow.Position = Vector2.new(minX,minY); o.shadow.Size = Vector2.new(w,h); o.shadow.Visible = true
    o.box.Position = Vector2.new(minX,minY); o.box.Size = Vector2.new(w,h); o.box.Visible = true
    o.name.Text = string.upper(inst.Name); o.name.Position = Vector2.new(minX+w/2, minY-17); o.name.Visible = true

    local amt
    if C.PrinterAmount then
        if o.amountSrc == nil and os.clock() >= resolveCooldown then
            o.amountSrc = resolveAmountSource(inst) or false
            resolveCooldown = os.clock() + 0.1
        end
        if o.amountSrc and o.amountSrc ~= false then
            amt = readAmount(o.amountSrc)
            if amt == nil then o.amountSrc = nil end
        end
    end
    if amt then
        o.amount.Text = "$" .. string.format("%d", amt)
        o.amount.Position = Vector2.new(minX+w/2, minY-42)
        o.amount.Visible = true
    else
        o.amount.Visible = false
    end

    o.dist.Text = math.floor(dist).."m"; o.dist.Position = Vector2.new(minX+w/2, maxY+2); o.dist.Visible = true
end

task.spawn(function()
    while running do
        if C.Master and C.Printers and not hiddenNow() then
            local all = workspace:GetDescendants()
            for i = 1, #all, 800 do
                if not running then return end
                local stop = math.min(i+799, #all)
                for j = i, stop do
                    local v = all[j]
                    if not printers[v] and pMatch(v) and not hasTrackedPrinterAncestor(v) then
                        trackPrinter(v)
                    end
                end
                task.wait()
            end
            for inst,o in pairs(printers) do
                if not inst or not inst.Parent then destroyPrinter(o); printers[inst]=nil end
            end
        end
        task.wait(5)
    end
end)

-- ================= AIMBOT =================
local function aimPartPos(ch, hum)
    local which = C.AimPart
    if which == "Head" then
        local h = ch:FindFirstChild("Head")
        if h then return h.Position end
    elseif which == "Torso" then
        local t = ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Torso")
        if t then return t.Position end
    elseif which == "Root" then
        local r = ch:FindFirstChild("HumanoidRootPart")
        if r then return r.Position end
    end
    local h = ch:FindFirstChild("Head")
    if h then return h.Position end
    local r = ch:FindFirstChild("HumanoidRootPart")
    return r and r.Position or nil
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function aimVisible(ch, point)
    local origin = cam.CFrame.Position
    local ignore = {}
    if lp.Character then table.insert(ignore, lp.Character) end
    rayParams.FilterDescendantsInstances = ignore
    local res = workspace:Raycast(origin, point - origin, rayParams)
    if not res then return true end
    return res.Instance:IsDescendantOf(ch)
end

local function findAimTarget()
    local center = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
    local best, bestD = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp then
            local ch = p.Character
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                local pos = aimPartPos(ch, hum)
                if pos then
                    local sp = cam:WorldToViewportPoint(pos)
                    if sp.Z > 0 then
                        local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                        if d <= C.AimFOV then
                            if not C.AimWall or aimVisible(ch, pos) then
                                if d < bestD then best, bestD = pos, d end
                            end
                        end
                    end
                end
            end
        end
    end
    return best
end

aimCircle = dnew("Circle", {Visible=false, Thickness=1, NumSides=64, Filled=false, Color=Color3.fromRGB(255,80,80), Transparency=0.6, Radius=C.AimFOV})

RunService:BindToRenderStep(bindName, Enum.RenderPriority.Camera.Value + 1, function()
    cam = workspace.CurrentCamera
    if aimCircle then
        aimCircle.Position = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
        aimCircle.Radius = C.AimFOV
        aimCircle.Visible = C.Aimbot and C.AimShowFOV and not hiddenNow() and running
    end
    if not (C.Aimbot and running and not hiddenNow()) then return end
    if not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then return end
    local target = findAimTarget()
    if target then
        local goal = CFrame.new(cam.CFrame.Position, target)
        if C.AimSmooth <= 1 then
            cam.CFrame = goal
        else
            cam.CFrame = cam.CFrame:Lerp(goal, 1/C.AimSmooth)
        end
    end
end)

-- ================= SNOW OVERLAY =================
local snowFlakes = {}
local function ensureSnow()
    if snowGui then return end
    local parent = (gethui and gethui()) or lp:FindFirstChild("PlayerGui")
    if not parent then return end
    snowGui = Instance.new("ScreenGui")
    snowGui.Name = "FestiveSnow"
    snowGui.ResetOnSpawn = false
    snowGui.IgnoreGuiInset = true
    snowGui.DisplayOrder = 1
    snowGui.Parent = parent
    for i = 1, 45 do
        local f = Instance.new("Frame")
        local size = math.random(2, 5)
        f.Size = UDim2.fromOffset(size, size)
        f.BackgroundColor3 = Color3.fromRGB(255,255,255)
        f.BackgroundTransparency = 0.35 + math.random()*0.35
        f.BorderSizePixel = 0
        f.Position = UDim2.fromScale(math.random(), math.random())
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1,0); c.Parent = f
        f.Parent = snowGui
        snowFlakes[i] = {frame=f, x=math.random(), y=math.random(), speed=0.04+math.random()*0.08, drift=math.random()*0.02-0.01}
    end
end

local function updateSnow(dt)
    if not snowGui or hiddenNow() then return end
    for _, s in ipairs(snowFlakes) do
        s.y = s.y + s.speed * dt
        s.x = s.x + math.sin(os.clock()*1.2 + s.speed*10) * s.drift * dt
        if s.y > 1.05 then s.y = -0.05; s.x = math.random() end
        if s.x < -0.05 then s.x = 1.05 elseif s.x > 1.05 then s.x = -0.05 end
        s.frame.Position = UDim2.fromScale(s.x, s.y)
    end
end

-- ================= CHAT HISTORY =================
local function ensureChatGui()
    if chatGui then return true end
    local pg = lp:FindFirstChild("PlayerGui")
    if not pg then return false end
    chatGui = Instance.new("ScreenGui")
    chatGui.Name = "ChatHistoryViewer"
    chatGui.ResetOnSpawn = false
    chatGui.IgnoreGuiInset = true
    chatGui.DisplayOrder = 3
    chatGui.Parent = pg

    chatFrame = Instance.new("Frame")
    chatFrame.Size = UDim2.fromOffset(440, 330)
    chatFrame.Position = UDim2.new(0, 24, 0, 90)
    chatFrame.BackgroundColor3 = Color3.fromRGB(16, 28, 20)
    chatFrame.BorderSizePixel = 0
    chatFrame.Visible = false
    chatFrame.Active = true
    chatFrame.Draggable = true
    chatFrame.Parent = chatGui
    local sc = Instance.new("UIStroke"); sc.Color = Color3.fromRGB(200, 40, 45); sc.Thickness = 2; sc.Parent = chatFrame
    local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0,10); corner.Parent = chatFrame

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1,0,0,32); header.BackgroundColor3 = Color3.fromRGB(150,25,30)
    header.BorderSizePixel = 0; header.Parent = chatFrame
    local hc = Instance.new("UICorner"); hc.CornerRadius = UDim.new(0,10); hc.Parent = header

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1,-40,1,0); title.Position = UDim2.fromOffset(12,0)
    title.BackgroundTransparency = 1; title.Text = "🎄 CHAT HISTORY 🎄"
    title.TextColor3 = Color3.fromRGB(255,245,230); title.TextSize = 13
    title.Font = Enum.Font.GothamBold; title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.fromOffset(26,26); closeBtn.Position = UDim2.new(1,-30,0,3)
    closeBtn.BackgroundTransparency = 1; closeBtn.Text = "x"
    closeBtn.TextColor3 = Color3.fromRGB(255,220,200); closeBtn.TextSize = 16
    closeBtn.Parent = header
    closeBtn.MouseButton1Click:Connect(function() chatVisible = false; chatFrame.Visible = false end)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "ChatScroll"
    scroll.Size = UDim2.new(1,-16,1,-46); scroll.Position = UDim2.fromOffset(8,38)
    scroll.BackgroundTransparency = 1; scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4; scroll.ScrollBarImageColor3 = Color3.fromRGB(200,40,45)
    scroll.CanvasSize = UDim2.new(0,0,0,0); scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = chatFrame

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0,2); layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = scroll

    for i, m in ipairs(chatHistory) do
        local line = Instance.new("TextLabel")
        line.Size = UDim2.new(1,-4,0,18); line.BackgroundTransparency = 1
        line.Text = m.speaker .. ": " .. m.text
        line.TextColor3 = Color3.fromRGB(235,245,235); line.TextSize = 12
        line.Font = Enum.Font.Code; line.TextXAlignment = Enum.TextXAlignment.Left
        line.TextWrapped = true; line.LayoutOrder = i; line.Parent = scroll
    end
    return true
end

local function pushChat(speaker, text)
    table.insert(chatHistory, {speaker=speaker, text=text})
    if #chatHistory > MAX_CHAT then table.remove(chatHistory, 1) end
    if chatFrame and chatFrame.Parent then
        local scroll = chatFrame:FindFirstChild("ChatScroll")
        if scroll then
            local line = Instance.new("TextLabel")
            line.Size = UDim2.new(1,-4,0,18); line.BackgroundTransparency = 1
            line.Text = speaker .. ": " .. text
            line.TextColor3 = Color3.fromRGB(235,245,235); line.TextSize = 12
            line.Font = Enum.Font.Code; line.TextXAlignment = Enum.TextXAlignment.Left
            line.TextWrapped = true; line.LayoutOrder = #chatHistory; line.Parent = scroll
            if #chatHistory > MAX_CHAT then
                local first = scroll:FindFirstChildOfClass("TextLabel")
                if first then first:Destroy() end
            end
            scroll.CanvasPosition = Vector2.new(0, scroll.AbsoluteCanvasSize.Y)
        end
    end
end

local lastMsg, lastTime = "", 0
local function onChat(message)
    local speaker = message.TextSource and message.TextSource.Name or "?"
    local text = message.Text or ""
    if text == "" then return end
    local key = speaker .. "\0" .. text
    local now = os.clock()
    if key == lastMsg and now - lastTime < 0.05 then return end
    lastMsg, lastTime = key, now
    pushChat(speaker, text)
end
pcall(function()
    TextChatService.OnIncomingMessage = function(msg)
        onChat(msg)
        return nil
    end
end)
pcall(function()
    table.insert(conns, TextChatService.MessageReceived:Connect(onChat))
end)

-- ================= AUTO STREAMER HIDE =================
local function setUIEnabled(vis)
    if rayfieldGui and rayfieldGui.Parent then rayfieldGui.Enabled = vis end
    if chatGui and chatGui.Parent then chatGui.Enabled = vis end
    if snowGui and snowGui.Parent then snowGui.Enabled = vis end
end

local function applyAutoHide()
    if autoHidden then
        for _, o in pairs(objs) do hideESP(o) end
        for _, o in pairs(printers) do hidePrinter(o) end
        setUIEnabled(false)
    else
        setUIEnabled(true)
    end
end

table.insert(conns, UIS.WindowFocusReleased:Connect(function()
    autoHidden = true
    applyAutoHide()
end))
table.insert(conns, UIS.WindowFocused:Connect(function()
    autoHidden = false
    applyAutoHide()
end))

-- ================= HOTKEYS =================
table.insert(conns, UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        if autoHidden then return end
        if rayfieldGui and rayfieldGui.Parent then
            rayfieldGui.Enabled = not rayfieldGui.Enabled
        end
    elseif input.KeyCode == Enum.KeyCode.F3 then
        if autoHidden then return end
        if ensureChatGui() then
            chatVisible = not chatVisible
            chatFrame.Visible = chatVisible
        end
    end
end))

-- ================= RENDER =================
local lastDt = os.clock()
table.insert(conns, RunService.RenderStepped:Connect(function()
    local now = os.clock()
    local dt = now - lastDt
    lastDt = now
    cam = workspace.CurrentCamera
    if not running or autoHidden then return end
    updateSnow(dt)
    if not C.Master then
        for _, o in pairs(objs) do hideESP(o) end
        for _, o in pairs(printers) do hidePrinter(o) end
        return
    end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp then drawPlayer(p) end
    end
    for inst, o in pairs(printers) do stepPrinter(inst, o) end
end))

table.insert(conns, Players.PlayerRemoving:Connect(function(p)
    if objs[p] then destroyESP(objs[p]); objs[p] = nil end
end))

-- ================= CONFIG =================
local CFG_FILE = "festive_esp_config.json"
local function configToTable()
    local t = {}
    for k,v in pairs(C) do
        if type(v) == "Color3" then t[k] = {v.R, v.G, v.B}
        else t[k] = v end
    end
    return t
end
local function saveConfig()
    local ok, err = pcall(function()
        writefile(CFG_FILE, HttpService:JSONEncode(configToTable()))
    end)
    if Rayfield then
        Rayfield:Notify({Title="🎄 Config", Content=ok and "Saved" or ("Save failed: "..tostring(err)), Duration=4})
    end
end
local function loadConfig()
    local ok, err = pcall(function()
        if not (isfile and isfile(CFG_FILE)) then error("No config file") end
        local data = HttpService:JSONDecode(readfile(CFG_FILE))
        for k,v in pairs(data) do
            if DEFAULTS[k] ~= nil then
                if k == "Color" and type(v) == "table" then
                    C[k] = Color3.new(v[1], v[2], v[3])
                elseif type(C[k]) == type(v) then
                    C[k] = v
                end
            end
        end
    end)
    if Rayfield then
        Rayfield:Notify({Title="🎄 Config", Content=ok and "Loaded" or ("Load failed: "..tostring(err)), Duration=4})
    end
end
local function resetConfig()
    for k,v in pairs(DEFAULTS) do
        if type(v) == "Color3" then C[k] = v else C[k] = v end
    end
    if Rayfield then Rayfield:Notify({Title="🎄 Config", Content="Defaults restored", Duration=4}) end
end

-- ================= UNLOAD =================
local function doUnload()
    if not running then return end
    running = false
    pcall(function() RunService:UnbindFromRenderStep(bindName) end)
    for _, c in ipairs(conns) do pcall(c.Disconnect, c) end
    for _, o in pairs(objs) do destroyESP(o) end
    objs = {}
    for _, o in pairs(printers) do destroyPrinter(o) end
    printers = {}
    if aimCircle then pcall(aimCircle.Remove, aimCircle); aimCircle = nil end
    if chatGui then pcall(chatGui.Destroy, chatGui); chatGui = nil; chatFrame = nil end
    if snowGui then pcall(snowGui.Destroy, snowGui); snowGui = nil end
    if Rayfield then pcall(function() Rayfield:Destroy() end) end
    if rayfieldGui then pcall(rayfieldGui.Destroy, rayfieldGui); rayfieldGui = nil end
    if getgenv then getgenv().__espUnload = nil end
end
if getgenv then getgenv().__espUnload = doUnload end

-- ================= RAYFIELD BUILD =================
local function snapshotGuis()
    local set = {}
    for _, par in ipairs({game:GetService("CoreGui"), gethui and gethui() or nil, lp:FindFirstChild("PlayerGui")}) do
        if par then
            for _, ch in ipairs(par:GetChildren()) do
                if ch:IsA("ScreenGui") then set[ch] = true end
            end
        end
    end
    return set
end

task.spawn(function()
    ensureSnow()
    local before = snapshotGuis()
    local ok, rf = pcall(function()
        return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
    end)
    if not ok or not rf then warn("Rayfield failed to load"); return end
    Rayfield = rf

    local Window = Rayfield:CreateWindow({
        Name = "🎄 ESP 🎄",
        LoadingTitle = "🎄 Loading 🎄",
        LoadingSubtitle = "Festive build",
        ToggleUIKeybind = Enum.KeyCode.RightShift,
        ConfigurationSaving = {Enabled=false, FolderName="ESP", FileName="Config"},
        KeySystem = false,
    })
    task.wait()

    -- capture Rayfield GUI
    for _, par in ipairs({game:GetService("CoreGui"), gethui and gethui() or nil, lp:FindFirstChild("PlayerGui")}) do
        if par then
            for _, ch in ipairs(par:GetChildren()) do
                if ch:IsA("ScreenGui") and not before[ch] and ch ~= chatGui and ch ~= snowGui then
                    rayfieldGui = ch
                end
            end
        end
    end
    if not rayfieldGui then
        for _, par in ipairs({game:GetService("CoreGui"), gethui and gethui() or nil, lp:FindFirstChild("PlayerGui")}) do
            if par then
                for _, ch in ipairs(par:GetChildren()) do
                    if ch:IsA("ScreenGui") and string.lower(ch.Name):find("rayfield") then rayfieldGui = ch end
                end
            end
        end
    end

    local TabESP = Window:CreateTab("🎄 ESP", 4483362458)
    TabESP:CreateSection("Player ESP")
    TabESP:CreateToggle({Name="Enabled", CurrentValue=C.Master, Flag="Master", Callback=function(v) C.Master=v end})
    TabESP:CreateToggle({Name="Boxes", CurrentValue=C.Boxes, Flag="Boxes", Callback=function(v) C.Boxes=v end})
    TabESP:CreateToggle({Name="Display Names", CurrentValue=C.Names, Flag="Names", Callback=function(v) C.Names=v end})
    TabESP:CreateToggle({Name="Health Bar", CurrentValue=C.Health, Flag="Health", Callback=function(v) C.Health=v end})
    TabESP:CreateToggle({Name="Skeleton", CurrentValue=C.Skeleton, Flag="Skeleton", Callback=function(v) C.Skeleton=v end})
    TabESP:CreateToggle({Name="Distance", CurrentValue=C.Distance, Flag="Distance", Callback=function(v) C.Distance=v end})
    TabESP:CreateToggle({Name="Tracers", CurrentValue=C.Tracers, Flag="Tracers", Callback=function(v) C.Tracers=v end})
    task.wait()
    TabESP:CreateSlider({Name="Max Distance", Range={100,5000}, Increment=50, Suffix=" studs", CurrentValue=C.MaxDist, Flag="MaxDist", Callback=function(v) C.MaxDist=v end})
    TabESP:CreateSlider({Name="Skeleton Distance", Range={50,5000}, Increment=50, Suffix=" studs", CurrentValue=C.SkelDist, Flag="SkelDist", Callback=function(v) C.SkelDist=v end})
    TabESP:CreateColorPicker({Name="ESP Color", Color=C.Color, Flag="Color", Callback=function(c) C.Color=c end})
    task.wait()

    TabESP:CreateSection("Money Printers")
    TabESP:CreateToggle({Name="Money Printer ESP", CurrentValue=C.Printers, Flag="Printers", Callback=function(v) C.Printers=v end})
    TabESP:CreateToggle({Name="Show Amount", CurrentValue=C.PrinterAmount, Flag="PrinterAmount", Callback=function(v) C.PrinterAmount=v end})
    TabESP:CreateInput({Name="Printer Keyword", CurrentValue=C.PrinterKey, PlaceholderText="printer", Flag="PrinterKey", Callback=function(v) if v ~= "" then C.PrinterKey = string.lower(v) end end})
    task.wait()

    local TabAim = Window:CreateTab("🎯 Aimbot", 4483362458)
    TabAim:CreateSection("Aimbot")
    TabAim:CreateToggle({Name="Enabled (hold RMB)", CurrentValue=C.Aimbot, Flag="Aimbot", Callback=function(v) C.Aimbot=v end})
    TabAim:CreateToggle({Name="Wall Check", CurrentValue=C.AimWall, Flag="AimWall", Callback=function(v) C.AimWall=v end})
    TabAim:CreateToggle({Name="Show FOV Circle", CurrentValue=C.AimShowFOV, Flag="AimShowFOV", Callback=function(v) C.AimShowFOV=v end})
    TabAim:CreateSlider({Name="FOV", Range={20,400}, Increment=5, CurrentValue=C.AimFOV, Flag="AimFOV", Callback=function(v) C.AimFOV=v end})
    TabAim:CreateSlider({Name="Smoothness", Range={1,20}, Increment=1, CurrentValue=C.AimSmooth, Flag="AimSmooth", Callback=function(v) C.AimSmooth=v end})
    TabAim:CreateDropdown({Name="Aim Part", Options={"Head","Torso","Root"}, CurrentOption=C.AimPart, Flag="AimPart", Callback=function(v) C.AimPart=v end})
    task.wait()

    local TabCfg = Window:CreateTab("⚙️ Configs", 4483362458)
    TabCfg:CreateSection("Configuration")
    TabCfg:CreateButton({Name="Save Config", Callback=saveConfig})
    TabCfg:CreateButton({Name="Load Config", Callback=loadConfig})
    TabCfg:CreateButton({Name="Reset Defaults", Callback=resetConfig})
    TabCfg:CreateSection("Script")
    TabCfg:CreateButton({Name="Unload ESP", Callback=doUnload})
    TabCfg:CreateButton({Name="Reload Menu (RightShift)", Callback=function()
        if rayfieldGui then rayfieldGui.Enabled = true end
    end})

    applyAutoHide()
    Rayfield:Notify({Title="🎄 ESP 🎄", Content="RightShift: menu | F3: chat", Duration=5})
end)
