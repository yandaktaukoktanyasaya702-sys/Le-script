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

    theme = "Gold",
    toggleKey = "RightShift",
    sound = false,
    soundId = "rbxassetid://12221967",

    tracers = true,
    hitmarker = true,
    hitSound = true,
    snapLines = false,
    chams = false,
    tracerLifeMs = 160,
    tracerWidth = 9,
    hitSoundId = "rbxassetid://12221967",
    killSoundId = "rbxassetid://12221967",
    fxVolume = 50,
}
local CFG_DEFAULTS = {}
for k, v in pairs(Cfg) do CFG_DEFAULTS[k] = v end

local Themes = {
    Gold = {
        accent = Color3.fromRGB(230, 190, 96), accent2 = Color3.fromRGB(246, 226, 150),
        eye = Color3.fromRGB(120, 205, 255), bg0 = Color3.fromRGB(9, 9, 12),
        bg1 = Color3.fromRGB(17, 16, 21), bg2 = Color3.fromRGB(30, 28, 37),
        txt = Color3.fromRGB(240, 234, 214), muted = Color3.fromRGB(156, 146, 118),
        off = Color3.fromRGB(46, 43, 52),
    },
    Emerald = {
        accent = Color3.fromRGB(60, 200, 130), accent2 = Color3.fromRGB(150, 245, 200),
        eye = Color3.fromRGB(190, 255, 225), bg0 = Color3.fromRGB(7, 12, 10),
        bg1 = Color3.fromRGB(14, 22, 18), bg2 = Color3.fromRGB(26, 40, 33),
        txt = Color3.fromRGB(220, 245, 232), muted = Color3.fromRGB(130, 165, 148),
        off = Color3.fromRGB(40, 54, 47),
    },
    Crimson = {
        accent = Color3.fromRGB(220, 70, 80), accent2 = Color3.fromRGB(255, 150, 150),
        eye = Color3.fromRGB(255, 175, 175), bg0 = Color3.fromRGB(12, 7, 9),
        bg1 = Color3.fromRGB(22, 14, 17), bg2 = Color3.fromRGB(40, 25, 30),
        txt = Color3.fromRGB(245, 224, 224), muted = Color3.fromRGB(168, 132, 136),
        off = Color3.fromRGB(54, 40, 44),
    },
    Cyan = {
        accent = Color3.fromRGB(80, 200, 240), accent2 = Color3.fromRGB(170, 240, 255),
        eye = Color3.fromRGB(190, 250, 255), bg0 = Color3.fromRGB(7, 11, 14),
        bg1 = Color3.fromRGB(14, 20, 26), bg2 = Color3.fromRGB(25, 35, 44),
        txt = Color3.fromRGB(222, 240, 248), muted = Color3.fromRGB(128, 156, 172),
        off = Color3.fromRGB(40, 52, 62),
    },
}
local THEME_ORDER = { "Gold", "Emerald", "Crimson", "Cyan" }
local Theme = {}
for k, v in pairs(Themes.Gold) do Theme[k] = v end
-- snapshots for ESP/FOV (built before the GUI); live recolors go through the registry
local ACCENT, ACCENT2, EYE = Theme.accent, Theme.accent2, Theme.eye
local BG0, BG1, BG2 = Theme.bg0, Theme.bg1, Theme.bg2
local TXT, MUTED, OFF = Theme.txt, Theme.muted, Theme.off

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

-- config persistence (guarded: not every executor exposes file IO)
local CONFIG_FILE = "rocam_config.json"
local function jsonEncode(t)
    local ok, s = pcall(function() return game:GetService("HttpService"):JSONEncode(t) end)
    return ok and s or nil
end
local function jsonDecode(s)
    local ok, t = pcall(function() return game:GetService("HttpService"):JSONDecode(s) end)
    return ok and t or nil
end
local function loadConfig()
    local ok, raw = pcall(function() return readfile(CONFIG_FILE) end)
    if not ok or type(raw) ~= "string" then return end
    local data = jsonDecode(raw)
    if type(data) ~= "table" then return end
    for k, v in pairs(data) do
        if Cfg[k] ~= nil and type(v) == type(Cfg[k]) then Cfg[k] = v end
    end
end
local function saveConfig()
    local data = {}
    for k, v in pairs(Cfg) do
        local t = type(v)
        if t == "boolean" or t == "number" or t == "string" then data[k] = v end
    end
    local s = jsonEncode(data)
    if s then pcall(function() writefile(CONFIG_FILE, s) end) end
end
ge.RC_SaveConfig = saveConfig
loadConfig()
-- migrate old fractional fxVolume (0.5) to percent (50); keep 0 as muted
local fv0 = tonumber(Cfg.fxVolume)
if fv0 and fv0 > 0 and fv0 <= 1 then Cfg.fxVolume = math.floor(fv0 * 100 + 0.5) end
if Themes[Cfg.theme] then
    for k, v in pairs(Themes[Cfg.theme]) do Theme[k] = v end
end
ACCENT, ACCENT2, EYE = Theme.accent, Theme.accent2, Theme.eye
BG0, BG1, BG2 = Theme.bg0, Theme.bg1, Theme.bg2
TXT, MUTED, OFF = Theme.txt, Theme.muted, Theme.off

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

-- Silent aim. Two independent paths so a rejoin or stale module cache can't kill it:
--   1) wrap AimRay.shot (preserving all return values)
--   2) hook the Fire remote via __namecall (module-identity independent)
-- getgenv survives rejoins, so state is keyed to game.JobId.
local sessionJob = game.JobId
if RC.sessionJob ~= sessionJob then
    RC.sessionJob = sessionJob
    RC.hooked = false
    RC.aimWrapped = false
    RC.shotWrapper = nil
end

local function shotReturnCount(fn)
    local rp = RaycastParams.new()
    local ok, n = pcall(function() return select("#", fn(false, 100, rp)) end)
    return ok and n or 0
end
-- unwrap any old/nested shot wrappers down to the real implementation (returns 4 values)
local function realShot(fn, depth)
    depth = depth or 0
    if type(fn) ~= "function" then return fn end
    if shotReturnCount(fn) >= 3 then return fn end
    if depth >= 3 then return fn end
    for i = 1, 6 do
        local ok, a, b = pcall(debug.getupvalue, fn, i)
        if not ok then break end
        local v = type(a) == "function" and a or (type(b) == "function" and b or nil)
        if v then
            local r = realShot(v, depth + 1)
            if shotReturnCount(r) >= 3 then return r end
        end
    end
    return fn
end

local aimWrapped = false
if AimRay and type(AimRay.shot) == "function" then
    aimWrapped = true
    if AimRay.shot ~= RC.shotWrapper then
        local base = realShot(AimRay.shot)
        RC.origShot = base
        local wrapper
        wrapper = function(...)
            -- AimRay.shot returns (origin, dir, eyeOrigin, lookDir): preserve all of them.
            local res = table.pack(base(...))
            local st = ge.RC_State
            local o, d = res[1], res[2]
            if st and st.Cfg and st.Cfg.silent and typeof(o) == "Vector3" and typeof(d) == "Vector3" and d.Magnitude > 1e-3 then
                local _, part = st.pickTarget(o, d.Unit)
                if part then
                    local nd = part.Position - o
                    if nd.Magnitude > 0.5 then
                        res[2] = nd.Unit
                    end
                end
            end
            if st and st.onShot and typeof(res[1]) == "Vector3" and typeof(res[2]) == "Vector3" then
                task.spawn(st.onShot, res[1], res[2])
            end
            return table.unpack(res, 1, res.n)
        end
        RC.shotWrapper = wrapper
        pcall(function() AimRay.shot = wrapper end)
    end
    RC.aimWrapped = true
end

