local RunService = game:GetService("RunService")

local function block(parent, size, cf, color)
    local p = Instance.new("Part")
    p.Anchored = true
    p.CanCollide = false
    p.CanQuery = false
    p.CastShadow = false
    p.Material = Enum.Material.Neon
    p.Color = color
    p.Size = size
    p.CFrame = cf
    p.Parent = parent
    return p
end

function UI_SHOTS(char, start)
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root or not char:FindFirstChild("Head") then return end
    local camera = workspace.CurrentCamera
    local origin = CFrame.new(root.Position + Vector3.new(0, 1000, 0))
    local black = Color3.new(0, 0, 0)
    local white = Color3.fromRGB(235, 238, 238)
    local gray = Color3.fromRGB(150, 153, 153)

    local stage = Instance.new("Folder")
    stage.Name = "UiShadowStage"

    for _, n in ipairs({ Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis }) do
        local size = Vector3.new(124, 124, 124) - Vector3.new(math.abs(n.X), math.abs(n.Y), math.abs(n.Z)) * 120
        block(stage, size, origin + n * 62, white)
    end

    char.Archivable = true
    for _, d in ipairs(char:GetDescendants()) do d.Archivable = true end
    local body = char:Clone()
    local figure = {}
    for _, d in ipairs(body:GetDescendants()) do
        if d:IsA("LuaSourceContainer") or d:IsA("ParticleEmitter") or d:IsA("Highlight") or d:IsA("Tool")
            or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Light") or d:IsA("Clothing") or d:IsA("ShirtGraphic")
            or d:IsA("Decal") or d:IsA("SurfaceAppearance") or d:IsA("Humanoid") or d:IsA("JointInstance")
            or d:IsA("Constraint") or d:IsA("WeldConstraint") or d:IsA("BaseWrap") then
            d:Destroy()
        elseif d:IsA("SpecialMesh") then
            d.TextureId = ""
        elseif d:IsA("BasePart") then
            d.Anchored = true
            d.CanCollide = false
            d.CanQuery = false
            d.CastShadow = false
            d.LocalTransparencyModifier = 0
            d.Material = Enum.Material.Neon
            d.Color = black
            if d:IsA("MeshPart") then d.TextureID = "" end
            local base = d.Name == "HumanoidRootPart" and 1 or d.Transparency
            table.insert(figure, { part = d, base = base })
        end
    end

    local function get(name)
        return body:FindFirstChild(name)
    end

    local bodyRoot = get("HumanoidRootPart")
    if not bodyRoot then return end
    bodyRoot.CFrame = origin

    local points = {}
    for _, p in ipairs(body:GetChildren()) do
        if p:IsA("BasePart") then
            for _, at in ipairs(p:GetChildren()) do
                if at:IsA("Attachment") then points[at.Name] = { part = p, cf = at.CFrame } end
            end
        end
    end

    local function join(parentName, childName, joint, turn)
        local a, b = get(parentName), get(childName)
        if not a or not b then return end
        local c0 = a:FindFirstChild(joint .. "RigAttachment")
        local c1 = b:FindFirstChild(joint .. "RigAttachment")
        if c0 and c1 then
            b.CFrame = a.CFrame * c0.CFrame * turn * c1.CFrame:Inverse()
        end
    end

    local function set(name, cf)
        local p = get(name)
        if p then p.CFrame = cf end
    end

    local r15 = get("UpperTorso") ~= nil

    local function pose(bow, nod)
        local lean = bow * 1.35
        local neck = CFrame.Angles(-bow * 0.65 - nod, 0, 0)
        if r15 then
            join("HumanoidRootPart", "LowerTorso", "Root", CFrame.Angles(-lean * 0.35, 0, 0))
            join("LowerTorso", "UpperTorso", "Waist", CFrame.Angles(-lean * 0.65, 0, 0))
            join("UpperTorso", "Head", "Neck", neck)
            for _, side in ipairs({ "Left", "Right" }) do
                local s = side == "Left" and -1 or 1
                join("UpperTorso", side .. "UpperArm", side .. "Shoulder", CFrame.Angles(lean * 0.85, 0, s * 0.1))
                join(side .. "UpperArm", side .. "LowerArm", side .. "Elbow", CFrame.Angles(0.25 * bow, 0, 0))
                join(side .. "LowerArm", side .. "Hand", side .. "Wrist", CFrame.identity)
                join("LowerTorso", side .. "UpperLeg", side .. "Hip", CFrame.Angles(lean * 0.35, 0, 0))
                join(side .. "UpperLeg", side .. "LowerLeg", side .. "Knee", CFrame.identity)
                join(side .. "LowerLeg", side .. "Foot", side .. "Ankle", CFrame.identity)
            end
        else
            local torso = origin * CFrame.new(0, -1, 0) * CFrame.Angles(-lean, 0, 0) * CFrame.new(0, 1, 0)
            set("Torso", torso)
            set("Head", torso * CFrame.new(0, 1, 0) * neck * CFrame.new(0, 0.5, 0))
            for _, side in ipairs({ "Left", "Right" }) do
                local s = side == "Left" and -1 or 1
                set(side .. " Arm", torso * CFrame.new(s, 0.5, 0) * CFrame.Angles(lean * 0.85, 0, s * 0.1) * CFrame.new(s * 0.5, -0.5, 0))
                set(side .. " Leg", origin * CFrame.new(s * 0.5, -2, 0))
            end
        end
        for _, acc in ipairs(body:GetChildren()) do
            local handle = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
            local at = handle and handle:FindFirstChildOfClass("Attachment")
            local point = at and points[at.Name]
            if point then handle.CFrame = point.part.CFrame * point.cf * at.CFrame:Inverse() end
        end
    end

    local rocks = {}
    local rng = Random.new()

    local function rock(x, z, size, speed, color)
        local turn = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6))
        table.insert(rocks, {
            main = block(stage, Vector3.new(size, size * 1.5, size * 0.8), origin, color),
            chunk = block(stage, Vector3.new(size * 0.8, size, size * 0.9), origin, color),
            turn = turn,
            offset = CFrame.new(size * 0.25, size * 0.2, 0) * CFrame.Angles(0.6, 0.5, 0.7),
            x = z,
            z = -x,
            y = rng:NextNumber(0, 28),
            speed = speed,
            spin = rng:NextNumber(-0.8, 0.8),
        })
    end

    local function side(i, low, high)
        return (i % 2 == 0 and 1 or -1) * rng:NextNumber(low, high)
    end

    for i = 1, 8 do
        rock(side(i, 4.5, 13), rng:NextNumber(1, 5), rng:NextNumber(0.9, 1.8), rng:NextNumber(18, 24), black)
    end
    for i = 1, 22 do
        rock(side(i, 6, 15), rng:NextNumber(-5, 0), rng:NextNumber(0.3, 0.8), rng:NextNumber(11, 15), black)
    end
    for _ = 1, 50 do
        rock(rng:NextNumber(-22, 22), rng:NextNumber(-14, -8), rng:NextNumber(0.1, 0.3), rng:NextNumber(5, 8), gray)
    end

    local eyeGray = Color3.fromRGB(125, 125, 140)
    local eye = block(stage, Vector3.new(0.05, 0.1, 0.32), origin, eyeGray)
    eye.Transparency = 1

    pose(1, 0)
    for _, f in ipairs(figure) do f.part.Transparency = 1 end
    body.Parent = stage
    stage.Parent = workspace

    local function view(from, to)
        camera.CFrame = CFrame.lookAt(from, to)
    end

    local function at(x, y, z)
        return (origin * CFrame.new(x, y, z)).Position
    end

    local function ease(x)
        x = math.clamp(x, 0, 1)
        return x * x * (3 - 2 * x)
    end

    local shots = {
        { 8, 16.5, function()
            view(at(14, 0.5, -0.5), at(0, 0, -0.5))
        end },
        { 16.5, 23, function()
            view(at(8, -0.3, -0.8), at(0, 0.1, -0.8))
        end },
        { 23, 31.5, function(a)
            local zoom = math.min(a * 3, 1)
            view(at(4.2 + 0.6 * zoom, 1.1, -0.7), at(0, 1.1, -0.7))
        end },
    }

    local fov, last
    RunService:BindToRenderStep("UiShots", Enum.RenderPriority.Camera.Value + 2, function()
        local t = os.clock() - start
        if t >= 31.5 or not char.Parent then
            RunService:UnbindFromRenderStep("UiShots")
            if fov then camera.FieldOfView = fov end
            stage:Destroy()
            return
        end
        local bow = 1 - 0.5 * ease((t - 17) / 4)
        if t >= 23 then bow = 0.5 - 0.45 * ease((t - 23) / 3.5) end
        local twitch = math.sin(math.clamp((t - 26.2) / 1.2, 0, 1) * math.pi)
        pose(bow - 0.14 * twitch, 0.22 * ease((t - 27.4) / 0.8))

        local head = get("Head")
        if head and t >= 23 then
            local lid = 1 - math.clamp((t - 27.7) / 0.3, 0, 1)
            if t >= 30.9 then lid = math.clamp((t - 30.9) / 0.15, 0, 1) end
            eye.Size = Vector3.new(0.05, math.max(0.1 * lid, 0.05), 0.32)
            eye.CFrame = head.CFrame * CFrame.new(0.72, 0.15, -0.38) * CFrame.Angles(math.rad(-18), 0, 0)
            eye.Color = t >= 30.9 and Color3.fromRGB(220, 220, 230) or eyeGray
            eye.Transparency = lid > 0 and 0 or 1
        end

        local hidden = 1 - math.clamp(t - 9, 0, 1)
        for _, f in ipairs(figure) do
            f.part.Transparency = math.max(f.base, hidden)
        end
        for _, r in ipairs(rocks) do
            local y = -14 + (r.y + r.speed * t) % 28
            local cf = origin * CFrame.new(r.x, y, r.z) * r.turn * CFrame.Angles(0, 0, r.spin * t)
            r.main.CFrame = cf
            r.chunk.CFrame = cf * r.offset
        end
        local active
        for _, s in ipairs(shots) do
            if t >= s[1] and t < s[2] then active = s end
        end
        if active then
            if not last then fov = camera.FieldOfView end
            camera.FieldOfView = 50
            active[3]((t - active[1]) / (active[2] - active[1]))
        elseif last then
            camera.FieldOfView = fov
        end
        last = active
    end)
