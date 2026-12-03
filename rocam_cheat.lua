-- RO-CAM cheat // olliE
-- Delta / mobile friendly. Gui: draggable, animated, neverlose-style.
-- Features: ESP, silent aim (fov + team + wall), no recoil, no spread, no shake.
-- Marks are server-authoritative (TF_Marks is replicated only) - no client exploit ships.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")

local LP = Players.LocalPlayer

-- ---------------------------------------------------------------------------
-- config
-- ---------------------------------------------------------------------------
local Cfg = {
    silent = true,
    fov = 30,
    aimTeam = true,
    aimWall = true,
    aimPart = "Head",
    showFov = true,

    esp = true,
    espBox = true,
    espName = true,
    espHealth = true,
    espDist = true,
    espTeam = false,
    espMax = 600,

    noRecoil = true,
    noSpread = true,
    noShake = true,
}

local ACCENT = Color3.fromRGB(138, 92, 246)
local ACCENT2 = Color3.fromRGB(56, 189, 248)
local BG0 = Color3.fromRGB(10, 12, 18)
local BG1 = Color3.fromRGB(16, 19, 28)
local BG2 = Color3.fromRGB(24, 28, 40)
local TXT = Color3.fromRGB(226, 232, 240)
local MUTED = Color3.fromRGB(120, 130, 150)
local OFF = Color3.fromRGB(44, 48, 62)

local TEAMCOLOR = {
    Blue = Color3.fromRGB(86, 156, 255),
    Red = Color3.fromRGB(255, 84, 84),
    ["Blue Team"] = Color3.fromRGB(86, 156, 255),
    ["Red Team"] = Color3.fromRGB(255, 84, 84),
}

-- only real humanoid rig parts; excludes held weapons/tools that sit in the model
local BODY_PARTS = {
    Head = true, UpperTorso = true, LowerTorso = true, Torso = true, HumanoidRootPart = true,
    LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
    RightUpperArm = true, RightLowerArm = true, RightHand = true,
    LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
    RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
    ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true,
}

-- ---------------------------------------------------------------------------
-- helpers
-- ---------------------------------------------------------------------------
local function getHui()
    local ok, h = pcall(function() return gethui() end)
    if ok and h then return h end
    local ok2, h2 = pcall(function() return game:GetService("CoreGui") end)
    if ok2 and h2 then return h2 end
    return LP:WaitForChild("PlayerGui")
end
local HUI = getHui()
local ge = (getgenv and getgenv()) or _G

-- kill any previous injection so re-running never stacks GUIs / handlers
pcall(function()
    for _, m in ipairs(HUI:GetDescendants()) do
        if m:IsA("ScreenGui") and (m.Name == "RC_MENU" or m.Name == "RC_ESP" or m.Name == "RC_FOV") then
            m:Destroy()
        end
    end
end)