-- The __namecall Fire hook blocked firing on this executor, so it is disabled.
-- If a previous injection installed one, restore the original namecall now.
if RC.hooked and type(RC.oldNamecall) == "function" then
    pcall(function() hookmetamethod(game, "__namecall", RC.oldNamecall) end)
    RC.hooked = false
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

-- live target tracker: one raycast per frame, shared by ESP / FOV / header
local liveTarget, livePart = nil, nil
RunService.RenderStepped:Connect(function()
    local cam = workspace.CurrentCamera
    if not (Cfg.silent and cam) then
        liveTarget, livePart = nil, nil
        return
    end
    local origin = (View and View.muzzlePos) or cam.CFrame.Position
    local dir
    if AimRay then
        local ok, d = pcall(function() return AimRay.direction(false) end)
        if ok and typeof(d) == "Vector3" and d.Magnitude > 1e-3 then dir = d end
    end
    dir = dir or cam.CFrame.LookVector
    liveTarget, livePart = pickTarget(origin, dir)
end)
RC.getTarget = function() return liveTarget end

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
    local lock = mk("TextLabel", {
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
        Text = "◎ TARGET", TextColor3 = Theme.accent2, TextStrokeTransparency = 0.15,
        TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center, Visible = false,
        Position = UDim2.new(0, 0, -0.22, 0), Size = UDim2.new(1, 0, 0.17, 0), ZIndex = 6,
    }, bg)
    mk("UITextSizeConstraint", { MaxTextSize = 20 }, lock)
    pool[i] = { bg = bg, box = box, healthBg = healthBg, health = health, name = name, dist = dist, lock = lock }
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
    local tgtPl = liveTarget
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
                                local isTgt = (pl == tgtPl)
                                local st = e.box:FindFirstChildOfClass("UIStroke")
                                if st then
                                    st.Color = isTgt and Theme.accent2 or col
                                    st.Thickness = isTgt and 2.6 or 1.4
                                    st.Enabled = Cfg.espBox
                                end
                                e.lock.Visible = isTgt and Cfg.espBox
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
local fovStroke = stroke(fov, ACCENT, 1.2, 0.15)
local lockDot = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(6, 6), BackgroundColor3 = Theme.accent2,
    BackgroundTransparency = 0.1, BorderSizePixel = 0, Visible = false, Parent = fov, ZIndex = 5,
})
corner(lockDot, 9999)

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
    local locked = liveTarget ~= nil
    fovStroke.Color = locked and Theme.accent2 or Theme.accent
    fovStroke.Transparency = locked and 0.02 or 0.15
    fovStroke.Thickness = locked and 2 or 1.2
    lockDot.Visible = locked
end)

-- ---------------------------------------------------------------------------
-- gui
-- ---------------------------------------------------------------------------
local gui = makeScreen("RC_MENU", 50, false)

local function viewport()
    local cam = workspace.CurrentCamera
    return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

local V0 = viewport()
local PW = math.min(560, V0.X * 0.94)
local PH = math.min(382, V0.Y * 0.82)

-- theme plumbing ------------------------------------------------------------
local themed = {}
local grads = {}
local activeTab = "Aimbot"
local gotoPage, doToast, refreshToggles, refreshStatus
local capturing = false

local function th(inst, prop, role)
    themed[#themed + 1] = { inst = inst, prop = prop, role = role }
    inst[prop] = Theme[role]
    return inst
end
-- items built before th() existed: register now so themes recolor them
for _, e in ipairs(pool) do if e.lock then th(e.lock, "TextColor3", "accent2") end end
th(lockDot, "BackgroundColor3", "accent2")
local function thGrad(grad, a, b)
    grads[#grads + 1] = { grad = grad, a = a, b = b }
    grad.Color = ColorSequence.new(Theme[a], Theme[b])
end

local function applyTheme(name, silent)
    if not Themes[name] then name = "Gold" end
    Cfg.theme = name
    for k, v in pairs(Themes[name]) do Theme[k] = v end
    for _, e in ipairs(themed) do
        if e.inst and e.inst.Parent ~= nil then
            pcall(function() e.inst[e.prop] = Theme[e.role] end)
        end
    end
    for _, g in ipairs(grads) do
        if g.grad and g.grad.Parent ~= nil then
            pcall(function() g.grad.Color = ColorSequence.new(Theme[g.a], Theme[g.b]) end)
        end
    end
    if refreshToggles then refreshToggles() end
    if refreshStatus then refreshStatus() end
    if gotoPage then gotoPage(activeTab) end
    if not silent and doToast then doToast("Theme · " .. name) end
    pcall(saveConfig)
end
ge.RC_ApplyTheme = applyTheme

-- sound + press polish ------------------------------------------------------
local clickSound = mk("Sound", {
    SoundId = Cfg.soundId or "", Volume = 0.35,
    Parent = game:GetService("SoundService"),
})
local function clickSfx()
    if Cfg.sound and clickSound.SoundId ~= "" then
        pcall(function() clickSound:Play() end)
    end
end

local function pressFx(btn, down)
    down = down or 0.93
    local us = btn:FindFirstChildOfClass("UIScale") or mk("UIScale", { Scale = 1 }, btn)
    btn.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            clickSfx()
            TweenService:Create(us, TweenInfo.new(0.07, Enum.EasingStyle.Quad), { Scale = down }):Play()
        end
    end)
    local function up()
        TweenService:Create(us, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
    end
    btn.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then up() end
    end)
    pcall(function() btn.MouseLeave:Connect(up) end)
    return us
end

local function hoverBg(btn, base, lit)
    pcall(function()
        btn.MouseEnter:Connect(function() TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = lit }):Play() end)
        btn.MouseLeave:Connect(function() TweenService:Create(btn, TweenInfo.new(0.18), { BackgroundColor3 = base }):Play() end)
    end)
end

-- panel ---------------------------------------------------------------------
local panel = mk("CanvasGroup", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(PW, PH),
    BackgroundColor3 = Theme.bg0,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    GroupTransparency = 0,
    ZIndex = 2,
    Parent = gui,
})
corner(panel, 14)
th(panel, "BackgroundColor3", "bg0")
th(stroke(panel, Theme.accent, 1.4, 0.15), "Color", "accent")
local panelScale = mk("UIScale", { Scale = 1 }, panel)

-- halo sits behind the panel; setOpen toggles it so nothing glows when closed
local glow = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(PW + 26, PH + 26), BackgroundColor3 = Theme.accent,
    BackgroundTransparency = 0.9, BorderSizePixel = 0, ZIndex = 1, Parent = gui,
})
corner(glow, 20)
th(glow, "BackgroundColor3", "accent")

local inner = mk("Frame", {
    Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12),
    BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1, Parent = panel,
})
corner(inner, 10)
th(stroke(inner, Theme.accent2, 1, 0.72), "Color", "accent2")

-- corner filigree
for _, o in ipairs({
    { "◤", UDim2.fromOffset(4, 4), Vector2.new(0, 0) },
    { "◥", UDim2.new(1, -4, 0, 4), Vector2.new(1, 0) },
    { "◣", UDim2.new(0, 4, 1, -4), Vector2.new(0, 1) },
    { "◢", UDim2.new(1, -4, 1, -4), Vector2.new(1, 1) },
}) do
    local g = mk("TextLabel", {
        BackgroundTransparency = 1, Position = o[2], AnchorPoint = o[3],
        Size = UDim2.fromOffset(18, 18), Font = Enum.Font.GothamBold,
        Text = o[1], TextColor3 = Theme.accent, TextTransparency = 0.35,
        ZIndex = 3, Parent = panel,
    })
    th(g, "TextColor3", "accent")
end

-- header --------------------------------------------------------------------
local header = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 54), BackgroundColor3 = Theme.bg1,
    BorderSizePixel = 0, Parent = panel, ZIndex = 4,
})
corner(header, 14)
th(header, "BackgroundColor3", "bg1")

