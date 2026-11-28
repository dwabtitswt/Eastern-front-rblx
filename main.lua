
-- Visual Aid - head aim + ammo counter + unified red-dot cursor
local scriptStartTime = os.clock()

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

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

    ShowAmmoCounter       = true,
    AmmoLabelPos          = UDim2.new(1, -220, 1, -160),
    AmmoLabelSize         = UDim2.new(0, 200, 0, 60),
    AmmoLabelFontSize     = 42,

    MENU_KEY              = Enum.KeyCode.Home,
    REMOVE_KEY            = Enum.KeyCode.Delete,
    UNSTICK_KEY           = Enum.KeyCode.Insert,
}
-- =================================

local state = {
    Enabled = true, EnableHighlight = true, EnableBillboard = true, EnableTracer = true,
    AimAssistOn = CONFIG.AimAssistEnabled, FogRemoved = CONFIG.RemoveFog, BrightnessOn = CONFIG.BrightnessEnabled,
}

local tracking = {}
local connections = {}
local removed = false

local function track(conn)
    table.insert(connections, conn)
    return conn
end

-- ============ TEAM ============
local function isTeammate(player)
    if not CONFIG.IgnoreTeammates then return false end
    if player == LocalPlayer then return true end
    if LocalPlayer.Team and player.Team and LocalPlayer.Team == player.Team then return true end

    if CONFIG.IgnoreSameTeamName then
        local mt = LocalPlayer.Team and LocalPlayer.Team.Name
        local tt = player.Team and player.Team.Name
        if mt and tt and mt ~= "" and mt == tt then return true end
    end

    return false
end

local function getColorFor(player)
    if isTeammate(player) then return CONFIG.TeammateColor end
    return CONFIG.HighlightColor
end

-- ============ STRENGTH NAMES ============
local function getStrengthName(value)
    if value < 0.25 then return "Soft"
    elseif value < 0.45 then return "Medium"
    elseif value < 0.65 then return "Strong"
    else return "Hard"
    end
end

-- ============ FOG ============
local savedFog = {
    FogEnd = Lighting.FogEnd,
    FogStart = Lighting.FogStart,
    FogColor = Lighting.FogColor
}

local existingAtmosphere = Lighting:FindFirstChildOfClass("Atmosphere")

if existingAtmosphere then
    savedFog.Atmosphere = {
        Density = existingAtmosphere.Density,
        Haze = existingAtmosphere.Haze,
        Glare = existingAtmosphere.Glare
    }
end

local function setFogRemoved(remove)
    if remove then
        Lighting.FogEnd = 100000
        Lighting.FogStart = 100000

        local atm = Lighting:FindFirstChildOfClass("Atmosphere")
        if atm then
            atm.Density = 0
            atm.Haze = 0
            atm.Glare = 0
        end
    else
        Lighting.FogEnd = savedFog.FogEnd
        Lighting.FogStart = savedFog.FogStart
        Lighting.FogColor = savedFog.FogColor

        local atm = Lighting:FindFirstChildOfClass("Atmosphere")
        if atm and savedFog.Atmosphere then
            atm.Density = savedFog.Atmosphere.Density
            atm.Haze = savedFog.Atmosphere.Haze
            atm.Glare = savedFog.Atmosphere.Glare
        end
    end
end

task.spawn(function()
    while not removed do
        if state.FogRemoved then
            if Lighting.FogEnd < 90000 then
                Lighting.FogEnd = 100000
                Lighting.FogStart = 100000
            end

            local atm = Lighting:FindFirstChildOfClass("Atmosphere")
            if atm and atm.Density > 0.01 then
                atm.Density = 0
                atm.Haze = 0
                atm.Glare = 0
            end
        end

        task.wait(1)
    end
end)

