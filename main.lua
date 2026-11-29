-- Visual Aid with dropdown HUD (fixed dropdowns)
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Camera = workspace.CurrentCamera
local player = Players.LocalPlayer


local MENU_NAME = "adm hub"


local NAMES = {
    SectionAim    = "AIM ASSIST",
    SectionVisual = "esp",
    SectionWorld  = "WORLD",
    AimAssist     = "Aim assist",
    AimForHead    = "Aim for head",
    Strength      = "STRENGTH",
    Highlight     = "Highlight outline",
    NameTag       = "Name + distance",
    FeetMarker    = "Feet marker",
    Crosshair     = "Red dot crosshair",
    Fog           = "Remove fog",
    Brightness    = "Brighter world",
    Hint          = "Home toggle · Delete eject · Insert unstick",
}
-- ═══════════════════════════════════════════════════════════

-- ============ CONFIG ============
local CONFIG = {
    HighlightColor        = Color3.fromRGB(255, 0, 255),
    TeammateColor         = Color3.fromRGB(0, 140, 255),
    HighlightTransparency = 0.70,
    BillboardSize         = 24,
    MaxDistance           = 500,
    TracerColor           = Color3.fromRGB(255, 80, 80),
    CrosshairEnabled      = true,
    DotSize               = 3,
    DotColor              = Color3.fromRGB(255, 80, 80),
    AimAssistEnabled      = true,
    AimAssistRange        = 200,
    AimAssistFOV          = 12,
    AimAssistStrength     = 0.25,
    AimAssistMinStrength  = 0.05,
    AimAssistMaxStrength  = 0.80,
    AimAssistMaxPull      = 0.05,
    AimAssistPrediction   = 0.12,
    RequireLineOfSight    = true,
    AimForHead            = true,
    IgnoreTeammates       = true,
    IgnoreSameTeamName    = true,
    RemoveFog             = true,
    BrightnessEnabled     = true,
    AmbientValue          = 0.55,
    OutdoorAmbientValue   = 0.55,
    ExposureCompensation  = 0.35,
    EnvironmentDiffuseScale = 0.7,
    EnvironmentSpecularScale = 0.7,
    MENU_KEY              = Enum.KeyCode.Home,
    REMOVE_KEY            = Enum.KeyCode.Delete,
    UNSTICK_KEY           = Enum.KeyCode.Insert,
}

local INK = Color3.fromRGB(248, 250, 252)
local MUTED = Color3.fromRGB(151, 160, 174)
local ACCENT = Color3.fromRGB(245, 158, 11)
local MONO = Enum.Font.RobotoMono

local state = {
    Enabled = true, EnableHighlight = true, EnableBillboard = true, EnableTracer = true,
    AimAssistOn = CONFIG.AimAssistEnabled, FogRemoved = CONFIG.RemoveFog, BrightnessOn = CONFIG.BrightnessEnabled,
}

local tracking = {}
local connections = {}
local removed = false
local function track(conn) table.insert(connections, conn); return conn end

-- ============ HELPERS ============
local function isTeammate(p)
    if not CONFIG.IgnoreTeammates then return false end
    if p == player then return true end
    if player.Team and p.Team and player.Team == p.Team then return true end
    if CONFIG.IgnoreSameTeamName then
        local mt = player.Team and player.Team.Name
        local tt = p.Team and p.Team.Name
        if mt and tt and mt ~= "" and mt == tt then return true end
    end
    return false
end
local function getColorFor(p)
    if isTeammate(p) then return CONFIG.TeammateColor end
    return CONFIG.HighlightColor
end
local function getStrengthName(v)
    if v < 0.25 then return "SOFT"
    elseif v < 0.45 then return "MED"
    elseif v < 0.65 then return "STRONG"
    else return "SNAP"
    end
end

-- ============ FOG ============
local savedFog = { FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart, FogColor = Lighting.FogColor }
local existingAtmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
if existingAtmosphere then
    savedFog.Atmosphere = { Density = existingAtmosphere.Density, Haze = existingAtmosphere.Haze, Glare = existingAtmosphere.Glare }
end
local function setFogRemoved(remove)
    if remove then
        Lighting.FogEnd = 100000; Lighting.FogStart = 100000
        local atm = Lighting:FindFirstChildOfClass("Atmosphere")
        if atm then atm.Density = 0; atm.Haze = 0; atm.Glare = 0 end
    else
        Lighting.FogEnd = savedFog.FogEnd; Lighting.FogStart = savedFog.FogStart; Lighting.FogColor = savedFog.FogColor
        local atm = Lighting:FindFirstChildOfClass("Atmosphere")
        if atm and savedFog.Atmosphere then
            atm.Density = savedFog.Atmosphere.Density; atm.Haze = savedFog.Atmosphere.Haze; atm.Glare = savedFog.Atmosphere.Glare
        end
    end