local emblem = mk("Frame", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 8),
    Size = UDim2.fromOffset(40, 40), Parent = header, ZIndex = 5,
})
local eGlow = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(50, 50), BackgroundColor3 = Theme.accent,
    BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 4, Parent = emblem,
})
corner(eGlow, 9999)
th(eGlow, "BackgroundColor3", "accent")
th(mk("TextLabel", {
    BackgroundTransparency = 1, Size = UDim2.fromOffset(40, 40),
    Font = Enum.Font.GothamBlack, Text = "▲", TextColor3 = Theme.accent,
    TextSize = 36, Parent = emblem, ZIndex = 5,
}), "TextColor3", "accent")
local eye = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.62, 0),
    Size = UDim2.fromOffset(18, 10), BackgroundColor3 = Color3.fromRGB(6, 8, 12),
    BorderSizePixel = 0, Parent = emblem, ZIndex = 6,
})
corner(eye, 9999)
th(stroke(eye, Theme.accent2, 1, 0.25), "Color", "accent2")
local iris = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(8, 8), BackgroundColor3 = Theme.eye, BorderSizePixel = 0, Parent = eye, ZIndex = 7,
})
corner(iris, 9999)
th(iris, "BackgroundColor3", "eye")
local pupil = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.fromRGB(5, 5, 8), BorderSizePixel = 0, Parent = iris, ZIndex = 8,
})
corner(pupil, 9999)

task.spawn(function()
    while gui.Parent do
        TweenService:Create(eGlow, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { BackgroundTransparency = 0.72 }):Play()
        task.wait(1.6)
        TweenService:Create(eGlow, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { BackgroundTransparency = 0.86 }):Play()
        task.wait(1.6)
    end
end)
task.spawn(function()
    while gui.Parent do
        task.wait(math.random(25, 45) / 10)
        TweenService:Create(eye, TweenInfo.new(0.08), { Size = UDim2.fromOffset(18, 2) }):Play()
        TweenService:Create(iris, TweenInfo.new(0.08), { BackgroundTransparency = 0.4 }):Play()
        task.wait(0.1)
        TweenService:Create(eye, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(18, 10) }):Play()
        TweenService:Create(iris, TweenInfo.new(0.14), { BackgroundTransparency = 0 }):Play()
    end
end)

th(mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(62, 8),
    Size = UDim2.fromOffset(220, 24), Font = Enum.Font.Antique,
    Text = "RO-CAM", TextColor3 = Theme.txt, TextSize = 20,
    TextXAlignment = Enum.TextXAlignment.Left, Parent = header, ZIndex = 5,
}), "TextColor3", "txt")
th(mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(63, 30),
    Size = UDim2.fromOffset(260, 14), Font = Enum.Font.Gotham,
    Text = "ORDO ILLUMINATUS  ·  olliE", TextColor3 = Theme.muted, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, Parent = header, ZIndex = 5,
}), "TextColor3", "muted")

local line = mk("Frame", {
    Position = UDim2.new(0, 0, 0, 54), Size = UDim2.new(1, 0, 0, 2),
    BackgroundColor3 = Theme.accent, BorderSizePixel = 0, Parent = panel, ZIndex = 4,
})
th(line, "BackgroundColor3", "accent")
local lineGrad = mk("UIGradient", {
    Color = ColorSequence.new(Theme.accent, Theme.accent2),
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.5, 0.05),
        NumberSequenceKeypoint.new(1, 1),
    }),
}, line)
thGrad(lineGrad, "accent", "accent2")
task.spawn(function()
    while gui.Parent do
        lineGrad.Offset = Vector2.new(-1, 0)
        TweenService:Create(lineGrad, TweenInfo.new(2.6, Enum.EasingStyle.Linear), { Offset = Vector2.new(1, 0) }):Play()
        task.wait(2.6)
    end
end)

local closeBtn = mk("TextButton", {
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0, 27),
    Size = UDim2.fromOffset(26, 26), BackgroundColor3 = Theme.bg2,
    AutoButtonColor = false, Text = "×", Font = Enum.Font.GothamBold,
    TextSize = 18, TextColor3 = Theme.muted, BorderSizePixel = 0, Parent = header, ZIndex = 6,
})
corner(closeBtn, 8)
th(closeBtn, "BackgroundColor3", "bg2")
th(stroke(closeBtn, Theme.accent, 1, 0.6), "Color", "accent")
pressFx(closeBtn)
hoverBg(closeBtn, Theme.bg2, Theme.accent)
closeBtn.MouseEnter:Connect(function() TweenService:Create(closeBtn, TweenInfo.new(0.12), { TextColor3 = Theme.bg0 }):Play() end)
closeBtn.MouseLeave:Connect(function() TweenService:Create(closeBtn, TweenInfo.new(0.18), { TextColor3 = Theme.muted }):Play() end)

local tgtVal = mk("TextLabel", {
    AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -48, 0, 9),
    Size = UDim2.fromOffset(180, 16), Font = Enum.Font.GothamBold,
    Text = "◎ —", TextColor3 = Theme.accent2, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1,
    Parent = header, ZIndex = 5,
})
th(tgtVal, "TextColor3", "accent2")
local popVal = mk("TextLabel", {
    AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -48, 0, 28),
    Size = UDim2.fromOffset(180, 14), Font = Enum.Font.Gotham,
    Text = "", TextColor3 = Theme.muted, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1,
    Parent = header, ZIndex = 5,
})
th(popVal, "TextColor3", "muted")
task.spawn(function()
    while gui.Parent do
        local pl = liveTarget
        local t = pl and ("◎ " .. pl.Name) or "◎ —"
        if tgtVal.Text ~= t then tgtVal.Text = t end
        local p = #Players:GetPlayers() .. " ONLINE"
        if popVal.Text ~= p then popVal.Text = p end
        task.wait(0.2)
    end
end)

-- rail (manual positions so the indicator can slide) -----------------------
local rail = mk("Frame", {
    Position = UDim2.fromOffset(0, 56), Size = UDim2.new(0, 132, 1, -78),
    BackgroundColor3 = Theme.bg1, BorderSizePixel = 0, Parent = panel, ZIndex = 3,
})
th(rail, "BackgroundColor3", "bg1")
local TAB_H, TAB_GAP, TAB_TOP = 38, 6, 10

local indicator = mk("Frame", {
    Size = UDim2.new(0, 3, 0, 24), Position = UDim2.new(0, 0, 0, TAB_TOP + 7),
    BackgroundColor3 = Theme.accent2, BorderSizePixel = 0, ZIndex = 5, Parent = rail,
})
corner(indicator, 2)
th(indicator, "BackgroundColor3", "accent2")

local content = mk("Frame", {
    Position = UDim2.fromOffset(132, 56), Size = UDim2.new(1, -132, 1, -78),
    BackgroundTransparency = 1, Parent = panel, ZIndex = 3,
})
th(mk("TextLabel", {
    BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0),
    Font = Enum.Font.GothamBlack, Text = "▲", TextColor3 = Theme.accent,
    TextTransparency = 0.97, TextScaled = true, ZIndex = 1, Parent = content,
}), "TextColor3", "accent")

-- pages / tabs --------------------------------------------------------------
local pages = {}
local tabButtons = {}
local tabOrder = {}

local function makePage(name)
    local p = mk("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        BorderSizePixel = 0, Visible = false, Parent = content, ZIndex = 3,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.accent,
    })
    pad(p, 8)
    list(p, 8)
    th(p, "ScrollBarImageColor3", "accent")
    mk("UIScale", { Scale = 1 }, p)
    pages[name] = p
    return p
end