-- ============ BRIGHTNESS ============
local savedLighting = {
    Ambient = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient,
    ExposureCompensation = Lighting.ExposureCompensation,
    Brightness = Lighting.Brightness,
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

        if Lighting.ClockTime < 6 or Lighting.ClockTime > 20 then
            Lighting.ClockTime = 12
        end
    else
        Lighting.Ambient = savedLighting.Ambient
        Lighting.OutdoorAmbient = savedLighting.OutdoorAmbient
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
    hl.FillColor = color
    hl.OutlineColor = color
    hl.FillTransparency = CONFIG.HighlightTransparency
    hl.OutlineTransparency = 0
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Adornee = character
    hl.Parent = character
    return hl
end

-- CHANGE 3: Head wait reduced from 5 seconds to 2 seconds
local function makeBillboard(character, player, color)
    local head = character:WaitForChild("Head", 2)
    if not head then return nil end

    local bb = Instance.new("BillboardGui")
    bb.Name = "VisualAidTag"
    bb.Size = UDim2.new(0, CONFIG.BillboardSize * 4, 0, CONFIG.BillboardSize * 1.4)
    bb.StudsOffset = Vector3.new(0, 2.5, 0)
    bb.AlwaysOnTop = true
    bb.MaxDistance = CONFIG.MaxDistance
    bb.Adornee = head
    bb.Parent = head

    local text = Instance.new("TextLabel")
    text.BackgroundTransparency = 1
    text.Size = UDim2.new(1, 0, 1, 0)
    text.Font = Enum.Font.GothamBold
    text.TextScaled = true
    text.TextColor3 = color
    text.TextStrokeTransparency = 0
    text.TextStrokeColor3 = Color3.new(0, 0, 0)
    text.Text = player.Name
    text.Parent = bb

    task.spawn(function()
        while bb.Parent and character.Parent do
            local dist = (character:GetPivot().Position - Camera.CFrame.Position).Magnitude
            text.Text = string.format("%s\n[%d]", player.Name, math.floor(dist))
            task.wait(0.25)
        end
    end)

    return bb
end

-- CHANGE 4: HumanoidRootPart wait reduced from 5 seconds to 2 seconds
local function makeTracer(character, color)
    local hrp = character:WaitForChild("HumanoidRootPart", 2)
    if not hrp then return nil end

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "VisualAidTracer"
    billboard.Size = UDim2.new(0, 8, 0, 8)
    billboard.AlwaysOnTop = true
    billboard.Adornee = hrp
    billboard.Parent = hrp

    local dot2 = Instance.new("Frame")
    dot2.Size = UDim2.new(1, 0, 1, 0)
    dot2.BackgroundColor3 = color
    dot2.BorderSizePixel = 0
    dot2.BackgroundTransparency = 0.1

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0.5, 0)
    corner.Parent = dot2
    dot2.Parent = billboard

    return billboard
end

-- ============ STATE APPLY ============
local function applyStateToPlayer(player, data)
    if removed then return end

    local character = player.Character
    if not character or not data then return end

    local color = getColorFor(player)
    local wantH = state.Enabled and state.EnableHighlight

    if wantH and not data.highlight then
        data.highlight = makeHighlight(character, color)
    elseif not wantH and data.highlight then
        data.highlight:Destroy()
        data.highlight = nil
    elseif wantH and data.highlight then
        data.highlight.FillColor = color
        data.highlight.OutlineColor = color
    end

    local wantB = state.Enabled and state.EnableBillboard

    if wantB and not data.billboard then
        data.billboard = makeBillboard(character, player, color)
    elseif not wantB and data.billboard then
        data.billboard:Destroy()
        data.billboard = nil
    elseif wantB and data.billboard then
        local lbl = data.billboard:FindFirstChildOfClass("TextLabel")
        if lbl then lbl.TextColor3 = color end
    end

    local wantT = state.Enabled and state.EnableTracer

    if wantT and not data.tracer then
        data.tracer = makeTracer(character, color)
    elseif not wantT and data.tracer then
        data.tracer:Destroy()
        data.tracer = nil
    elseif wantT and data.tracer then
        local f = data.tracer:FindFirstChildOfClass("Frame")
        if f then f.BackgroundColor3 = color end
    end
end

local function applyStateToAll()
    if removed then return end
    for player, data in pairs(tracking) do
        applyStateToPlayer(player, data)
    end
end

-- ============ PLAYER TRACKING ============
local function setupPlayer(player)
    if removed or player == LocalPlayer or tracking[player] then return end

    local data = {}
    tracking[player] = data

    -- CHANGE 2: Character setup no longer blocks the calling thread
    local function onCharacter(character)
        if removed then return end

        if data.highlight then
            data.highlight:Destroy()
            data.highlight = nil
        end

        if data.billboard then
            data.billboard:Destroy()
            data.billboard = nil
        end

        if data.tracer then
            data.tracer:Destroy()
            data.tracer = nil
        end

        task.spawn(function()
            character:WaitForChild("HumanoidRootPart", 2)

            if removed then return end

            applyStateToPlayer(player, data)
        end)
    end

    if player.Character then
        onCharacter(player.Character)
    end

    track(player.CharacterAdded:Connect(onCharacter))

    track(player:GetPropertyChangedSignal("Team"):Connect(function()
        if removed then return end
        applyStateToPlayer(player, data)
    end))
end

local function removePlayer(player)
    local data = tracking[player]
    if not data then return end

    if data.highlight then data.highlight:Destroy() end
    if data.billboard then data.billboard:Destroy() end
    if data.tracer then data.tracer:Destroy() end

    tracking[player] = nil
end

-- CHANGE 1: Spawn the initial player loop
task.spawn(function()
    for _, p in ipairs(Players:GetPlayers()) do
        setupPlayer(p)
    end
end)