end
task.spawn(function()
    while not removed do
        if state.FogRemoved then
            if Lighting.FogEnd < 90000 then Lighting.FogEnd = 100000; Lighting.FogStart = 100000 end
            local atm = Lighting:FindFirstChildOfClass("Atmosphere")
            if atm and atm.Density > 0.01 then atm.Density = 0; atm.Haze = 0; atm.Glare = 0 end
        end
        task.wait(1)
    end
end)

-- ============ BRIGHTNESS ============
local savedLighting = {
    Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
    ExposureCompensation = Lighting.ExposureCompensation, Brightness = Lighting.Brightness,
    EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
    EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
    ClockTime = Lighting.ClockTime,
}
local function setBrightness(on)
    if on then
        Lighting.Ambient = Color3.new(CONFIG.AmbientValue, CONFIG.AmbientValue, CONFIG.AmbientValue)
        Lighting.OutdoorAmbient = Color3.new(CONFIG.OutdoorAmbientValue, CONFIG.OutdoorAmbientValue, CONFIG.OutdoorAmbientValue)
        Lighting.ExposureCompensation = CONFIG.ExposureCompensation
        Lighting.EnvironmentDiffuseScale = CONFIG.EnvironmentDiffuseScale
        Lighting.EnvironmentSpecularScale = CONFIG.EnvironmentSpecularScale
        if Lighting.ClockTime < 6 or Lighting.ClockTime > 20 then Lighting.ClockTime = 12 end
    else
        Lighting.Ambient = savedLighting.Ambient; Lighting.OutdoorAmbient = savedLighting.OutdoorAmbient
        Lighting.ExposureCompensation = savedLighting.ExposureCompensation
        Lighting.EnvironmentDiffuseScale = savedLighting.EnvironmentDiffuseScale
        Lighting.EnvironmentSpecularScale = savedLighting.EnvironmentSpecularScale
        Lighting.ClockTime = savedLighting.ClockTime
    end
end
task.spawn(function()
    while not removed do
        if state.BrightnessOn then
            if Lighting.Ambient.R < CONFIG.AmbientValue * 0.6 then
                Lighting.Ambient = Color3.new(CONFIG.AmbientValue, CONFIG.AmbientValue, CONFIG.AmbientValue)
            end
            if Lighting.OutdoorAmbient.R < CONFIG.OutdoorAmbientValue * 0.6 then
                Lighting.OutdoorAmbient = Color3.new(CONFIG.OutdoorAmbientValue, CONFIG.OutdoorAmbientValue, CONFIG.OutdoorAmbientValue)
            end
        end
        task.wait(1)
    end
end)

-- ============ BUILDERS ============
local function makeHighlight(character, color)
    local hl = Instance.new("Highlight")
    hl.FillColor = color; hl.OutlineColor = color
    hl.FillTransparency = CONFIG.HighlightTransparency; hl.OutlineTransparency = 0
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Adornee = character; hl.Parent = character
    return hl
end
local function makeBillboard(character, p, color)
    local head = character:WaitForChild("Head", 2)
    if not head then return nil end
    local bb = Instance.new("BillboardGui")
    bb.Name = "VisualAidTag"
    bb.Size = UDim2.new(0, CONFIG.BillboardSize * 4, 0, CONFIG.BillboardSize * 1.4)
    bb.StudsOffset = Vector3.new(0, 2.5, 0); bb.AlwaysOnTop = true
    bb.MaxDistance = CONFIG.MaxDistance; bb.Adornee = head; bb.Parent = head
    local t = Instance.new("TextLabel")
    t.BackgroundTransparency = 1; t.Size = UDim2.new(1, 0, 1, 0)
    t.Font = Enum.Font.GothamBold; t.TextScaled = true
    t.TextColor3 = color; t.TextStrokeTransparency = 0; t.TextStrokeColor3 = Color3.new(0, 0, 0)
    t.Text = p.Name; t.Parent = bb
    task.spawn(function()
        while bb.Parent and character.Parent do
            local dist = (character:GetPivot().Position - Camera.CFrame.Position).Magnitude
            t.Text = string.format("%s\n[%d]", p.Name, math.floor(dist))
            task.wait(0.25)
        end
    end)
    return bb