local function section(parent, order, text)
    local f = mk("Frame", {
        Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1,
        LayoutOrder = order, Parent = parent, ZIndex = 3,
    })
    th(mk("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0),
        Font = Enum.Font.Antique, Text = text, TextColor3 = Theme.accent,
        TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        Parent = f, ZIndex = 4,
    }), "TextColor3", "accent")
    th(mk("Frame", {
        Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.accent, BackgroundTransparency = 0.55,
        BorderSizePixel = 0, Parent = f, ZIndex = 4,
    }), "BackgroundColor3", "accent")
    return f
end

gotoPage = function(name)
    activeTab = name
    for n, p in pairs(pages) do
        p.Visible = (n == name)
        if n == name then
            p.Position = UDim2.new(0, 0, 0, 10)
            local us = p:FindFirstChildOfClass("UIScale")
            if us then
                us.Scale = 0.98
                TweenService:Create(us, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
            end
            TweenService:Create(p, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0, 0, 0, 0) }):Play()
        end
    end
    for n, b in pairs(tabButtons) do
        local active = (n == name)
        TweenService:Create(b, TweenInfo.new(0.16), {
            BackgroundColor3 = active and Theme.accent or Theme.bg2,
            TextColor3 = active and Theme.bg0 or Theme.muted,
        }):Play()
    end
    local ord = tabOrder[name] or 1
    TweenService:Create(indicator, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Position = UDim2.new(0, 0, 0, TAB_TOP + (ord - 1) * (TAB_H + TAB_GAP) + 7),
    }):Play()
end

local function makeTab(name, order, glyph)
    local b = mk("TextButton", {
        Size = UDim2.new(1, 0, 0, TAB_H),
        Position = UDim2.new(0, 0, 0, TAB_TOP + (order - 1) * (TAB_H + TAB_GAP)),
        BackgroundColor3 = Theme.bg2,
        AutoButtonColor = false, Text = "  " .. (glyph and (glyph .. "   ") or "") .. name,
        Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Theme.muted,
        TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0,
        Parent = rail, ZIndex = 4,
    })
    corner(b, 8)
    th(b, "BackgroundColor3", "bg2")
    th(stroke(b, Theme.accent, 1, 0.82), "Color", "accent")
    pressFx(b)
    b.Activated:Connect(function() gotoPage(name) end)
    tabButtons[name] = b
    tabOrder[name] = order
    return b
end

-- controls ------------------------------------------------------------------
local toggleRefs = {}
local function rowButton(parent, order)
    local r = mk("TextButton", {
        Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Theme.bg1,
        AutoButtonColor = false, Text = "", BorderSizePixel = 0,
        LayoutOrder = order, Parent = parent, ZIndex = 3,
    })
    corner(r, 8)
    th(r, "BackgroundColor3", "bg1")
    th(stroke(r, Theme.accent, 1, 0.86), "Color", "accent")
    pressFx(r, 0.96)
    hoverBg(r, Theme.bg1, Theme.bg2)
    return r
end

local function makeToggle(parent, order, label, key, cb)
    local r = rowButton(parent, order)
    th(mk("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -76, 1, 0), Font = Enum.Font.Gotham,
        Text = label, TextColor3 = Theme.txt, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = r, ZIndex = 4,
    }), "TextColor3", "txt")
    local sw = mk("Frame", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
        Size = UDim2.fromOffset(44, 24), BackgroundColor3 = Cfg[key] and Theme.accent or Theme.off,
        BorderSizePixel = 0, Parent = r, ZIndex = 4,
    })
    corner(sw, 12)
    local swGlow = mk("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(1, 6, 1, 6), BackgroundColor3 = Theme.accent,
        BackgroundTransparency = Cfg[key] and 0.72 or 1, BorderSizePixel = 0, ZIndex = 3, Parent = sw,
    })
    corner(swGlow, 9999)
    local knob = mk("Frame", {
        Size = UDim2.fromOffset(18, 18),
        Position = UDim2.fromOffset(Cfg[key] and 23 or 3, 3),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = sw, ZIndex = 5,
    })
    corner(knob, 9)
    toggleRefs[#toggleRefs + 1] = { sw = sw, glow = swGlow, key = key }
    local function set(v)
        Cfg[key] = v
        TweenService:Create(knob, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Position = UDim2.fromOffset(v and 23 or 3, 3),
        }):Play()
        TweenService:Create(sw, TweenInfo.new(0.18), { BackgroundColor3 = v and Theme.accent or Theme.off }):Play()
        TweenService:Create(swGlow, TweenInfo.new(0.18), { BackgroundTransparency = v and 0.72 or 1 }):Play()
        if cb then cb(v) end
    end
    r.Activated:Connect(function()
        set(not Cfg[key])
        applyMods()
        if doToast then doToast(label .. " · " .. (Cfg[key] and "ON" or "OFF")) end
        if refreshStatus then refreshStatus() end
        pcall(saveConfig)
    end)
    return r
end

local function makeSlider(parent, order, label, key, min, max, fmt)
    local r = mk("Frame", {
        Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = Theme.bg1,
        BorderSizePixel = 0, LayoutOrder = order, Parent = parent, ZIndex = 3,
    })
    corner(r, 8)
    th(r, "BackgroundColor3", "bg1")
    th(stroke(r, Theme.accent, 1, 0.86), "Color", "accent")
    th(mk("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 5),
        Size = UDim2.new(1, -24, 0, 16), Font = Enum.Font.Gotham,
        Text = label, TextColor3 = Theme.txt, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = r, ZIndex = 4,
    }), "TextColor3", "txt")
    local val = mk("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 5),
        Size = UDim2.new(1, -24, 0, 16), Font = Enum.Font.GothamBold,
        Text = "", TextColor3 = Theme.accent2, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Right, Parent = r, ZIndex = 4,
    })
    th(val, "TextColor3", "accent2")
    local track = mk("Frame", {
        Position = UDim2.new(0, 12, 1, -18), Size = UDim2.new(1, -24, 0, 5),
        BackgroundColor3 = Theme.off, BorderSizePixel = 0, Parent = r, ZIndex = 4,
    })
    corner(track, 3)
    th(track, "BackgroundColor3", "off")
    local hit = mk("Frame", {
        Position = UDim2.new(0, -4, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
        Size = UDim2.new(1, 8, 0, 24), BackgroundTransparency = 1, Parent = track, ZIndex = 6,
    })
    local fill = mk("Frame", {
        Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Theme.accent,
        BorderSizePixel = 0, Parent = track, ZIndex = 4,
    })
    corner(fill, 3)
    thGrad(mk("UIGradient", { Color = ColorSequence.new(Theme.accent, Theme.accent2) }, fill), "accent", "accent2")
    local knob = mk("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0, ZIndex = 5, Parent = track,
    })
    corner(knob, 8)
    local knobGlow = mk("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(1, 8, 1, 8), BackgroundColor3 = Theme.accent,
        BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 4, Parent = knob,
    })
    corner(knobGlow, 9999)
    th(knobGlow, "BackgroundColor3", "accent")
    local knobScale = mk("UIScale", { Scale = 1 }, knob)

    local function applyFromX(px)
        local absX = track.AbsolutePosition.X
        local size = track.AbsoluteSize.X
        local f = math.clamp((px - absX) / math.max(size, 1), 0, 1)
        local v = math.floor(min + (max - min) * f + 0.5)
        Cfg[key] = v
        local ff = (v - min) / math.max(max - min, 1)
        fill.Size = UDim2.fromScale(ff, 1)
        knob.Position = UDim2.fromScale(ff, 0.5)
        val.Text = (fmt and fmt(v)) or tostring(v)
    end

    local dragging = false
    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            TweenService:Create(knobScale, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.35 }):Play()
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
            TweenService:Create(knobScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
            pcall(saveConfig)
        end
    end)

    local ff = (Cfg[key] - min) / math.max(max - min, 1)
    fill.Size = UDim2.fromScale(ff, 1)
    knob.Position = UDim2.fromScale(ff, 0.5)
    val.Text = (fmt and fmt(Cfg[key])) or tostring(Cfg[key])
    return r