track(Players.PlayerAdded:Connect(setupPlayer))
track(Players.PlayerRemoving:Connect(removePlayer))

track(LocalPlayer:GetPropertyChangedSignal("Team"):Connect(function()
    if removed then return end
    applyStateToAll()
end))

-- ============ RED DOT (also acts as cursor) ============
local crosshairGui = Instance.new("ScreenGui")
crosshairGui.Name = "VisualAidCrosshair"
crosshairGui.ResetOnSpawn = false
crosshairGui.IgnoreGuiInset = true
crosshairGui.DisplayOrder = 1000
crosshairGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local dot = Instance.new("Frame")
dot.Name = "Dot"
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.new(0.5, 0, 0.5, 0)
dot.Size = UDim2.new(0, CONFIG.DotSize, 0, CONFIG.DotSize)
dot.BackgroundColor3 = CONFIG.DotColor
dot.BorderSizePixel = 0
dot.Parent = crosshairGui

local dotCorner = Instance.new("UICorner")
dotCorner.CornerRadius = UDim.new(0.5, 0)
dotCorner.Parent = dot

local dotStroke = Instance.new("UIStroke")
dotStroke.Color = Color3.fromRGB(255, 255, 255)
dotStroke.Thickness = 1.5
dotStroke.Transparency = 1
dotStroke.Parent = dot

-- ============ AMMO COUNTER ============
local ammoGui = Instance.new("ScreenGui")
ammoGui.Name = "VisualAidAmmo"
ammoGui.ResetOnSpawn = false
ammoGui.IgnoreGuiInset = true
ammoGui.DisplayOrder = 1000
ammoGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local ammoLabel = Instance.new("TextLabel")
ammoLabel.Name = "AmmoLabel"
ammoLabel.Size = CONFIG.AmmoLabelSize
ammoLabel.Position = CONFIG.AmmoLabelPos
ammoLabel.BackgroundTransparency = 1
ammoLabel.Font = Enum.Font.GothamBold
ammoLabel.TextSize = CONFIG.AmmoLabelFontSize
ammoLabel.TextColor3 = Color3.new(1, 1, 1)
ammoLabel.TextStrokeTransparency = 0
ammoLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
ammoLabel.TextXAlignment = Enum.TextXAlignment.Right
ammoLabel.TextYAlignment = Enum.TextYAlignment.Center
ammoLabel.Text = ""
ammoLabel.Visible = false
ammoLabel.Parent = ammoGui

local AMMO_NAME_HINTS = {"ammo", "bullet", "clip", "mag", "round", "shot"}

local function nameLooksLikeAmmo(name)
    local lower = name:lower()

    for _, hint in ipairs(AMMO_NAME_HINTS) do
        if lower:find(hint) then return true end
    end

    return false
end

local cachedAmmoLabel = nil

local function scanForAmmo()
    if cachedAmmoLabel and cachedAmmoLabel.Parent and cachedAmmoLabel.Visible then
        local t = cachedAmmoLabel.Text
        if t:match("%d") then return t end
        cachedAmmoLabel = nil
    end

    cachedAmmoLabel = nil

    local char = LocalPlayer.Character
    local tool = char and char:FindFirstChildOfClass("Tool")

    if tool then
        for _, name in ipairs({
            "Ammo", "CurrentAmmo", "Clip", "Magazine", "Bullets",
            "AmmoCount", "Current", "Rounds", "RoundsInMag"
        }) do
            local ok, val = pcall(function()
                return tool:GetAttribute(name)
            end)

            if ok and type(val) == "number" then
                return string.format("%d", val)
            end
        end

        for _, child in ipairs(tool:GetChildren()) do
            if child:IsA("IntValue") or child:IsA("NumberValue") or child:IsA("StringValue") then
                if nameLooksLikeAmmo(child.Name) then
                    return tostring(child.Value)
                end
            end
        end
    end

    local playerGui = LocalPlayer:FindFirstChild("PlayerGui")

    if playerGui then
        for _, obj in ipairs(playerGui:GetDescendants()) do
            if obj:IsA("TextLabel") and obj.Visible and obj.AbsoluteSize.X > 0 then
                local text = obj.Text

                if (text:match("^%d+$") or text:match("^%d+%s*/%s*%d+$"))
                    and nameLooksLikeAmmo(obj.Name) then
                    cachedAmmoLabel = obj
                    return text
                end
            end
        end
    end

    return nil
end

local function updateAmmoDisplay()
    if not CONFIG.ShowAmmoCounter then
        ammoLabel.Visible = false
        return
    end

    local char = LocalPlayer.Character
    local tool = char and char:FindFirstChildOfClass("Tool")

    if tool then
        local ammo = scanForAmmo()
        ammoLabel.Visible = true
        ammoLabel.Text = ammo or "--"
    else
        ammoLabel.Visible = false
        cachedAmmoLabel = nil
    end