end

UI_SKIP = 0
UI_MUTE = false
ORB = 0

local SOUND_FILE = "UltraInstinct.mp3"
local SOUND_URL = "https://github.com/piuduh6-dev/Savage/raw/refs/heads/main/UltraInstinct.mp3"

if not isfile(SOUND_FILE) then
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "Ultra Instinct",
        Text = "Downloading sound file (first run only)",
        Duration = 5,
    })
    writefile(SOUND_FILE, game:HttpGet(SOUND_URL))
end

UI_SFX = Instance.new("Sound")
UI_SFX.SoundId = getcustomasset(SOUND_FILE)
UI_SFX.Volume = 1
UI_SFX.Parent = game:GetService("SoundService")
game:GetService("ContentProvider"):PreloadAsync({ UI_SFX })

local src = game:HttpGet("https://raw.githubusercontent.com/GGSOZI/Ultrainstinct/refs/heads/main/Ultra_Instinct.lua")

local function swap(old, new)
    local pattern = old:gsub("%p", "%%%0")
    local replacement = new:gsub("%%", "%%%%")
    local result, count = src:gsub(pattern, replacement)
    assert(count > 0, "Script changed: " .. old)
    src = result
end

swap("local function playSound(key, volumeMul, looped, speedMul)", "local function playSound(key, volumeMul, looped, speedMul) if UI_MUTE then return nil end")
swap("local function endCutsceneSounds()", "local function endCutsceneSounds() UI_MUTE = false")
swap([[playSound("orbAppear", 1)]], "UI_MUTE = true UI_SFX.TimePosition = UI_SKIP UI_SFX:Play() ORB = os.clock() - UI_SKIP task.spawn(UI_SHOTS, char, ORB)")
swap("while os.clock() - tb < 13 do", "while os.clock() - ORB < 33 do")
swap("(t / 13)", "(t / 26.5)")
swap("local FADE = 3", "local FADE = 5")
swap("tw(scaleVal, FADE, { Value = 0.02 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)", "tw(scaleVal, FADE, { Value = 0.02 }, Enum.EasingStyle.Linear)")
swap("while os.clock() - tf < FADE + 0.4 do", "while os.clock() - ORB < 38 do")
swap("tw(camVal, 5, { Value = CFrame.lookAt(headPos", "tw(camVal, 10, { Value = CFrame.lookAt(headPos")
swap("task.wait(5)", "task.wait(10) while UI_SFX.IsPlaying do task.wait() end")

loadstring(src)()