end

local function actionButton(parent, i, text, cb)
    local b = mk("TextButton", {
        Position = UDim2.new((i - 1) / 3, 0, 0, 0), Size = UDim2.new(1 / 3, -4, 1, 0),
        BackgroundColor3 = Theme.bg2, AutoButtonColor = false, Text = text,
        Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = Theme.txt,
        BorderSizePixel = 0, Parent = parent, ZIndex = 4,
    })
    corner(b, 7)
    th(b, "BackgroundColor3", "bg2")
    th(b, "TextColor3", "txt")
    th(stroke(b, Theme.accent, 1, 0.7), "Color", "accent")
    pressFx(b, 0.94)
    b.Activated:Connect(cb)
    return b
end

-- build pages ---------------------------------------------------------------
makeTab("Aimbot", 1, "◈")
makeTab("ESP", 2, "◉")
makeTab("Misc", 3, "✦")
makeTab("Config", 4, "⚙")

local aimPage = makePage("Aimbot")
section(aimPage, 1, "COMBAT")
makeToggle(aimPage, 2, "Silent Aim", "silent", nil)
makeToggle(aimPage, 3, "Team Check", "aimTeam", nil)
makeToggle(aimPage, 4, "Wall Check", "aimWall", nil)
section(aimPage, 5, "TARGETING")
makeSlider(aimPage, 6, "Field of View", "fov", 5, 89, function(v) return v .. "°" end)
local partToggle = rowButton(aimPage, 7)
th(mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
    Size = UDim2.new(1, -120, 1, 0), Font = Enum.Font.Gotham,
    Text = "Target Bone", TextColor3 = Theme.txt, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, Parent = partToggle, ZIndex = 4,
}), "TextColor3", "txt")
local partVal = mk("TextLabel", {
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
    Size = UDim2.fromOffset(90, 16), Font = Enum.Font.GothamBold,
    Text = Cfg.aimPart, TextColor3 = Theme.accent2, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Right, Parent = partToggle, ZIndex = 4,
})
th(partVal, "TextColor3", "accent2")
partToggle.Activated:Connect(function()
    Cfg.aimPart = Cfg.aimPart == "Head" and "Body" or "Head"
    partVal.Text = Cfg.aimPart
    if doToast then doToast("Bone · " .. Cfg.aimPart) end
    pcall(saveConfig)
end)
makeToggle(aimPage, 8, "Show FOV Circle", "showFov", nil)

local espPage = makePage("ESP")
section(espPage, 1, "VISUALS")
makeToggle(espPage, 2, "Enable ESP", "esp", nil)
makeToggle(espPage, 3, "Box", "espBox", nil)
makeToggle(espPage, 4, "Name", "espName", nil)
makeToggle(espPage, 5, "Health Bar", "espHealth", nil)
makeToggle(espPage, 6, "Distance", "espDist", nil)
makeToggle(espPage, 7, "Team Check", "espTeam", nil)
section(espPage, 8, "RANGE")
makeSlider(espPage, 9, "Max Distance", "espMax", 50, 1200, function(v) return v .. "m" end)
section(espPage, 10, "FX  ·  CS-STYLE")
makeToggle(espPage, 11, "Bullet Tracers", "tracers", nil)
makeToggle(espPage, 12, "Hit Marker", "hitmarker", nil)
makeToggle(espPage, 13, "Hit Sound", "hitSound", nil)
makeToggle(espPage, 14, "Snaplines", "snapLines", nil)
makeToggle(espPage, 15, "Chams (Glow)", "chams", nil)
makeSlider(espPage, 16, "Tracer Life", "tracerLifeMs", 40, 800, function(v) return v .. "ms" end)
makeSlider(espPage, 17, "Tracer Width", "tracerWidth", 2, 30, function(v) return string.format("%.2f", v / 100) end)
makeSlider(espPage, 18, "FX Volume", "fxVolume", 0, 100, function(v) return v .. "%" end)

local miscPage = makePage("Misc")
section(miscPage, 1, "SYSTEM")
makeToggle(miscPage, 2, "No Recoil", "noRecoil", nil)
makeToggle(miscPage, 3, "No Spread", "noSpread", nil)
makeToggle(miscPage, 4, "No Screen Shake", "noShake", nil)
section(miscPage, 5, "STATS")
local marksRow = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Theme.bg1,
    BorderSizePixel = 0, LayoutOrder = 6, Parent = miscPage, ZIndex = 3,
})
corner(marksRow, 8)
th(marksRow, "BackgroundColor3", "bg1")
th(stroke(marksRow, Theme.accent, 1, 0.86), "Color", "accent")
th(mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
    Size = UDim2.new(1, -120, 1, 0), Font = Enum.Font.Gotham,
    Text = "Marks", TextColor3 = Theme.txt, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, Parent = marksRow, ZIndex = 4,
}), "TextColor3", "txt")
local marksVal = mk("TextLabel", {
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
    Size = UDim2.fromOffset(100, 16), Font = Enum.Font.GothamBold,
    Text = "0", TextColor3 = Color3.fromRGB(120, 220, 150), TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Right, Parent = marksRow, ZIndex = 4,
})
task.spawn(function()
    while gui.Parent do
        local m = LP:GetAttribute("TF_Marks")
        marksVal.Text = type(m) == "number" and string.format("%d", m) or "-"
        task.wait(0.5)
    end
end)

local cfgPage = makePage("Config")
section(cfgPage, 1, "THEME")
local swRow = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1,
    LayoutOrder = 2, Parent = cfgPage, ZIndex = 3,
})
for i, name in ipairs(THEME_ORDER) do
    local t = Themes[name]
    local b = mk("TextButton", {
        Position = UDim2.new((i - 1) / 4, 0, 0, 0), Size = UDim2.new(0.25, -4, 1, 0),
        BackgroundColor3 = t.accent, AutoButtonColor = false, Text = name,
        Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = t.bg0,
        BorderSizePixel = 0, Parent = swRow, ZIndex = 4,
    })
    corner(b, 7)
    stroke(b, t.accent2, 1, 0.35)
    pressFx(b, 0.92)
    b.Activated:Connect(function() applyTheme(name) end)
end

section(cfgPage, 3, "CONTROLS")
local keyRow = rowButton(cfgPage, 4)
th(mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
    Size = UDim2.new(1, -120, 1, 0), Font = Enum.Font.Gotham,
    Text = "Toggle Key", TextColor3 = Theme.txt, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, Parent = keyRow, ZIndex = 4,
}), "TextColor3", "txt")
local keyVal = mk("TextLabel", {
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
    Size = UDim2.fromOffset(110, 16), Font = Enum.Font.GothamBold,
    Text = Cfg.toggleKey, TextColor3 = Theme.accent2, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Right, Parent = keyRow, ZIndex = 4,
})
th(keyVal, "TextColor3", "accent2")
keyRow.Activated:Connect(function()
    capturing = true
    keyVal.Text = "press a key…"
    if doToast then doToast("Press a key to bind") end
end)
makeToggle(cfgPage, 5, "Click Sound", "sound", nil)