end

task.spawn(function()
    while not removed do
        updateAmmoDisplay()
        task.wait(0.2)
    end
end)

-- ============ AIM ASSIST (head targeting) ============
local cosFOV = math.cos(math.rad(CONFIG.AimAssistFOV))

local function getHRP(character)
    if not character then return nil end
    return character:FindFirstChild("HumanoidRootPart")
end

local function getAimPart(character)
    if CONFIG.AimForHead then
        local head = character:FindFirstChild("Head")
        if head then return head end
    end

    return character:FindFirstChild("UpperTorso")
        or character:FindFirstChild("Torso")
        or character:FindFirstChild("HumanoidRootPart")
end

local function getAimPosition(character)
    local part = getAimPart(character)
    return part and part.Position
end

local function getPredictedAimPosition(character, basePos)
    if CONFIG.AimAssistPrediction <= 0 then return basePos end

    local part = getAimPart(character)
    if not part then return basePos end

    local vel = part.AssemblyLinearVelocity or Vector3.zero
    local dist = (basePos - Camera.CFrame.Position).Magnitude
    local distScale = math.clamp(dist / 100, 0.5, 1.5)
    local leadTime = math.min(CONFIG.AimAssistPrediction * distScale, 0.15)

    return basePos + Vector3.new(
        vel.X * leadTime,
        vel.Y * leadTime * 0.3,
        vel.Z * leadTime
    )
end

local function isPartSeeThrough(part)
    if part.Material == Enum.Material.Glass
        or part.Material == Enum.Material.Grass
        or part.Material == Enum.Material.LeafyGrass
        or part.Material == Enum.Material.ForceField then
        return true
    end

    if part.Transparency > 0.4 then return true end
    if not part.CanCollide then return true end

    return false
end

local function hasLineOfSight(myPos, targetPos, targetCharacter)
    if not CONFIG.RequireLineOfSight then return true end

    local targetPlayer = targetCharacter and Players:GetPlayerFromCharacter(targetCharacter)
    local dir = targetPos - myPos
    local dirUnit = dir.Unit
    local remaining = dir.Magnitude
    local origin = myPos
    local ignore = {LocalPlayer.Character}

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

        if isPartSeeThrough(hit) then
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
    local bestPlayer, bestScore = nil, math.huge

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and not isTeammate(player) then
            local char = player.Character

            if char then
                local humanoid = char:FindFirstChildOfClass("Humanoid")

                if humanoid and humanoid.Health > 0 then
                    local aimPos = getAimPosition(char)

                    if aimPos then
                        local toTarget = aimPos - myPos
                        local dist = toTarget.Magnitude

                        if dist <= CONFIG.AimAssistRange and dist > 0.1 then
                            local dirNorm = toTarget.Unit
                            local dotv = lookDir:Dot(dirNorm)

                            if dotv >= cosFOV and hasLineOfSight(myPos, aimPos, char) then
                                local score = (1 - dotv) * 10 + dist * 0.001

                                if score < bestScore then
                                    bestScore = score
                                    bestPlayer = player
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    return bestPlayer
end

local currentTarget = nil

track(RunService.RenderStepped:Connect(function(dt)
    if removed then return end

    if not state.AimAssistOn or not state.Enabled then
        currentTarget = nil
        return
    end

    if currentTarget then
        if isTeammate(currentTarget) then
            currentTarget = nil
        else
            local c = currentTarget.Character
            local h = c and c:FindFirstChildOfClass("Humanoid")

            if not h or h.Health <= 0 then
                currentTarget = nil
            end
        end
    end

    if not currentTarget then
        currentTarget = findBestTarget()
    end

    if math.random() < 0.05 then
        local nt = findBestTarget()
        if nt then currentTarget = nt end
    end

    if not currentTarget then return end

    local char = currentTarget.Character
    if not char then
        currentTarget = nil
        return
    end

    local actualPos = getAimPosition(char)
    if not actualPos then
        currentTarget = nil
        return
    end

    local myPos = Camera.CFrame.Position

    if not hasLineOfSight(myPos, actualPos, char) then
        currentTarget = nil
        return
    end

    local aimPos = getPredictedAimPosition(char, actualPos)
    local toTarget = aimPos - myPos

    if toTarget.Magnitude < 0.1 then return end

    local curDir = Camera.CFrame.LookVector
    local wantDir = toTarget.Unit
    local dotv = math.clamp(curDir:Dot(wantDir), -1, 1)
    local angle = math.acos(dotv)

    if angle < 0.001 then return end

    local strength = math.max(CONFIG.AimAssistStrength, 0.01)
    local tau = 0.1 / strength
    local fraction = math.min(dt / tau, 1)

    if angle > math.rad(5) then
        fraction = math.min(fraction * 1.5, 1)
    end

    local pull = math.min(angle * fraction, CONFIG.AimAssistMaxPull)
    local blend = pull / angle
    local newDir = (curDir * (1 - blend) + wantDir * blend).Unit

    Camera.CFrame = CFrame.lookAt(myPos, myPos + newDir)
end))