local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end
local function corner(o, r) mk("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o) end
local function stroke(o, c, t, tr)
    return mk("UIStroke", {
        Color = c or ACCENT, Thickness = t or 1, Transparency = tr or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, o)
end
local function pad(o, p)
    mk("UIPadding", {
        PaddingTop = UDim.new(0, p), PaddingBottom = UDim.new(0, p),
        PaddingLeft = UDim.new(0, p), PaddingRight = UDim.new(0, p),
    }, o)
end
local function list(o, p)
    mk("UIListLayout", {
        Padding = UDim.new(0, p or 6), SortOrder = Enum.SortOrder.LayoutOrder,
        HorizontalAlignment = Enum.HorizontalAlignment.Left,
    }, o)
end

local function makeScreen(name, order, ignoreInset)
    local g = Instance.new("ScreenGui")
    g.Name = name
    g.ResetOnSpawn = false
    g.IgnoreGuiInset = ignoreInset or false
    g.DisplayOrder = order or 10
    g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local ok = pcall(function() g.Parent = HUI end)
    if not ok then g.Parent = LP:WaitForChild("PlayerGui") end
    return g
end

-- ---------------------------------------------------------------------------
-- modules (weapon / aim / view)
-- ---------------------------------------------------------------------------
local function safeRequire(path)
    local ok, m = pcall(function()
        local node = RS
        for _, part in ipairs(path) do node = node:FindFirstChild(part) or node:WaitForChild(part, 5) end
        return require(node)
    end)
    if ok then return m end
    return nil
end

local Weapons = safeRequire({ "Shared", "Weapons" })
local Tuning = safeRequire({ "Shared", "Tuning" })

local Client = LP:FindFirstChild("PlayerScripts") and LP.PlayerScripts:FindFirstChild("Client")
local Lib = Client and Client:FindFirstChild("Lib")
local AimRay, View
if Lib then
    local okA, a = pcall(function() return require(Lib.AimRay) end)
    AimRay = okA and a or nil
    local okV, v = pcall(function() return require(Lib.View) end)
    View = okV and v or nil
end

-- ---------------------------------------------------------------------------
-- fire remote + silent aim hook
-- ---------------------------------------------------------------------------
local NetFolder = RS:WaitForChild("TacticalFpNet", 15)
local FireRemote = NetFolder and NetFolder:WaitForChild("Fire", 15)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function localTeam()
    local t = LP:GetAttribute("TF_Team")
    return type(t) == "string" and t or nil
end

local function humanoidOf(ch)
    return ch and ch:FindFirstChildOfClass("Humanoid")
end

local function targetPart(ch)
    if not ch then return nil end
    if Cfg.aimPart == "Head" then
        return ch:FindFirstChild("Head") or ch:FindFirstChild("HumanoidRootPart")
    end
    return ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("UpperTorso")
end

local function losClear(origin, part)
    if not Cfg.aimWall then return true end
    local ignore = { part.Parent }
    if LP.Character then table.insert(ignore, LP.Character) end
    if workspace.CurrentCamera then table.insert(ignore, workspace.CurrentCamera) end
    rayParams.FilterDescendantsInstances = ignore
    local hit = workspace:Raycast(origin, part.Position - origin, rayParams)
    if not hit then return true end
    return hit.Instance:IsDescendantOf(part.Parent)
end

local function pickTarget(origin, dir)
    local bestPart, bestAng, bestPl
    local limit = math.cos(math.rad(Cfg.fov))
    local eye = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    local myTeam = localTeam()
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and pl:GetAttribute("TF_InMatch") == true then
            local ch = pl.Character
            local hum = humanoidOf(ch)
            if hum and hum.Health > 0 then
                local teamOk = true
                if Cfg.aimTeam and myTeam and pl:GetAttribute("TF_Team") == myTeam then
                    teamOk = false
                end
                if teamOk then
                    local part = targetPart(ch)
                    if part then
                        local vec = part.Position - origin
                        local dist = vec.Magnitude
                        if dist > 0.5 and dist <= 500 then
                            local ang = dir:Dot(vec / dist)
                            if ang >= limit and (not bestAng or ang > bestAng) then
                                if losClear(origin, part) then
                                    bestAng, bestPart, bestPl = ang, part, pl
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return bestPl, bestPart
end

local RC = ge.RC_State
if not RC then RC = {}; ge.RC_State = RC end
RC.Cfg = Cfg
RC.pickTarget = pickTarget
RC.FireRemote = FireRemote

-- Primary silent aim: wrap AimRay.shot so the client's own shot ray snaps to
-- the target before it is sent. Revertable (module table), no namecall hook.
local aimWrapped = false
if AimRay and type(AimRay.shot) == "function" then
    aimWrapped = true
    if not RC.aimWrapped then
        RC.aimWrapped = true
        local origShot = AimRay.shot
        RC.origShot = origShot
        pcall(function()
            AimRay.shot = function(...)
                local o, d = origShot(...)
                local st = ge.RC_State
                if st and st.Cfg and st.Cfg.silent and typeof(o) == "Vector3" and typeof(d) == "Vector3" and d.Magnitude > 1e-3 then
                    local _, part = st.pickTarget(o, d.Unit)
                    if part then
                        local nd = part.Position - o
                        if nd.Magnitude > 0.5 then
                            return o, nd.Unit
                        end
                    end
                end
                return o, d
            end
        end)
    end
end

-- Fallback only: if AimRay is unreachable, intercept the Fire remote instead.
if FireRemote and not aimWrapped and not RC.hooked then
    RC.hooked = true
    local ok = pcall(function()
        RC.oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
            local st = ge.RC_State
            if st and st.oldNamecall then
                local method
                local okm, m = pcall(function() return getnamecallmethod() end)
                if okm then method = m end
                if method == "FireServer" and self == st.FireRemote and st.Cfg and st.Cfg.silent then
                    local args = table.pack(...)
                    local origin, dir = args[1], args[2]
                    if typeof(origin) == "Vector3" and typeof(dir) == "Vector3" and dir.Magnitude > 1e-3 then
                        local _, part = st.pickTarget(origin, dir.Unit)
                        if part then
                            local nd = part.Position - origin
                            if nd.Magnitude > 0.5 then
                                args[2] = nd.Unit
                                args[6] = part
                                if args.n < 6 then args.n = 6 end
                                return st.oldNamecall(self, table.unpack(args, 1, args.n))
                            end
                        end
                    end
                end
                return st.oldNamecall(self, ...)
            end
        end))
    end)
    if not ok then
        RC.hooked = false
        warn("[RC] namecall hook failed")
    end
end

-- ---------------------------------------------------------------------------
-- no recoil / no spread / no shake
-- ---------------------------------------------------------------------------
local RECOIL_KEYS = {
    Pitch = true, Yaw = true, Roll = true, Back = true, Up = true,
    CamPitch = true, CamYaw = true, CamRollGain = true, Gain = true,
    Climb = true, Drift = true,
}
local SHAKE_KEYS = {
    ShakeAdd = true, ShakeMax = true,
    ShakePitchDeg = true, ShakeYawDeg = true, ShakeRollDeg = true,
}
local RT_KEYS = { PitchDeg = true, YawDeg = true, RollDeg = true, BackCm = true, UpCm = true }
local GUN_SPREAD = { "HipSpread", "AdsSpread", "MoveSpread", "Bloom", "BloomMax", "BloomAds" }