end
local function makeTracer(character, color)
    local hrp = character:WaitForChild("HumanoidRootPart", 2)
    if not hrp then return nil end
    local bb = Instance.new("BillboardGui")
    bb.Name = "VisualAidTracer"
    bb.Size = UDim2.new(0, 8, 0, 8); bb.AlwaysOnTop = true
    bb.Adornee = hrp; bb.Parent = hrp
    local d = Instance.new("Frame")
    d.Size = UDim2.new(1, 0, 1, 0); d.BackgroundColor3 = color
    d.BorderSizePixel = 0; d.BackgroundTransparency = 0.1
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.5, 0); c.Parent = d
    d.Parent = bb
    return bb
end

-- ============ STATE APPLY ============
local function applyStateToPlayer(p, data)
    if removed then return end
    local char = p.Character
    if not char or not data then return end
    local color = getColorFor(p)
    local wantH = state.Enabled and state.EnableHighlight
    if wantH and not data.highlight then data.highlight = makeHighlight(char, color)
    elseif not wantH and data.highlight then data.highlight:Destroy(); data.highlight = nil
    elseif wantH and data.highlight then data.highlight.FillColor = color; data.highlight.OutlineColor = color end
    local wantB = state.Enabled and state.EnableBillboard
    if wantB and not data.billboard then data.billboard = makeBillboard(char, p, color)
    elseif not wantB and data.billboard then data.billboard:Destroy(); data.billboard = nil
    elseif wantB and data.billboard then
        local lbl = data.billboard:FindFirstChildOfClass("TextLabel")
        if lbl then lbl.TextColor3 = color end
    end
    local wantT = state.Enabled and state.EnableTracer
    if wantT and not data.tracer then data.tracer = makeTracer(char, color)
    elseif not wantT and data.tracer then data.tracer:Destroy(); data.tracer = nil
    elseif wantT and data.tracer then
        local f = data.tracer:FindFirstChildOfClass("Frame")
        if f then f.BackgroundColor3 = color end
    end
end
local function applyStateToAll()
    if removed then return end
    for p, data in pairs(tracking) do applyStateToPlayer(p, data) end
end

-- ============ PLAYER TRACKING ============
local function setupPlayer(p)
    if removed or p == player or tracking[p] then return end
    local data = {}
    tracking[p] = data
    local function onCharacter(char)
        if removed then return end
        if data.highlight then data.highlight:Destroy(); data.highlight = nil end
        if data.billboard then data.billboard:Destroy(); data.billboard = nil end
        if data.tracer then data.tracer:Destroy(); data.tracer = nil end
        task.spawn(function()
            char:WaitForChild("HumanoidRootPart", 2)
            if removed then return end
            applyStateToPlayer(p, data)
        end)
    end
    if p.Character then onCharacter(p.Character) end
    track(p.CharacterAdded:Connect(onCharacter))
    track(p:GetPropertyChangedSignal("Team"):Connect(function()
        if removed then return end
        applyStateToPlayer(p, data)
    end))
end
local function removePlayer(p)
    local data = tracking[p]
    if not data then return end
    if data.highlight then data.highlight:Destroy() end
    if data.billboard then data.billboard:Destroy() end
    if data.tracer then data.tracer:Destroy() end
    tracking[p] = nil
end
task.spawn(function()
    for _, p in ipairs(Players:GetPlayers()) do setupPlayer(p) end
end)
track(Players.PlayerAdded:Connect(setupPlayer))
track(Players.PlayerRemoving:Connect(removePlayer))
track(player:GetPropertyChangedSignal("Team"):Connect(function()
    if removed then return end
    applyStateToAll()
end))

-- ============ RED DOT ============
local crosshairGui = Instance.new("ScreenGui")
crosshairGui.Name = "VisualAidCrosshair"
crosshairGui.ResetOnSpawn = false
crosshairGui.IgnoreGuiInset = true
crosshairGui.DisplayOrder = 1000
crosshairGui.Parent = player:WaitForChild("PlayerGui")
local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0.5, 0.5); dot.Position = UDim2.new(0.5, 0, 0.5, 0)
dot.Size = UDim2.new(0, CONFIG.DotSize, 0, CONFIG.DotSize)
dot.BackgroundColor3 = CONFIG.DotColor; dot.BorderSizePixel = 0; dot.Parent = crosshairGui
local dotCorner = Instance.new("UICorner"); dotCorner.CornerRadius = UDim.new(0.5, 0); dotCorner.Parent = dot