-- =====================================================
-- GUI STYLING
-- =====================================================
local ACCENT_TOP    = Color3.fromRGB(230, 60, 240)
local ACCENT_BOTTOM = Color3.fromRGB(140, 10, 170)
local BG_TOP        = Color3.fromRGB(70, 70, 85)
local BG_BOTTOM     = Color3.fromRGB(45, 45, 60)

local function styleText(lbl)
    lbl.TextColor3 = Color3.new(1, 1, 1)
    lbl.TextStrokeTransparency = 0
    lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
end

local function styleButton(btn, bgColor3)
    btn.BackgroundColor3 = bgColor3 or Color3.fromRGB(50, 50, 62)
    btn.AutoButtonColor = false
    btn.ZIndex = 2

    styleText(btn)

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 8)
    c.Parent = btn

    local grad = Instance.new("UIGradient")
    grad.Rotation = 90
    grad.Color = ColorSequence.new{
        ColorSequenceKeypoint.new(0, BG_TOP),
        ColorSequenceKeypoint.new(1, BG_BOTTOM),
    }
    grad.Parent = btn

    return grad
end

local function setButtonOn(grad, on)
    if on then
        grad.Color = ColorSequence.new{
            ColorSequenceKeypoint.new(0, ACCENT_TOP),
            ColorSequenceKeypoint.new(1, ACCENT_BOTTOM),
        }
    else
        grad.Color = ColorSequence.new{
            ColorSequenceKeypoint.new(0, BG_TOP),
            ColorSequenceKeypoint.new(1, BG_BOTTOM),
        }
    end
end

local gui = Instance.new("ScreenGui")
gui.Name = "VisualAidGui"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999
gui.Enabled = true
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.new(0, 280, 0, 560)
panel.Position = UDim2.new(0, 20, 0.5, -280)
panel.BackgroundColor3 = Color3.fromRGB(50, 40, 70)
panel.BorderSizePixel = 0
panel.Active = true
panel.Draggable = true
panel.Visible = false
panel.ZIndex = 1
panel.Parent = gui

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 14)
panelCorner.Parent = panel

local panelGrad = Instance.new("UIGradient")
panelGrad.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(50, 40, 70)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(32, 25, 45)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 14, 28)),
}
panelGrad.Rotation = 135
panelGrad.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -16, 0, 34)
title.Position = UDim2.new(0, 8, 0, 8)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 22
title.TextColor3 = Color3.fromRGB(255, 130, 255)
title.TextStrokeTransparency = 0
title.TextStrokeColor3 = Color3.new(0, 0, 0)
title.Text = "Visual Aid"
title.TextXAlignment = Enum.TextXAlignment.Left
title.ZIndex = 2
title.Parent = panel

local hint = Instance.new("TextLabel")
hint.Size = UDim2.new(0, 110, 0, 34)
hint.Position = UDim2.new(1, -118, 0, 8)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.GothamBold
hint.TextSize = 11
hint.TextColor3 = Color3.fromRGB(220, 220, 235)
hint.TextStrokeTransparency = 0
hint.TextStrokeColor3 = Color3.new(0, 0, 0)
hint.Text = "Home to close"
hint.TextXAlignment = Enum.TextXAlignment.Right
hint.ZIndex = 2
hint.Parent = panel

local divider = Instance.new("Frame")
divider.Size = UDim2.new(1, -16, 0, 2)
divider.Position = UDim2.new(0, 8, 0, 46)
divider.BackgroundColor3 = Color3.new(1, 1, 1)
divider.BorderSizePixel = 0
divider.ZIndex = 2
divider.Parent = panel

local dividerCorner = Instance.new("UICorner")
dividerCorner.CornerRadius = UDim.new(1, 0)
dividerCorner.Parent = divider

local dividerGrad = Instance.new("UIGradient")
dividerGrad.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 255)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(140, 80, 180)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(50, 40, 70)),
}
dividerGrad.Parent = divider

local function makeToggle(labelText, getter, setter, yPos)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -16, 0, 36)
    btn.Position = UDim2.new(0, 8, 0, yPos)
    btn.BorderSizePixel = 0
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 15
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.Text = "  " .. labelText
    btn.Parent = panel

    local grad = styleButton(btn)

    local function refresh()
        local on = getter()
        btn.Text = (on and "✔  " or "✘  ") .. labelText
        setButtonOn(grad, on)
    end

    btn.MouseButton1Click:Connect(function()
        if removed then return end
        setter(not getter())
        refresh()
    end)

    refresh()
    return btn, refresh