local snap = setmetatable({}, { __mode = "k" })
local function snapshot(g)
    local o = snap[g]
    if o then return o end
    o = { recoil = {}, runtime = {}, gun = {} }
    local r = g.Recoil
    if type(r) == "table" then
        for k, v in pairs(r) do
            if type(v) == "number" then o.recoil[k] = v end
        end
        if type(r.Runtime) == "table" then
            for k, v in pairs(r.Runtime) do
                if type(v) == "number" then o.runtime[k] = v end
            end
        end
    end
    for _, k in ipairs(GUN_SPREAD) do
        if type(g[k]) == "number" then o.gun[k] = g[k] end
    end
    snap[g] = o
    return o
end

local function applyGunTable(g)
    if type(g) ~= "table" then return end
    local o = snapshot(g)
    local r = g.Recoil
    if type(r) == "table" then
        for k, v in pairs(o.recoil) do
            local z = (Cfg.noRecoil and RECOIL_KEYS[k]) or (Cfg.noShake and SHAKE_KEYS[k])
            r[k] = z and 0 or v
        end
        if type(r.Runtime) == "table" then
            for k, v in pairs(o.runtime) do
                r.Runtime[k] = (Cfg.noRecoil and RT_KEYS[k]) and 0 or v
            end
        end
    end
    for k, v in pairs(o.gun) do
        g[k] = Cfg.noSpread and 0 or v
    end
end

-- Wrap the Weapons accessors so EVERY gun the controller pulls is cleaned,
-- even when it isn't in Weapons.list yet. This is what makes it stick.
if Weapons then
    local function wrap(name)
        local orig = Weapons[name]
        if type(orig) == "function" then
            pcall(function()
                Weapons[name] = function(...)
                    local g = orig(...)
                    if Cfg.noRecoil or Cfg.noSpread or Cfg.noShake then
                        pcall(applyGunTable, g)
                    end
                    return g
                end
            end)
        end
    end
    wrap("get")
    wrap("effective")
    wrap("slot")
end

local tuningSnap
-- no-op the shared CameraShake module: kills the bodycam shot kick at its source
local function applyAntiShake()
    if not (Cfg.noShake or Cfg.noRecoil) then return end
    if ge.__rcShakeVer == 2 then return end
    ge.__rcShakeOrig = ge.__rcShakeOrig or {}
    pcall(function()
        local m = RS.Shared.Core:FindFirstChild("CameraShake")
        local CS = m and require(m)
        if type(CS) ~= "table" then return end
        for _, k in ipairs({ "start", "sample", "raw", "stop", "setScale" }) do
            if type(CS[k]) == "function" then
                ge.__rcShakeOrig[k] = ge.__rcShakeOrig[k] or CS[k]
                CS[k] = (k == "sample" or k == "raw") and function() return 0, 0, 0 end
                    or function() return nil end
            end
        end
    end)
    -- the actual shot shake: BodycamController does View.shakePitch = Comfort.shake(...) + Comfort.hit(...)
    pcall(function()
        local m = RS.Shared.Core:FindFirstChild("Comfort")
        local C = m and require(m)
        if type(C) ~= "table" then return end
        ge.__rcComfortOrig = ge.__rcComfortOrig or {}
        ge.__rcComfortOrig[C] = ge.__rcComfortOrig[C] or {}
        for _, k in ipairs({ "shake", "hit" }) do
            if type(C[k]) == "function" then
                ge.__rcComfortOrig[C][k] = ge.__rcComfortOrig[C][k] or C[k]
                C[k] = function() return 0 end
            end
        end
    end)
    pcall(function()
        local m = RS.Shared.Config:FindFirstChild("CameraShakeConfig")
        local cfg = m and require(m)
        local function z(t, d)
            d = d or 0
            if type(t) ~= "table" or d > 4 then return end
            for k, v in pairs(t) do
                if type(v) == "number" then t[k] = 0
                elseif type(v) == "table" then z(v, d + 1) end
            end
        end
        z(cfg)
    end)
    ge.__rcShakeVer = 2
end