track(RunService.RenderStepped:Connect(function()
    if removed then return end
    local mouseFree = UIS.MouseBehavior ~= Enum.MouseBehavior.LockCenter
    dot.Visible = CONFIG.CrosshairEnabled and state.Enabled and not mouseFree
end))

-- ============ AIM ASSIST ============
local cosFOV = math.cos(math.rad(CONFIG.AimAssistFOV))
local function getAimPart(char)
    if CONFIG.AimForHead then
        local head = char:FindFirstChild("Head")
        if head then return head end
    end
    return char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")
end
local function getAimPosition(char)
    local part = getAimPart(char)
    return part and part.Position
end
local function getPredicted(char, basePos)
    if CONFIG.AimAssistPrediction <= 0 then return basePos end
    local part = getAimPart(char)
    if not part then return basePos end
    local vel = part.AssemblyLinearVelocity or Vector3.zero
    local dist = (basePos - Camera.CFrame.Position).Magnitude
    local distScale = math.clamp(dist / 100, 0.5, 1.5)
    local lead = math.min(CONFIG.AimAssistPrediction * distScale, 0.15)
    return basePos + Vector3.new(vel.X * lead, vel.Y * lead * 0.3, vel.Z * lead)
end
local function isSeeThrough(part)
    if part.Material == Enum.Material.Glass or part.Material == Enum.Material.Grass
        or part.Material == Enum.Material.LeafyGrass or part.Material == Enum.Material.ForceField then return true end
    if part.Transparency > 0.4 then return true end
    if not part.CanCollide then return true end
    return false
end
local function hasLOS(myPos, targetPos, targetChar)
    if not CONFIG.RequireLineOfSight then return true end
    local targetPlayer = targetChar and Players:GetPlayerFromCharacter(targetChar)
    local dir = targetPos - myPos
    local dirUnit = dir.Unit
    local remaining = dir.Magnitude
    local origin = myPos
    local ignore = {player.Character}
    for _ = 1, 10 do
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = ignore
        params.IgnoreWater = true
        local result = workspace:Raycast(origin, dirUnit * remaining, params)
        if not result then return true end
        local hit = result.Instance
        local hitModel = hit:FindFirstAncestorOfClass("Model")
        local hitPlayer = hitModel and Players:GetPlayerFromCharacter(hitModel)
        if hitPlayer and hitPlayer == targetPlayer then return true end
        if isSeeThrough(hit) then
            table.insert(ignore, hit)
            origin = result.Position + dirUnit * 0.15
            remaining = (targetPos - origin).Magnitude
            if remaining <= 0.1 then return true end
        else
            return false
        end
    end
    return true
end
local function findBestTarget()
    local myPos = Camera.CFrame.Position
    local lookDir = Camera.CFrame.LookVector
    local best, bestScore = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player and not isTeammate(p) then
            local char = p.Character
            if char then
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then
                    local aimPos = getAimPosition(char)
                    if aimPos then
                        local toT = aimPos - myPos
                        local dist = toT.Magnitude
                        if dist <= CONFIG.AimAssistRange and dist > 0.1 then
                            local dotv = lookDir:Dot(toT.Unit)
                            if dotv >= cosFOV and hasLOS(myPos, aimPos, char) then
                                local score = (1 - dotv) * 10 + dist * 0.001
                                if score < bestScore then bestScore = score; best = p end
                            end
                        end
                    end
                end
            end
        end
    end
    return best
end
local currentTarget = nil
track(RunService.RenderStepped:Connect(function(dt)
    if removed then return end
    if not state.AimAssistOn or not state.Enabled then currentTarget = nil; return end
    if currentTarget then
        if isTeammate(currentTarget) then currentTarget = nil
        else
            local c = currentTarget.Character
            local h = c and c:FindFirstChildOfClass("Humanoid")
            if not h or h.Health <= 0 then currentTarget = nil end
        end
    end
    if not currentTarget then currentTarget = findBestTarget() end
    if math.random() < 0.05 then
        local nt = findBestTarget()
        if nt then currentTarget = nt end
    end
    if not currentTarget then return end
    local char = currentTarget.Character
    if not char then currentTarget = nil; return end
    local actual = getAimPosition(char)
    if not actual then currentTarget = nil; return end
    local myPos = Camera.CFrame.Position
    if not hasLOS(myPos, actual, char) then currentTarget = nil; return end
    local aimPos = getPredicted(char, actual)
    local toT = aimPos - myPos
    if toT.Magnitude < 0.1 then return end
    local curDir = Camera.CFrame.LookVector
    local wantDir = toT.Unit
    local dotv = math.clamp(curDir:Dot(wantDir), -1, 1)
    local angle = math.acos(dotv)
    if angle < 0.001 then return end

    local strength = math.max(CONFIG.AimAssistStrength, 0.01)
    local SNAP_THRESHOLD = 0.65
    if strength >= SNAP_THRESHOLD then
        local fraction = math.min(dt * 80, 1)
        local newDir = (curDir * (1 - fraction) + wantDir * fraction).Unit
        Camera.CFrame = CFrame.lookAt(myPos, myPos + newDir)
    else
        local tau = 0.1 / strength
        local fraction = math.min(dt / tau, 1)
        if angle > math.rad(5) then fraction = math.min(fraction * 1.5, 1) end
        local pull = math.min(angle * fraction, CONFIG.AimAssistMaxPull)
        local blend = pull / angle
        local newDir = (curDir * (1 - blend) + wantDir * blend).Unit
        Camera.CFrame = CFrame.lookAt(myPos, myPos + newDir)
    end
end))