end

local y = 56
local rowGap = 42

local masterBtn = Instance.new("TextButton")
masterBtn.Size = UDim2.new(1, -16, 0, 42)
masterBtn.Position = UDim2.new(0, 8, 0, y)
masterBtn.BorderSizePixel = 0
masterBtn.Font = Enum.Font.GothamBold
masterBtn.TextSize = 16
masterBtn.Text = "ON"
masterBtn.Parent = panel

local mGrad = styleButton(masterBtn)

local function refreshMaster()
    if state.Enabled then
        masterBtn.Text = "ON  (click to turn OFF)"
        setButtonOn(mGrad, true)
    else
        masterBtn.Text = "OFF  (click to turn ON)"
        mGrad.Color = ColorSequence.new{
            ColorSequenceKeypoint.new(0, Color3.fromRGB(210, 60, 70)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 25, 35)),
        }
    end
end

masterBtn.MouseButton1Click:Connect(function()
    if removed then return end
    state.Enabled = not state.Enabled
    refreshMaster()
    applyStateToAll()
end)

refreshMaster()

y = y + 50

local _, refreshH = makeToggle("Highlight outline", function()
    return state.EnableHighlight
end, function(v)
    state.EnableHighlight = v
    applyStateToAll()
end, y)

y = y + rowGap

local _, refreshB = makeToggle("Name + distance tag", function()
    return state.EnableBillboard
end, function(v)
    state.EnableBillboard = v
    applyStateToAll()
end, y)

y = y + rowGap

local _, refreshT = makeToggle("Feet marker dot", function()
    return state.EnableTracer
end, function(v)
    state.EnableTracer = v
    applyStateToAll()
end, y)

y = y + rowGap

local _, refreshDot = makeToggle("Red dot crosshair", function()
    return CONFIG.CrosshairEnabled
end, function(v)
    CONFIG.CrosshairEnabled = v
end, y)

y = y + rowGap

local _, refreshAA = makeToggle("Aim assist", function()
    return state.AimAssistOn
end, function(v)
    state.AimAssistOn = v
end, y)

y = y + rowGap

local _, refreshHead = makeToggle("Aim for head", function()
    return CONFIG.AimForHead
end, function(v)
    CONFIG.AimForHead = v
end, y)

y = y + rowGap

local _, refreshFog = makeToggle("Remove fog", function()
    return state.FogRemoved
end, function(v)
    state.FogRemoved = v
    setFogRemoved(v)
end, y)

y = y + rowGap

local _, refreshBright = makeToggle("Brighter world", function()
    return state.BrightnessOn
end, function(v)
    state.BrightnessOn = v
    setBrightness(v)
end, y)

y = y + rowGap + 4

-- Slider
local sliderLabel = Instance.new("TextLabel")
sliderLabel.Size = UDim2.new(1, -16, 0, 22)
sliderLabel.Position = UDim2.new(0, 8, 0, y)
sliderLabel.BackgroundTransparency = 1
sliderLabel.Font = Enum.Font.GothamBold
sliderLabel.TextSize = 14
sliderLabel.TextColor3 = Color3.new(1, 1, 1)
sliderLabel.TextStrokeTransparency = 0
sliderLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
sliderLabel.Text = "  Aim assist: " .. getStrengthName(CONFIG.AimAssistStrength)
sliderLabel.TextXAlignment = Enum.TextXAlignment.Left
sliderLabel.ZIndex = 2
sliderLabel.Parent = panel

y = y + 24

local sliderBg = Instance.new("Frame")
sliderBg.Size = UDim2.new(1, -16, 0, 18)
sliderBg.Position = UDim2.new(0, 8, 0, y)
sliderBg.BackgroundColor3 = Color3.fromRGB(35, 30, 50)
sliderBg.BorderSizePixel = 0
sliderBg.Active = true
sliderBg.ZIndex = 2
sliderBg.Parent = panel

local sliderBgCorner = Instance.new("UICorner")
sliderBgCorner.CornerRadius = UDim.new(1, 0)
sliderBgCorner.Parent = sliderBg

local sliderFill = Instance.new("Frame")
sliderFill.Size = UDim2.new(0.5, 0, 1, 0)
sliderFill.BackgroundColor3 = Color3.new(1, 1, 1)
sliderFill.BorderSizePixel = 0
sliderFill.ZIndex = 2
sliderFill.Parent = sliderBg

local sliderFillCorner = Instance.new("UICorner")
sliderFillCorner.CornerRadius = UDim.new(1, 0)
sliderFillCorner.Parent = sliderFill