local function applyMods()
    local list = Weapons and Weapons.list
    if type(list) == "table" then
        for _, g in ipairs(list) do
            applyGunTable(g)
        end
    end
    if Weapons and Weapons.get then
        pcall(function() applyGunTable(Weapons.get(Weapons.Default)) end)
    end

    local tf = RS:FindFirstChild("TF_Tuning")
    if not tf then
        tf = Instance.new("Folder")
        tf.Name = "TF_Tuning"
        tf.Parent = RS
    end
    if not tuningSnap then
        tuningSnap = {
            rg = tf:GetAttribute("Weapon.RecoilGain"),
            cs = tf:GetAttribute("Weapon.CamShakeScale"),
            aw = tf:GetAttribute("Weapon.AimWanderDeg"),
            js = tf:GetAttribute("Jump.AirSpreadDeg"),
            pc = tf:GetAttribute("Aim.PointCantSpreadScale"),
        }
    end
    tf:SetAttribute("Weapon.RecoilGain", Cfg.noRecoil and 0 or tuningSnap.rg)
    tf:SetAttribute("Weapon.CamShakeScale", Cfg.noShake and 0 or tuningSnap.cs)
    tf:SetAttribute("Weapon.AimWanderDeg", Cfg.noRecoil and 0 or tuningSnap.aw)
    tf:SetAttribute("Jump.AirSpreadDeg", Cfg.noSpread and 0 or tuningSnap.js)
    tf:SetAttribute("Aim.PointCantSpreadScale", Cfg.noSpread and 0 or tuningSnap.pc)
    -- CameraShake.Enabled is inverted in WeaponController: true suppresses the extra fire shake
    tf:SetAttribute("CameraShake.Enabled", true)
    tf:SetAttribute("CameraShake.FireGain", Cfg.noShake and 0 or 1)
    tf:SetAttribute("CameraShake.MinCameraShake", Cfg.noShake and 0 or 1)
    tf:SetAttribute("CameraShake.HitSpringScale", Cfg.noShake and 0 or 0.5)
    tf:SetAttribute("CameraShake.Master.ShakeScale", Cfg.noShake and 0 or 1)
    tf:SetAttribute("CameraShake.Master.BobScale", Cfg.noShake and 0 or 1)
    -- the real fix: force the bodycam's own comfort profile inert (noShake/hitShake/firePunch=0)
    if Cfg.noShake then
        tf:SetAttribute("Comfort.Mode", true)
        tf:SetAttribute("Comfort.ReducedMotion", true)
        tf:SetAttribute("Comfort.NoAimLag", true)
        tf:SetAttribute("Comfort.LevelHorizon", true)
        tf:SetAttribute("ComfortCfg.FirePunchScale", 0)
        tf:SetAttribute("ComfortCfg.ShotShakeScale", 0)
        tf:SetAttribute("ComfortCfg.HitShakeScale", 0)
        tf:SetAttribute("ComfortCfg.MantleCamScale", 0)
    end
end

applyAntiShake()
applyMods()
task.spawn(function()
    while task.wait(0.75) do
        pcall(applyAntiShake)
        pcall(applyMods)
    end
end)

-- belt-and-braces: scrub kernel/camera shake fields before the camera consumes them.
-- View.shake* is the bodycam shot kick; camKick*/recoil* are the weapon kick.
if View then
    local function scrubView()
        if Cfg.noRecoil then
            View.camKickPitch = 0; View.camKickYaw = 0; View.camKickRoll = 0
            View.recoilPitch = 0; View.recoilYaw = 0; View.recoilRoll = 0
            View.recoilBack = 0; View.recoilUp = 0
            View.recoilViewPitch = 0; View.recoilViewYaw = 0
        end
        if Cfg.noShake then
            View.shakePitch = 0; View.shakeYaw = 0; View.shakeRoll = 0
        end
    end
    pcall(function()
        RunService:BindToRenderStep("RC_NoShake", Enum.RenderPriority.Camera.Value - 1, scrubView)
    end)
    RunService.RenderStepped:Connect(scrubView)
end

-- ---------------------------------------------------------------------------
-- esp
-- ---------------------------------------------------------------------------
local ESP_MAX = 24
local espGui = makeScreen("RC_ESP", 20, false)
local espHolder = mk("Frame", {
    Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = espGui,
})

local pool = {}
local bgFolder
local function ensureBgFolder()
    local cam = workspace.CurrentCamera
    if not cam then return nil end
    if not bgFolder or bgFolder.Parent ~= cam then
        local f = Instance.new("Folder")
        f.Name = "RC_ESP_BG"
        f.Parent = cam
        bgFolder = f
        for _, e in ipairs(pool) do
            if e.bg then e.bg.Parent = f end
        end
    end
    return bgFolder
end

for i = 1, ESP_MAX do
    local bg = mk("BillboardGui", {
        Name = "RC_ESP_" .. i,
        AlwaysOnTop = true,
        LightInfluence = 0,
        ClipsDescendants = false,
        Enabled = false,
        Size = UDim2.fromScale(1, 2),
    })
    local box = mk("Frame", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
    }, bg)
    stroke(box, ACCENT, 1.4, 0)
    local healthBg = mk("Frame", {
        BackgroundColor3 = BG0, BackgroundTransparency = 0.25,
        BorderSizePixel = 0, Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(0.08, 0, 1, 0),
    }, box)
    local health = mk("Frame", {
        BackgroundColor3 = Color3.fromRGB(80, 220, 130),
        BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
    }, healthBg)
    local name = mk("TextLabel", {
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
        TextColor3 = TXT, TextStrokeTransparency = 0.4, TextScaled = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(1, 0, 0.18, 0),
    }, bg)
    mk("UITextSizeConstraint", { MaxTextSize = 22 }, name)
    local dist = mk("TextLabel", {
        BackgroundTransparency = 1, Font = Enum.Font.Gotham,
        TextColor3 = MUTED, TextStrokeTransparency = 0.5, TextScaled = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        Position = UDim2.new(0, 0, 0.82, 0), Size = UDim2.new(1, 0, 0.18, 0),
    }, bg)
    mk("UITextSizeConstraint", { MaxTextSize = 18 }, dist)
    pool[i] = { bg = bg, box = box, healthBg = healthBg, health = health, name = name, dist = dist }