section(cfgPage, 6, "CONFIG")
local actRow = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1,
    LayoutOrder = 7, Parent = cfgPage, ZIndex = 3,
})
actionButton(actRow, 1, "Save", function()
    saveConfig()
    if doToast then doToast("Config saved") end
end)
actionButton(actRow, 2, "Load", function()
    loadConfig()
    applyMods()
    applyTheme(Cfg.theme, true)
    if keyVal then keyVal.Text = Cfg.toggleKey end
    if doToast then doToast("Config loaded") end
end)
actionButton(actRow, 3, "Reset", function()
    for k, v in pairs(CFG_DEFAULTS) do Cfg[k] = v end
    applyMods()
    applyTheme(Cfg.theme, true)
    if keyVal then keyVal.Text = Cfg.toggleKey end
    if doToast then doToast("Config reset") end
end)

local unloadRow = mk("TextButton", {
    Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = Theme.bg1,
    AutoButtonColor = false, Text = "Unload UI", Font = Enum.Font.GothamBold,
    TextSize = 12, TextColor3 = Color3.fromRGB(220, 90, 90), BorderSizePixel = 0,
    LayoutOrder = 8, Parent = cfgPage, ZIndex = 3,
})
corner(unloadRow, 8)
th(unloadRow, "BackgroundColor3", "bg1")
th(stroke(unloadRow, Theme.accent, 1, 0.86), "Color", "accent")
pressFx(unloadRow, 0.96)
unloadRow.Activated:Connect(function()
    if type(ge.RC_Unload) == "function" then pcall(ge.RC_Unload) end
end)

-- footer --------------------------------------------------------------------
local footer = mk("Frame", {
    AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0),
    Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = Theme.bg1,
    BorderSizePixel = 0, Parent = panel, ZIndex = 4,
})
th(footer, "BackgroundColor3", "bg1")
th(mk("Frame", {
    Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(1, 0, 0, 1),
    BackgroundColor3 = Theme.accent, BackgroundTransparency = 0.55, BorderSizePixel = 0, Parent = footer,
}), "BackgroundColor3", "accent")
local statusVal = mk("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0),
    Size = UDim2.new(1, -92, 1, 0), Font = Enum.Font.Gotham,
    RichText = true, Text = "", TextColor3 = Theme.muted, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, Parent = footer, ZIndex = 5,
})
th(statusVal, "TextColor3", "muted")
local fpsVal = mk("TextLabel", {
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
    Size = UDim2.fromOffset(70, 14), Font = Enum.Font.Gotham,
    Text = "60 fps", TextColor3 = Theme.muted, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Right, Parent = footer, ZIndex = 5,
})
th(fpsVal, "TextColor3", "muted")
task.spawn(function()
    local frames, t = 0, os.clock()
    RunService.RenderStepped:Connect(function()
        if not gui.Parent then return end
        frames = frames + 1
        if os.clock() - t >= 0.5 then
            fpsVal.Text = math.floor(frames / (os.clock() - t) + 0.5) .. " fps"
            frames, t = 0, os.clock()
        end
    end)
end)

local function hex(c)
    return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end
refreshStatus = function()
    local function dot(label, on)
        return string.format('<font color="%s">%s</font>', hex(on and Theme.accent or Theme.off), label)
    end
    statusVal.Text = dot("● AIM", Cfg.silent) .. "  " .. dot("● ESP", Cfg.esp) .. "  " .. dot("● RC", Cfg.noRecoil)
end
refreshToggles = function()
    for _, t in ipairs(toggleRefs) do
        local on = Cfg[t.key]
        t.sw.BackgroundColor3 = on and Theme.accent or Theme.off
        t.glow.BackgroundTransparency = on and 0.72 or 1
    end
    refreshStatus()
end

-- floating eye button -------------------------------------------------------
local float = mk("TextButton", {
    AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18),
    Size = UDim2.fromOffset(54, 54), BackgroundColor3 = Theme.bg0,
    AutoButtonColor = false, Text = "◉", Font = Enum.Font.GothamBold,
    TextSize = 24, TextColor3 = Theme.accent, BorderSizePixel = 0, Parent = gui, ZIndex = 60,
})
corner(float, 27)
th(float, "BackgroundColor3", "bg0")
th(float, "TextColor3", "accent")
th(stroke(float, Theme.accent, 1.6, 0.05), "Color", "accent")
pressFx(float, 0.9)
local fGlow = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromScale(1.7, 1.7), BackgroundColor3 = Theme.accent,
    BackgroundTransparency = 0.9, BorderSizePixel = 0, ZIndex = 0, Parent = float,
})
corner(fGlow, 9999)
th(fGlow, "BackgroundColor3", "accent")
task.spawn(function()
    while gui.Parent do
        TweenService:Create(fGlow, TweenInfo.new(1.4, Enum.EasingStyle.Sine), { BackgroundTransparency = 0.84 }):Play()
        task.wait(1.4)
        TweenService:Create(fGlow, TweenInfo.new(1.4, Enum.EasingStyle.Sine), { BackgroundTransparency = 0.93 }):Play()
        task.wait(1.4)
    end
end)

local ping = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
    ZIndex = 1, Parent = float,
})
corner(ping, 9999)
local pingStroke = stroke(ping, Theme.accent, 1.4, 0.15)
th(pingStroke, "Color", "accent")
task.spawn(function()
    while gui.Parent do
        ping.Size = UDim2.fromScale(1, 1)
        pingStroke.Transparency = 0.15
        TweenService:Create(ping, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(2.2, 2.2) }):Play()
        TweenService:Create(pingStroke, TweenInfo.new(1.5), { Transparency = 1 }):Play()
        task.wait(1.7)
    end
end)