local sliderFillGrad = Instance.new("UIGradient")
sliderFillGrad.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 255)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 40, 255)),
}
sliderFillGrad.Parent = sliderFill

local sliderKnob = Instance.new("Frame")
sliderKnob.Size = UDim2.new(0, 18, 0, 18)
sliderKnob.Position = UDim2.new(0.5, -9, 0.5, -9)
sliderKnob.BackgroundColor3 = Color3.new(1, 1, 1)
sliderKnob.BorderSizePixel = 0
sliderKnob.ZIndex = 3
sliderKnob.Parent = sliderBg

local sliderKnobCorner = Instance.new("UICorner")
sliderKnobCorner.CornerRadius = UDim.new(0.5, 0)
sliderKnobCorner.Parent = sliderKnob

y = y + 26

local sliderDragging = false

local function setSliderFromInput(inputPos)
    local bgAbs = sliderBg.AbsolutePosition
    local bgSize = sliderBg.AbsoluteSize

    if bgSize.X <= 0 then return end

    local relX = math.clamp((inputPos.X - bgAbs.X) / bgSize.X, 0, 1)

    local strength = CONFIG.AimAssistMinStrength
        + relX * (CONFIG.AimAssistMaxStrength - CONFIG.AimAssistMinStrength)

    CONFIG.AimAssistStrength = strength
    sliderFill.Size = UDim2.new(relX, 0, 1, 0)
    sliderKnob.Position = UDim2.new(relX, -9, 0.5, -9)
    sliderLabel.Text = "  Aim assist: " .. getStrengthName(strength)
end

track(sliderBg.MouseEnter:Connect(function()
    panel.Draggable = false
end))

track(sliderBg.MouseLeave:Connect(function()
    if not sliderDragging then
        panel.Draggable = true
    end
end))

track(sliderBg.InputBegan:Connect(function(input)
    if removed then return end

    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        sliderDragging = true
        panel.Draggable = false
        setSliderFromInput(input.Position)
    end
end))

track(UserInputService.InputChanged:Connect(function(input)
    if removed then return end

    if sliderDragging and (
        input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
    ) then
        setSliderFromInput(input.Position)
    end
end))

track(UserInputService.InputEnded:Connect(function(input)
    if removed then return end

    if (
        input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
    ) and sliderDragging then
        sliderDragging = false

        local mousePos = UserInputService:GetMouseLocation()
        local bgPos = sliderBg.AbsolutePosition
        local bgSize = sliderBg.AbsoluteSize

        local overSlider = mousePos.X >= bgPos.X
            and mousePos.X <= bgPos.X + bgSize.X
            and mousePos.Y >= bgPos.Y
            and mousePos.Y <= bgPos.Y + bgSize.Y

        if not overSlider then
            panel.Draggable = true
        end
    end
end))

local function refreshSliderVisual()
    local range = CONFIG.AimAssistMaxStrength - CONFIG.AimAssistMinStrength
    local rel = 0

    if range > 0 then
        rel = math.clamp(
            (CONFIG.AimAssistStrength - CONFIG.AimAssistMinStrength) / range,
            0,
            1
        )
    end

    sliderFill.Size = UDim2.new(rel, 0, 1, 0)
    sliderKnob.Position = UDim2.new(rel, -9, 0.5, -9)
    sliderLabel.Text = "  Aim assist: " .. getStrengthName(CONFIG.AimAssistStrength)
end

refreshSliderVisual()

y = y + 12

local colorBtn = Instance.new("TextButton")
colorBtn.Size = UDim2.new(1, -16, 0, 36)
colorBtn.Position = UDim2.new(0, 8, 0, y)
colorBtn.BorderSizePixel = 0
colorBtn.Font = Enum.Font.GothamBold
colorBtn.TextSize = 14
colorBtn.TextXAlignment = Enum.TextXAlignment.Left
colorBtn.Text = "  Enemy color: Magenta"
colorBtn.Parent = panel

local cbGrad = styleButton(colorBtn)
setButtonOn(cbGrad, true)

local colorPresets = {
    {name = "Magenta", color = Color3.fromRGB(255, 0, 255)},
    {name = "Green", color = Color3.fromRGB(0, 255, 150)},
    {name = "Yellow", color = Color3.fromRGB(255, 240, 0)},
    {name = "Cyan", color = Color3.fromRGB(0, 220, 255)},
    {name = "Orange", color = Color3.fromRGB(255, 140, 0)},
}

local colorIndex = 1