end

local function teamColor(pl)
    local t = pl:GetAttribute("TF_Team")
    return TEAMCOLOR[t] or Color3.fromRGB(190, 190, 205)
end

local espConn = RunService.RenderStepped:Connect(function()
    local cam = workspace.CurrentCamera
    if not cam then return end
    ensureBgFolder()
    local idx = 0
    if Cfg.esp then
        local myTeam = localTeam()
        for _, pl in ipairs(Players:GetPlayers()) do
            if idx >= ESP_MAX then break end
            if pl ~= LP and pl:GetAttribute("TF_InMatch") == true then
                local ch = pl.Character
                local hum = humanoidOf(ch)
                local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
                if hum and hum.Health > 0 and hrp then
                    local skip = false
                    if Cfg.espTeam and myTeam and pl:GetAttribute("TF_Team") == myTeam then
                        skip = true
                    end
                    if not skip then
                        local minY, maxY = math.huge, -math.huge
                        for _, bp in ipairs(ch:GetChildren()) do
                            if bp:IsA("BasePart") and BODY_PARTS[bp.Name] then
                                local t = bp.Position.Y + bp.Size.Y * 0.5
                                local b = bp.Position.Y - bp.Size.Y * 0.5
                                if t > maxY then maxY = t end
                                if b < minY then minY = b end
                            end
                        end
                        if minY ~= math.huge then
                            local hrpPos = hrp.Position
                            local worldH = (maxY - minY) + 0.3
                            local centerY = (maxY + minY) * 0.5
                            local dist = (Vector3.new(hrpPos.X, centerY, hrpPos.Z) - cam.CFrame.Position).Magnitude
                            if dist <= Cfg.espMax then
                                idx = idx + 1
                                local e = pool[idx]
                                local col = teamColor(pl)
                                e.bg.Adornee = hrp
                                e.bg.StudsOffsetWorldSpace = Vector3.new(0, centerY - hrpPos.Y, 0)
                                e.bg.Size = UDim2.fromScale(worldH * 0.52, worldH)
                                e.bg.Enabled = true
                                local st = e.box:FindFirstChildOfClass("UIStroke")
                                if st then
                                    st.Color = col
                                    st.Enabled = Cfg.espBox
                                end
                                local hp = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
                                e.healthBg.Visible = Cfg.espHealth
                                e.health.Size = UDim2.fromScale(1, hp)
                                e.health.Position = UDim2.fromScale(0, 1 - hp)
                                e.health.BackgroundColor3 = Color3.fromRGB(255 * (1 - hp), 220 * hp, 70 * hp)
                                e.name.Visible = Cfg.espName
                                e.name.Text = pl.Name
                                e.name.TextColor3 = col
                                e.dist.Visible = Cfg.espDist
                                e.dist.Text = string.format("%dm", math.floor(dist + 0.5))
                            end
                        end
                    end
                end
            end
        end
    end
    for i = idx + 1, ESP_MAX do
        pool[i].bg.Enabled = false
    end
end)

-- ---------------------------------------------------------------------------
-- fov circle
-- ---------------------------------------------------------------------------
local fovGui = makeScreen("RC_FOV", 21, false)
local fov = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1,
    Visible = false, Parent = fovGui,
})
corner(fov, 9999)
stroke(fov, ACCENT, 1.2, 0.15)

local fovConn = RunService.RenderStepped:Connect(function()
    local cam = workspace.CurrentCamera
    if not cam then return end
    if not (Cfg.silent and Cfg.showFov) then
        fov.Visible = false
        return
    end
    local vp = cam.ViewportSize
    local radius
    local deg = math.clamp(Cfg.fov, 1, 89)
    radius = math.tan(math.rad(deg)) / math.tan(math.rad(cam.FieldOfView * 0.5)) * (vp.Y * 0.5)
    local cx, cy = vp.X * 0.5, vp.Y * 0.5
    if AimRay and View then
        local okd, dir = pcall(function() return AimRay.direction(false) end)
        local origin = View.muzzlePos or (View.camCF and View.camCF.Position)
        if okd and typeof(dir) == "Vector3" and origin then
            local pt, on = cam:WorldToViewportPoint(origin + dir * 100)
            if pt.Z > 0 and on then cx, cy = pt.X, pt.Y end
        end
    end
    local d = math.clamp(radius * 2, 12, math.min(vp.X, vp.Y) * 2)
    fov.Size = UDim2.fromOffset(d, d)
    fov.Position = UDim2.fromOffset(cx, cy)
    fov.Visible = true
end)

-- ---------------------------------------------------------------------------
-- gui
-- ---------------------------------------------------------------------------
local gui = makeScreen("RC_MENU", 50, false)

local function viewport()
    local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
    return vp
end

local V0 = viewport()
local PW = math.min(560, V0.X * 0.94)
local PH = math.min(382, V0.Y * 0.82)

local panel = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(PW, PH),
    BackgroundColor3 = BG0,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Parent = gui,
})
corner(panel, 12)
stroke(panel, ACCENT, 1, 0.35)
local panelScale = mk("UIScale", { Scale = 1 }, panel)