-- ═══════════════════════════════════════════════════════════
-- HUD (fixed-size, manual layout)
-- ═══════════════════════════════════════════════════════════
local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end

local HUD_W = 320
local HUD_H = 420
local HANDLE_H = 26
local STATS_H = 34
local BODY_H = HUD_H - HANDLE_H - STATS_H

local hudGui = new("ScreenGui", {
    Name = "VisualAidHUD", ResetOnSpawn = false,
    IgnoreGuiInset = true, DisplayOrder = 999,
}, player:WaitForChild("PlayerGui"))

local frame = new("Frame", {
    Size = UDim2.fromOffset(HUD_W, HUD_H),
    Position = UDim2.new(1, -HUD_W - 24, 0, 24),
    BackgroundColor3 = Color3.fromRGB(22, 24, 30),
    BorderSizePixel = 0, Visible = true,
}, hudGui)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, frame)
new("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(18, 20, 24), Color3.fromRGB(28, 32, 38)),
    Rotation = 90,
}, frame)

-- Handle
local handle = new("Frame", {
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.fromOffset(244, HANDLE_H),
    BackgroundTransparency = 1, Active = true,
}, frame)
local gripFrame = new("Frame", {
    Position = UDim2.fromOffset(118, 6), Size = UDim2.fromOffset(28, 3),
    BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.78,
    BorderSizePixel = 0,
}, handle)
new("UICorner", { CornerRadius = UDim.new(0, 2) }, gripFrame)

local titleLabel = new("TextLabel", {
    Text = MENU_NAME, Position = UDim2.fromOffset(14, 0),
    Size = UDim2.fromOffset(180, HANDLE_H),
    BackgroundTransparency = 1, TextSize = 11, Font = MONO, TextColor3 = MUTED,
    TextXAlignment = Enum.TextXAlignment.Left,
}, handle)

-- Icon buttons
local function iconButton(glyph, x)
    local b = new("TextButton", {
        Text = glyph, Position = UDim2.fromOffset(x, 2),
        Size = UDim2.fromOffset(22, 22),
        BackgroundTransparency = 1, TextSize = 16,
        Font = Enum.Font.Gotham, TextColor3 = MUTED, AutoButtonColor = false,
    }, frame)
    new("UICorner", { CornerRadius = UDim.new(0, 4) }, b)
    b.MouseEnter:Connect(function()
        TweenService:Create(b, TweenInfo.new(0.1), { TextColor3 = INK, BackgroundTransparency = 0.88 }):Play()
    end)
    b.MouseLeave:Connect(function()
        TweenService:Create(b, TweenInfo.new(0.1), { TextColor3 = MUTED, BackgroundTransparency = 1 }):Play()
    end)
    return b
end
local powerBtn = iconButton("⏻", 244)
local minBtn = iconButton("–", 268)
local closeBtn = iconButton("×", 292)

-- Body
local body = new("ScrollingFrame", {
    Position = UDim2.fromOffset(0, HANDLE_H),
    Size = UDim2.fromOffset(HUD_W, BODY_H),
    BackgroundTransparency = 1, BorderSizePixel = 0,
    ScrollBarThickness = 2, ScrollBarImageColor3 = MUTED,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    ScrollingDirection = Enum.ScrollingDirection.Y,
}, frame)

-- Stats bar
local statsBar = new("Frame", {
    Position = UDim2.fromOffset(0, HANDLE_H + BODY_H),
    Size = UDim2.fromOffset(HUD_W, STATS_H),
    BackgroundTransparency = 1, BorderSizePixel = 0,
}, frame)
new("Frame", {
    Position = UDim2.fromOffset(14, 0), Size = UDim2.fromOffset(292, 1),
    BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.91,
    BorderSizePixel = 0,
}, statsBar)