-- toast ---------------------------------------------------------------------
local toastBox = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -88),
    Size = UDim2.fromOffset(180, 30), BackgroundColor3 = Theme.bg1,
    BackgroundTransparency = 1, BorderSizePixel = 0, Parent = gui, ZIndex = 70,
})
corner(toastBox, 8)
th(toastBox, "BackgroundColor3", "bg1")
local toastStroke = stroke(toastBox, Theme.accent, 1, 1)
th(toastStroke, "Color", "accent")
local toastLabel = mk("TextLabel", {
    BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Enum.Font.Gotham,
    Text = "", TextColor3 = Theme.txt, TextSize = 11, TextTransparency = 1,
    Parent = toastBox, ZIndex = 71,
})
th(toastLabel, "TextColor3", "txt")
local toastSeq = 0
doToast = function(msg)
    toastSeq = toastSeq + 1
    local my = toastSeq
    toastLabel.Text = msg
    toastBox.Size = UDim2.fromOffset(math.clamp(#msg * 7 + 34, 130, 300), 30)
    toastBox.Position = UDim2.new(0.5, 0, 1, -70)
    toastBox.BackgroundTransparency = 0.12
    toastLabel.TextTransparency = 0
    toastStroke.Transparency = 0.35
    TweenService:Create(toastBox, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Position = UDim2.new(0.5, 0, 1, -88),
    }):Play()
    task.delay(1.5, function()
        if toastSeq ~= my then return end
        TweenService:Create(toastBox, TweenInfo.new(0.25), {
            BackgroundTransparency = 1, Position = UDim2.new(0.5, 0, 1, -74),
        }):Play()
        TweenService:Create(toastLabel, TweenInfo.new(0.2), { TextTransparency = 1 }):Play()
        TweenService:Create(toastStroke, TweenInfo.new(0.2), { Transparency = 1 }):Play()
    end)
end

-- open / close --------------------------------------------------------------
local open = true
local function setOpen(v)
    open = v
    if v then
        panel.Visible = true
        glow.Visible = true
        panel.Rotation = 0
        panel.GroupTransparency = 1
        panelScale.Scale = 0.96
        glow.BackgroundTransparency = 0.97
        TweenService:Create(panel, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
        TweenService:Create(panelScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
        TweenService:Create(glow, TweenInfo.new(0.3), { BackgroundTransparency = 0.9 }):Play()
        TweenService:Create(float, TweenInfo.new(0.2), { TextColor3 = Theme.accent }):Play()
    else
        TweenService:Create(panel, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 }):Play()
        TweenService:Create(panelScale, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.96 }):Play()
        TweenService:Create(glow, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
        TweenService:Create(float, TweenInfo.new(0.2), { TextColor3 = Theme.muted }):Play()
        task.delay(0.24, function()
            if not open then
                panel.Visible = false
                panel.Rotation = 0
                glow.Visible = false
            end
        end)
    end
end
closeBtn.Activated:Connect(function() setOpen(false) end)

-- jelly drag ----------------------------------------------------------------
local jelly = { active = false, rot = 0, rv = 0, sc = 0, sv = 0 }
RunService.RenderStepped:Connect(function(dt)
    if not gui.Parent then return end
    if not jelly.active then return end
    dt = math.min(dt, 0.05)
    local k, c = 140, 6.5
    jelly.rv = jelly.rv + (-k * jelly.rot - c * jelly.rv) * dt
    jelly.rot = jelly.rot + jelly.rv * dt
    jelly.sv = jelly.sv + (-k * jelly.sc - c * jelly.sv) * dt
    jelly.sc = jelly.sc + jelly.sv * dt
    panel.Rotation = jelly.rot
    panelScale.Scale = 1 + jelly.sc
    if math.abs(jelly.rot) < 0.05 and math.abs(jelly.rv) < 0.2 and math.abs(jelly.sc) < 0.002 and math.abs(jelly.sv) < 0.05 then
        panel.Rotation = 0
        panelScale.Scale = 1
        jelly.active = false
    end
end)

local dragging, dragStart, startPos
local lastX, lastY, lastT, vx, vy = 0, 0, 0, 0, 0
local function beginDrag(input)
    if not (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then return end
    local cp, cs, p = closeBtn.AbsolutePosition, closeBtn.AbsoluteSize, input.Position
    if p.X >= cp.X and p.X <= cp.X + cs.X and p.Y >= cp.Y and p.Y <= cp.Y + cs.Y then return end
    dragging = true
    jelly.active = false
    dragStart = input.Position
    startPos = panel.Position
    lastX, lastY, lastT = input.Position.X, input.Position.Y, os.clock()
    vx, vy = 0, 0
    input.Changed:Connect(function()
        if input.UserInputState == Enum.UserInputState.End then
            dragging = false
            jelly.active = true
            jelly.rot = panel.Rotation
            jelly.sc = panelScale.Scale - 1
            jelly.rv = math.clamp(vx * 0.35, -70, 70)
            jelly.sv = 0
            return
        end
        if input.UserInputState ~= Enum.UserInputState.Change then return end
        local d = input.Position - dragStart
        panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        local now = os.clock()
        local dt = math.max(now - lastT, 1 / 240)
        vx = (input.Position.X - lastX) / dt
        vy = (input.Position.Y - lastY) / dt
        lastX, lastY, lastT = input.Position.X, input.Position.Y, now
        panel.Rotation = math.clamp(vx * 0.02, -8, 8)
        panelScale.Scale = 1 + math.clamp(math.abs(vy) * 0.00025, 0, 0.05)
    end)
end
header.InputBegan:Connect(beginDrag)

-- floating button drag + tap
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

-- keyboard: bind capture + toggle
UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if capturing then
        if input.UserInputType == Enum.UserInputType.Keyboard then
            Cfg.toggleKey = input.KeyCode.Name
            capturing = false
            if keyVal then keyVal.Text = Cfg.toggleKey end
            if doToast then doToast("Toggle key · " .. Cfg.toggleKey) end
            pcall(saveConfig)
        end
        return
    end
    local ok, key = pcall(function() return Enum.KeyCode[Cfg.toggleKey] end)
    if ok and key and input.KeyCode == key then
        setOpen(not open)
    end
end)

-- resize handling
local camConn = workspace.CurrentCamera and workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
    local vp = viewport()
    panel.Size = UDim2.fromOffset(math.min(560, vp.X * 0.94), math.min(382, vp.Y * 0.82))
end)

applyTheme(Cfg.theme, true)

-- ===========================================================================
-- FX PACK: bullet tracers, hit marker, hit sound, snaplines, chams
-- ===========================================================================
local FX = {}
FX.gui = makeScreen("RC_FX", 22, false)

-- hit marker: four diagonal ticks with a center gap
FX.hitFrame = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1, Visible = false,
    Parent = FX.gui, ZIndex = 5,
})
FX.hitScale = mk("UIScale", { Scale = 1 }, FX.hitFrame)
FX.hitSegs = {}
for _, t in ipairs({ { -1, -1, 45 }, { 1, 1, 45 }, { 1, -1, -45 }, { -1, 1, -45 } }) do
    local seg = mk("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, t[1] * 9, 0.5, t[2] * 9),
        Size = UDim2.fromOffset(2.5, 10), BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0, ZIndex = 6, Parent = FX.hitFrame,
    })
    seg.Rotation = t[3]
    FX.hitSegs[#FX.hitSegs + 1] = seg
end
FX.hitSeq = 0
function FX.showHitmarker(head)
    FX.hitSeq = FX.hitSeq + 1
    local my = FX.hitSeq
    local col = head and Color3.fromRGB(255, 84, 84) or Color3.new(1, 1, 1)
    for _, s in ipairs(FX.hitSegs) do s.BackgroundColor3 = col; s.BackgroundTransparency = 0 end
    FX.hitFrame.Visible = true
    FX.hitScale.Scale = 1.7
    TweenService:Create(FX.hitScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
    task.delay(0.12, function()
        if FX.hitSeq ~= my then return end
        for _, s in ipairs(FX.hitSegs) do
            TweenService:Create(s, TweenInfo.new(0.16), { BackgroundTransparency = 1 }):Play()
        end
        task.delay(0.18, function() if FX.hitSeq == my then FX.hitFrame.Visible = false end end)
    end)
end

-- kill feed (top-right, slides in, fades)
FX.killLabel = mk("TextLabel", {
    AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 120),
    Size = UDim2.fromOffset(280, 20), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, Text = "", TextColor3 = Theme.accent2,
    TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right,
    TextStrokeTransparency = 0.4, TextTransparency = 1, Parent = FX.gui, ZIndex = 6,
})
th(FX.killLabel, "TextColor3", "accent2")
FX.killSeq = 0
function FX.showKill(name)
    FX.killSeq = FX.killSeq + 1
    local my = FX.killSeq
    FX.killLabel.Text = "☠ KILL  \u{25B8}  " .. name
    FX.killLabel.TextTransparency = 0
    FX.killLabel.Position = UDim2.new(1, -16, 0, 120)
    TweenService:Create(FX.killLabel, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(1, -16, 0, 108) }):Play()
    task.delay(2.4, function()
        if FX.killSeq ~= my then return end
        TweenService:Create(FX.killLabel, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
    end)
end

-- sounds (volume/pitch differ per event; ids are config-driven)
FX.hitSnd = mk("Sound", { SoundId = Cfg.hitSoundId, Volume = 0.5, PlaybackSpeed = 1.5, Parent = game:GetService("SoundService") })
FX.headSnd = mk("Sound", { SoundId = Cfg.hitSoundId, Volume = 0.5, PlaybackSpeed = 2.1, Parent = game:GetService("SoundService") })
FX.killSnd = mk("Sound", { SoundId = Cfg.killSoundId, Volume = 0.5, PlaybackSpeed = 1.0, Parent = game:GetService("SoundService") })
function FX.vol()
    local v = tonumber(Cfg.fxVolume) or 50
    if v <= 1 then v = v * 100 end
    return math.clamp(v / 100, 0, 1)
end
function FX.playHit(head)
    if not Cfg.hitSound then return end
    local s = head and FX.headSnd or FX.hitSnd
    s.SoundId = Cfg.hitSoundId
    s.Volume = FX.vol()
    pcall(function() s:Play() end)
end
function FX.playKill()
    if not Cfg.hitSound then return end
    FX.killSnd.SoundId = Cfg.killSoundId
    FX.killSnd.Volume = FX.vol()
    pcall(function() FX.killSnd:Play() end)
end

-- 3D neon tracer from muzzle to impact
function FX.spawnTracer(from, to)
    local len = (to - from).Magnitude
    if len < 1 then return end
    local life = math.clamp((tonumber(Cfg.tracerLifeMs) or 160) / 1000, 0.03, 2)
    local width = math.clamp((tonumber(Cfg.tracerWidth) or 9) / 100, 0.01, 0.6)
    local p = Instance.new("Part")
    p.Anchored = true
    p.CanCollide = false
    p.CanQuery = false
    p.CanTouch = false
    p.Material = Enum.Material.Neon
    p.Color = Theme.accent2
    p.Transparency = 0.15
    p.Size = Vector3.new(width, width, len)
    p.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -len / 2)
    p.Parent = workspace
    TweenService:Create(p, TweenInfo.new(life), { Transparency = 1 }):Play()
    task.delay(life + 0.05, function() if p then p:Destroy() end end)