-- soft glow behind panel
local glow = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.new(1, 18, 1, 18), BackgroundColor3 = ACCENT,
    BackgroundTransparency = 0.9, BorderSizePixel = 0, ZIndex = 0, Parent = panel,
})
corner(glow, 14)

-- header
local header = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = BG1,
    BorderSizePixel = 0, Parent = panel, ZIndex = 3,
})
corner(header, 12)

local title = mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8),
    Size = UDim2.fromOffset(200, 20), Font = Enum.Font.GothamBold,
    Text = "RO-CAM", TextColor3 = TXT, TextSize = 16,
    TextXAlignment = Enum.TextXAlignment.Left, Parent = header, ZIndex = 3,
})
local sub = mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 26),
    Size = UDim2.fromOffset(240, 14), Font = Enum.Font.Gotham,
    Text = "private build // olliE", TextColor3 = MUTED, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, Parent = header, ZIndex = 3,
})

-- animated accent line under header
local line = mk("Frame", {
    Position = UDim2.new(0, 0, 0, 46), Size = UDim2.new(1, 0, 0, 2),
    BackgroundColor3 = ACCENT, BorderSizePixel = 0, Parent = panel, ZIndex = 3,
})
local lineGrad = mk("UIGradient", {
    Color = ColorSequence.new(ACCENT, ACCENT2),
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.5, 0.1),
        NumberSequenceKeypoint.new(1, 1),
    }),
}, line)
task.spawn(function()
    while gui.Parent do
        lineGrad.Offset = Vector2.new(-1, 0)
        TweenService:Create(lineGrad, TweenInfo.new(2.4, Enum.EasingStyle.Linear), {
            Offset = Vector2.new(1, 0),
        }):Play()
        task.wait(2.4)
    end
end)

-- close button
local closeBtn = mk("TextButton", {
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0, 23),
    Size = UDim2.fromOffset(24, 24), BackgroundColor3 = BG2,
    AutoButtonColor = false, Text = "×", Font = Enum.Font.GothamBold,
    TextSize = 18, TextColor3 = TXT, BorderSizePixel = 0, Parent = header, ZIndex = 4,
})
corner(closeBtn, 6)
stroke(closeBtn, OFF, 1, 0)

-- tab rail
local rail = mk("Frame", {
    Position = UDim2.fromOffset(0, 48), Size = UDim2.new(0, 118, 1, -48),
    BackgroundColor3 = BG1, BorderSizePixel = 0, Parent = panel, ZIndex = 2,
})
pad(rail, 10)
list(rail, 6)

local content = mk("Frame", {
    Position = UDim2.fromOffset(118, 48), Size = UDim2.new(1, -118, 1, -48),
    BackgroundTransparency = 1, Parent = panel, ZIndex = 2,
})
pad(content, 14)

local pages = {}
local tabButtons = {}
local function gotoPage(name)
    for n, p in pairs(pages) do
        p.Visible = (n == name)
    end
    for n, b in pairs(tabButtons) do
        local active = (n == name)
        TweenService:Create(b, TweenInfo.new(0.16), {
            BackgroundColor3 = active and ACCENT or BG2,
            TextColor3 = active and Color3.new(1, 1, 1) or MUTED,
        }):Play()
        local bar = b:FindFirstChild("Bar")
        if bar then
            TweenService:Create(bar, TweenInfo.new(0.16), {
                BackgroundTransparency = active and 0 or 1,
            }):Play()
        end
    end
end

local function makePage(name)
    local p = mk("Frame", {
        Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        Visible = false, Parent = content,
    })
    list(p, 8)
    pages[name] = p
    return p
end

local function makeTab(name, order)
    local b = mk("TextButton", {
        Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = BG2,
        AutoButtonColor = false, Text = "  " .. name, Font = Enum.Font.GothamBold,
        TextSize = 12, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left,
        BorderSizePixel = 0, LayoutOrder = order, Parent = rail,
    })
    corner(b, 7)
    local bar = mk("Frame", {
        Size = UDim2.new(0, 3, 0.7, 0), Position = UDim2.new(0, 0, 0.15, 0),
        BackgroundColor3 = ACCENT2, BorderSizePixel = 0, BackgroundTransparency = 1,
        Name = "Bar", Parent = b,
    })
    corner(bar, 2)
    b.Activated:Connect(function() gotoPage(name) end)
    tabButtons[name] = b
    return b
end

-- controls
local function rowButton(parent, order)
    local r = mk("TextButton", {
        Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = BG1,
        AutoButtonColor = false, Text = "", BorderSizePixel = 0,
        LayoutOrder = order, Parent = parent,
    })
    corner(r, 7)
    return r
end