local function txt(parent, str, x, y, w, h, size, font, color, align)
    return new("TextLabel", {
        Text = str, Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1,
        TextSize = size, Font = font, TextColor3 = color,
        TextXAlignment = align or Enum.TextXAlignment.Left,
    }, parent)
end

txt(statsBar, "FPS", 14, 6, 90, 12, 10, MONO, MUTED)
txt(statsBar, "PING", 114, 6, 90, 12, 10, MONO, MUTED)
txt(statsBar, "POS X, Z", 214, 6, 92, 12, 10, MONO, MUTED)
local fpsLabel = txt(statsBar, "--", 14, 18, 90, 14, 12, MONO, INK)
local pingLabel = txt(statsBar, "-- ms", 114, 18, 90, 14, 12, MONO, INK)
local posLabel = txt(statsBar, "--", 214, 18, 92, 14, 12, MONO, INK)

-- ═══════════════════════════════════════════════════════════
-- MANUAL LAYOUT FOR SECTIONS (fixed key mismatch)
-- ═══════════════════════════════════════════════════════════
local SECTIONS = {
    AIM    = "AIM ASSIST",
    VISUAL = "VISUAL AID",
    WORLD  = "WORLD",
}

local sectionExpanded = {
    [SECTIONS.AIM] = false,
    [SECTIONS.VISUAL] = false,
    [SECTIONS.WORLD] = false,
}
local layoutRows = {}

local function recalcLayout()
    local y = 6
    for _, entry in ipairs(layoutRows) do
        local show = (entry.section == nil) or (sectionExpanded[entry.section] == true)
        entry.row.Visible = show
        if show then
            entry.row.Position = UDim2.fromOffset(14, y)
            y = y + entry.height + 2
        end
    end
    body.CanvasSize = UDim2.new(0, 0, 0, y + 8)
end