end

-- shot handler: called from the AimRay.shot wrapper with the final (post-aim) ray
FX.shotParams = RaycastParams.new()
FX.shotParams.FilterType = Enum.RaycastFilterType.Exclude
FX.shotParams.IgnoreWater = true
function FX.onShot(origin, dir)
    if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" or dir.Magnitude < 1e-3 then return end
    if not (Cfg.tracers or Cfg.hitmarker) then return end
    local d = dir.Unit
    local ignore = {}
    if LP.Character then ignore[#ignore + 1] = LP.Character end
    if workspace.CurrentCamera then ignore[#ignore + 1] = workspace.CurrentCamera end
    FX.shotParams.FilterDescendantsInstances = ignore
    local hit = workspace:Raycast(origin, d * 1000, FX.shotParams)
    local to = hit and hit.Position or (origin + d * 300)
    if Cfg.tracers then FX.spawnTracer(origin, to) end
    if Cfg.hitmarker and hit then
        local model = hit.Instance:FindFirstAncestorOfClass("Model")
        local pl = model and Players:GetPlayerFromCharacter(model)
        if pl and pl ~= LP and pl:GetAttribute("TF_InMatch") == true then
            local myTeam = localTeam()
            local friendly = Cfg.aimTeam and myTeam and pl:GetAttribute("TF_Team") == myTeam
            if not friendly then
                local head = hit.Instance.Name == "Head"
                FX.showHitmarker(head)
                FX.playHit(head)
                local hum = model:FindFirstChildOfClass("Humanoid")
                if hum then
                    task.delay(0.1, function()
                        if hum.Parent and hum.Health <= 0 then
                            FX.showKill(pl.Name)
                            FX.playKill()
                        end
                    end)
                end
            end
        end
    end
end
RC.onShot = FX.onShot

-- snaplines: bottom-center to each visible enemy
FX.SNAP_MAX = 24
FX.snapPool = {}
for i = 1, FX.SNAP_MAX do
    local ln = mk("Frame", {
        AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Theme.accent,
        BackgroundTransparency = 0.28, BorderSizePixel = 0, Visible = false,
        Parent = espHolder, ZIndex = 2,
    })
    th(ln, "BackgroundColor3", "accent")
    FX.snapPool[i] = ln
end
FX.snapConn = RunService.RenderStepped:Connect(function()
    local cam = workspace.CurrentCamera
    if not (Cfg.snapLines and cam and Cfg.esp) then
        for i = 1, FX.SNAP_MAX do FX.snapPool[i].Visible = false end
        return
    end
    local vp = cam.ViewportSize
    local from = Vector2.new(vp.X * 0.5, vp.Y)
    local myTeam = localTeam()
    local idx = 0
    for _, pl in ipairs(Players:GetPlayers()) do
        if idx >= FX.SNAP_MAX then break end
        if pl ~= LP and pl:GetAttribute("TF_InMatch") == true then
            local ch = pl.Character
            local hum = humanoidOf(ch)
            local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
            if hum and hum.Health > 0 and hrp then
                local skip = Cfg.espTeam and myTeam and pl:GetAttribute("TF_Team") == myTeam
                if not skip then
                    local sp, on = cam:WorldToViewportPoint(hrp.Position)
                    if sp.Z > 0 and on then
                        local b = Vector2.new(sp.X, sp.Y)
                        local d = b - from
                        local len = d.Magnitude
                        if len > 4 then
                            idx = idx + 1
                            local ln = FX.snapPool[idx]
                            ln.Position = UDim2.fromOffset(from.X, from.Y)
                            ln.Size = UDim2.fromOffset(len, 1)
                            ln.Rotation = math.deg(math.atan(d.Y, d.X))
                            ln.BackgroundColor3 = teamColor(pl)
                            ln.Visible = true
                        end
                    end
                end
            end
        end
    end
    for i = idx + 1, FX.SNAP_MAX do FX.snapPool[i].Visible = false end
end)

-- chams: through-wall Highlight per enemy, team-coloured fill + accent outline
FX.chams = {}
function FX.clearChams()
    for pl, h in pairs(FX.chams) do
        pcall(function() h:Destroy() end)
        FX.chams[pl] = nil
    end
end
task.spawn(function()
    while gui.Parent do
        if not Cfg.chams then
            FX.clearChams()
        else
            local myTeam = localTeam()
            local seen = {}
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl ~= LP and pl:GetAttribute("TF_InMatch") == true then
                    local ch = pl.Character
                    local hum = humanoidOf(ch)
                    local friendly = Cfg.espTeam and myTeam and pl:GetAttribute("TF_Team") == myTeam
                    if ch and hum and hum.Health > 0 and not friendly then
                        seen[pl] = true
                        local h = FX.chams[pl]
                        if not h or h.Parent ~= ch then
                            if h then pcall(function() h:Destroy() end) end
                            h = Instance.new("Highlight")
                            h.Name = "RC_Cham"
                            h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                            h.FillTransparency = 0.62
                            h.OutlineTransparency = 0.15
                            h.Parent = ch
                            FX.chams[pl] = h
                        end
                        h.FillColor = teamColor(pl)
                        h.OutlineColor = Theme.accent2
                    end
                end
            end
            for pl, h in pairs(FX.chams) do
                if not seen[pl] then pcall(function() h:Destroy() end); FX.chams[pl] = nil end
            end
        end
        task.wait(0.3)
    end
end)

RC.fxCleanup = function()
    if FX.snapConn then FX.snapConn:Disconnect() end
    pcall(FX.clearChams)
    for _, s in ipairs({ FX.hitSnd, FX.headSnd, FX.killSnd }) do pcall(function() s:Destroy() end) end
    pcall(function() FX.gui:Destroy() end)
end

-- unload
ge.RC_Unload = function()
    if type(ge.RC_SaveConfig) == "function" then pcall(ge.RC_SaveConfig) end
    if espConn then espConn:Disconnect() end
    if fovConn then fovConn:Disconnect() end
    if camConn then camConn:Disconnect() end
    if ge.RC_State and type(ge.RC_State.fxCleanup) == "function" then pcall(ge.RC_State.fxCleanup) end
    if ge.RC_State then ge.RC_State.onShot = nil end
    if ge.RC_State and ge.RC_State.Cfg then ge.RC_State.Cfg.silent = false end
    pcall(function() gui:Destroy() end)
    pcall(function() espGui:Destroy() end)
    pcall(function() fovGui:Destroy() end)
    if bgFolder then pcall(function() bgFolder:Destroy() end) end
end