local function makeToggle(parent, order, label, key, cb)
    local r = rowButton(parent, order)
    mk("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(1, -70, 1, 0), Font = Enum.Font.Gotham,
        Text = label, TextColor3 = TXT, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = r,
    })
    local sw = mk("Frame", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
        Size = UDim2.fromOffset(40, 20), BackgroundColor3 = Cfg[key] and ACCENT or OFF,
        BorderSizePixel = 0, Parent = r,
    })
    corner(sw, 10)
    local knob = mk("Frame", {
        Size = UDim2.fromOffset(14, 14),
        Position = UDim2.fromOffset(Cfg[key] and 23 or 3, 3),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = sw,
    })
    corner(knob, 7)
    local function set(v)
        Cfg[key] = v
        TweenService:Create(knob, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
            Position = UDim2.fromOffset(v and 23 or 3, 3),
        }):Play()
        TweenService:Create(sw, TweenInfo.new(0.16), {
            BackgroundColor3 = v and ACCENT or OFF,
        }):Play()
        if cb then cb(v) end
    end
    r.Activated:Connect(function()
        set(not Cfg[key])
        applyMods()
    end)
    return r
end

local function makeSlider(parent, order, label, key, min, max, fmt)
    local r = mk("Frame", {
        Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = BG1,
        BorderSizePixel = 0, LayoutOrder = order, Parent = parent,
    })
    corner(r, 7)
    local lab = mk("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 4),
        Size = UDim2.new(1, -20, 0, 16), Font = Enum.Font.Gotham,
        Text = label, TextColor3 = TXT, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = r,
    })
    local val = mk("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 4),
        Size = UDim2.new(1, -20, 0, 16), Font = Enum.Font.GothamBold,
        Text = "", TextColor3 = ACCENT2, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Right, Parent = r,
    })
    local track = mk("Frame", {
        Position = UDim2.new(0, 10, 1, -20), Size = UDim2.new(1, -20, 0, 5),
        BackgroundColor3 = OFF, BorderSizePixel = 0, Parent = r,
    })
    corner(track, 3)
    local fill = mk("Frame", {
        Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = ACCENT,
        BorderSizePixel = 0, Parent = track,
    })
    corner(fill, 3)
    local knob = mk("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0, ZIndex = 3, Parent = track,
    })
    corner(knob, 6)

    local function applyFromX(px)
        local abs = track.AbsolutePosition
        local size = track.AbsoluteSize.X
        local f = math.clamp((px - abs) / math.max(size, 1), 0, 1)
        local v = math.floor(min + (max - min) * f + 0.5)
        Cfg[key] = v
        local ff = (v - min) / math.max(max - min, 1)
        fill.Size = UDim2.fromScale(ff, 1)
        knob.Position = UDim2.fromScale(ff, 0.5)
        val.Text = (fmt and fmt(v)) or tostring(v)
    end

    local dragging = false
    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            applyFromX(input.Position.X)
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            applyFromX(input.Position.X)
        end
    end)
    UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    local ff = (Cfg[key] - min) / math.max(max - min, 1)
    fill.Size = UDim2.fromScale(ff, 1)
    knob.Position = UDim2.fromScale(ff, 0.5)
    val.Text = (fmt and fmt(Cfg[key])) or tostring(Cfg[key])
    return r
end

-- pages
makeTab("Aimbot", 1)
makeTab("ESP", 2)
makeTab("Misc", 3)

local aimPage = makePage("Aimbot")
makeToggle(aimPage, 1, "Silent Aim", "silent", nil)
makeToggle(aimPage, 2, "Team Check", "aimTeam", nil)
makeToggle(aimPage, 3, "Wall Check", "aimWall", nil)
makeSlider(aimPage, 4, "Field of View", "fov", 5, 89, function(v) return v .. "°" end)
local partToggle = rowButton(aimPage, 5)
local partLabel = mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0),
    Size = UDim2.new(1, -110, 1, 0), Font = Enum.Font.Gotham,
    Text = "Target Bone", TextColor3 = TXT, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, Parent = partToggle,
})
local partVal = mk("TextLabel", {
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
    Size = UDim2.fromOffset(90, 16), Font = Enum.Font.GothamBold,
    Text = Cfg.aimPart, TextColor3 = ACCENT2, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Right, Parent = partToggle,
})
partToggle.Activated:Connect(function()
    Cfg.aimPart = Cfg.aimPart == "Head" and "Body" or "Head"
    partVal.Text = Cfg.aimPart
end)
makeToggle(aimPage, 6, "Show FOV Circle", "showFov", nil)

local espPage = makePage("ESP")
makeToggle(espPage, 1, "Enable ESP", "esp", nil)
makeToggle(espPage, 2, "Box", "espBox", nil)
makeToggle(espPage, 3, "Name", "espName", nil)
makeToggle(espPage, 4, "Health Bar", "espHealth", nil)
makeToggle(espPage, 5, "Distance", "espDist", nil)
makeToggle(espPage, 6, "Team Check", "espTeam", nil)
makeSlider(espPage, 7, "Max Distance", "espMax", 50, 1200, function(v) return v .. "m" end)