colorBtn.MouseButton1Click:Connect(function()
    if removed then return end

    colorIndex = (colorIndex % #colorPresets) + 1

    local preset = colorPresets[colorIndex]
    CONFIG.HighlightColor = preset.color
    colorBtn.Text = "  Enemy color: " .. preset.name

    applyStateToAll()
end)

y = y + rowGap

local removeBtn = Instance.new("TextButton")
removeBtn.Size = UDim2.new(1, -16, 0, 42)
removeBtn.Position = UDim2.new(0, 8, 0, y)
removeBtn.BorderSizePixel = 0
removeBtn.Font = Enum.Font.GothamBold
removeBtn.TextSize = 15
removeBtn.Text = "REMOVE EVERYTHING  (Delete)"
removeBtn.Parent = panel

local rbGrad = styleButton(removeBtn)

rbGrad.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(220, 60, 70)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 25, 35)),
}

-- =====================================================
-- MOUSE / CURSOR / EJECT (unified)
-- =====================================================
local isOpen = false
local savedCameraType = Camera.CameraType
local prePanelMouseWasLocked = false

local function setPanelVisible(visible)
    if visible == isOpen then return end

    if visible then
        prePanelMouseWasLocked = (UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter)
        savedCameraType = Camera.CameraType
        Camera.CameraType = Enum.CameraType.Scriptable

        pcall(function()
            GuiService.MenuIsOpen = true
        end)

        UserInputService.MouseIconEnabled = false
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
    else
        pcall(function()
            GuiService.MenuIsOpen = false
        end)

        if prePanelMouseWasLocked then
            UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
        end

        sliderDragging = false
        panel.Draggable = true
        Camera.CameraType = savedCameraType

        if Camera.CameraType == Enum.CameraType.Scriptable then
            Camera.CameraType = Enum.CameraType.Custom
        end

        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")

        if hum then
            Camera.CameraSubject = hum
        end
    end

    isOpen = visible
    panel.Visible = visible
end

track(RunService.RenderStepped:Connect(function()
    if removed then return end
    if gui.Enabled == false then gui.Enabled = true end

    if UserInputService.MouseIconEnabled then
        UserInputService.MouseIconEnabled = false
    end

    if isOpen and not GuiService.MenuIsOpen then
        pcall(function()
            GuiService.MenuIsOpen = true
        end)
    end

    local mouseFree = isOpen or (UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter)

    if mouseFree then
        local pos = UserInputService:GetMouseLocation()
        dot.Position = UDim2.fromOffset(pos.X, pos.Y)
        dotStroke.Transparency = 0
    else
        dot.Position = UDim2.new(0.5, 0, 0.5, 0)
        dotStroke.Transparency = 1
    end

    dot.Visible = CONFIG.CrosshairEnabled and state.Enabled
end))

local safetyDeadline = 0

track(RunService.Heartbeat:Connect(function()
    if removed then return end

    if os.clock() < safetyDeadline and not isOpen then
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")

        if hum then
            if hum.WalkSpeed == 0 then hum.WalkSpeed = 16 end
            if hum.PlatformStand then hum.PlatformStand = false end
        end
    end
end))

-- =====================================================
-- EJECT (fully remove)
-- =====================================================
local function fullyRemove()
    if removed then return end
    removed = true

    local isGameplayContext

    if isOpen then
        isGameplayContext = prePanelMouseWasLocked
    else
        isGameplayContext = (UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter)
    end

    isOpen = false

    pcall(function()
        GuiService.MenuIsOpen = false
    end)

    if isGameplayContext then
        UserInputService.MouseIconEnabled = false
        UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
    else
        UserInputService.MouseIconEnabled = true
    end

    Camera.CameraType = Enum.CameraType.Custom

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

    for _, conn in ipairs(connections) do
        pcall(function()
            conn:Disconnect()
        end)
    end

    connections = {}

    gui:Destroy()
    crosshairGui:Destroy()
    ammoGui:Destroy()

    print("[Visual Aid] Fully removed.")
end

local function safeUnstick()
    pcall(function()
        GuiService.MenuIsOpen = false
    end)

    UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
    UserInputService.MouseIconEnabled = false
    Camera.CameraType = Enum.CameraType.Custom

    local char = LocalPlayer.Character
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

track(UserInputService.InputBegan:Connect(function(input, processed)
    if removed then return end
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end

    if input.KeyCode == CONFIG.MENU_KEY then
        setPanelVisible(not isOpen)

        if not isOpen then
            safetyDeadline = os.clock() + 3
        end
    elseif input.KeyCode == CONFIG.REMOVE_KEY then
        fullyRemove()
    elseif input.KeyCode == CONFIG.UNSTICK_KEY then
        safeUnstick()
    end
end))

removeBtn.MouseButton1Click:Connect(fullyRemove)

setFogRemoved(state.FogRemoved)
setBrightness(state.BrightnessOn)
applyStateToAll()

-- CHANGE 5: Startup confirmation with actual elapsed load time
print("[Visual Aid] Loaded in " .. string.format("%.2f", os.clock() - scriptStartTime) .. "s")