local function addSectionHeader(sectionKey, displayText, startExpanded)
    sectionExpanded[sectionKey] = startExpanded or false

    local header = new("TextButton", {
        Text = (startExpanded and "▼  " or "▶  ") .. displayText,
        BackgroundTransparency = 1, AutoButtonColor = false,
        Size = UDim2.new(1, 0, 0, 20),
        Font = MONO, TextSize = 11,
        TextColor3 = startExpanded and INK or MUTED,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, body)
    header.MouseEnter:Connect(function()
        if not sectionExpanded[sectionKey] then
            TweenService:Create(header, TweenInfo.new(0.1), { TextColor3 = INK }):Play()
        end
    end)
    header.MouseLeave:Connect(function()
        if not sectionExpanded[sectionKey] then
            TweenService:Create(header, TweenInfo.new(0.1), { TextColor3 = MUTED }):Play()
        end
    end)
    header.MouseButton1Click:Connect(function()
        if removed then return end
        sectionExpanded[sectionKey] = not sectionExpanded[sectionKey]
        header.Text = (sectionExpanded[sectionKey] and "▼  " or "▶  ") .. displayText
        header.TextColor3 = sectionExpanded[sectionKey] and INK or MUTED
        recalcLayout()
    end)
    table.insert(layoutRows, {row = header, section = nil, height = 20})
    return header
end

local function addToggleRow(sectionKey, label, getter, setter)
    local row = new("TextButton", {
        Text = "", BackgroundTransparency = 1, AutoButtonColor = false,
        Size = UDim2.new(1, 0, 0, 18),
    }, body)
    local ind = new("Frame", {
        Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(6, 6),
        BackgroundColor3 = MUTED, BorderSizePixel = 0,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(0, 3) }, ind)
    local lbl = new("TextLabel", {
        Text = label, Position = UDim2.fromOffset(24, 0),
        Size = UDim2.new(1, -24, 1, 0), BackgroundTransparency = 1,
        TextSize = 11, Font = MONO, TextColor3 = MUTED,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local function refresh()
        local on = getter()
        ind.BackgroundColor3 = on and ACCENT or MUTED
        ind.BackgroundTransparency = on and 0 or 0.6
        lbl.TextColor3 = on and INK or MUTED
    end
    row.MouseButton1Click:Connect(function()
        if removed then return end
        setter(not getter())
        refresh()
    end)
    refresh()
    table.insert(layoutRows, {row = row, section = sectionKey, height = 18})
    return row
end

local function addSliderRow(sectionKey)
    local row = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24),
    }, body)
    local lbl = new("TextLabel", {
        Text = NAMES.Strength .. ": " .. getStrengthName(CONFIG.AimAssistStrength),
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(1, -10, 0, 12), BackgroundTransparency = 1,
        TextSize = 10, Font = MONO, TextColor3 = MUTED,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local barBg = new("Frame", {
        Position = UDim2.fromOffset(10, 15), Size = UDim2.new(1, -20, 0, 3),
        BackgroundColor3 = Color3.fromRGB(60, 60, 70), BorderSizePixel = 0,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, barBg)
    local fill = new("Frame", {
        Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0,
    }, barBg)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)

    local hit = new("TextButton", {
        Text = "", BackgroundTransparency = 1, AutoButtonColor = false,
        Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 12),
    }, row)

    local sliderDragging = false
    local function setFromX(absX)
        local bgAbs = barBg.AbsolutePosition
        local bgSize = barBg.AbsoluteSize
        if bgSize.X <= 0 then return end
        local rel = math.clamp((absX - bgAbs.X) / bgSize.X, 0, 1)
        local s = CONFIG.AimAssistMinStrength + rel * (CONFIG.AimAssistMaxStrength - CONFIG.AimAssistMinStrength)
        CONFIG.AimAssistStrength = s
        fill.Size = UDim2.fromScale(rel, 1)
        lbl.Text = NAMES.Strength .. ": " .. getStrengthName(s)
    end
    hit.InputBegan:Connect(function(input)
        if removed then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            sliderDragging = true
            setFromX(input.Position.X)
        end
    end)
    track(UIS.InputChanged:Connect(function(input)
        if removed then return end
        if sliderDragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            setFromX(input.Position.X)
        end
    end))
    track(UIS.InputEnded:Connect(function(input)
        if removed then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            sliderDragging = false
        end
    end))
    table.insert(layoutRows, {row = row, section = sectionKey, height = 24})
    return row
end

local function addHintRow()
    local row = new("TextLabel", {
        Text = NAMES.Hint,
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14),
        TextSize = 10, Font = MONO, TextColor3 = MUTED,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, body)
    table.insert(layoutRows, {row = row, section = nil, height = 14})
end

-- ═══════════════════════════════════════════════════════════
-- BUILD SECTIONS
-- ═══════════════════════════════════════════════════════════

-- AIM ASSIST (starts expanded)
addSectionHeader(SECTIONS.AIM, NAMES.SectionAim, true)
addToggleRow(SECTIONS.AIM, NAMES.AimAssist,
    function() return state.AimAssistOn end,
    function(v) state.AimAssistOn = v end)
addToggleRow(SECTIONS.AIM, NAMES.AimForHead,
    function() return CONFIG.AimForHead end,
    function(v) CONFIG.AimForHead = v end)
addSliderRow(SECTIONS.AIM)

-- VISUAL AID (starts collapsed)
addSectionHeader(SECTIONS.VISUAL, NAMES.SectionVisual, false)
addToggleRow(SECTIONS.VISUAL, NAMES.Highlight,
    function() return state.EnableHighlight end,
    function(v) state.EnableHighlight = v; applyStateToAll() end)
addToggleRow(SECTIONS.VISUAL, NAMES.NameTag,
    function() return state.EnableBillboard end,
    function(v) state.EnableBillboard = v; applyStateToAll() end)
addToggleRow(SECTIONS.VISUAL, NAMES.FeetMarker,
    function() return state.EnableTracer end,
    function(v) state.EnableTracer = v; applyStateToAll() end)
addToggleRow(SECTIONS.VISUAL, NAMES.Crosshair,
    function() return CONFIG.CrosshairEnabled end,
    function(v) CONFIG.CrosshairEnabled = v end)

-- WORLD (starts collapsed)
addSectionHeader(SECTIONS.WORLD, NAMES.SectionWorld, false)
addToggleRow(SECTIONS.WORLD, NAMES.Fog,
    function() return state.FogRemoved end,
    function(v) state.FogRemoved = v; setFogRemoved(v) end)
addToggleRow(SECTIONS.WORLD, NAMES.Brightness,
    function() return state.BrightnessOn end,
    function(v) state.BrightnessOn = v; setBrightness(v) end)

addHintRow()
recalcLayout()

-- ═══════════════════════════════════════════════════════════
-- DRAGGING
-- ═══════════════════════════════════════════════════════════
local dragging, dragStart, startPos
handle.InputBegan:Connect(function(input)
    local t = input.UserInputType
    if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
        dragging, dragStart, startPos = true, input.Position, frame.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
UIS.InputChanged:Connect(function(input)
    local t = input.UserInputType
    if dragging and (t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch) then
        local d = input.Position - dragStart
        frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
            startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)

-- ═══════════════════════════════════════════════════════════
-- MINIMIZE
-- ═══════════════════════════════════════════════════════════
local minimized = false
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    if minimized then
        body.Visible = false
        statsBar.Visible = false
        frame.Size = UDim2.fromOffset(HUD_W, HANDLE_H)
    else
        body.Visible = true
        statsBar.Visible = true
        frame.Size = UDim2.fromOffset(HUD_W, HUD_H)
    end
end)

-- ═══════════════════════════════════════════════════════════
-- POWER BUTTON
-- ═══════════════════════════════════════════════════════════
local function refreshPower()
    powerBtn.TextColor3 = state.Enabled and ACCENT or Color3.fromRGB(200, 60, 60)
end
powerBtn.MouseButton1Click:Connect(function()
    state.Enabled = not state.Enabled
    applyStateToAll()
    refreshPower()
end)
refreshPower()

-- ═══════════════════════════════════════════════════════════
-- STATS UPDATER
-- ═══════════════════════════════════════════════════════════
local statFrames, statLast = 0, os.clock()
track(RunService.RenderStepped:Connect(function()
    if removed then return end
    statFrames += 1
    local now = os.clock()
    if now - statLast >= 0.5 then
        fpsLabel.Text = tostring(math.floor(statFrames / (now - statLast) + 0.5))
        pingLabel.Text = math.floor(player:GetNetworkPing() * 1000 + 0.5) .. " ms"
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        posLabel.Text = root
            and (math.floor(root.Position.X + 0.5) .. ", " .. math.floor(root.Position.Z + 0.5)) or "--"
        statFrames, statLast = 0, now
    end
end))

-- ═══════════════════════════════════════════════════════════
-- EJECT
-- ═══════════════════════════════════════════════════════════
local function fullyRemove()
    if removed then return end
    removed = true
    setFogRemoved(false)
    Lighting.Ambient = savedLighting.Ambient
    Lighting.OutdoorAmbient = savedLighting.OutdoorAmbient
    Lighting.ExposureCompensation = savedLighting.ExposureCompensation
    Lighting.EnvironmentDiffuseScale = savedLighting.EnvironmentDiffuseScale
    Lighting.EnvironmentSpecularScale = savedLighting.EnvironmentSpecularScale
    Lighting.ClockTime = savedLighting.ClockTime
    for _, data in pairs(tracking) do
        if data.highlight then data.highlight:Destroy() end
        if data.billboard then data.billboard:Destroy() end
        if data.tracer then data.tracer:Destroy() end
    end
    tracking = {}
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "VisualAidTag" or obj.Name == "VisualAidTracer" then
            obj:Destroy()
        end
    end
    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    connections = {}
    hudGui:Destroy()
    crosshairGui:Destroy()
    print("[" .. MENU_NAME .. "] Fully removed.")
end
closeBtn.MouseButton1Click:Connect(fullyRemove)

-- ═══════════════════════════════════════════════════════════
-- UNSTICK
-- ═══════════════════════════════════════════════════════════
local function safeUnstick()
    UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
    UIS.MouseIconEnabled = false
    Camera.CameraType = Enum.CameraType.Custom
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        if hum.WalkSpeed == 0 then hum.WalkSpeed = 16 end
        if hum.PlatformStand then hum.PlatformStand = false end
        local s = hum:GetState()
        if s == Enum.HumanoidStateType.Physics then
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end
        Camera.CameraSubject = hum
    end
end

-- ═══════════════════════════════════════════════════════════
-- KEYBINDS
-- ═══════════════════════════════════════════════════════════
track(UIS.InputBegan:Connect(function(input, processed)
    if removed then return end
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    if input.KeyCode == CONFIG.MENU_KEY then
        frame.Visible = not frame.Visible
    elseif input.KeyCode == CONFIG.REMOVE_KEY then
        fullyRemove()
    elseif input.KeyCode == CONFIG.UNSTICK_KEY then
        safeUnstick()
    end
end))

-- ═══════════════════════════════════════════════════════════
-- INIT
-- ═══════════════════════════════════════════════════════════
setFogRemoved(state.FogRemoved)
setBrightness(state.BrightnessOn)
applyStateToAll()
print("[" .. MENU_NAME .. "] Loaded in " .. string.format("%.2f", os.clock()) .. "s")