local miscPage = makePage("Misc")
makeToggle(miscPage, 1, "No Recoil", "noRecoil", nil)
makeToggle(miscPage, 2, "No Spread", "noSpread", nil)
makeToggle(miscPage, 3, "No Screen Shake", "noShake", nil)
local marksRow = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = BG1,
    BorderSizePixel = 0, LayoutOrder = 4, Parent = miscPage,
})
corner(marksRow, 7)
mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0),
    Size = UDim2.new(1, -120, 1, 0), Font = Enum.Font.Gotham,
    Text = "Marks", TextColor3 = TXT, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, Parent = marksRow,
})
local marksVal = mk("TextLabel", {
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
    Size = UDim2.fromOffset(100, 16), Font = Enum.Font.GothamBold,
    Text = "0", TextColor3 = Color3.fromRGB(80, 220, 130), TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Right, Parent = marksRow,
})
task.spawn(function()
    while gui.Parent do
        local m = LP:GetAttribute("TF_Marks")
        marksVal.Text = type(m) == "number" and string.format("%d", m) or "-"
        task.wait(0.5)
    end
end)

-- footer status
local footer = mk("Frame", {
    AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0),
    Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = BG1,
    BorderSizePixel = 0, Parent = panel, ZIndex = 3,
})
mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
    Size = UDim2.new(1, -24, 1, 0), Font = Enum.Font.Gotham,
    Text = "olliE // absolute olliE", TextColor3 = MUTED, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, Parent = footer,
})
local fpsVal = mk("TextLabel", {
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
    Size = UDim2.fromOffset(70, 14), Font = Enum.Font.Gotham,
    Text = "60 fps", TextColor3 = MUTED, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Right, Parent = footer,
})
task.spawn(function()
    local frames, t = 0, os.clock()
    RunService.RenderStepped:Connect(function()
        frames = frames + 1
        if os.clock() - t >= 0.5 then
            fpsVal.Text = math.floor(frames / (os.clock() - t) + 0.5) .. " fps"
            frames, t = 0, os.clock()
        end
    end)
end)

gotoPage("Aimbot")

-- ---------------------------------------------------------------------------
-- dragging panel
-- ---------------------------------------------------------------------------
local dragging, dragInput, dragStart, startPos
local function beginDrag(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = panel.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end
header.InputBegan:Connect(beginDrag)
header.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - dragStart
        panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)

-- ---------------------------------------------------------------------------
-- floating toggle button
-- ---------------------------------------------------------------------------
local float = mk("TextButton", {
    AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18),
    Size = UDim2.fromOffset(52, 52), BackgroundColor3 = BG0,
    AutoButtonColor = false, Text = "O", Font = Enum.Font.GothamBold,
    TextSize = 22, TextColor3 = ACCENT, BorderSizePixel = 0, Parent = gui,
})
corner(float, 26)
stroke(float, ACCENT, 1.4, 0.1)
local fGlow = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromScale(1.6, 1.6), BackgroundColor3 = ACCENT,
    BackgroundTransparency = 0.88, BorderSizePixel = 0, ZIndex = 0, Parent = float,
})
corner(fGlow, 9999)

local open = true
local function setOpen(v)
    open = v
    if v then
        panel.Visible = true
        panelScale.Scale = 0.9
        panel.BackgroundTransparency = 1
        TweenService:Create(panelScale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
        TweenService:Create(panel, TweenInfo.new(0.2), { BackgroundTransparency = 0 }):Play()
        TweenService:Create(float, TweenInfo.new(0.2), { TextColor3 = ACCENT }):Play()
    else
        TweenService:Create(panelScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.9 }):Play()
        TweenService:Create(panel, TweenInfo.new(0.16), { BackgroundTransparency = 1 }):Play()
        TweenService:Create(float, TweenInfo.new(0.2), { TextColor3 = MUTED }):Play()
        task.delay(0.17, function()
            if not open then panel.Visible = false end
        end)
    end
end

closeBtn.Activated:Connect(function() setOpen(false) end)

local fdrag, fmoved, fstart, fpos
float.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        fdrag = true
        fmoved = false
        fstart = input.Position
        fpos = float.Position
    end
end)
float.InputChanged:Connect(function(input)
    if fdrag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - fstart
        if d.Magnitude > 6 then fmoved = true end
        if fmoved then
            float.Position = UDim2.new(fpos.X.Scale, fpos.X.Offset + d.X, fpos.Y.Scale, fpos.Y.Offset + d.Y)
        end
    end
end)
float.InputEnded:Connect(function(input)
    if fdrag then
        fdrag = false
        if not fmoved then setOpen(not open) end
    end
end)

-- keyboard toggle (desktop)
UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        setOpen(not open)
    end
end)

-- resize handling
local camConn = workspace.CurrentCamera and workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
    local vp = viewport()
    panel.Size = UDim2.fromOffset(math.min(560, vp.X * 0.94), math.min(382, vp.Y * 0.82))
end)

-- unload
ge.RC_Unload = function()
    if espConn then espConn:Disconnect() end
    if fovConn then fovConn:Disconnect() end
    if camConn then camConn:Disconnect() end
    if ge.RC_State and ge.RC_State.Cfg then ge.RC_State.Cfg.silent = false end
    pcall(function() gui:Destroy() end)
    pcall(function() espGui:Destroy() end)
    pcall(function() fovGui:Destroy() end)
    if bgFolder then pcall(function() bgFolder:Destroy() end) end
end
