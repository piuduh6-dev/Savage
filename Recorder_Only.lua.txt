-- Recorder ++ (recorder only) by DuaKNo
local G = (getgenv and getgenv()) or _G
G.__RPP = nil -- run in its own window, not inside Instance X

local function recorder()


local K = {}
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local HttpService = game:GetService("HttpService")
local Debris = game:GetService("Debris")
local lp = Players.LocalPlayer

local Run = { alive = true, conns = {} }
local X = {
	filter = "", compact = false, deep = true, thorough = true, guess = false, pre = 2,
	camSegs = {}, winLog = {}, sv = { list = {}, map = {} }, ds = { buttons = {} }, off = {}, offWhy = {}, cost = {},
	GUARD = { anim = "Animation logging", vfx = "VFX logging", sfx = "SFX logging", obj = "Spawned-object logging", cam = "Cutscene camera logging" },
	GUARD_ORDER = { "anim", "vfx", "sfx", "obj", "cam" },
	g = { frames = 0, time = 0, worst = 0 }, guardOn = true, t0 = os.clock(), svFilter = "all", svQuery = "",
	ACCESS_URL = "https://avl-design-server.mohammedsaifullahsaifmohammed.workers.dev",
	objOn = true, objSeen = setmetatable({}, { __mode = "k" }),
	markers = {}, fxEdit = {}, lens = {}, fastAnim = setmetatable({}, { __mode = "k" }), lastRow = setmetatable({}, { __mode = "k" }), compactButtons = {}, sizeIdx = 2,
}
do
	local env = (getgenv and getgenv()) or _G
	local prev = env.__AnimVFXLogger
	if type(prev) == "table" and type(prev.cleanup) == "function" then pcall(prev.cleanup) end
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	if pg then
		for _, old in ipairs(pg:GetChildren()) do
			if old.Name == "AnimVFXLogger" or old.Name == "AnimVFXLoggerLoading" then pcall(function() old:Destroy() end) end
		end
	end
	env.__AnimVFXLogger = Run
end

X.loadStart = os.clock()
function X.finishLoading() X.loadDone = true end

local SETTINGS_FILE = "AnimVFXLogger_Settings.json"
local MAX_ENTRIES = 150
local POLL_RATE = 0.1
local CAPTURE_STEP = 1 / 30

local QUALITIES = { "Full", "High", "Medium", "Low" }
local QUALITY_TOL = { Full = 0, High = 0.01, Medium = 0.03, Low = 0.08 }
local QUALITY_INFO = {
	Full = "every sampled frame (largest script)",
	High = "drops frames that are almost exactly in between",
	Medium = "good balance of size and accuracy",
	Low = "smallest script, slightly less smooth",
}

local paused = false
local ownOnly = true
local uniqueOnly = true
local detailedMode = false
local QUALITY = "Medium"
local currentTab = "Anim"
local seenKeys = { Anim = {}, VFX = {}, SFX = {}, OBJ = {}, Model = {}, Search = {} }
local queues = { Anim = {}, VFX = {}, SFX = {}, OBJ = {}, Model = {}, Search = {} }
local counter = 0
local exportLog = { Anim = {}, VFX = {}, SFX = {}, OBJ = {}, Model = {}, Search = {} }
local ownTracks = setmetatable({}, { __mode = "k" })
local MAX_EXPORT = 2000

local excluded = {}
local excludedVFX = {}
local excludedSFX = {}
local blocked = {}
local blockedLogged = {}
X.blockV, X.blockS = {}, {}
X.fxAll = true
X.variants, X.strict = false, true
X.lead = setmetatable({}, { __mode = "k" })
X.vfxOff = setmetatable({}, { __mode = "k" })
local animInfo = {}
local animLabel = {}
local vfxLabel = {}
local sfxLabel = {}
local vfxSpec = {}
local sfxSpec = {}
local details = {}
local detailErr = {}
local rbxmxCache = {}
local detailJobs = {}
local detailQueue, detailWorking = {}, false
local progressListeners = {}
local entriesById = {}
local updaters = {}
local animFX = {}
local fxWindows = {}
local syncFns = {}
function K.syncUI()
	for _, f in ipairs(syncFns) do pcall(f) end
end

local VFX_CLASSES = {
	ParticleEmitter = true, Beam = true, Trail = true, Fire = true,
	Smoke = true, Sparkles = true, Explosion = true, Highlight = true,
	PointLight = true, SpotLight = true, SurfaceLight = true,
	ForceField = true, Atmosphere = true, BloomEffect = true, BlurEffect = true,
	ColorCorrectionEffect = true, DepthOfFieldEffect = true, SunRaysEffect = true,
}

local setclip = setclipboard or toclipboard

X.gui2d = true
X.animInstOf = setmetatable({}, { __mode = "v" })
X.rigKeep, X.rigKeepOrder = {}, {}
function X.keepRig(id, owner)
	if X.rigKeep[id] or not owner then return end
	pcall(function()
		local has = false
		for _, d in ipairs(owner:GetDescendants()) do
			if d:IsA("Motor6D") then
				has = true
				break
			end
		end
		if not has then return end
		local oa = owner.Archivable
		owner.Archivable = true
		local c = owner:Clone()
		owner.Archivable = oa
		if not c then return end
		c.Parent = nil
		X.rigKeep[id] = c
		table.insert(X.rigKeepOrder, id)
		while #X.rigKeepOrder > 12 do
			local oldId = table.remove(X.rigKeepOrder, 1)
			local oc = X.rigKeep[oldId]
			X.rigKeep[oldId] = nil
			if oc then pcall(function() oc:Destroy() end) end
		end
	end)
end

function K.loadSettings()
	if not (isfile and readfile) then return nil end
	local ok, data = pcall(function()
		if not isfile(SETTINGS_FILE) then return nil end
		return HttpService:JSONDecode(readfile(SETTINGS_FILE))
	end)
	if ok and type(data) == "table" then return data end
	return nil
end

X.guiSize = "big"
X.cutscenes = true
X.logMove = true
X.kept = {}
X.GUI_FACTOR = { big = 1, small = 0.75, tiny = 0.55 }
function X.viewSize()
	local g = X.rootGui
	local sz = g and g.Parent and g.AbsoluteSize
	if sz and sz.X > 50 and sz.Y > 50 then return sz end
	local cam = workspace.CurrentCamera
	return cam and cam.ViewportSize or Vector2.new(1280, 720)
end
function X.guiScale()
	local vp = X.viewSize()
	return math.clamp(math.min(vp.X / 1100, vp.Y / 540), 0.5, 3) * (X.GUI_FACTOR[X.guiSize] or 1)
end

local loaded = K.loadSettings()
if loaded then
	local function applyMap(target, src, labels)
		if type(src) ~= "table" then return end
		for id, label in pairs(src) do
			target[id] = true
			if labels and type(label) == "string" and label ~= "" then labels[id] = label end
		end
	end
	applyMap(excluded, loaded.excluded, animLabel)
	applyMap(excludedVFX, loaded.excludedVFX, vfxLabel)
	applyMap(excludedSFX, loaded.excludedSFX, sfxLabel)
	applyMap(blocked, loaded.blocked, animLabel)
	if type(loaded.logVariants) == "boolean" then X.variants = loaded.logVariants end
	if type(loaded.strictFX) == "boolean" then X.strict = loaded.strictFX end
	if type(loaded.fxAll) == "boolean" then X.fxAll = loaded.fxAll end
	if X.GUI_FACTOR[loaded.guiSize] then X.guiSize = loaded.guiSize end
	if type(loaded.logCutscenes) == "boolean" then X.cutscenes = loaded.logCutscenes end
	if type(loaded.logMovement) == "boolean" then X.logMove = loaded.logMovement end
	if type(loaded.cut) == "table" then X.cutLoad = loaded.cut end
	X.comboLoad = { on = loaded.autoCombineV3, gap = loaded.comboGap }
	applyMap(X.blockV, loaded.blockedVFX, vfxLabel)
	applyMap(X.blockS, loaded.blockedSFX, sfxLabel)
	if (tonumber(loaded.version) or 1) >= 2 then
		if type(loaded.ownOnly) == "boolean" then ownOnly = loaded.ownOnly end
		if type(loaded.uniqueOnly) == "boolean" then uniqueOnly = loaded.uniqueOnly end
	end
	if type(loaded.detailedMode) == "boolean" then detailedMode = loaded.detailedMode end
	if QUALITY_TOL[loaded.quality] then QUALITY = loaded.quality end
	if type(loaded.tab) == "string" then currentTab = loaded.tab end
	if type(loaded.filter) == "string" then X.filter = loaded.filter end
	if type(loaded.compact) == "boolean" then X.compact = loaded.compact end
	if type(loaded.deepHook) == "boolean" then X.deep = loaded.deepHook end
	if type(loaded.thorough) == "boolean" and (tonumber(loaded.version) or 1) >= 3 then X.thorough = loaded.thorough end
	if type(loaded.guessFX) == "boolean" then X.guess = loaded.guessFX end
	if type(loaded.objOn) == "boolean" then X.objOn = loaded.objOn end
	if type(loaded.gui2d) == "boolean" then X.gui2d = loaded.gui2d end
	if type(loaded.guardOn) == "boolean" then X.guardOn = loaded.guardOn end
	if tonumber(loaded.fxPre) then X.pre = math.clamp(tonumber(loaded.fxPre), 1, 10) end
end

function K.esc(s)
	return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

function K.shortPath(inst)
	local parts, cur = {}, inst
	while cur and cur ~= workspace and cur ~= game do
		table.insert(parts, 1, cur.Name)
		cur = cur.Parent
	end
	if #parts > 3 then parts = { "..", parts[#parts - 2], parts[#parts - 1], parts[#parts] } end
	return table.concat(parts, ".")
end

function K.isOwn(inst)
	local char = lp.Character
	return char ~= nil and inst:IsDescendantOf(char)
end

function X.player()
	local t = X.filter:lower()
	if t == "" then return nil end
	local best
	for _, p in ipairs(Players:GetPlayers()) do
		local n, d = p.Name:lower(), p.DisplayName:lower()
		if n == t or d == t then return p end
		if not best and (n:find(t, 1, true) or d:find(t, 1, true)) then best = p end
	end
	return best
end
-- body parts every avatar has: anything else added to the character (a transformation, armor, wings) is a transformation part
X.DEFAULT_RIG = {}
for _, n in ipairs({ "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg", "HumanoidRootPart", "UpperTorso", "LowerTorso",
	"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "Humanoid", "Animate", "Health", "Shirt", "Pants", "ShirtGraphic", "Body Colors",
	"BodyColors", "Pose", "Status", "ForceField", "RobloxLocked" }) do X.DEFAULT_RIG[n] = true end

-- a model or part added straight to my character that is not a normal body part or accessory
function X.isRigTop(d)
	local char = lp.Character
	if not char or d.Parent ~= char then return false end
	if X.DEFAULT_RIG[d.Name] then return false end
	if d:IsA("Accoutrement") or d:IsA("Humanoid") or d:IsA("LuaSourceContainer") or d:IsA("Tool") then return false end
	return d:IsA("Model") or d:IsA("BasePart")
end

-- true when a model belongs to my transformation even though it is not inside my character:
-- welded to me, the seat I sit in, what my camera follows, or tagged with my name / id
X.rigCache = setmetatable({}, { __mode = "k" })
function X.isMyRig(inst)
	if X.rigOn == false or not inst then return false end
	local char = lp.Character
	if not char then return false end
	local model = inst:FindFirstAncestorOfClass("Model") or inst
	local now = os.clock()
	local c = X.rigCache[model]
	if c and now - c.t < 1.5 then return c.v end
	local v = false
	pcall(function()
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and hum.SeatPart and hum.SeatPart:IsDescendantOf(model) then v = true return end
		local cam = workspace.CurrentCamera
		local subj = cam and cam.CameraSubject
		if subj and subj:IsDescendantOf(model) then v = true return end
		for _, a in ipairs({ "Owner", "OwnerName", "Player", "PlayerName", "User", "UserId", "OwnerId" }) do
			local att = model:GetAttribute(a)
			if att ~= nil and (att == lp.Name or att == lp.DisplayName or att == lp.UserId) then v = true return end
			local o = model:FindFirstChild(a)
			if o and o:IsA("ValueBase") then
				local val = o.Value
				if val == lp or val == lp.Name or val == lp.UserId or val == char then v = true return end
			end
		end
		if model.Name:lower():find(lp.Name:lower(), 1, true) then v = true return end
		local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
		if root then
			for _, part in ipairs(root:GetConnectedParts(true)) do
				if part:IsDescendantOf(model) then v = true return end
			end
		end
	end)
	X.rigCache[model] = { t = now, v = v }
	return v
end

function X.passes(inst)
	if X.forceLog then return true end
	if X.filter ~= "" then
		local p = X.player()
		local ch = p and p.Character
		return ch ~= nil and inst:IsDescendantOf(ch)
	end
	return (not ownOnly) or K.isOwn(inst) or X.isMyRig(inst)
end

function K.countKeys(t)
	local n = 0
	for _ in pairs(t) do n += 1 end
	return n
end

function K.getRoot()
	local char = lp.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local Clip = {}
Clip.HEADER = "--This was generated by Recorder ++ by DuaKNo"
function Clip.stamp(text)
	text = tostring(text)
	if text:sub(1, #Clip.HEADER) == Clip.HEADER or text:match("^%s*<") then return text end
	return Clip.HEADER .. "\n" .. text
end
function K.animName(id)
	local l = animLabel[id] or ""
	l = l:match("^(.-) / ") or l
	l = l:gsub("[\r\n]", " ")
	if l == "" then l = "(unnamed)" end
	return l
end
Clip.MAX = 900000
function Clip.set(text)
	if not setclip then return false end
	text = Clip.stamp(text)
	-- clean characters that crash some clipboards (null bytes, broken utf8)
	if text:find("\0", 1, true) then text = (text:gsub("[^\1-\255]", "")) end
	if not utf8.len(text) then text = (text:gsub("[\128-\255]", "?")) end
	if #text > Clip.MAX then return false, "big" end
	return (pcall(setclip, text))
end

function K.g(n)
	if n == math.huge then return "math.huge" end
	if n == -math.huge then return "-math.huge" end
	if n ~= n then return "0" end
	return string.format("%.6g", n)
end

function K.num(n)
	local s = string.format("%.4f", n):gsub("0+$", ""):gsub("%.$", "")
	if s == "-0" or s == "" then s = "0" end
	return s
end

function K.cfStr(cf)
	local c = { cf:GetComponents() }
	for i, v in ipairs(c) do c[i] = K.num(v) end
	return "CFrame.new(" .. table.concat(c, ",") .. ")"
end

function K.cfDiffers(a, b)
	return (a.Position - b.Position).Magnitude > 0.002
		or (a.XVector - b.XVector).Magnitude > 0.002
		or (a.YVector - b.YVector).Magnitude > 0.002
end

function K.withTimeout(seconds, fn)
	local done, result = false, nil
	task.spawn(function()
		local ok, r = pcall(fn)
		if ok then result = r end
		done = true
	end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < seconds do task.wait(0.05) end
	return result
end

function K.lit(v)
	local t = typeof(v)
	if t == "number" then
		return K.g(v)
	elseif t == "boolean" then
		return tostring(v)
	elseif t == "string" then
		return string.format("%q", v)
	elseif t == "Vector3" then
		return string.format("Vector3.new(%s,%s,%s)", K.g(v.X), K.g(v.Y), K.g(v.Z))
	elseif t == "Vector2" then
		return string.format("Vector2.new(%s,%s)", K.g(v.X), K.g(v.Y))
	elseif t == "Color3" then
		return string.format("Color3.new(%s,%s,%s)", K.g(v.R), K.g(v.G), K.g(v.B))
	elseif t == "NumberRange" then
		return string.format("NumberRange.new(%s,%s)", K.g(v.Min), K.g(v.Max))
	elseif t == "NumberSequence" then
		local kps = {}
		for _, k in ipairs(v.Keypoints) do
			kps[#kps + 1] = string.format("NumberSequenceKeypoint.new(%s,%s,%s)", K.g(k.Time), K.g(k.Value), K.g(k.Envelope))
		end
		return "NumberSequence.new({" .. table.concat(kps, ",") .. "})"
	elseif t == "ColorSequence" then
		local kps = {}
		for _, k in ipairs(v.Keypoints) do
			kps[#kps + 1] = string.format(
				"ColorSequenceKeypoint.new(%s,Color3.new(%s,%s,%s))",
				K.g(k.Time), K.g(k.Value.R), K.g(k.Value.G), K.g(k.Value.B)
			)
		end
		return "ColorSequence.new({" .. table.concat(kps, ",") .. "})"
	elseif t == "EnumItem" then
		return tostring(v)
	elseif t == "UDim2" then
		return string.format("UDim2.new(%s,%s,%s,%s)", K.g(v.X.Scale), K.g(v.X.Offset), K.g(v.Y.Scale), K.g(v.Y.Offset))
	elseif t == "UDim" then
		return string.format("UDim.new(%s,%s)", K.g(v.Scale), K.g(v.Offset))
	elseif t == "Rect" then
		return string.format("Rect.new(%s,%s,%s,%s)", K.g(v.Min.X), K.g(v.Min.Y), K.g(v.Max.X), K.g(v.Max.Y))
	elseif t == "CFrame" then
		return K.cfStr(v)
	end
	return nil
end

function K.playAnim(id)
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then error("no humanoid") end
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local a = Instance.new("Animation")
	a.AnimationId = id
	local track = animator:LoadAnimation(a)
	ownTracks[track] = true
	track:Play()
end

function K.frameError(a, b)
	return (a.Position - b.Position).Magnitude
		+ (a.XVector - b.XVector).Magnitude
		+ (a.YVector - b.YVector).Magnitude
end

function K.simplifyJoints(joints, tol)
	local n = #joints[1].frames
	if tol <= 0 or n <= 2 then return joints, n, n end

	local keep = { [1] = true, [n] = true }
	local stack = { { 1, n } }
	local ops = 0
	local times = joints[1].frames
	while #stack > 0 do
		local seg = table.remove(stack)
		local i, j = seg[1], seg[2]
		if j - i > 1 then
			local ti, tj = times[i][1], times[j][1]
			local span = math.max(tj - ti, 1e-6)
			local worst, worstK = 0, nil
			for k = i + 1, j - 1 do
				local alpha = (times[k][1] - ti) / span
				local e = 0
				for _, jt in ipairs(joints) do
					local f = jt.frames
					local err = K.frameError(f[k][2], f[i][2]:Lerp(f[j][2], alpha))
					if err > e then e = err end
				end
				if e > worst then worst, worstK = e, k end
				ops += #joints
			end
			if worst > tol and worstK then
				keep[worstK] = true
				stack[#stack + 1] = { i, worstK }
				stack[#stack + 1] = { worstK, j }
			end
			if ops > 40000 then
				ops = 0
				if coroutine.isyieldable() then task.wait() end
			end
		end
	end

	local out, kept = {}, 0
	for _, jt in ipairs(joints) do
		local list = {}
		for idx, f in ipairs(jt.frames) do
			if keep[idx] then list[#list + 1] = f end
		end
		kept = #list
		out[#out + 1] = { name = jt.name, part0 = jt.part0, part1 = jt.part1, frames = list }
	end
	return out, kept, n
end

local VFX_PROPS = {
	ParticleEmitter = {
		"Texture", "Rate", "Lifetime", "Speed", "Size", "Color", "Transparency", "Rotation", "RotSpeed",
		"SpreadAngle", "Acceleration", "Drag", "EmissionDirection", "LightEmission", "LightInfluence",
		"LockedToPart", "ZOffset", "Orientation", "VelocityInheritance", "TimeScale", "Squash", "Shape",
		"ShapeInOut", "ShapeStyle", "ShapePartial", "FlipbookLayout", "FlipbookMode", "FlipbookFramerate",
		"FlipbookStartRandom", "Brightness",
	},
	Beam = {
		"Texture", "TextureLength", "TextureMode", "TextureSpeed", "Color", "Transparency", "LightEmission",
		"LightInfluence", "Width0", "Width1", "Segments", "CurveSize0", "CurveSize1", "FaceCamera", "ZOffset",
	},
	Trail = {
		"Texture", "TextureLength", "TextureMode", "Color", "Transparency", "LightEmission", "LightInfluence",
		"Lifetime", "MinLength", "MaxLength", "WidthScale", "FaceCamera",
	},
	Fire = { "Color", "SecondaryColor", "Size", "Heat", "TimeScale" },
	Smoke = { "Color", "Size", "Opacity", "RiseVelocity", "TimeScale" },
	Sparkles = { "SparkleColor", "TimeScale" },
	PointLight = { "Brightness", "Color", "Range", "Shadows" },
	SpotLight = { "Brightness", "Color", "Range", "Shadows", "Angle", "Face" },
	SurfaceLight = { "Brightness", "Color", "Range", "Shadows", "Angle", "Face" },
	Highlight = { "FillColor", "FillTransparency", "OutlineColor", "OutlineTransparency", "DepthMode" },
	Explosion = { "BlastRadius", "DestroyJointRadiusPercent", "ExplosionType", "Visible" },
	ForceField = { "Visible" },
	Atmosphere = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" },
	BloomEffect = { "Intensity", "Size", "Threshold" },
	BlurEffect = { "Size" },
	ColorCorrectionEffect = { "Brightness", "Contrast", "Saturation", "TintColor" },
	DepthOfFieldEffect = { "FarIntensity", "FocusDistance", "InFocusRadius", "NearIntensity" },
	SunRaysEffect = { "Intensity", "Spread" },
}
local SFX_PROPS = {
	"SoundId", "Volume", "PlaybackSpeed", "Looped", "TimePosition",
	"RollOffMode", "RollOffMinDistance", "RollOffMaxDistance",
}

function K.readProps(inst, list)
	local props = {}
	for _, name in ipairs(list) do
		local ok, v = pcall(function() return inst[name] end)
		if ok then
			local l = K.lit(v)
			if l then props[#props + 1] = { name, l } end
		end
	end
	return props
end

function K.attachMount(att, model)
	if not att then return nil end
	local part = att.Parent
	if part and part:IsA("BasePart") then
		local root = model and model:FindFirstChild("HumanoidRootPart")
		local world = part.CFrame * att.CFrame
		if model and part:IsDescendantOf(model) then
			-- rcf: the same spot relative to the root, used when the rig that plays it has no part with this name
			return { part = part.Name, cf = att.CFrame, rcf = root and root.CFrame:ToObjectSpace(world) or nil }
		end
		return { part = nil, cf = root and root.CFrame:ToObjectSpace(world) or world }
	end
	return nil
end

function K.mountInfo(inst, model)
	local parent = inst.Parent
	if parent and parent:IsA("Attachment") then
		return K.attachMount(parent, model) or { cf = CFrame.new() }
	end
	if parent and parent:IsA("BasePart") then
		local root = model and model:FindFirstChild("HumanoidRootPart")
		if model and parent:IsDescendantOf(model) then
			return { part = parent.Name, cf = CFrame.new(), rcf = root and root.CFrame:ToObjectSpace(parent.CFrame) or nil }
		end
		return { part = nil, cf = root and root.CFrame:ToObjectSpace(parent.CFrame) or parent.CFrame }
	end
	return { part = nil, cf = CFrame.new() }
end

function K.buildVFXEvent(inst, model, t)
	local class = inst.ClassName
	local list = VFX_PROPS[class]
	if not list then return nil end
	local ev = {
		kind = "vfx", class = class, name = inst.Name, t = math.max(t or 0, 0),
		mount = K.mountInfo(inst, model), props = K.readProps(inst, list), enabled = false,
	}
	local okE, en = pcall(function() return inst.Enabled end)
	if okE then ev.enabled = en end
	if class == "ParticleEmitter" then
		ev.emit = tonumber(inst:GetAttribute("EmitCount")) or 15
		if not ev.enabled then ev.dur = inst.Lifetime.Max + 0.5 end
	elseif class == "Beam" or class == "Trail" then
		ev.att0 = K.attachMount(inst.Attachment0, model)
		ev.att1 = K.attachMount(inst.Attachment1, model)
	end
	return ev
end

function K.buildSFXEvent(s, _model, t)
	local ev = {
		kind = "sfx", name = s.Name, t = math.max(t or 0, 0), props = K.readProps(s, SFX_PROPS),
		pos = s.Parent ~= nil and (s.Parent:IsA("BasePart") or s.Parent:IsA("Attachment")),
	}
	local len, speed = s.TimeLength, math.max(s.PlaybackSpeed, 0.1)
	if len > 0 and not s.Looped then ev.dur = len / speed end
	if ev.pos then
		-- where the sound comes from (a hand, an attachment, a spot in the world): played from the same place
		local okM, mi = pcall(K.mountInfo, s, _model or lp.Character)
		if okM and mi then ev.mount = mi end
	end
	return ev
end

K.OBJ_PROPS = { "Size", "Color", "Material", "Transparency", "Reflectance" }
K.OBJ_EXTRA = { Part = { "Shape" }, MeshPart = { "MeshId", "TextureID" } }
K.OBJ_KIDS = {
	SpecialMesh = { "MeshId", "TextureId", "Scale", "Offset", "MeshType", "VertexColor" },
	Decal = { "Texture", "Face", "Transparency", "Color3" },
	Texture = { "Texture", "Face", "Transparency", "Color3", "StudsPerTileU", "StudsPerTileV" },
	SurfaceAppearance = { "ColorMap", "NormalMap", "MetalnessMap", "RoughnessMap", "AlphaMode" },
	PointLight = { "Brightness", "Range", "Color", "Enabled" },
	SpotLight = { "Brightness", "Range", "Color", "Angle", "Enabled" },
	SurfaceLight = { "Brightness", "Range", "Color", "Angle", "Face", "Enabled" },
	Attachment = { "CFrame", "Visible" },
	ParticleEmitter = { "Texture", "Color", "Size", "Transparency", "Lifetime", "Rate", "Speed", "SpreadAngle", "Rotation", "RotSpeed", "LightEmission", "LightInfluence", "Acceleration", "Drag", "EmissionDirection", "Enabled", "ZOffset", "Orientation", "LockedToPart", "VelocityInheritance", "TimeScale", "Squash" },
	Fire = { "Color", "SecondaryColor", "Heat", "Size", "Enabled" },
	Smoke = { "Color", "Opacity", "RiseVelocity", "Size", "Enabled" },
	Sparkles = { "SparkleColor", "Enabled" },
	Highlight = { "FillColor", "OutlineColor", "FillTransparency", "OutlineTransparency", "DepthMode", "Enabled" },
	Sound = { "SoundId", "Volume", "PlaybackSpeed", "Looped", "RollOffMaxDistance", "RollOffMinDistance", "Playing" },
}
K.OBJ_CLASS = { Part = true, WedgePart = true, CornerWedgePart = true, TrussPart = true, MeshPart = true }

function K.objPivot(inst)
	if inst:IsA("BasePart") then return inst.CFrame end
	local h = inst:FindFirstChild("Handle")
	if h and h:IsA("BasePart") then return h.CFrame end
	local ok, cf = pcall(inst.GetPivot, inst)
	if ok and cf then return cf end
	local p = inst:FindFirstChildWhichIsA("BasePart", true)
	return p and p.CFrame
end

function K.objMount(inst, model, pivot)
	if not (model and inst:IsDescendantOf(model)) then return nil end
	local handle = inst:IsA("BasePart") and inst or inst:FindFirstChild("Handle") or inst:FindFirstChildWhichIsA("BasePart", true)
	if not handle then return nil end
	local ok, joints = pcall(handle.GetJoints, handle)
	if not ok then return nil end
	for _, j in ipairs(joints) do
		local okJ, other = pcall(function() return j.Part0 == handle and j.Part1 or j.Part0 end)
		if okJ and other and other ~= handle and other:IsA("BasePart") and other:IsDescendantOf(model) and not other:IsDescendantOf(inst) then
			return { part = other.Name, cf = other.CFrame:ToObjectSpace(pivot) }
		end
	end
	return nil
end

function K.buildObjEvent(inst, model, t)
	local root = (model and model:FindFirstChild("HumanoidRootPart")) or K.getRoot()
	if not root then return nil end
	local pivot = K.objPivot(inst)
	if not pivot then return nil end
	local list = {}
	if inst:IsA("BasePart") then
		list[1] = inst
	else
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("BasePart") and #list < 300 then list[#list + 1] = d end
		end
	end
	if #list == 0 then return nil end
	local parts = {}
	for _, d in ipairs(list) do
		local cls = K.OBJ_CLASS[d.ClassName] and d.ClassName or "Part"
		local names = table.clone(K.OBJ_PROPS)
		for _, n in ipairs(K.OBJ_EXTRA[cls] or {}) do names[#names + 1] = n end
		local kids = {}
		for _, k in ipairs(d:GetChildren()) do
			local kp = K.OBJ_KIDS[k.ClassName]
			if kp and #kids < 24 then
				local ent = { cls = k.ClassName, props = K.readProps(k, kp) }
				if k.ClassName == "Attachment" then
					-- effects live under attachments: keep them
					local sub = {}
					for _, sk in ipairs(k:GetChildren()) do
						local sp = K.OBJ_KIDS[sk.ClassName]
						if sp and sk.ClassName ~= "Attachment" and #sub < 10 then sub[#sub + 1] = { cls = sk.ClassName, props = K.readProps(sk, sp) } end
					end
					ent.kids = sub
				end
				kids[#kids + 1] = ent
			end
		end
		parts[#parts + 1] = { cls = cls, name = d.Name, rel = pivot:ToObjectSpace(d.CFrame), props = K.readProps(d, names), kids = kids }
	end
	return {
		kind = "obj", class = inst.ClassName, name = inst.Name, t = math.max(t or 0, 0), props = {},
		spec = { parts = parts }, rel = root.CFrame:ToObjectSpace(pivot), _root0 = root.CFrame,
		dummy = inst:IsA("Model") and inst:FindFirstChildWhichIsA("Humanoid", true) ~= nil,
		mount = K.objMount(inst, model, pivot),
	}
end

X.guiCache = setmetatable({}, { __mode = "k" })
X.guiActive = 0
X.GUI_COMMON = { "AnchorPoint", "Position", "Size", "Rotation", "BackgroundColor3", "BackgroundTransparency", "BorderSizePixel", "Visible", "ZIndex", "ClipsDescendants", "LayoutOrder" }
X.GUI_IMG = { "Image", "ImageColor3", "ImageTransparency", "ScaleType", "SliceCenter", "ImageRectOffset", "ImageRectSize", "TileSize" }
X.GUI_TXT = { "Text", "TextColor3", "TextSize", "Font", "TextTransparency", "TextStrokeColor3", "TextStrokeTransparency", "TextScaled", "TextXAlignment", "TextYAlignment", "RichText", "TextWrapped" }
X.GUI_OBJ = {
	Frame = {}, ScrollingFrame = {}, CanvasGroup = { "GroupTransparency", "GroupColor3" },
	ImageLabel = X.GUI_IMG, ImageButton = X.GUI_IMG, TextLabel = X.GUI_TXT, TextButton = X.GUI_TXT,
	ViewportFrame = { "Ambient", "LightColor", "ImageColor3", "ImageTransparency" },
}
X.GUI_MOD = {
	UICorner = { "CornerRadius" }, UIStroke = { "Color", "Thickness", "Transparency", "ApplyStrokeMode", "LineJoinMode" },
	UIGradient = { "Color", "Transparency", "Rotation", "Offset" }, UIScale = { "Scale" },
	UIAspectRatioConstraint = { "AspectRatio", "AspectType", "DominantAxis" },
	UIListLayout = { "FillDirection", "HorizontalAlignment", "VerticalAlignment", "Padding", "SortOrder" },
	UIPadding = { "PaddingBottom", "PaddingLeft", "PaddingRight", "PaddingTop" },
	UISizeConstraint = { "MaxSize", "MinSize" }, UITextSizeConstraint = { "MaxTextSize", "MinTextSize" },
}
do
	local base = { "Position", "Size", "Rotation", "AnchorPoint", "BackgroundTransparency", "BackgroundColor3", "Visible" }
	local function join(extra)
		local t = table.clone(base)
		for _, n in ipairs(extra) do t[#t + 1] = n end
		return t
	end
	local img = join({ "ImageTransparency", "ImageColor3", "Image", "ImageRectOffset", "ImageRectSize" })
	local txt = join({ "Text", "TextTransparency", "TextColor3", "TextStrokeTransparency" })
	X.GUI_TRACK = {
		Frame = base, ScrollingFrame = base, CanvasGroup = join({ "GroupTransparency" }), ViewportFrame = img,
		ImageLabel = img, ImageButton = img, TextLabel = txt, TextButton = txt,
		UIStroke = { "Transparency", "Thickness", "Color" }, UIGradient = { "Offset", "Rotation", "Transparency", "Color" },
		UIScale = { "Scale" }, UICorner = { "CornerRadius" },
	}
end

function X.guiTrack(ev, insts, target, flat)
	if X.guiActive >= 4 then return end
	X.guiActive += 1
	task.spawn(function()
		local g = ev.gui
		local tracked, last = {}, {}
		for i = 1, 160 do
			local inst = insts[i]
			local plist = inst and X.GUI_TRACK[inst.ClassName]
			if plist and #tracked < 80 then
				tracked[#tracked + 1] = { i, inst, plist }
				local l = {}
				for _, pn in ipairs(plist) do
					local ok, v = pcall(function() return inst[pn] end)
					l[pn] = ok and K.lit(v) or nil
				end
				last[i] = l
			end
		end
		local t0 = os.clock()
		while Run.alive and os.clock() - t0 < 25 do
			task.wait(0.05)
			local dt = os.clock() - t0
			for _, tr in ipairs(tracked) do
				local i, inst, plist = tr[1], tr[2], tr[3]
				if inst.Parent then
					local cur = last[i]
					pcall(function()
						for _, pn in ipairs(plist) do
							if not (flat and i == 2 and (pn == "Position" or pn == "Size" or pn == "AnchorPoint")) then
								local l = K.lit(inst[pn])
								if l and l ~= cur[pn] then
									cur[pn] = l
									if #g.keys < 4000 then g.keys[#g.keys + 1] = { math.floor(dt * 100 + 0.5) / 100, i, pn, l } end
								end
							end
						end
					end)
				end
			end
			g.dur = dt
			local gone = not target.Parent
			if not gone then
				if target:IsA("ScreenGui") then gone = not target.Enabled else gone = not target.Visible end
			end
			if gone then break end
		end
		g.dur = math.max(g.dur or 0, 0.3)
		X.guiActive -= 1
	end)
end

function X.snapshotGui(target, static)
	if target:GetAttribute("_Replay") then return nil end
	local isSg = target:IsA("ScreenGui")
	local isLayer = isSg or target:IsA("BillboardGui") or target:IsA("SurfaceGui")
	if not isLayer and not target:IsA("GuiObject") then return nil end
	if not static then
		if isLayer and not target.Enabled then return nil end
		if not isLayer and not target.Visible then return nil end
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
		local best = 0
		for _, o in ipairs(isLayer and target:GetChildren() or { target }) do
			if o:IsA("GuiObject") and o.Visible then
				local a = (o.AbsoluteSize.X * o.AbsoluteSize.Y) / math.max(vp.X * vp.Y, 1)
				if a > best then best = a end
			end
		end
		if best < (X.inWindow() and 0.03 or 0.18) and not X.inCutscene() then return nil end
	end
	local owner = isSg and target or target:FindFirstAncestorOfClass("ScreenGui")
	local ign = owner and owner.IgnoreGuiInset
	if ign == nil then ign = true end
	local nodes, insts = {}, {}
	nodes[1] = { c = "ScreenGui", n = "Replay2D", p = 0, pr = {
		{ "DisplayOrder", K.g(owner and owner.DisplayOrder or 998) }, { "IgnoreGuiInset", tostring(ign) }, { "ResetOnSpawn", "false" },
	} }
	insts[1] = isSg and target or nil
	local queue, head = {}, 1
	if isSg then
		for _, ch in ipairs(target:GetChildren()) do queue[#queue + 1] = { ch, 1 } end
	elseif isLayer then
		local w, h = 300, 300
		local okA, asz = pcall(function() return target.AbsoluteSize end)
		if okA and asz.X > 0 and asz.Y > 0 then w, h = math.min(asz.X, 1200), math.min(asz.Y, 1200) end
		nodes[2] = { c = "Frame", n = target.Name, p = 1, pr = {
			{ "AnchorPoint", "Vector2.new(0.5,0.5)" }, { "Position", "UDim2.fromScale(0.5,0.5)" },
			{ "Size", string.format("UDim2.fromOffset(%s,%s)", K.g(w), K.g(h)) }, { "BackgroundTransparency", "1" },
		} }
		for _, ch in ipairs(target:GetChildren()) do queue[#queue + 1] = { ch, 2 } end
	else
		queue[1] = { target, 1 }
	end
	while queue[head] and #nodes < 150 do
		local item = queue[head]
		head += 1
		local inst, parentIdx = item[1], item[2]
		local cls = inst.ClassName
		local plist, mod = X.GUI_OBJ[cls], X.GUI_MOD[cls]
		if plist or mod then
			local names = {}
			local pr = {}
			if plist then
				for _, n in ipairs(X.GUI_COMMON) do names[#names + 1] = n end
				for _, n in ipairs(plist) do names[#names + 1] = n end
				pr[1] = { "Active", "false" }
			else
				names = mod
			end
			for _, pn in ipairs(names) do
				local ok, v = pcall(function() return inst[pn] end)
				if ok then
					local l = K.lit(v)
					if l then pr[#pr + 1] = { pn, l } end
				end
			end
			nodes[#nodes + 1] = { c = cls, n = inst.Name, p = parentIdx, pr = pr }
			insts[#nodes] = inst
			local idx = #nodes
			for _, ch in ipairs(inst:GetChildren()) do queue[#queue + 1] = { ch, idx } end
		end
	end
	if #nodes < ((isLayer and not isSg) and 3 or 2) then return nil end
	local flat = false
	if not isLayer and nodes[2] and target.Parent ~= owner then
		flat = true
		for _, kv in ipairs(nodes[2].pr) do
			if kv[1] == "Position" then
				kv[2] = string.format("UDim2.fromOffset(%s,%s)", K.g(target.AbsolutePosition.X), K.g(target.AbsolutePosition.Y))
			elseif kv[1] == "Size" then
				kv[2] = string.format("UDim2.fromOffset(%s,%s)", K.g(target.AbsoluteSize.X), K.g(target.AbsoluteSize.Y))
			elseif kv[1] == "AnchorPoint" then
				kv[2] = "Vector2.new(0,0)"
			end
		end
	end
	local ev = {
		kind = "gui", class = target.ClassName, name = "2D: " .. target.Name, t = 0, props = {}, dur = 3,
		gui = { nodes = nodes, keys = {}, dur = static and 3 or 0.3 },
	}
	if not static then X.guiTrack(ev, insts, target, flat) end
	return ev
end

function K.buildGuiEvent(inst, model, t)
	local ev = X.guiCache[inst]
	if ev == nil then
		ev = X.snapshotGui(inst, false) or false
		X.guiCache[inst] = ev
	end
	if not ev then return nil end
	local c = table.clone(ev)
	c.t = math.max(t or 0, 0)
	return c
end

function K.kidStr(k)
	local kp = {}
	for _, kv in ipairs(k.props) do kp[#kp + 1] = string.format("{%q, %s}", kv[1], kv[2]) end
	local sub = {}
	for _, sk in ipairs(k.kids or {}) do sub[#sub + 1] = K.kidStr(sk) end
	return string.format("{ cls = %q, props = { %s }, kids = { %s } }", k.cls, table.concat(kp, ", "), table.concat(sub, ", "))
end

function K.specStr(sp)
	local L = { "{ parts = {" }
	for _, d in ipairs(sp.parts) do
		local ps, ks = {}, {}
		for _, kv in ipairs(d.props) do ps[#ps + 1] = string.format("{%q, %s}", kv[1], kv[2]) end
		for _, k in ipairs(d.kids) do ks[#ks + 1] = K.kidStr(k) end
		L[#L + 1] = string.format("{ cls = %q, name = %q, rel = %s, props = { %s }, kids = { %s } },", d.cls, d.name, K.cfStr(d.rel), table.concat(ps, ", "), table.concat(ks, ", "))
	end
	L[#L + 1] = "} }"
	return table.concat(L, "\n")
end

function K.camKeep(e)
	local sm = e.cam
	if not sm or #sm < 2 then return false end
	if e.forced and sm[#sm][1] >= 0.5 then return true end
	local p0, fov0 = sm[1][2].Position, sm[1][3]
	local mv, df, far = 0, 0, 0
	for _, f in ipairs(sm) do
		mv = math.max(mv, (f[2].Position - p0).Magnitude)
		df = math.max(df, math.abs(f[3] - fov0))
		far = math.max(far, f[2].Position.Magnitude)
	end
	return mv > 1.5 or df > 3 or far > 20
end

function K.findAnimContext(id)
	local nid = tostring(id):match("%d+")
	local res = { modules = {}, models = {}, scripts = {} }
	if not nid then return res end
	local roots = { game:GetService("ReplicatedStorage"), game:GetService("StarterPack"), game:GetService("StarterPlayer"), game:GetService("Lighting"), workspace }
	local bp = lp:FindFirstChildOfClass("Backpack")
	if bp then table.insert(roots, 1, bp) end
	if lp.Character then table.insert(roots, 1, lp.Character) end
	local anim, n = nil, 0
	for _, root in ipairs(roots) do
		for _, d in ipairs(root:GetDescendants()) do
			n += 1
			if n % 3000 == 0 then task.wait() end
			if d:IsA("Animation") and tostring(d.AnimationId):find(nid, 1, true) then
				anim = d
				break
			end
		end
		if anim then break end
	end
	if not anim then return res end
	local top = anim:FindFirstAncestorOfClass("Tool")
	if not top then
		top = anim.Parent
		for _ = 1, 2 do
			local p = top and top.Parent
			if p and p ~= game and p.Parent ~= game then top = p else break end
		end
	end
	res.anim, res.top = anim, top
	if not top then return res end
	local list = top:GetDescendants()
	table.insert(list, 1, top)
	for i, d in ipairs(list) do
		if i % 2000 == 0 then task.wait() end
		if d:IsA("ModuleScript") then
			if #res.modules < 12 then
				local src
				if decompile then
					local ok, text = pcall(decompile, d)
					if ok and type(text) == "string" then src = text:sub(1, 60000) end
				end
				res.modules[#res.modules + 1] = { path = d:GetFullName(), class = d.ClassName, source = src }
			end
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			if #res.scripts < 12 then res.scripts[#res.scripts + 1] = d:GetFullName() end
		elseif (d:IsA("Model") or d:IsA("Tool") or d:IsA("Accoutrement")) and #res.models < 4 then
			local ok, ev = pcall(K.buildObjEvent, d, nil, 0)
			if ok and ev and ev.spec then res.models[#res.models + 1] = { name = d.Name, path = d:GetFullName(), spec = ev.spec } end
		end
	end
	return res
end

function K.longStr(str)
	local n = 0
	while str:find("]" .. string.rep("=", n) .. "]", 1, true) do n += 1 end
	local eq = string.rep("=", n)
	return "[" .. eq .. "[\n" .. str .. "\n]" .. eq .. "]"
end

function K.buildToolCode(id, animCode, ctx, label)
	local name = tostring(label or "Animation"):gsub("[^%w _%-]", ""):sub(1, 28)
	if name == "" then name = "Animation" end
	local L = {}
	local function add(t) L[#L + 1] = t end
	add("-- TOOL generated by the FX / Animation Logger")
	add("-- Equip / hold the tool and click (or tap) to play: " .. name)
	add("-- Models and modules found next to the animation are listed in MODELS and MODULES below.")
	if ctx and ctx.top then add("-- Found in: " .. ctx.top:GetFullName()) end
	for _, sp in ipairs(ctx and ctx.scripts or {}) do add("-- script: " .. sp) end
	add("")
	add("local NAME = " .. string.format("%q", name))
	add("local ANIM = " .. K.longStr(animCode))
	add("")
	add("local MODELS = {")
	for _, m in ipairs(ctx and ctx.models or {}) do
		add(string.format("\t{ name = %q, path = %q, spec = %s },", m.name, m.path, (K.specStr(m.spec):gsub("\n", "\n\t"))))
	end
	add("}")
	add("local MODULES = {")
	for _, m in ipairs(ctx and ctx.modules or {}) do
		add(string.format("\t{ path = %q, class = %q, source = %s },", m.path, m.class, m.source and K.longStr(m.source) or "nil"))
	end
	add("}")
	add("local GENV = getgenv and getgenv() or _G")
	add("GENV.AVL_ToolModules = MODULES")
	add([==[

local Players = game:GetService("Players")
local lp = Players.LocalPlayer

local function mkPart(d)
	local ok, o = pcall(Instance.new, d.cls)
	local p = (ok and o and o:IsA("BasePart")) and o or Instance.new("Part")
	for _, kv in ipairs(d.props) do pcall(function() p[kv[1]] = kv[2] end) end
	p.Name = d.name
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	local function addKids(parent, kids, depth)
		for _, k in ipairs(kids or {}) do
			local okK, o2 = pcall(Instance.new, k.cls)
			if okK and o2 then
				for _, kv in ipairs(k.props) do pcall(function() o2[kv[1]] = kv[2] end) end
				o2.Parent = parent
				if depth < 2 and k.kids then addKids(o2, k.kids, depth + 1) end
			end
		end
	end
	addKids(p, d.kids, 0)
	return p
end

-- the first model found next to the animation becomes what you hold
local function buildHandle(tool)
	local m = MODELS[1]
	if not (m and m.spec and m.spec.parts[1]) then return false end
	local made, first = {}, nil
	for i, d in ipairs(m.spec.parts) do
		local ok, p = pcall(mkPart, d)
		if ok and p then
			made[i] = p
			first = first or i
		end
	end
	if not first then return false end
	local h = made[first]
	h.Name = "Handle"
	h.Parent = tool
	local base = m.spec.parts[first].rel
	for i, p in pairs(made) do
		if p ~= h then
			p.CFrame = h.CFrame * (base:Inverse() * m.spec.parts[i].rel)
			local w = Instance.new("WeldConstraint")
			w.Part0 = h
			w.Part1 = p
			w.Parent = p
			p.Parent = tool
		end
	end
	return true
end

local last = 0
local function onActivated()
	if os.clock() - last < 0.25 then return end
	last = os.clock()
	local loader = loadstring or load
	local fn, err = loader(ANIM)
	if not fn then return warn("[tool] " .. tostring(err)) end
	task.spawn(function()
		local ok, e = pcall(fn)
		if not ok then warn("[tool] " .. tostring(e)) end
	end)
end

local function giveTool()
	local backpack = lp:FindFirstChildOfClass("Backpack") or lp:WaitForChild("Backpack", 5)
	if not backpack then return end
	local function clean(c)
		for _, t in ipairs(c:GetChildren()) do
			if t:IsA("Tool") and t:GetAttribute("_AVLTool") == NAME then t:Destroy() end
		end
	end
	clean(backpack)
	if lp.Character then clean(lp.Character) end
	local tool = Instance.new("Tool")
	tool.Name = NAME
	tool.CanBeDropped = false
	tool.ToolTip = "Plays: " .. NAME
	tool:SetAttribute("_AVLTool", NAME)
	tool.RequiresHandle = false
	if buildHandle(tool) then tool.RequiresHandle = true end
	tool.Activated:Connect(onActivated)
	tool.Parent = backpack
end

local G = getgenv and getgenv() or _G
if G.__AVLToolConn then pcall(function() G.__AVLToolConn:Disconnect() end) end
giveTool()
G.__AVLToolConn = lp.CharacterAdded:Connect(function()
	task.wait(1)
	giveTool()
end)
]==])
	return table.concat(L, "\n")
end

function K.animCat(e)
	local nm = tostring(e.name or ""):lower()
	local hp = nm .. " " .. tostring(e.path or ""):lower()
	local function has(h, list)
		for _, w in ipairs(list) do
			if h:find(w, 1, true) then return true end
		end
		return false
	end
	if X.cutIds[e.id] or (X.isCutText and X.isCutText(hp)) then return "Cutscenes" end
	if has(nm, { "hit", "hurt", "damage", "stun", "knock", "ragdoll", "flinch", "getup", "recoil", "impact", "pain", "stagger" }) then return "Hits" end
	if has(nm, { "block", "parry", "guard", "deflect", "defend" }) then return "Block" end
	if has(nm, { "emote", "dance", "wave", "laugh", "cheer", "point", "salute", "taunt", "bow", "clap" }) then return "Emotes" end
	if has(hp, { "moveset", "skill", "abilit", "special", "ultimate", "spell", "cast", "technique", "finisher", "awaken", "stance", "charge", "beam", "blast", "move1", "move2", "move3", "move4", "move5", "move 1", "move 2", "move 3", "move 4" }) then return "Movesets" end
	if has(nm, { "m1", "m2", "punch", "slash", "swing", "attack", "combo", "kick", "strike", "uppercut", "stab", "shoot", "throw", "light", "heavy" }) then return "Attacks" end
	if has(nm, { "walk", "run", "idle", "jump", "fall", "climb", "swim", "sprint", "dash", "slide", "crouch", "roll", "dodge", "land", "sit", "fly" }) then return "Movement" end
	return "Other"
end

function K.simpleCode(id)
	local info = animInfo[id] or {}
	return "-- Animation: " .. K.animName(id) .. " | Type: SIMPLE\n" .. string.format([==[-- Play animation %s on your character
-- (the animation must be usable by that game/account - otherwise use the frame-by-frame script)
local Players = game:GetService("Players")
local char = Players.LocalPlayer.Character or Players.LocalPlayer.CharacterAdded:Wait()
local hum = char:WaitForChild("Humanoid")
local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)

local anim = Instance.new("Animation")
anim.AnimationId = "%s"
local track = animator:LoadAnimation(anim)
track.Priority = Enum.AnimationPriority.%s
track.Looped = %s
track:Play(0.1, 1, %s)
]==], id, id, info.priority or "Action", tostring(info.looped or false), K.num(info.speed or 1))
end

local FX_RUNTIME = [==[
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local fxChar = lp.Character or lp.CharacterAdded:Wait()
local fxRoot = fxChar:WaitForChild("HumanoidRootPart")

-- Private / blocked audio can't load outside its own game. Map its id to audio that DOES play for you:
-- SFX_SWAP["123456789"] = 987654321          -- another public rbxassetid
-- SFX_SWAP["123456789"] = "mysound.mp3"      -- your own file in the executor workspace folder
local SFX_SWAP = {}

local function resolveSwap(alt)
	if type(alt) == "number" then return "rbxassetid://" .. math.floor(alt) end
	if type(alt) ~= "string" or alt == "" then return nil end
	if alt:find("^rbxassetid://") then return alt end
	if alt:match("^%d+$") then return "rbxassetid://" .. alt end
	if getcustomasset and isfile and isfile(alt) then
		local ok, r = pcall(getcustomasset, alt)
		if ok and r then return r end
	end
	return nil
end

-- another rig names its parts differently (R6 "Right Arm" / R15 "RightHand"): try the matching part
local PART_ALIAS = {
	["Torso"] = { "UpperTorso", "LowerTorso" }, ["UpperTorso"] = { "Torso" }, ["LowerTorso"] = { "Torso" },
	["Right Arm"] = { "RightHand", "RightLowerArm", "RightUpperArm" }, ["Left Arm"] = { "LeftHand", "LeftLowerArm", "LeftUpperArm" },
	["Right Leg"] = { "RightFoot", "RightLowerLeg", "RightUpperLeg" }, ["Left Leg"] = { "LeftFoot", "LeftLowerLeg", "LeftUpperLeg" },
	["RightHand"] = { "Right Arm" }, ["RightLowerArm"] = { "Right Arm" }, ["RightUpperArm"] = { "Right Arm" },
	["LeftHand"] = { "Left Arm" }, ["LeftLowerArm"] = { "Left Arm" }, ["LeftUpperArm"] = { "Left Arm" },
	["RightFoot"] = { "Right Leg" }, ["RightLowerLeg"] = { "Right Leg" }, ["RightUpperLeg"] = { "Right Leg" },
	["LeftFoot"] = { "Left Leg" }, ["LeftLowerLeg"] = { "Left Leg" }, ["LeftUpperLeg"] = { "Left Leg" },
}
local function findPart(name)
	local p = fxChar:FindFirstChild(name, true)
	if p then return p end
	for _, alt in ipairs(PART_ALIAS[name] or {}) do
		p = fxChar:FindFirstChild(alt, true)
		if p then return p end
	end
	return nil
end

local function mountFor(m)
	local att = Instance.new("Attachment")
	local part = m and m.part and findPart(m.part)
	if part and part:IsA("BasePart") then
		att.CFrame = m.cf or CFrame.new()
		att.Parent = part
		return att, att
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = fxRoot.CFrame * ((m and ((m.part and m.rcf) or m.cf)) or CFrame.new())
	p:SetAttribute("_Replay", true)
	p.Parent = workspace
	att.Parent = p
	return att, p
end

local function setProps(inst, props)
	for _, kv in ipairs(props) do
		pcall(function() inst[kv[1]] = kv[2] end)
	end
end

local function mkPart(d)
	local ok, o = pcall(Instance.new, d.cls)
	local p = (ok and o and o:IsA("BasePart")) and o or Instance.new("Part")
	for _, kv in ipairs(d.props) do
		pcall(function() p[kv[1]] = kv[2] end)
	end
	p.Name = d.name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	local function addKids(parent, kids, depth)
		for _, k in ipairs(kids or {}) do
			local okK, o2 = pcall(Instance.new, k.cls)
			if okK and o2 then
				for _, kv in ipairs(k.props) do pcall(function() o2[kv[1]] = kv[2] end) end
				o2.Parent = parent
				if depth < 2 and k.kids then addKids(o2, k.kids, depth + 1) end
			end
		end
	end
	addKids(p, d.kids, 0)
	return p
end

-- a spawned object (sword, dummy, parts...) rebuilt from its parts
local function playObj(e)
	local holder = Instance.new("Model")
	holder:SetAttribute("_Replay", true)
	holder.Name = e.name or "Spawned"
	local made = {}
	for i, d in ipairs(e.spec.parts) do
		local ok, p = pcall(mkPart, d)
		if ok and p then
			made[i] = p
			p.Parent = holder
		end
	end
	if next(made) == nil then
		holder:Destroy()
		return
	end
	local attached = e.mount and e.mount.part and findPart(e.mount.part)
	local pivotCF
	if attached and attached:IsA("BasePart") then
		pivotCF = attached.CFrame * e.mount.cf
	else
		attached = nil
		pivotCF = fxRoot.CFrame * (e.rel or CFrame.new())
	end
	for i, d in ipairs(e.spec.parts) do
		if made[i] then made[i].CFrame = pivotCF * d.rel end
	end
	holder.Parent = workspace
	local life = (e.dur or 2.5)
	if attached then -- held / worn: follows the animation
		for _, p in pairs(made) do
			p.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = attached
			w.Part1 = p
			w.Parent = p
		end
	elseif e.path and #e.path >= 2 then -- flies / moves on its own
		local root0 = fxRoot.CFrame
		task.spawn(function()
			local t0 = os.clock()
			local path = e.path
			local i = 1
			while holder.Parent and os.clock() - t0 < life do
				local t = os.clock() - t0
				while i < #path - 1 and path[i + 1][1] < t do i += 1 end
				local a, b = path[i], path[i + 1]
				local al = math.clamp((t - a[1]) / math.max(b[1] - a[1], 1e-4), 0, 1)
				local pc = root0 * a[2]:Lerp(b[2], al)
				for k, d in ipairs(e.spec.parts) do
					if made[k] then made[k].CFrame = pc * d.rel end
				end
				RunService.Heartbeat:Wait()
			end
		end)
	end
	Debris:AddItem(holder, life + 0.3)
end

-- cutscene camera: plays the recorded camera path (relative to where you stand), then gives the camera back
local function playCam(e)
	local cam = workspace.CurrentCamera
	local pts = e.cam
	if not cam or not pts or #pts < 2 then return end
	local rootCF = fxRoot.CFrame
	local oldType, oldFov = cam.CameraType, cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	pcall(function() workspace:SetAttribute("_ReplayCam", true) end)
	local t0 = os.clock()
	local last = pts[#pts][1]
	local i = 1
	while os.clock() - t0 < last do
		local t = os.clock() - t0
		while i < #pts - 1 and pts[i + 1][1] < t do i += 1 end
		local a, b = pts[i], pts[i + 1]
		local al = math.clamp((t - a[1]) / math.max(b[1] - a[1], 1e-4), 0, 1)
		cam.CFrame = rootCF * a[2]:Lerp(b[2], al)
		cam.FieldOfView = a[3] + (b[3] - a[3]) * al
		RunService.RenderStepped:Wait()
	end
	cam.CameraType = oldType
	cam.FieldOfView = oldFov
	pcall(function() workspace:SetAttribute("_ReplayCam", nil) end)
end

local TweenService = game:GetService("TweenService")
local function playGui(e)
	local g = e.gui
	if not g or not g.nodes or #g.nodes == 0 then return end
	local insts = {}
	for i, n in ipairs(g.nodes) do
		local inst = Instance.new(n.c)
		inst.Name = n.n
		for _, kv in ipairs(n.pr) do pcall(function() inst[kv[1]] = kv[2] end) end
		insts[i] = inst
	end
	for i, n in ipairs(g.nodes) do
		if n.p > 0 and insts[n.p] then insts[i].Parent = insts[n.p] end
	end
	local root = insts[1]
	root:SetAttribute("_Replay", true)
	local okH, hui = pcall(function() return gethui() end)
	root.Parent = (okH and hui) or lp:WaitForChild("PlayerGui")
	task.spawn(function()
		local t0 = os.clock()
		for _, k in ipairs(g.keys or {}) do
			local w = k[1] - (os.clock() - t0)
			if w > 0 then task.wait(w) end
			local inst = insts[k[2]]
			if inst then
				pcall(function()
					local tv = typeof(k[4])
					if tv == "UDim2" or tv == "number" or tv == "Color3" or tv == "Vector2" or tv == "UDim" then
						TweenService:Create(inst, TweenInfo.new(0.06, Enum.EasingStyle.Linear), { [k[3]] = k[4] }):Play()
					else
						inst[k[3]] = k[4]
					end
				end)
			end
		end
	end)
	task.delay((e.dur or g.dur or 3) + 0.5, function() pcall(function() root:Destroy() end) end)
end

-- Private / blocked audio cannot be downloaded (Roblox only gives it to the game that owns it).
-- With this on, the script looks for a PUBLIC sound with the same name and the closest length and plays that instead.
local AUTO_PUBLIC_SFX = true
local PUBLIC_SFX = {}
local HttpService = game:GetService("HttpService")

local function httpJson(url)
	local rq = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)
	if not rq then return nil end
	local ok, res = pcall(rq, { Url = url, Method = "GET", Headers = { ["Accept"] = "application/json" } })
	if not ok or type(res) ~= "table" or not (res.Success or res.StatusCode == 200) then return nil end
	local okJ, data = pcall(function() return HttpService:JSONDecode(res.Body) end)
	return okJ and data or nil
end

local function soundLoads(id, wait)
	local s = Instance.new("Sound")
	s:SetAttribute("_Replay", true)
	s.Volume = 0
	s.SoundId = id
	s.Parent = SoundService
	local t0 = os.clock()
	while os.clock() - t0 < (wait or 3) and not (s.IsLoaded and s.TimeLength > 0) do task.wait(0.1) end
	local ok, len = s.IsLoaded and s.TimeLength > 0, s.TimeLength
	pcall(function() s:Destroy() end)
	return ok, len
end

local function publicFor(name, target)
	local base = tostring(name or ""):gsub("(%l)(%u)", "%1 %2"):gsub("[_%-%.%d]+", " "):gsub("%s+", " ")
	base = base:match("^%s*(.-)%s*$") or ""
	local words = {}
	if #base >= 3 and base:lower() ~= "sound" then
		words[#words + 1] = base
		words[#words + 1] = base .. " sound effect"
	end
	words[#words + 1] = "sound effect"
	for _, kw in ipairs(words) do
		local data = httpJson("https://apis.roblox.com/toolbox-service/v1/marketplace/3?keyword=" .. HttpService:UrlEncode(kw) .. "&num=20&pageNumber=0&sortType=Relevance")
		local ids = {}
		for _, it in ipairs(data and data.data or {}) do
			if it.id then ids[#ids + 1] = it.id end
		end
		local n = math.min(#ids, 10)
		if n > 0 then
			local res, pending = {}, n
			for i = 1, n do
				task.spawn(function()
					local ok, len = soundLoads("rbxassetid://" .. ids[i], 3)
					res[i] = { id = ids[i], ok = ok, len = len }
					pending = pending - 1
				end)
			end
			local t0 = os.clock()
			while pending > 0 and os.clock() - t0 < 6 do task.wait(0.1) end
			local best, bestScore
			for i = 1, n do
				local r = res[i]
				if r and r.ok then
					local score = target and math.abs(r.len - target) or i
					if not bestScore or score < bestScore then best, bestScore = r.id, score end
				end
			end
			if best then return "rbxassetid://" .. best end
		end
	end
	return nil
end

local function sfxSpeed(e)
	for _, kv in ipairs(e.props or {}) do
		if kv[1] == "PlaybackSpeed" then return math.max(tonumber(kv[2]) or 1, 0.1) end
	end
	return 1
end

-- checks every sound before it is due, so the replacement is already known when it plays
local sfxChecked = {}
local function prepareSfx(e)
	local raw
	for _, kv in ipairs(e.props or {}) do
		if kv[1] == "SoundId" then raw = tostring(kv[2]) end
	end
	if not raw or raw == "" or raw:find("^rbxasset://") or sfxChecked[raw] then return end
	sfxChecked[raw] = true
	task.spawn(function()
		if soundLoads(raw, 3) then return end
		local alt = resolveSwap(SFX_SWAP[raw] or SFX_SWAP[raw:match("%d+") or ""])
		if not alt and AUTO_PUBLIC_SFX then alt = publicFor(e.name, e.dur and e.dur * sfxSpeed(e) or nil) end
		if alt then PUBLIC_SFX[raw] = alt end
	end)
end

-- a VFX / SFX that was riding on something that moves follows the recorded path
local function followPath(holder, e)
	local path = e.path
	if not (holder and holder:IsA("BasePart") and type(path) == "table" and #path >= 2) then return end
	local root0 = fxRoot.CFrame
	task.spawn(function()
		local t0, i = os.clock(), 1
		local last = path[#path][1]
		while holder.Parent and os.clock() - t0 < last do
			local t = os.clock() - t0
			while i < #path - 1 and path[i + 1][1] < t do i += 1 end
			local a, b = path[i], path[i + 1]
			local al = math.clamp((t - a[1]) / math.max(b[1] - a[1], 1e-4), 0, 1)
			holder.CFrame = root0 * a[2]:Lerp(b[2], al)
			RunService.Heartbeat:Wait()
		end
	end)
end

local function playFX(e)
	if e.kind == "gui" then return playGui(e) end
	if e.kind == "obj" then return playObj(e) end
	if e.kind == "cam" then return playCam(e) end
	if e.kind == "sfx" then
		local s = Instance.new("Sound")
		s:SetAttribute("_Replay", true)
		setProps(s, e.props)
		local rawNow = tostring(s.SoundId)
		if PUBLIC_SFX[rawNow] then s.SoundId = PUBLIC_SFX[rawNow] end
		local sfxHolder
		if e.pos and e.mount then
			local att
			att, sfxHolder = mountFor(e.mount)
			s.Parent = att
			followPath(sfxHolder, e)
		else
			s.Parent = e.pos and fxRoot or SoundService
		end
		s:Play()
		Debris:AddItem(s, e.dur or 5)
		if sfxHolder then Debris:AddItem(sfxHolder, (e.dur or 5) + 1) end
		task.spawn(function()
			local t0 = os.clock()
			while s.Parent and not s.IsLoaded and os.clock() - t0 < 2 do task.wait(0.1) end
			if not s.Parent or (s.IsLoaded and s.TimeLength > 0) then return end
			local raw = tostring(s.SoundId)
			local alt = resolveSwap(SFX_SWAP[raw] or SFX_SWAP[raw:match("%d+") or ""]) or PUBLIC_SFX[raw]
			if not alt and AUTO_PUBLIC_SFX then
				alt = publicFor(e.name, e.dur and e.dur * sfxSpeed(e) or nil)
				if alt then PUBLIC_SFX[raw] = alt end
			end
			if alt and os.clock() - t0 < 0.6 then
				pcall(function()
					s:Stop()
					s.SoundId = alt
					s:Play()
				end)
			else
				warn("[FX] sound " .. raw .. " is private/blocked here and no public match was found. Add it to SFX_SWAP to hear it.")
			end
		end)
		return
	end

	local cls = e.class
	local fx = Instance.new(cls)
	fx:SetAttribute("_Replay", true)
	fx.Name = e.name or cls
	setProps(fx, e.props)
	local life = (e.dur or 2) + 2

	if cls == "Highlight" then
		fx.Adornee = fxChar
		fx.Parent = fxChar
	elseif cls == "Explosion" then
		fx.BlastPressure = 0
		fx.DestroyJointRadiusPercent = 0
		fx.Position = (fxRoot.CFrame * ((e.mount and ((e.mount.part and e.mount.rcf) or e.mount.cf)) or CFrame.new())).Position
		fx.Parent = workspace
	elseif cls == "ForceField" then
		fx.Parent = fxChar
	elseif cls == "Atmosphere" or fx:IsA("PostEffect") then
		fx.Parent = game:GetService("Lighting")
	elseif cls == "Beam" or cls == "Trail" then
		local a0, h0 = mountFor(e.att0 or e.mount)
		local a1, h1 = mountFor(e.att1 or e.mount)
		fx.Attachment0, fx.Attachment1 = a0, a1
		fx.Parent = a0
		Debris:AddItem(h0, life)
		Debris:AddItem(h1, life)
	else
		local att, holder = mountFor(e.mount)
		followPath(holder, e)
		if cls == "Fire" or cls == "Smoke" or cls == "Sparkles" then
			fx.Parent = att.Parent -- these legacy effects need a BasePart
		else
			fx.Parent = att
		end
		if cls == "ParticleEmitter" then
			if e.enabled then
				fx.Enabled = true
				task.delay(e.dur or 1.5, function() pcall(function() fx.Enabled = false end) end)
			else
				fx.Enabled = false
				task.spawn(function()
					RunService.Heartbeat:Wait()
					RunService.Heartbeat:Wait()
					if fx.Parent then fx:Emit(e.emit or 10) end
				end)
			end
		end
		Debris:AddItem(holder, life)
	end
	Debris:AddItem(fx, life)
end

for _, e in ipairs(FX) do
	if e.kind == "sfx" then prepareSfx(e) end
end

local mine = fxRoot.Parent == game:GetService("Players").LocalPlayer.Character
if mine then _G.__AnimClock = nil end

-- load particle textures first, otherwise a burst can be invisible
local textures = {}
for _, e in ipairs(FX) do
	for _, kv in ipairs(e.props or {}) do
		if kv[1] == "Texture" then textures[#textures + 1] = tostring(kv[2]) end
	end
end
task.spawn(function() pcall(function() game:GetService("ContentProvider"):PreloadAsync(textures) end) end)

for _, e in ipairs(FX) do
	task.spawn(function()
		local t0 = os.clock()
		while true do
			local clock, waited = mine and _G.__AnimClock, os.clock() - t0
			if e.tp and clock then
				-- follow the animation itself, so lag or speed changes can't desync it
				if clock >= e.tp or waited >= (e.t or 0) + 2 then break end
			elseif waited >= (e.t or 0) then
				break
			end
			task.wait()
		end
		local ok, err = pcall(playFX, e)
		if not ok then warn("[FX] skipped:", err) end
	end)
end
]==]

function K.indentLines(s, prefix)
	return (s:gsub("[^\n]+", function(l) return prefix .. l end))
end

function K.mountStr(m)
	if not m then return "nil" end
	return string.format(
		"{ part = %s, cf = %s%s }",
		m.part and string.format("%q", m.part) or "nil", K.cfStr(m.cf or CFrame.new()),
		m.rcf and (", rcf = " .. K.cfStr(m.rcf)) or ""
	)
end

-- long sequences are written one keypoint per line so the script reads cleanly
function K.prettyVal(v)
	v = tostring(v)
	local head = v:match("^(NumberSequence%.new%(%{)") or v:match("^(ColorSequence%.new%(%{)")
	if not head then return v end
	local pts = {}
	for kp in v:gmatch("%w+Keypoint%.new%b()") do pts[#pts + 1] = kp end
	if #pts <= 3 then return v end
	return head .. "\n\t\t\t" .. table.concat(pts, ",\n\t\t\t") .. ",\n\t\t})"
end

function K.evStr(ev)
	local L = {}
	local head = { "t = " .. K.g(ev.t or 0), string.format("kind = %q", ev.kind) }
	if ev.class then head[#head + 1] = string.format("class = %q", ev.class) end
	head[#head + 1] = string.format("name = %q", ev.name or "")
	if ev.enabled ~= nil then head[#head + 1] = "enabled = " .. tostring(ev.enabled) end
	if ev.emit then head[#head + 1] = "emit = " .. K.g(ev.emit) end
	if ev.dur then head[#head + 1] = "dur = " .. K.g(ev.dur) end
	if ev.pos then head[#head + 1] = "pos = true" end
	if ev.tp and ev.t == ev.tpt then head[#head + 1] = "tp = " .. K.g(ev.tp) end
	L[#L + 1] = "{ " .. table.concat(head, ", ") .. ","
	if ev.mount then L[#L + 1] = "\tmount = " .. K.mountStr(ev.mount) .. "," end
	if ev.att0 then L[#L + 1] = "\tatt0 = " .. K.mountStr(ev.att0) .. "," end
	if ev.att1 then L[#L + 1] = "\tatt1 = " .. K.mountStr(ev.att1) .. "," end
	if (ev.kind == "vfx" or ev.kind == "sfx") and ev.path and #ev.path >= 2 then
		local ps = {}
		for _, pt in ipairs(ev.path) do ps[#ps + 1] = string.format("{%s, %s}", K.g(pt[1]), K.cfStr(pt[2])) end
		L[#L + 1] = "\tpath = { " .. table.concat(ps, ", ") .. " },"
	end
	if ev.kind == "obj" and ev.spec then
		L[#L + 1] = "\trel = " .. K.cfStr(ev.rel or CFrame.new()) .. ","
		L[#L + 1] = "\tspec = " .. K.specStr(ev.spec) .. ","
		if ev.path and #ev.path >= 2 then
			local ps = {}
			for _, pt in ipairs(ev.path) do ps[#ps + 1] = string.format("{%s, %s}", K.g(pt[1]), K.cfStr(pt[2])) end
			L[#L + 1] = "\tpath = { " .. table.concat(ps, ", ") .. " },"
		end
	elseif ev.kind == "cam" and ev.cam then
		local cs = {}
		for _, pt in ipairs(ev.cam) do cs[#cs + 1] = string.format("{%s, %s, %s}", K.g(pt[1]), K.cfStr(pt[2]), K.g(pt[3])) end
		L[#L + 1] = "\tcam = { " .. table.concat(cs, ", ") .. " },"
	elseif ev.kind == "gui" and ev.gui then
		local ns = {}
		for _, n in ipairs(ev.gui.nodes) do
			local prs = {}
			for _, kv in ipairs(n.pr) do prs[#prs + 1] = string.format("{%q,%s}", kv[1], kv[2]) end
			ns[#ns + 1] = string.format("{c=%q,n=%q,p=%d,pr={%s}}", n.c, n.n, n.p, table.concat(prs, ","))
		end
		local ks = {}
		for _, k in ipairs(ev.gui.keys) do ks[#ks + 1] = string.format("{%s,%d,%q,%s}", K.g(k[1]), k[2], k[3], k[4]) end
		L[#L + 1] = "\tgui = { dur = " .. K.g(ev.gui.dur or 3) .. ", nodes = {\n\t\t" .. table.concat(ns, ",\n\t\t") .. " },\n\tkeys = {\n\t\t" .. table.concat(ks, ",\n\t\t") .. " } },"
	end
	L[#L + 1] = "\tprops = {"
	for _, kv in ipairs(ev.props) do
		L[#L + 1] = string.format("\t\t{%q, %s},", kv[1], K.prettyVal(kv[2]))
	end
	L[#L + 1] = "\t} }"
	return table.concat(L, "\n")
end

function K.genFXBlock(events)
	local L = {}
	local function add(s) L[#L + 1] = s end
	add("-- VFX / SFX / spawned objects / cutscene camera: rebuilt from properties. Each runs inside pcall,")
	add("-- so if a sound or effect fails, the rest - and the animation - still play.")
	add("task.spawn(function()")
	add("\tlocal ok, err = pcall(function()")
	add("\t\tlocal FX = {")
	local count = 0
	for _, ev in ipairs(events) do
		if not (ev.kind == "cam" and #(ev.cam or {}) < 2) and not (ev.kind == "obj" and not ev.spec) and not (ev.kind == "gui" and not ev.gui) then
			count = count + 1
			add(string.format("\t\t\t-- [%d] %s %s \"%s\"  (starts at %.2fs)", count, string.upper(tostring(ev.kind)), tostring(ev.class or ""), (tostring(ev.name or ""):gsub("%c", " ")), tonumber(ev.t) or 0))
			add(K.indentLines(K.evStr(ev), "\t\t\t") .. ",")
			add("")
		end
	end
	add("\t\t}")
	add(K.indentLines(FX_RUNTIME, "\t\t"))
	add("\tend)")
	add('\tif not ok then warn("[FX] failed (animation unaffected):", err) end')
	add("end)")
	return table.concat(L, "\n")
end

function K.genStandaloneFX(events, title)
	return table.concat({
		"-- " .. title,
		"-- Rebuilt from properties - no original asset / instance needed",
		'local Players = game:GetService("Players")',
		"local lp = Players.LocalPlayer",
		"",
		K.genFXBlock(events),
		"",
	}, "\n")
end

function K.runEvents(events, title)
	if not loadstring then error("loadstring is not available in this executor") end
	local fn, err = loadstring(K.genStandaloneFX(events, title))
	if not fn then error(err) end
	fn()
end

local PLAYBACK_CODE = [==[
-- stop a previous run of this script (if any)
if _G.StopRecreatedAnim then pcall(_G.StopRecreatedAnim) end

local char = lp.Character or lp.CharacterAdded:Wait()
local hum = char:WaitForChild("Humanoid")

local function notify(text)
	print("[RecreatedAnim] " .. text)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "Recreated anim", Text = text, Duration = 3,
		})
	end)
end

if hum.RigType.Name ~= RIG then
	notify("Captured on " .. RIG .. " but your character is " .. hum.RigType.Name .. " - can't play here.")
	return
end

local motors, count = {}, 0
for _, d in ipairs(char:GetDescendants()) do
	if d:IsA("Motor6D") and JOINTS[d.Name] and d.Part1 and not motors[d.Name] then
		motors[d.Name] = d
		count += 1
	end
end
if count == 0 then
	notify("No matching joints found on your character.")
	return
end

local function apply(pose)
	for name, cf in pairs(pose) do
		local m = motors[name]
		if m then m.Transform = cf end
	end
end

-- take the Animator(s) off the character while playing (we put the same ones back at the end)
local animate = char:FindFirstChild("Animate")
local animateWasDisabled = animate and animate.Disabled
local detached = {}

local function detachAnimators()
	for _, d in ipairs(hum:GetChildren()) do
		if d:IsA("Animator") then
			detached[#detached + 1] = d
			d.Parent = nil
		end
	end
end

if DISABLE_DEFAULT_ANIMATE then
	if animate then animate.Disabled = true end
	detachAnimators()
end

local accumulated = 0
local index = 1
local lastFrame
local conns = {}
local stopped = false
local startClock = os.clock()
local elapsed = 0

-- root movement (dash distance, rising, ...) logged while the original animation played
local rootPart = char:FindFirstChild("HumanoidRootPart")
local rootOrigin = rootPart and rootPart.CFrame
local rootIdx = 0
local useRoot = MOVE_ROOT and ROOT ~= nil and rootPart ~= nil

local function rootOffset(t)
	while ROOT[rootIdx + 1] and ROOT[rootIdx + 1].t <= t do rootIdx += 1 end
	local prev, nxt = ROOT[rootIdx], ROOT[rootIdx + 1]
	local pt, pcf = 0, CFrame.new()
	if prev then pt, pcf = prev.t, prev.cf end
	local o = pcf
	if nxt then o = pcf:Lerp(nxt.cf, math.clamp((t - pt) / math.max(nxt.t - pt, 1e-6), 0, 1)) end
	if MOVE_SCALE ~= 1 then o = CFrame.new(o.Position * MOVE_SCALE) * (o - o.Position) end
	return o
end

local ROOT_STOP = math.min(ROOT_END, LENGTH + 0.25)

local function applyRoot(t)
	if not (useRoot and rootPart.Parent) then return end
	rootPart.CFrame = rootOrigin * rootOffset(t)
	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.AssemblyAngularVelocity = Vector3.zero
end

local function stop()
	if stopped then return end
	stopped = true
	_G.__AnimClock = nil
	for _, c in ipairs(conns) do c:Disconnect() end
	table.clear(conns)
	for _, m in pairs(motors) do m.Transform = CFrame.new() end
	if useRoot and rootPart.Parent then rootPart.AssemblyLinearVelocity = Vector3.zero end

	-- give the character its original Animator(s) back
	if #detached > 0 then
		for _, a in ipairs(hum:GetChildren()) do
			if a:IsA("Animator") then a:Destroy() end -- any replacement made while we played
		end
		for _, a in ipairs(detached) do a.Parent = hum end
	end
	if animate and DISABLE_DEFAULT_ANIMATE then animate.Disabled = animateWasDisabled end
	_G.StopRecreatedAnim = nil
end

table.insert(conns, hum.Died:Connect(stop))

table.insert(conns, RunService.Heartbeat:Connect(function(dt)
	if stopped then return end

	-- you moved / jumped: hand control back so your own animations work
	if CANCEL_ON_MOVE and os.clock() - startClock > 0.25 then
		if hum.MoveDirection.Magnitude > 0.1 or hum.Jump then
			stop()
			return
		end
	end

	accumulated += dt * SPEED
	elapsed += dt * SPEED
	_G.__AnimClock = elapsed
	if DISABLE_DEFAULT_ANIMATE then detachAnimators() end
	if useRoot then applyRoot(math.min(elapsed, ROOT_STOP)) end
	local rootDone = not useRoot or elapsed >= ROOT_STOP

	-- advance through the captured frames
	while frames[index] and accumulated >= frames[index].dt do
		accumulated -= frames[index].dt
		lastFrame = frames[index]
		index += 1
	end

	local nextFrame = frames[index]
	if not nextFrame then
		-- reached the end of the pose frames
		if lastFrame then apply(lastFrame.j) end
		if not rootDone then return end -- the movement is still going, hold the last pose
		if LOOP_FOREVER then
			index, accumulated, elapsed, rootIdx = 1, 0, 0, 0
			if useRoot then rootOrigin = rootPart.CFrame end
		else
			stop()
		end
		return
	end

	if lastFrame and SMOOTH then
		-- blend from the last frame toward the next one
		local alpha = math.clamp(accumulated / math.max(nextFrame.dt, 1e-6), 0, 1)
		for name, cf in pairs(nextFrame.j) do
			local m = motors[name]
			local from = lastFrame.j[name]
			if m and from then m.Transform = from:Lerp(cf, alpha) end
		end
	elseif lastFrame then
		apply(lastFrame.j)
	end
end))

-- call _G.StopRecreatedAnim() to stop early (only you can see this - it's client-side)
_G.StopRecreatedAnim = stop
notify(string.format("Playing (%d joints, %.2fs) - move or jump to cancel", count, LENGTH))
]==]

function K.genDetailedCode(id, rig, length, looped, joints, fx, note)
	local L = {}
	local function add(s) table.insert(L, s) end

	local names = {}
	for _, j in ipairs(joints) do table.insert(names, j.part1 .. " [" .. j.name .. "]") end

	add("-- Animation: " .. K.animName(id) .. " | Type: " .. ((fx and #fx > 0) and "FULL FX" or "FRAME BY FRAME"))
	add("-- Recreated animation - runs WITHOUT the original animation")
	add("-- Source AnimationId: " .. (tostring(id):gsub("#saved$", "")))
	add(string.format("-- Rig: %s | Length: %.2fs | Original looped: %s", rig, length, tostring(looped)))
	add("-- Parts moved: " .. table.concat(names, ", "))
	local rr = X.rootOn and X.rootFor(id) or nil
	if rr then add("-- Root movement logged: " .. X.rootSummary(rr)) end
	if note then add("-- " .. note) end
	add("-- Every frame lists where each joint goes - e.g. the 'Left Shoulder' joint is")
	add("-- what moves the Left Arm (rot = degrees XYZ, just for reading).")
	if fx and #fx > 0 then
		add(string.format("-- Includes %d VFX/SFX events (rebuilt from properties, each inside pcall).", #fx))
	end
	add("")
	add('local Players = game:GetService("Players")')
	add('local RunService = game:GetService("RunService")')
	add("local lp = Players.LocalPlayer")
	add("")
	add("-- ================= SETTINGS =================")
	add("local LENGTH = " .. K.num(length))
	add("local SPEED = 1")
	add(string.format("local RIG = %q -- rig type this was captured on (must match yours)", rig))
	add("local SMOOTH = true -- blend between frames (false = exact frame steps)")
	add("local LOOP_FOREVER = false -- plays once; set true to repeat until _G.StopRecreatedAnim()")
	if rr then
		add("local CANCEL_ON_MOVE = false -- off while replaying movement (holding a key would cancel the dash); true = input cancels it")
	else
		add("local CANCEL_ON_MOVE = true -- moving or jumping cancels it so your own animations work")
	end
	add("local DISABLE_DEFAULT_ANIMATE = true -- detaches your Animator while playing, restored after")
	if rr then
		add("local MOVE_ROOT = true -- also replays how you moved during the animation (dash, rise, ...)")
		add("local MOVE_SCALE = 1 -- 1 = the exact distance you moved, 2 = double, 0.5 = half")
	else
		add("local MOVE_ROOT, MOVE_SCALE = false, 1")
	end
	add("")
	add("-- ================= JOINTS =================")
	add("local JOINTS = { -- the Motor6D joints this animation moves")
	for _, j in ipairs(joints) do
		add(string.format("\t[%q] = true, -- %s  (%s -> %s)", j.name, j.part1, j.part0, j.part1))
	end
	add("}")
	add("")
	add("-- one entry per frame: dt = seconds since the previous frame, j = where every joint goes")
	add("-- ================= FRAMES =================")
	add("local frames = {")
	local base = joints[1].frames
	for i = 1, #base do
		local dt = i > 1 and (base[i][1] - base[i - 1][1]) or 0
		add(string.format("\t{ dt = %s, j = {", K.num(dt)))
		for _, j in ipairs(joints) do
			local cf = j.frames[i][2]
			local rx, ry, rz = cf:ToEulerAnglesXYZ()
			add(string.format(
				"\t\t[%q] = %s, -- %s rot %d, %d, %d",
				j.name, K.cfStr(cf), j.part1,
				math.floor(math.deg(rx) + 0.5), math.floor(math.deg(ry) + 0.5), math.floor(math.deg(rz) + 0.5)
			))
		end
		add("\t} },")
	end
	add("}")
	add("")
	add("-- ================= MOVEMENT =================")
	if rr then
		add("-- how you moved while the animation played: t = seconds since it started,")
		add("-- cf = where your root went relative to where you were standing (facing = start)")
		add("local ROOT = {")
		for _, smp in ipairs(rr.samples) do
			add(string.format("\t{ t = %s, cf = %s },", K.num(smp[1]), K.cfStr(smp[2])))
		end
		add("}")
		add("local ROOT_END = " .. K.num(rr.samples[#rr.samples][1]))
	else
		add("local ROOT, ROOT_END = nil, 0")
	end
	add("")
	if fx and #fx > 0 then
		add(K.genFXBlock(fx))
		add("")
	end
	add("-- ================= PLAYER =================")
	add(PLAYBACK_CODE)
	local code = table.concat(L, "\n")
	local victim = not K.noVictim and K.victimBlock and K.victimBlock(id)
	if victim then code = victim .. "\n" .. code end
	return code
end

-- the target's reaction, run next to the attack on the nearest NPC with the same rig
function K.victimBlock(id)
	local v = X.victimOf and X.victimOf[(tostring(id):gsub("#saved$", ""))]
	if not (v and details[v.id] and X.npc) then return nil end
	local ok, code = pcall(X.npc.genCode, v.id)
	if not ok then return nil end
	code = code:gsub("local AUTO = true", "local AUTO = false", 1)
	code = code:gsub("local TARGET_PLAYERS = true", "local TARGET_PLAYERS = false", 1)
	if v.rel then
		local place = "local npc = TARGET_MODEL or nearestNpc()\n"
		local parts = { v.rel:GetComponents() }
		for i, n in ipairs(parts) do parts[i] = string.format("%.4f", n) end
		local move = place
			.. "\tlocal mine = lp.Character and lp.Character:FindFirstChild(\"HumanoidRootPart\")\n"
			.. "\tlocal theirs = npc and npc:FindFirstChild(\"HumanoidRootPart\")\n"
			.. "\tif mine and theirs then theirs.CFrame = mine.CFrame * CFrame.new(" .. table.concat(parts, ", ") .. ") end\n"
		local a, b = code:find(place, 1, true)
		if a then code = code:sub(1, a - 1) .. move .. code:sub(b + 1) end
	end
	return "-- ================= VICTIM (nearest NPC, same rig) =================\n"
		.. "task.spawn(function()\ntask.wait(" .. string.format("%.3f", v.delay) .. ")\n"
		.. code .. "\nend)\n\n-- ================= ATTACKER (you) =================\n"
end

function K.xmlEsc(s)
	return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"))
end

local CF_TAGS = { "X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22" }
function K.cfXml(cf)
	local c = { cf:GetComponents() }
	local parts = { '<CoordinateFrame name="CFrame">' }
	for i, tag in ipairs(CF_TAGS) do
		parts[#parts + 1] = "<" .. tag .. ">" .. K.g(c[i]) .. "</" .. tag .. ">"
	end
	parts[#parts + 1] = "</CoordinateFrame>"
	return table.concat(parts)
end

local RBXMX_HEAD = '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
	.. 'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
	.. 'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'

function K.buildRbxmx(name, loop, priority, emitKeyframes)
	local lines, refN = {}, -1
	local function w(s) lines[#lines + 1] = s end
	local function ref() refN += 1 return refN end

	w(RBXMX_HEAD)
	w('<Meta name="ExplicitAutoJoints">true</Meta>')
	w(string.format('<Item class="KeyframeSequence" referent="RBX%d"><Properties>', ref()))
	w(string.format(
		'<bool name="Loop">%s</bool><string name="Name">%s</string><token name="Priority">%d</token>',
		tostring(loop), K.xmlEsc(name), priority
	))
	w("</Properties>")
	emitKeyframes(w, ref)
	w("</Item>")
	w("</roblox>")
	return table.concat(lines, "\n")
end

function K.keyframeOpen(ref, t)
	return string.format(
		'<Item class="Keyframe" referent="RBX%d"><Properties><string name="Name">Keyframe</string><float name="Time">%s</float></Properties>',
		ref(), K.g(t)
	)
end

function K.emitPoseInst(w, ref, pose)
	w(string.format('<Item class="Pose" referent="RBX%d"><Properties>', ref()))
	w(K.cfXml(pose.CFrame))
	w(string.format(
		'<token name="EasingDirection">%d</token><token name="EasingStyle">%d</token>',
		pose.EasingDirection.Value, pose.EasingStyle.Value
	))
	w(string.format('<string name="Name">%s</string><float name="Weight">%s</float>', K.xmlEsc(pose.Name), K.g(pose.Weight)))
	w("</Properties>")
	for _, c in ipairs(pose:GetChildren()) do
		if c:IsA("Pose") then K.emitPoseInst(w, ref, c) end
	end
	w("</Item>")
end

function K.rbxmxFromInstance(ks)
	local kfs = {}
	for _, c in ipairs(ks:GetChildren()) do
		if c:IsA("Keyframe") then table.insert(kfs, c) end
	end
	table.sort(kfs, function(a, b) return a.Time < b.Time end)
	if #kfs == 0 then error("empty KeyframeSequence") end
	return K.buildRbxmx(ks.Name, ks.Loop, ks.Priority.Value, function(w, ref)
		for _, kf in ipairs(kfs) do
			w(K.keyframeOpen(ref, kf.Time))
			for _, p in ipairs(kf:GetChildren()) do
				if p:IsA("Pose") then K.emitPoseInst(w, ref, p) end
			end
			w("</Item>")
		end
	end)
end

function K.emitCapturedPose(w, ref, name, cf, weight, kids, i)
	w(string.format('<Item class="Pose" referent="RBX%d"><Properties>', ref()))
	w(K.cfXml(cf))
	w('<token name="EasingDirection">0</token><token name="EasingStyle">0</token>')
	w(string.format('<string name="Name">%s</string><float name="Weight">%d</float>', K.xmlEsc(name), weight))
	w("</Properties>")
	for _, k in ipairs(kids[name] or {}) do
		K.emitCapturedPose(w, ref, k.name, k.samples[i][2], 1, kids, i)
	end
	w("</Item>")
end

function K.rbxmxFromCapture(name, loop, priority, motorsInfo)
	local kids, isChild, roots, seenRoot = {}, {}, {}, {}
	for _, mi in ipairs(motorsInfo) do
		kids[mi.parent] = kids[mi.parent] or {}
		table.insert(kids[mi.parent], mi)
		isChild[mi.name] = true
	end
	for _, mi in ipairs(motorsInfo) do
		if not isChild[mi.parent] and not seenRoot[mi.parent] then
			seenRoot[mi.parent] = true
			table.insert(roots, mi.parent)
		end
	end
	local n = math.huge
	for _, mi in ipairs(motorsInfo) do n = math.min(n, #mi.samples) end

	return K.buildRbxmx(name, loop, priority, function(w, ref)
		for i = 1, n do
			w(K.keyframeOpen(ref, motorsInfo[1].samples[i][1]))
			for _, rootName in ipairs(roots) do
				K.emitCapturedPose(w, ref, rootName, CFrame.new(), 0, kids, i)
			end
			w("</Item>")
		end
	end)
end

function K.fetchOriginalSequence(id)
	local ks = K.withTimeout(3, function()
		local objs = game:GetObjects(id)
		if typeof(objs) == "table" then
			for _, o in ipairs(objs) do
				if o:IsA("KeyframeSequence") then return o end
				local inner = o:FindFirstChildWhichIsA("KeyframeSequence", true)
				if inner then return inner end
			end
		end
		return nil
	end)
	if ks then return ks end
	return K.withTimeout(3, function()
		return game:GetService("KeyframeSequenceProvider"):GetKeyframeSequenceAsync(id)
	end)
end

local STYLE_MAP = {
	[Enum.PoseEasingStyle.Linear] = Enum.EasingStyle.Linear,
	[Enum.PoseEasingStyle.Bounce] = Enum.EasingStyle.Bounce,
	[Enum.PoseEasingStyle.Cubic] = Enum.EasingStyle.Cubic,
	[Enum.PoseEasingStyle.Elastic] = Enum.EasingStyle.Elastic,
}
local DIR_MAP = {
	[Enum.PoseEasingDirection.In] = Enum.EasingDirection.In,
	[Enum.PoseEasingDirection.Out] = Enum.EasingDirection.Out,
	[Enum.PoseEasingDirection.InOut] = Enum.EasingDirection.InOut,
}

function K.evalCurve(list, t)
	local n = #list
	if n == 1 or t <= list[1].t then return list[1].cf end
	if t >= list[n].t then return list[n].cf end
	for i = 1, n - 1 do
		local a, b = list[i], list[i + 1]
		if t >= a.t and t <= b.t then
			local span = b.t - a.t
			if span <= 0 then return b.cf end
			if b.style == Enum.PoseEasingStyle.Constant then return a.cf end
			local alpha = TweenService:GetValue(
				(t - a.t) / span,
				STYLE_MAP[b.style] or Enum.EasingStyle.Linear,
				DIR_MAP[b.dir] or Enum.EasingDirection.InOut
			)
			return a.cf:Lerp(b.cf, alpha)
		end
	end
	return list[n].cf
end

function K.rawFromSequence(ks, char)
	local kfs = {}
	for _, c in ipairs(ks:GetChildren()) do
		if c:IsA("Keyframe") then kfs[#kfs + 1] = c end
	end
	if #kfs == 0 then error("no keyframes") end
	table.sort(kfs, function(a, b) return a.Time < b.Time end)
	local length = kfs[#kfs].Time
	if length <= 0 then length = 0.1 end

	local curves = {}
	for _, kf in ipairs(kfs) do
		for _, pose in ipairs(kf:GetDescendants()) do
			if pose:IsA("Pose") and pose.Weight > 0 then
				local list = curves[pose.Name]
				if not list then
					list = {}
					curves[pose.Name] = list
				end
				list[#list + 1] = { t = kf.Time, cf = pose.CFrame, style = pose.EasingStyle, dir = pose.EasingDirection }
			end
		end
	end

	local times = {}
	local steps = math.max(2, math.ceil(length / CAPTURE_STEP))
	for k = 0, steps do times[#times + 1] = math.min(k * (length / steps), length) end

	local motors, matched = {}, 0
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			local curve = curves[d.Part1.Name]
			local samples = {}
			for _, t in ipairs(times) do
				samples[#samples + 1] = { t, curve and K.evalCurve(curve, t) or CFrame.new() }
			end
			if curve then matched += 1 end
			motors[#motors + 1] = { motorName = d.Name, part0 = d.Part0.Name, part1 = d.Part1.Name, samples = samples }
		end
	end
	if matched == 0 then error("rig mismatch - none of the animation's joints exist on your character") end

	return {
		motors = motors, looped = ks.Loop,
		priorityName = ks.Priority.Name, priorityValue = ks.Priority.Value,
	}
end

-- every pose of an animation (bones and custom rigs too) as frame by frame data keyed by pose name
function X.poseData(id)
	local ks = K.fetchOriginalSequence(id)
	if not ks then return nil, "the animation cannot be downloaded here" end
	local kfs = {}
	for _, c in ipairs(ks:GetChildren()) do
		if c:IsA("Keyframe") then kfs[#kfs + 1] = c end
	end
	if #kfs == 0 then return nil, "no keyframes" end
	table.sort(kfs, function(a, b) return a.Time < b.Time end)
	local length = math.max(kfs[#kfs].Time, 0.1)
	local curves, nonLinear = {}, false
	for _, kf in ipairs(kfs) do
		for _, pose in ipairs(kf:GetDescendants()) do
			if pose:IsA("Pose") and pose.Weight > 0 then
				local list = curves[pose.Name]
				if not list then
					list = {}
					curves[pose.Name] = list
				end
				if pose.EasingStyle ~= Enum.PoseEasingStyle.Linear then nonLinear = true end
				list[#list + 1] = { t = kf.Time, cf = pose.CFrame, style = pose.EasingStyle, dir = pose.EasingDirection }
			end
		end
	end
	local tset, tlist = {}, {}
	local function addT(t)
		local k = math.floor(t * 1000 + 0.5)
		if not tset[k] then
			tset[k] = true
			tlist[#tlist + 1] = k / 1000
		end
	end
	addT(0)
	for _, kf in ipairs(kfs) do addT(kf.Time) end
	table.sort(tlist)
	if nonLinear then
		local base = table.clone(tlist)
		for i = 1, #base - 1 do
			local a, b = base[i], base[i + 1]
			local k = math.floor((b - a) / (1 / 15))
			for step = 1, k do addT(a + (b - a) * step / (k + 1)) end
		end
		table.sort(tlist)
	end
	local I = CFrame.new()
	local vals, moved = {}, {}
	for name, list in pairs(curves) do
		local col = {}
		local any = false
		for i, t in ipairs(tlist) do
			local cf = K.evalCurve(list, t)
			col[i] = cf
			if K.cfDiffers(cf, I) then any = true end
		end
		if any then
			vals[name] = col
			moved[#moved + 1] = name
		end
	end
	table.sort(moved)
	if #moved == 0 then return nil, "the animation moves nothing" end
	local frames = {}
	for i, t in ipairs(tlist) do
		local parts = {}
		for _, name in ipairs(moved) do parts[#parts + 1] = string.format("[%q]=%s", name, K.cfStr(vals[name][i])) end
		frames[#frames + 1] = string.format("{%s,{%s}},", K.num(i == 1 and 0 or (t - tlist[i - 1])), table.concat(parts, ","))
	end
	return { looped = ks.Loop and true or false, frames = frames, len = length, joints = #moved }
end

function K.rawFromPlaying(id, char, progress)
	local oldArch = char.Archivable
	char.Archivable = true
	local dummy = char:Clone()
	char.Archivable = oldArch
	if not dummy then error("couldn't clone your character") end

	dummy.Name = "_AnimCaptureDummy"
	dummy:SetAttribute("_LoggerClone", true)
	for _, d in ipairs(dummy:GetDescendants()) do
		d:SetAttribute("_LoggerClone", true)
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	dummy:PivotTo(CFrame.new(0, 20000, 0))

	local dHum = dummy:FindFirstChildOfClass("Humanoid")
	local holder = dHum or dummy:FindFirstChildWhichIsA("AnimationController", true)
	if not holder then
		holder = Instance.new("AnimationController")
		holder:SetAttribute("_LoggerClone", true)
		holder.Parent = dummy
	end
	if dHum then pcall(function() dHum.EvaluateStateMachine = false end) end
	local animator = holder:FindFirstChildOfClass("Animator") or dummy:FindFirstChildWhichIsA("Animator", true)
	if not animator then
		animator = Instance.new("Animator")
		animator:SetAttribute("_LoggerClone", true)
		animator.Parent = holder
	end
	dummy.Parent = workspace

	local motors = {}
	for _, d in ipairs(dummy:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then table.insert(motors, d) end
	end

	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local okLoad, track = pcall(function() return animator:LoadAnimation(anim) end)
	if not okLoad or not track then
		dummy:Destroy()
		error("couldn't load animation (not allowed / invalid id)")
	end
	ownTracks[track] = true

	local looped, priorityName, priorityValue, speed = track.Looped, track.Priority.Name, track.Priority.Value, track.Speed
	animInfo[id] = animInfo[id] or { priority = priorityName, looped = looped, speed = speed }
	track.Looped = false

	local waited = 0
	while track.Length == 0 and waited < 3 do waited += RunService.Heartbeat:Wait() end
	local length = track.Length
	local still = length == 0
	if still then length = 0.2 end
	local speedMul = length < 0.8 and math.max(length / 0.8, 0.1) or math.clamp(length / 2, 1, 4)
	local step = math.min(CAPTURE_STEP, length / 24)
	progress(string.format("Capturing on a hidden rig (%.1fx speed)...", speedMul))

	local samples = {}
	for _, m in ipairs(motors) do samples[m] = {} end

	if still then track.Looped = true end
	track:Play(0, 1, speedMul)
	local startClock, nextT, firstPos, lastReport = os.clock(), 0, nil, 0
	local maxWall = length / speedMul + 3
	if still then
		for _ = 1, 4 do RunService.Heartbeat:Wait() end
		for _, m in ipairs(motors) do
			local cf = m.Transform
			samples[m] = { { 0, cf }, { length, cf } }
		end
	end
	while not still and track.IsPlaying and os.clock() - startClock < maxWall do
		RunService.Heartbeat:Wait()
		local pos = track.TimePosition
		if pos > 0 and pos >= nextT then
			firstPos = firstPos or pos
			for _, m in ipairs(motors) do
				table.insert(samples[m], { pos - firstPos, m.Transform })
			end
			nextT = pos + step * 0.9
			if os.clock() - lastReport > 0.25 then
				lastReport = os.clock()
				progress(string.format("Capturing... %d%%", math.floor(pos / length * 100)))
			end
		end
	end
	track:Stop(0)
	dummy:Destroy()

	local list = {}
	for _, m in ipairs(motors) do
		list[#list + 1] = { motorName = m.Name, part0 = m.Part0.Name, part1 = m.Part1.Name, samples = samples[m] }
	end
	return { motors = list, looped = looped, priorityName = priorityName, priorityValue = priorityValue }
end

function K.buildRecord(id, raw, rig)
	local identity = CFrame.new()
	local joints, allMotors, totalLength = {}, {}, 0
	for _, m in ipairs(raw.motors) do
		local s = m.samples
		if #s >= 2 then
			allMotors[#allMotors + 1] = { name = m.part1, parent = m.part0, samples = s }
			local moved = false
			for _, f in ipairs(s) do
				if K.cfDiffers(f[2], identity) then moved = true break end
			end
			if moved then
				joints[#joints + 1] = { name = m.motorName, part0 = m.part0, part1 = m.part1, frames = s }
				totalLength = math.max(totalLength, s[#s][1])
			end
		end
	end
	if #joints == 0 then
		error("no joints moved - the animation may be unusable here or made for another rig (your rig is " .. rig .. ")")
	end
	animInfo[id] = animInfo[id] or { priority = raw.priorityName, looped = raw.looped, speed = 1 }
	return {
		rig = rig, length = totalLength, looped = raw.looped, joints = joints, allMotors = allMotors,
		priorityValue = raw.priorityValue, cache = {}, rawFrames = #joints[1].frames,
	}
end

function K.captureDetail(id, progress)
	progress = progress or function() end
	local char = X.rigKeep[id]
	if char and not char:FindFirstChildWhichIsA("Motor6D", true) then char = nil end
	local hum
	if char then
		hum = char:FindFirstChildOfClass("Humanoid")
	else
		char = lp.Character
		hum = char and char:FindFirstChildOfClass("Humanoid")
		if not (char and hum and K.getRoot()) then error("character not ready") end
	end
	local rig = hum and hum.RigType.Name or "Custom"
	if not hum then
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("Motor6D") and (d.Name == "Root" or d.Name == "RightShoulder" or d.Name == "Waist") then
				rig = "R15"
				break
			elseif d:IsA("Motor6D") and (d.Name == "RootJoint" or d.Name == "Right Shoulder") then
				rig = "R6"
				break
			end
		end
	end

	progress("Fetching the animation's keyframes...")
	local ks = K.fetchOriginalSequence(id)
	if ks then
		local ok, raw = pcall(K.rawFromSequence, ks, char)
		if ok then
			progress("Building from keyframes...")
			local rec = K.buildRecord(id, raw, rig)
			rec.source = "keyframes"
			pcall(function() rbxmxCache[id] = { xml = K.rbxmxFromInstance(ks), source = "original" } end)
			return rec
		end
	end

	progress("Keyframes not available - capturing on a hidden rig...")
	local raw = K.rawFromPlaying(id, char, progress)
	local rec = K.buildRecord(id, raw, rig)
	rec.source = "captured"
	return rec
end

function K.simplified(id)
	local d = details[id]
	local c = d.cache[QUALITY]
	if not c then
		local joints, kept, total = K.simplifyJoints(d.joints, QUALITY_TOL[QUALITY] or 0)
		c = { joints = joints, kept = kept, total = total }
		d.cache[QUALITY] = c
	end
	return c
end

function K.summaryFor(id)
	local d = details[id]
	local c = K.simplified(id)
	local names = {}
	for _, j in ipairs(d.joints) do names[#names + 1] = j.part1 .. " (" .. j.name .. ")" end
	return string.format(
		"Moved: %s | %d of %d frames (%s) | %.2fs | %s | %s",
		table.concat(names, ", "), c.kept, c.total, QUALITY, d.length, d.rig, d.source
	)
end

function X.fxKey(e)
	local function unq(v) return (tostring(v):gsub('^"', ""):gsub('"$', "")) end
	if e.kind == "sfx" then
		for _, p in ipairs(e.props or {}) do
			if p[1] == "SoundId" then return "s", unq(p[2]) end
		end
		return "s", ""
	elseif e.kind == "vfx" then
		local tex = ""
		for _, p in ipairs(e.props or {}) do
			if p[1] == "Texture" then
				tex = unq(p[2])
				break
			end
		end
		return "v", tostring(e.class) .. "|" .. tostring(e.name) .. "|" .. tex
	end
	return nil
end

function X.fxBlocked(e)
	local t, k = X.fxKey(e)
	if t == "s" then return X.blockS[k] == true end
	if t == "v" then return X.blockV[k] == true end
	return false
end

function K.fxFilter(list, mode)
	if not list or not mode then return nil end
	local out = {}
	for _, e in ipairs(list) do
		local k = X.evSection(e)
		local both = mode == "fx" or mode == "cut" or mode == "all"
		if not X.fxBlocked(e)
			and ((k == "vfx" and (both or mode == "vfx")) or (k == "sfx" and (both or mode == "sfx"))
				or (k == "cam" and (mode == "cut" or mode == "all" or mode == "cam"))
				or (k == "obj" and (mode == "all" or (e.kind == "gui" and (mode == "cut" or mode == "gui")) or (e.kind ~= "gui" and mode == "obj")))) then
			out[#out + 1] = e
		end
	end
	return out
end

function K.buildAnimCode(id, withFX)
	local mode = withFX
	if mode == true then mode = "fx" end
	local post
	if mode == "loop" or mode == "exact" then post, mode = mode, nil end
	local d = details[id]
	if not d then error("not captured yet") end
	local c = K.simplified(id)
	local note = string.format("Frames: %d kept of %d sampled (quality: %s)", c.kept, c.total, QUALITY)
		.. (X.keyNote and X.keyNote(id) or "")
	local code = K.genDetailedCode(id, d.rig, d.length, d.looped, c.joints, mode and K.fxFilter(fxWindows.liveFor(id), mode) or nil, note)
	if post == "loop" then
		code = (code:gsub("local LOOP_FOREVER = false", "local LOOP_FOREVER = true", 1))
	elseif post == "exact" then
		code = (code:gsub("local SMOOTH = true", "local SMOOTH = false", 1))
	end
	return code
end

-- ===== root motion helpers (movement logged while an animation plays) =====
X.rootRec = X.rootRec or {}
X.rootOn = true
X.rootActive = 0

function X.rootKey(id)
	return (tostring(id):gsub("#saved$", ""))
end

function X.rootFor(id)
	return X.rootRec[X.rootKey(id)]
end

function X.rootSummary(rr)
	local last = rr.samples[#rr.samples]
	local pos = last[2].Position
	return string.format("%.1f studs forward, %.1f sideways, %.1f up (peak %.1f up, %.1f away) in %.2fs",
		-pos.Z, pos.X, pos.Y, rr.maxUp, rr.maxHoriz, last[1])
end

function X.rootShort(rr)
	local pos = rr.samples[#rr.samples][2].Position
	return string.format("%.1f fwd, %.1f up", -pos.Z, math.max(pos.Y, rr.maxUp))
end

function X.recordRoot(id, animator, track)
	if not X.logMove then return end
	if not Run.alive or track.Looped then return end
	local owner = animator:FindFirstAncestorOfClass("Model")
	local root = owner and (owner:FindFirstChild("HumanoidRootPart") or owner.PrimaryPart)
	if not (root and root:IsA("BasePart")) then return end
	if owner ~= lp.Character and X.rootActive >= 4 then return end
	X.rootActive += 1
	task.spawn(function()
		local origin = root.CFrame
		local t0 = os.clock()
		local samples = { { 0, CFrame.new() } }
		local lastT, stoppedAt = 0, nil
		while Run.alive and root.Parent do
			local now = os.clock() - t0
			if now > 8 then break end
			if not track.IsPlaying then
				stoppedAt = stoppedAt or now
				if now - stoppedAt > 0.6 then break end
			end
			if now - lastT >= 1 / 30 then
				lastT = now
				samples[#samples + 1] = { now, origin:ToObjectSpace(root.CFrame) }
				local n = #samples
				if stoppedAt and n >= 6 then
					local a, b = samples[n - 5][2].Position, samples[n][2].Position
					if (a - b).Magnitude < 0.05 then break end
				end
			end
			RunService.Heartbeat:Wait()
		end
		X.rootActive -= 1
		if #samples < 3 then return end
		local lastP = samples[#samples][2].Position
		local keep = #samples
		while keep > 2 and (samples[keep - 1][2].Position - lastP).Magnitude < 0.03 do keep -= 1 end
		for i = #samples, keep + 1, -1 do samples[i] = nil end
		local maxH, maxUp, maxAbsY, maxRot = 0, 0, 0, 0
		for _, smp in ipairs(samples) do
			local pos = smp[2].Position
			maxH = math.max(maxH, Vector3.new(pos.X, 0, pos.Z).Magnitude)
			maxUp = math.max(maxUp, pos.Y)
			maxAbsY = math.max(maxAbsY, math.abs(pos.Y))
			local _, ang = smp[2]:ToAxisAngle()
			maxRot = math.max(maxRot, math.abs(ang))
		end
		if maxH < 0.75 and maxAbsY < 0.75 and maxRot < 0.5 then return end
		local rr = { samples = samples, maxH = maxH, maxHoriz = maxH, maxUp = maxUp }
		X.rootRec[X.rootKey(id)] = rr
		if X.logOut then pcall(X.logOut, "Logged movement for " .. tostring(animLabel[id] or id) .. ": " .. X.rootSummary(rr)) end
	end)
end

function X.genMoveOnly(id)
	local rr = X.rootFor(id)
	if not rr then error("no movement logged for this animation") end
	local L = {}
	local function add(t) L[#L + 1] = t end
	add("-- Movement only: " .. K.animName(id))
	add("-- Replays only how you moved while this animation played (no pose frames).")
	add("-- " .. X.rootSummary(rr))
	add("")
	add('local Players = game:GetService("Players")')
	add('local RunService = game:GetService("RunService")')
	add("local lp = Players.LocalPlayer")
	add("")
	add("local MOVE_SCALE = 1 -- 1 = exact distance, 2 = double")
	add("local SPEED = 1")
	add("local LOOP_FOREVER = false")
	add("")
	add("local ROOT = {")
	for _, smp in ipairs(rr.samples) do
		add(string.format("\t{ t = %s, cf = %s },", K.num(smp[1]), K.cfStr(smp[2])))
	end
	add("}")
	add("local ROOT_END = " .. K.num(rr.samples[#rr.samples][1]))
	add([==[

if _G.StopRecreatedMove then pcall(_G.StopRecreatedMove) end

local char = lp.Character or lp.CharacterAdded:Wait()
local hum = char:WaitForChild("Humanoid")
local root = char:WaitForChild("HumanoidRootPart")

local origin = root.CFrame
local elapsed, idx, stopped = 0, 0, false
local conn

local function offsetAt(t)
	while ROOT[idx + 1] and ROOT[idx + 1].t <= t do idx += 1 end
	local prev, nxt = ROOT[idx], ROOT[idx + 1]
	local pt, pcf = 0, CFrame.new()
	if prev then pt, pcf = prev.t, prev.cf end
	local o = pcf
	if nxt then o = pcf:Lerp(nxt.cf, math.clamp((t - pt) / math.max(nxt.t - pt, 1e-6), 0, 1)) end
	if MOVE_SCALE ~= 1 then o = CFrame.new(o.Position * MOVE_SCALE) * (o - o.Position) end
	return o
end

local function stop()
	if stopped then return end
	stopped = true
	if conn then conn:Disconnect() end
	if root.Parent then root.AssemblyLinearVelocity = Vector3.zero end
	_G.StopRecreatedMove = nil
end

conn = RunService.Heartbeat:Connect(function(dt)
	if stopped or not root.Parent then return stop() end
	elapsed += dt * SPEED
	root.CFrame = origin * offsetAt(math.min(elapsed, ROOT_END))
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	if elapsed >= ROOT_END then
		if LOOP_FOREVER then
			elapsed, idx, origin = 0, 0, root.CFrame
		else
			stop()
		end
	end
end)

hum.Died:Connect(stop)
_G.StopRecreatedMove = stop -- call this to cancel early]==])
	return table.concat(L, "\n")
end

local Th = {
	list = {
		{ name = "Cobalt", font = Enum.Font.SourceSans, bold = Enum.Font.SourceSansBold, corner = 0, wcorner = 0, c = {
			win = Color3.fromRGB(15, 15, 15),
			title = Color3.fromRGB(25, 25, 25),
			outline = Color3.fromRGB(31, 31, 31),
			btn = Color3.fromRGB(21, 21, 21),
			sel = Color3.fromRGB(58, 58, 64),
			green = Color3.fromRGB(32, 104, 62),
			text = Color3.fromRGB(255, 255, 255),
			sub = Color3.fromRGB(160, 160, 160),
			row1 = Color3.fromRGB(21, 21, 21),
			row2 = Color3.fromRGB(17, 17, 17),
			code = Color3.fromRGB(10, 10, 10),
			danger = Color3.fromRGB(150, 45, 45),
			anim = Color3.fromRGB(245, 166, 35),
			vfx = Color3.fromRGB(120, 180, 255),
			sfx = Color3.fromRGB(100, 210, 130),
			con = Color3.fromRGB(170, 230, 170),
		} },
		{ name = "Dex Dark", font = Enum.Font.SourceSans, bold = Enum.Font.SourceSansBold, corner = 0, wcorner = 0, c = {
			win = Color3.fromRGB(45, 45, 45),
			title = Color3.fromRGB(52, 52, 52),
			outline = Color3.fromRGB(33, 33, 33),
			btn = Color3.fromRGB(60, 60, 60),
			sel = Color3.fromRGB(11, 90, 175),
			green = Color3.fromRGB(40, 120, 70),
			text = Color3.fromRGB(255, 255, 255),
			sub = Color3.fromRGB(185, 185, 185),
			row1 = Color3.fromRGB(50, 50, 50),
			row2 = Color3.fromRGB(45, 45, 45),
			code = Color3.fromRGB(38, 38, 38),
			danger = Color3.fromRGB(135, 50, 50),
			anim = Color3.fromRGB(125, 185, 255),
			vfx = Color3.fromRGB(255, 170, 90),
			sfx = Color3.fromRGB(130, 220, 130),
			con = Color3.fromRGB(170, 230, 170),
		} },
		{ name = "Old Logger", font = Enum.Font.SourceSans, bold = Enum.Font.SourceSansBold, corner = 0, wcorner = 0, c = {
			win = Color3.fromRGB(22, 22, 30),
			title = Color3.fromRGB(40, 40, 58),
			outline = Color3.fromRGB(64, 64, 96),
			btn = Color3.fromRGB(50, 50, 70),
			sel = Color3.fromRGB(80, 80, 140),
			green = Color3.fromRGB(50, 130, 70),
			text = Color3.fromRGB(225, 225, 235),
			sub = Color3.fromRGB(170, 170, 190),
			row1 = Color3.fromRGB(34, 34, 46),
			row2 = Color3.fromRGB(28, 28, 38),
			code = Color3.fromRGB(16, 16, 22),
			danger = Color3.fromRGB(150, 60, 60),
			anim = Color3.fromRGB(120, 170, 235),
			vfx = Color3.fromRGB(230, 160, 80),
			sfx = Color3.fromRGB(120, 210, 130),
			con = Color3.fromRGB(200, 255, 200),
		} },
		{ name = "Midnight Blue", font = Enum.Font.SourceSans, bold = Enum.Font.SourceSansBold, corner = 0, wcorner = 0, c = {
			win = Color3.fromRGB(15, 20, 32),
			title = Color3.fromRGB(24, 33, 54),
			outline = Color3.fromRGB(50, 68, 105),
			btn = Color3.fromRGB(36, 50, 82),
			sel = Color3.fromRGB(37, 99, 235),
			green = Color3.fromRGB(22, 140, 74),
			text = Color3.fromRGB(235, 240, 255),
			sub = Color3.fromRGB(160, 175, 205),
			row1 = Color3.fromRGB(20, 28, 46),
			row2 = Color3.fromRGB(17, 24, 40),
			code = Color3.fromRGB(10, 14, 24),
			danger = Color3.fromRGB(190, 60, 70),
			anim = Color3.fromRGB(110, 170, 255),
			vfx = Color3.fromRGB(255, 175, 95),
			sfx = Color3.fromRGB(110, 225, 150),
			con = Color3.fromRGB(150, 230, 190),
		} },
		{ name = "Dracula", font = Enum.Font.SourceSans, bold = Enum.Font.SourceSansBold, corner = 0, wcorner = 0, c = {
			win = Color3.fromRGB(40, 42, 54),
			title = Color3.fromRGB(33, 34, 44),
			outline = Color3.fromRGB(98, 114, 164),
			btn = Color3.fromRGB(68, 71, 90),
			sel = Color3.fromRGB(118, 98, 190),
			green = Color3.fromRGB(60, 140, 80),
			text = Color3.fromRGB(248, 248, 242),
			sub = Color3.fromRGB(180, 185, 210),
			row1 = Color3.fromRGB(49, 51, 66),
			row2 = Color3.fromRGB(43, 45, 58),
			code = Color3.fromRGB(30, 31, 41),
			danger = Color3.fromRGB(170, 60, 80),
			anim = Color3.fromRGB(139, 233, 253),
			vfx = Color3.fromRGB(255, 184, 108),
			sfx = Color3.fromRGB(80, 250, 123),
			con = Color3.fromRGB(150, 240, 170),
		} },
		{ name = "Forest", font = Enum.Font.SourceSans, bold = Enum.Font.SourceSansBold, corner = 0, wcorner = 0, c = {
			win = Color3.fromRGB(24, 32, 26),
			title = Color3.fromRGB(34, 48, 38),
			outline = Color3.fromRGB(70, 100, 76),
			btn = Color3.fromRGB(46, 64, 50),
			sel = Color3.fromRGB(52, 120, 110),
			green = Color3.fromRGB(46, 125, 50),
			text = Color3.fromRGB(232, 244, 232),
			sub = Color3.fromRGB(160, 185, 165),
			row1 = Color3.fromRGB(30, 42, 33),
			row2 = Color3.fromRGB(26, 36, 29),
			code = Color3.fromRGB(18, 25, 20),
			danger = Color3.fromRGB(150, 55, 50),
			anim = Color3.fromRGB(120, 200, 230),
			vfx = Color3.fromRGB(240, 180, 90),
			sfx = Color3.fromRGB(150, 230, 120),
			con = Color3.fromRGB(170, 235, 170),
		} },
		{ name = "Crimson", font = Enum.Font.SourceSans, bold = Enum.Font.SourceSansBold, corner = 0, wcorner = 0, c = {
			win = Color3.fromRGB(32, 22, 24),
			title = Color3.fromRGB(52, 30, 34),
			outline = Color3.fromRGB(110, 60, 66),
			btn = Color3.fromRGB(66, 40, 44),
			sel = Color3.fromRGB(170, 40, 55),
			green = Color3.fromRGB(50, 130, 70),
			text = Color3.fromRGB(255, 240, 240),
			sub = Color3.fromRGB(200, 170, 175),
			row1 = Color3.fromRGB(42, 28, 31),
			row2 = Color3.fromRGB(37, 25, 28),
			code = Color3.fromRGB(24, 16, 18),
			danger = Color3.fromRGB(125, 70, 30),
			anim = Color3.fromRGB(130, 190, 255),
			vfx = Color3.fromRGB(255, 170, 90),
			sfx = Color3.fromRGB(140, 225, 140),
			con = Color3.fromRGB(240, 200, 170),
		} },
		{ name = "Ocean", font = Enum.Font.SourceSans, bold = Enum.Font.SourceSansBold, corner = 0, wcorner = 0, c = {
			win = Color3.fromRGB(14, 34, 40),
			title = Color3.fromRGB(20, 52, 62),
			outline = Color3.fromRGB(45, 100, 115),
			btn = Color3.fromRGB(28, 70, 82),
			sel = Color3.fromRGB(0, 128, 150),
			green = Color3.fromRGB(30, 140, 90),
			text = Color3.fromRGB(230, 250, 252),
			sub = Color3.fromRGB(150, 195, 205),
			row1 = Color3.fromRGB(18, 44, 52),
			row2 = Color3.fromRGB(16, 38, 45),
			code = Color3.fromRGB(9, 24, 29),
			danger = Color3.fromRGB(150, 60, 60),
			anim = Color3.fromRGB(120, 200, 255),
			vfx = Color3.fromRGB(255, 190, 110),
			sfx = Color3.fromRGB(120, 235, 170),
			con = Color3.fromRGB(150, 240, 220),
		} },
		{ name = "AMOLED Black", font = Enum.Font.SourceSans, bold = Enum.Font.SourceSansBold, corner = 0, wcorner = 0, c = {
			win = Color3.fromRGB(0, 0, 0),
			title = Color3.fromRGB(18, 18, 18),
			outline = Color3.fromRGB(60, 60, 60),
			btn = Color3.fromRGB(32, 32, 32),
			sel = Color3.fromRGB(0, 110, 220),
			green = Color3.fromRGB(30, 130, 60),
			text = Color3.fromRGB(255, 255, 255),
			sub = Color3.fromRGB(170, 170, 170),
			row1 = Color3.fromRGB(16, 16, 16),
			row2 = Color3.fromRGB(9, 9, 9),
			code = Color3.fromRGB(4, 4, 4),
			danger = Color3.fromRGB(140, 40, 40),
			anim = Color3.fromRGB(110, 170, 255),
			vfx = Color3.fromRGB(255, 170, 80),
			sfx = Color3.fromRGB(110, 230, 130),
			con = Color3.fromRGB(160, 230, 160),
		} },
		{ name = "Sunset", font = Enum.Font.SourceSans, bold = Enum.Font.SourceSansBold, corner = 0, wcorner = 0, c = {
			win = Color3.fromRGB(38, 28, 36),
			title = Color3.fromRGB(60, 38, 52),
			outline = Color3.fromRGB(120, 80, 96),
			btn = Color3.fromRGB(78, 52, 66),
			sel = Color3.fromRGB(214, 90, 60),
			green = Color3.fromRGB(60, 140, 80),
			text = Color3.fromRGB(255, 244, 236),
			sub = Color3.fromRGB(210, 180, 180),
			row1 = Color3.fromRGB(48, 34, 44),
			row2 = Color3.fromRGB(42, 30, 39),
			code = Color3.fromRGB(28, 20, 27),
			danger = Color3.fromRGB(130, 40, 70),
			anim = Color3.fromRGB(140, 190, 255),
			vfx = Color3.fromRGB(255, 200, 100),
			sfx = Color3.fromRGB(150, 230, 150),
			con = Color3.fromRGB(255, 215, 170),
		} },
		{ name = "Solarized Dark", font = Enum.Font.SourceSans, bold = Enum.Font.SourceSansBold, corner = 0, wcorner = 0, c = {
			win = Color3.fromRGB(0, 43, 54),
			title = Color3.fromRGB(7, 54, 66),
			outline = Color3.fromRGB(88, 110, 117),
			btn = Color3.fromRGB(16, 68, 82),
			sel = Color3.fromRGB(38, 139, 210),
			green = Color3.fromRGB(90, 125, 10),
			text = Color3.fromRGB(238, 232, 213),
			sub = Color3.fromRGB(160, 175, 175),
			row1 = Color3.fromRGB(4, 50, 62),
			row2 = Color3.fromRGB(2, 46, 58),
			code = Color3.fromRGB(0, 34, 43),
			danger = Color3.fromRGB(180, 60, 50),
			anim = Color3.fromRGB(120, 190, 240),
			vfx = Color3.fromRGB(230, 160, 60),
			sfx = Color3.fromRGB(150, 200, 70),
			con = Color3.fromRGB(150, 220, 180),
		} },
	},
}
Th.byName = {}
for _, t in ipairs(Th.list) do Th.byName[t.name] = t end
local wantTheme = loaded and loaded.theme
-- the Recorder starts with the normal Dex colors now. The old default (Cobalt, nearly black) and the "Custom" name that
-- used to fall back to Cobalt are moved to Dex Dark once; a Cobalt picked after this change is kept (themeV = 2)
if wantTheme == nil or wantTheme == "" or (wantTheme == "Cobalt" and not (loaded and loaded.themeV == 2)) then wantTheme = "Dex Dark" end
Th.cur = Th.byName[wantTheme] or Th.byName["Dex Dark"] or Th.list[1]
Th.font, Th.bold = Th.cur.font, Th.cur.bold
Th.rerender = {}

local C = {}
for role, col in pairs(Th.cur.c) do C[role] = col end

function K.hex(c)
	return string.format("#%02x%02x%02x", c.R * 255, c.G * 255, c.B * 255)
end

local gui = Instance.new("ScreenGui")
gui.Name = "AnimVFXLogger"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = (getgenv and getgenv().__RPP) and 95000 or 999
gui.Parent = lp:WaitForChild("PlayerGui")
X.rootGui = gui

local CORNER_CLASSES = { Frame = true, TextButton = true, TextLabel = true, TextBox = true, ScrollingFrame = true }
function Th.styleCorner(o)
	if not CORNER_CLASSES[o.ClassName] or o:GetAttribute("NoCorner") then return end
	local uc = o:FindFirstChildOfClass("UICorner")
	local r = o:GetAttribute("WinCorner") and Th.cur.wcorner or Th.cur.corner
	if o.BackgroundTransparency >= 1 or r <= 0 then
		if uc then uc:Destroy() end
		return
	end
	if not uc then
		uc = Instance.new("UICorner")
		uc.Parent = o
	end
	uc.CornerRadius = UDim.new(0, r)
end
table.insert(Run.conns, gui.DescendantAdded:Connect(function(o) Th.styleCorner(o) end))
local function dexSkin(o)
	if not o.Parent then return end
	local cn = o.ClassName
	if cn == "TextLabel" or cn == "TextButton" or cn == "TextBox" then
		if o.TextSize > 14 and not o:GetAttribute("KeepSize") and not o.TextScaled then o.TextSize = 14 end
		if cn == "TextBox" and not o:FindFirstChildOfClass("UIStroke") then
			local st = Instance.new("UIStroke")
			st.Color = Color3.fromRGB(42, 42, 42)
			st.Thickness = 1.4
			st.Parent = o
		end
	elseif cn == "ScrollingFrame" then
		o.ScrollBarImageColor3 = Color3.fromRGB(70, 70, 70)
		o.ScrollBarThickness = math.min(math.max(o.ScrollBarThickness, 0), 10)
	end
end
table.insert(Run.conns, gui.DescendantAdded:Connect(function(o) task.defer(dexSkin, o) end))

function Th.remap(col)
	for _, t in ipairs(Th.list) do
		for role, c in pairs(t.c) do
			if c == col then return C[role] end
		end
	end
	return col
end

local baseColor = setmetatable({}, { __mode = "k" })
local rowBase = setmetatable({}, { __mode = "k" })

function Th.apply(name)
	local new = Th.byName[name]
	if not new then return end
	local function key(c) return string.format("%.4f,%.4f,%.4f", c.R, c.G, c.B) end
	local map = {}
	local ORDER = { "win", "title", "outline", "btn", "sel", "green", "text", "sub", "row1", "row2", "code", "danger", "anim", "vfx", "sfx", "con" }
	for _, role in ipairs(ORDER) do
		local oc = C[role]
		if oc and new.c[role] and not map[key(oc)] then map[key(oc)] = new.c[role] end
	end
	local function m(c) return map[key(c)] end
	local oldFont, oldBold = Th.font, Th.bold

	for _, o in ipairs(gui:GetDescendants()) do
		if o:IsA("GuiObject") then
			local n = m(o.BackgroundColor3)
			if n then o.BackgroundColor3 = n end
			if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
				local t = m(o.TextColor3)
				if t then o.TextColor3 = t end
				if o.Font == oldBold then o.Font = new.bold elseif o.Font == oldFont then o.Font = new.font end
				if o:IsA("TextBox") then
					local p = m(o.PlaceholderColor3)
					if p then o.PlaceholderColor3 = p end
				end
			end
		elseif o:IsA("UIStroke") then
			local n = m(o.Color)
			if n then o.Color = n end
		end
	end
	for obj, col in pairs(baseColor) do
		local n = m(col)
		if n then baseColor[obj] = n end
	end
	for obj, col in pairs(rowBase) do
		local n = m(col)
		if n then rowBase[obj] = n end
	end

	Th.cur, Th.font, Th.bold = new, new.font, new.bold
	for role, col in pairs(new.c) do C[role] = col end
	for _, o in ipairs(gui:GetDescendants()) do Th.styleCorner(o) end
	for i = #Th.rerender, 1, -1 do
		local ok, alive = pcall(Th.rerender[i])
		if not ok or not alive then table.remove(Th.rerender, i) end
	end
	pcall(function()
		local R = getgenv and getgenv().__RPP
		if R and R.ApplyTheme then R.ApplyTheme(new) end
	end)
end

function Th.refreshRows()
	for i = #Th.rerender, 1, -1 do
		local ok, alive = pcall(Th.rerender[i])
		if not ok or not alive then table.remove(Th.rerender, i) end
	end
end

function X.setCompact(on)
	X.compact = on and true or false
	Th.refreshRows()
	K.syncUI()
end

function X.confirm(title, text, onYes, yesText)
	if X.dialog and X.dialog.Parent then X.dialog:Destroy() end
	local overlay = Instance.new("Frame")
	overlay.Name = "ConfirmDialog"
	overlay.Size = UDim2.new(1, 0, 1, 0)
	overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 1)
	overlay.BackgroundTransparency = 0.45
	overlay.BorderSizePixel = 0
	overlay.Active = true
	overlay.ZIndex = 200
	overlay:SetAttribute("NoCorner", true)
	overlay.Parent = gui
	X.dialog = overlay

	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.new(0.5, 0, 0.5, 0)
	box.Size = UDim2.new(0, 380, 0, 176)
	box.BackgroundColor3 = C.win
	box.BorderSizePixel = 0
	box.ZIndex = 201
	box:SetAttribute("WinCorner", true)
	box.Parent = overlay
	local stroke = Instance.new("UIStroke")
	stroke.Color = C.outline
	stroke.Thickness = 1
	stroke.Parent = box

	local t = Instance.new("TextLabel")
	t.Position = UDim2.new(0, 14, 0, 12)
	t.Size = UDim2.new(1, -28, 0, 28)
	t.BackgroundTransparency = 1
	t.Text = title
	t.TextColor3 = C.text
	t.Font = Th.bold
	t.TextSize = 22
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.ZIndex = 202
	t.Parent = box
	local m = Instance.new("TextLabel")
	m.Position = UDim2.new(0, 14, 0, 46)
	m.Size = UDim2.new(1, -28, 0, 70)
	m.BackgroundTransparency = 1
	m.Text = text
	m.TextColor3 = C.sub
	m.Font = Th.font
	m.TextSize = 16
	m.TextWrapped = true
	m.TextXAlignment = Enum.TextXAlignment.Left
	m.TextYAlignment = Enum.TextYAlignment.Top
	m.ZIndex = 202
	m.Parent = box

	local yes = K.newButton(box, yesText or "Yes, close", C.danger)
	yes.Position = UDim2.new(0, 14, 1, -52)
	yes.Size = UDim2.new(0.5, -20, 0, 38)
	yes.ZIndex = 202
	local no = K.newButton(box, "Cancel", C.btn)
	no.Position = UDim2.new(0.5, 6, 1, -52)
	no.Size = UDim2.new(0.5, -20, 0, 38)
	no.ZIndex = 202
	yes.MouseButton1Click:Connect(function()
		overlay:Destroy()
		onYes()
	end)
	no.MouseButton1Click:Connect(function() overlay:Destroy() end)
end

function X.prompt(title, default, onOk)
	if X.dialog and X.dialog.Parent then X.dialog:Destroy() end
	local overlay = Instance.new("TextButton")
	overlay.Name = "PromptDialog"
	overlay.Size = UDim2.new(1, 0, 1, 0)
	overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 1)
	overlay.BackgroundTransparency = 0.45
	overlay.BorderSizePixel = 0
	overlay.AutoButtonColor = false
	overlay.Text = ""
	overlay.ZIndex = 200
	overlay.Parent = gui
	X.dialog = overlay
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.new(0.5, 0, 0.5, 0)
	box.Size = UDim2.new(0, 340, 0, 150)
	box.BackgroundColor3 = C.win
	box.BorderSizePixel = 0
	box.ZIndex = 201
	box.Parent = overlay
	local bs = Instance.new("UIScale")
	bs.Scale = X.guiScale()
	bs.Parent = box
	local t = Instance.new("TextLabel")
	t.Position = UDim2.new(0, 14, 0, 10)
	t.Size = UDim2.new(1, -28, 0, 26)
	t.BackgroundTransparency = 1
	t.Text = title
	t.TextColor3 = C.text
	t.Font = Th.bold
	t.TextSize = 20
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.ZIndex = 202
	t.Parent = box
	local tb = Instance.new("TextBox")
	tb.Position = UDim2.new(0, 14, 0, 46)
	tb.Size = UDim2.new(1, -28, 0, 34)
	tb.BackgroundColor3 = C.code
	tb.BorderSizePixel = 0
	tb.Text = default or ""
	tb.PlaceholderText = "new name"
	tb.PlaceholderColor3 = C.sub
	tb.TextColor3 = C.text
	tb.Font = Th.font
	tb.TextSize = 16
	tb.ClearTextOnFocus = false
	tb.ZIndex = 202
	tb.Parent = box
	local ok = K.newButton(box, "OK", C.green)
	ok.Position = UDim2.new(0, 14, 1, -52)
	ok.Size = UDim2.new(0.5, -20, 0, 38)
	ok.ZIndex = 202
	local no = K.newButton(box, "Cancel", C.btn)
	no.Position = UDim2.new(0.5, 6, 1, -52)
	no.Size = UDim2.new(0.5, -20, 0, 38)
	no.ZIndex = 202
	local function done(accept)
		local text = tb.Text
		overlay:Destroy()
		if accept then onOk(text) end
	end
	ok.MouseButton1Click:Connect(function() done(true) end)
	no.MouseButton1Click:Connect(function() done(false) end)
	tb.FocusLost:Connect(function(enter) if enter then done(true) end end)
	task.defer(function() if tb.Parent then tb:CaptureFocus() end end)
end

function K.paint(b, color)
	baseColor[b] = color
	b.BackgroundColor3 = color
end

function K.newButton(parent, text, color)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BorderSizePixel = 1
	b.BorderColor3 = Color3.fromRGB(55, 55, 55)
	b.Text = text
	b.TextColor3 = C.text
	b.TextTransparency = 0.1
	b.Font = Th.font
	b.TextSize = 14
	K.paint(b, color or C.btn)
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = baseColor[b]:Lerp(Color3.new(1, 1, 1), 0.06)
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = baseColor[b]
	end)
	b.MouseButton1Down:Connect(function()
		b.BackgroundColor3 = baseColor[b]:Lerp(Color3.new(0, 0, 0), 0.3)
	end)
	b.MouseButton1Up:Connect(function()
		b.BackgroundColor3 = baseColor[b]:Lerp(Color3.new(1, 1, 1), 0.06)
	end)
	b.Parent = parent
	return b
end

function K.flash(btn, text)
	local old = btn:GetAttribute("IXOrig")
	if old == nil then
		old = btn.Text
		btn:SetAttribute("IXOrig", old)
	end
	btn.Text = text
	local my = (btn:GetAttribute("IXTok") or 0) + 1
	btn:SetAttribute("IXTok", my)
	task.delay(1.2, function()
		if btn.Parent and btn:GetAttribute("IXTok") == my then
			btn.Text = old
			btn:SetAttribute("IXOrig", nil)
		end
	end)
end

function K.isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

-- windows may hang outside the screen on every side except the top; 48px always stay on screen so they can be grabbed back
function X.freeClamp(vp, x, y, sz)
	local keep = 48
	x = math.clamp(x, keep - sz.X, vp.X - keep)
	y = math.clamp(y, 0, math.max(vp.Y - 30, 0))
	return x, y
end

local function makeDraggable(target, handle, onClick, conns)
	local dragging, startMouse, startPos, startAbs, moved = false, nil, nil, Vector2.zero, false
	handle.InputBegan:Connect(function(input)
		if K.isPress(input) then
			dragging, moved = true, false
			startMouse, startPos, startAbs = input.Position, target.Position, target.AbsolutePosition
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					if not moved and onClick then onClick() end
				end
			end)
		end
	end)
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		if dragging and isMove(input) then
			local d = input.Position - startMouse
			if math.abs(d.X) + math.abs(d.Y) > 5 then moved = true end
			-- the window can reach the very top of the screen (the cursor / finger cannot go under the Roblox top bar,
			-- so near the top it snaps flush) but no part of it goes outside the screen
			local vp = gui.AbsoluteSize
			local sz = target.AbsoluteSize
			local wy0 = startAbs.Y + d.Y
			if wy0 < 40 then wy0 = 0 end
			local wx, wy = X.freeClamp(vp, startAbs.X + d.X, wy0, sz)
			target.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + (wx - startAbs.X),
				startPos.Y.Scale, startPos.Y.Offset + (wy - startAbs.Y)
			)
		end
	end))
end

function X.dexSideWindow(opts)
	local R = getgenv().__RPP
	local w = R.RecorderWin
	local win = { content = w.GuiElems.Content, frame = w.GuiElems.Main, hosted = true, window = w }
	function win.setMinimized(v)
		if v then
			pcall(function() w:Close() end)
		else
			pcall(function() w:Show({ Align = "right", Pos = 3, Size = 330 }) end)
		end
	end
	function win.destroy() pcall(function() w:Close() end) end
	function win.getState() return {} end
	return win
end

local function createWindow(opts)
	if opts.dexSide and getgenv and getgenv().__RPP and getgenv().__RPP.RecorderWin then return X.dexSideWindow(opts) end
	local win, conns = {}, {}

	do
		local vp = X.viewSize()
		local sc = X.guiScale()
		local maxW, maxH = math.max((vp.X - 16) / sc, 200), math.max(vp.Y * 0.8 / sc, 180)
		local ow, oh = opts.size.X, opts.size.Y
		local nw, nh = math.min(ow, maxW), math.min(oh, maxH)
		if nw ~= ow or nh ~= oh then
			local p = opts.pos
			local px, py = p.X, p.Y
			if px.Scale == 0.5 then px = UDim.new(0.5, px.Offset + ow / 2 - nw / 2) end
			if py.Scale == 0.5 then py = UDim.new(0.5, py.Offset + oh / 2 - nh / 2) end
			opts.pos = UDim2.new(px.Scale, px.Offset, py.Scale, py.Offset)
			opts.size = Vector2.new(nw, nh)
		end
		if sc ~= 1 then
			local p = opts.pos
			local px, py = p.X, p.Y
			if px.Scale == 0.5 then px = UDim.new(0.5, px.Offset + opts.size.X * (1 - sc) / 2) end
			if py.Scale == 0.5 then py = UDim.new(0.5, py.Offset + opts.size.Y * (1 - sc) / 2) end
			opts.pos = UDim2.new(px.Scale, px.Offset, py.Scale, py.Offset)
		end
		if opts.minSize then
			opts.minSize = Vector2.new(math.min(opts.minSize.X, nw), math.min(opts.minSize.Y, nh))
		end
	end

	local frame = Instance.new("Frame")
	frame.Name = opts.title
	frame:SetAttribute("WinCorner", true)
	frame.Size = UDim2.fromOffset(opts.size.X, opts.size.Y)
	frame.Position = opts.pos
	frame.BackgroundColor3 = C.win
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true
	frame.Active = true
	frame.Parent = gui
	local fscale = Instance.new("UIScale")
	fscale.Name = "AVLScale"
	fscale.Scale = X.guiScale()
	fscale.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = C.outline
	stroke.Thickness = 1
	stroke.Parent = frame

	local titleBar = Instance.new("Frame")
	titleBar.Size = UDim2.new(1, 0, 0, 20)
	titleBar:SetAttribute("NoCorner", true)
	titleBar.BackgroundColor3 = C.title
	titleBar.BorderSizePixel = 0
	titleBar.Parent = frame

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.new(0, 5, 0, 0)
	titleLbl.Size = UDim2.new(1, -44, 1, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = opts.title
	titleLbl.TextColor3 = C.text
	titleLbl.Font = Enum.Font.SourceSans
	titleLbl.TextSize = 14
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.Parent = titleBar

	local function barButton(x, image)
		local b = Instance.new("TextButton")
		b.AutoButtonColor = false
		b.Text = ""
		b.BackgroundColor3 = Color3.fromRGB(32, 32, 32)
		b.BackgroundTransparency = 1
		b.BorderSizePixel = 0
		b.Size = UDim2.fromOffset(16, 16)
		b.Position = UDim2.new(1, x, 0, 2)
		b:SetAttribute("NoCorner", true)
		local uc = Instance.new("UICorner")
		uc.CornerRadius = UDim.new(0, 0)
		uc.Parent = b
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Image = image
		img.Position = UDim2.fromOffset(3, 3)
		img.Size = UDim2.fromOffset(10, 10)
		img.Parent = b
		b.MouseEnter:Connect(function() b.BackgroundTransparency = 0 end)
		b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
		b.Parent = titleBar
		return b
	end
	local minBtn = barButton(-36, "rbxassetid://5034768003")
	local closeBtn = barButton(-18, "rbxassetid://5054663650")

	local content = Instance.new("Frame")
	content.Position = UDim2.new(0, 0, 0, 20)
	content.Size = UDim2.new(1, 0, 1, -20)
	content.BackgroundTransparency = 1
	content.Parent = frame
	local topLine = Instance.new("Frame")
	topLine.Size = UDim2.new(1, 0, 0, 1)
	topLine.BackgroundColor3 = Color3.fromRGB(33, 33, 33)
	topLine.BorderSizePixel = 0
	topLine.ZIndex = 5
	topLine:SetAttribute("NoCorner", true)
	topLine.Parent = content

	local grip = Instance.new("Frame")
	grip.Size = UDim2.fromOffset(16, 16)
	grip.Position = UDim2.new(1, -16, 1, -16)
	grip.BackgroundTransparency = 1
	grip.Active = true
	grip.ZIndex = 20
	grip.Parent = frame
	for _, p in ipairs({ { 12, 12 }, { 8, 12 }, { 12, 8 }, { 4, 12 }, { 8, 8 }, { 12, 4 } }) do
		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(2, 2)
		dot.Position = UDim2.fromOffset(p[1], p[2])
		dot.BackgroundColor3 = C.sub
		dot.BorderSizePixel = 0
		dot:SetAttribute("NoCorner", true)
		dot.ZIndex = 21
		dot.Parent = grip
	end

	-- resize by holding any border or corner (the corner grip too); the window can grow past the screen edge
	local edgeDrag = nil
	local function hookEdge(h, mx, my)
		h.InputBegan:Connect(function(input)
			if not K.isPress(input) then return end
			local ms = opts.minSize or Vector2.new(200, 120)
			edgeDrag = {
				mx = mx, my = my, sPos = input.Position, sc = X.guiScale(), ms = ms,
				sW = frame.Size.X.Offset, sH = frame.Size.Y.Offset, pos = frame.Position, input = input,
			}
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End and edgeDrag and edgeDrag.input == input then edgeDrag = nil end
			end)
		end)
	end
	local EDGE = 8
	local edges = {
		{ UDim2.new(0, 12, 0, 0), UDim2.new(1, -24, 0, 5), 0, -1 },
		{ UDim2.new(0, 12, 1, -EDGE), UDim2.new(1, -24, 0, EDGE), 0, 1 },
		{ UDim2.new(0, 0, 0, 12), UDim2.new(0, EDGE, 1, -24), -1, 0 },
		{ UDim2.new(1, -EDGE, 0, 12), UDim2.new(0, EDGE, 1, -24), 1, 0 },
		{ UDim2.new(0, 0, 0, 0), UDim2.new(0, 12, 0, 5), -1, -1 },
		{ UDim2.new(1, -12, 0, 0), UDim2.new(0, 12, 0, 5), 1, -1 },
		{ UDim2.new(0, 0, 1, -12), UDim2.new(0, 12, 0, 12), -1, 1 },
	}
	for _, e in ipairs(edges) do
		local h = Instance.new("Frame")
		h.Name = "ResizeEdge"
		h.Position, h.Size = e[1], e[2]
		h.BackgroundTransparency = 1
		h.BorderSizePixel = 0
		h.Active = true
		h.ZIndex = 25
		h:SetAttribute("NoCorner", true)
		h.Parent = frame
		hookEdge(h, e[3], e[4])
	end
	hookEdge(grip, 1, 1)
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		local e = edgeDrag
		if not e or not isMove(input) then return end
		local d = (input.Position - e.sPos) / e.sc
		local nw = math.max(e.ms.X, e.sW + e.mx * d.X)
		local nh = math.max(e.ms.Y, e.sH + e.my * d.Y)
		nw, nh = math.min(nw, 6000), math.min(nh, 6000)
		frame.Size = UDim2.fromOffset(nw, nh)
		if e.mx < 0 or e.my < 0 then
			frame.Position = UDim2.new(
				e.pos.X.Scale, e.pos.X.Offset + (e.mx < 0 and (e.sW - nw) * e.sc or 0),
				e.pos.Y.Scale, e.pos.Y.Offset + (e.my < 0 and (e.sH - nh) * e.sc or 0)
			)
		end
	end))

	local mini = K.newButton(gui, opts.miniText or "+", C.title)
	mini.Size = UDim2.fromOffset(40, 40)
	mini.Font = Th.bold
	mini.TextSize = 17
	mini.Visible = false
	local mscale = Instance.new("UIScale")
	mscale.Name = "AVLScale"
	mscale.Scale = X.guiScale()
	mscale.Parent = mini
	local topMini = opts.topMini
	if topMini then mini.AnchorPoint = Vector2.new(0.5, 0) end
	local miniStroke = Instance.new("UIStroke")
	miniStroke.Color = C.outline
	miniStroke.Parent = mini

	local hostedTop = topMini and getgenv and getgenv().__RPP ~= nil
	function win.setMinimized(v)
		if hostedTop then
			frame.Visible = not v
			mini.Visible = false
			pcall(function()
				local app = getgenv().__RPP.Main.MenuApps.Recorder
				if app then (v and app.Disable or app.Enable)(true) end
			end)
			return
		end
		if v then
			mini.Position = topMini and UDim2.new(0.5, 0, 0, (getgenv and getgenv().__RPP) and 40 or 2) or frame.Position
			frame.Visible = false
			mini.Visible = true
		else
			if topMini then
				local sc = X.guiScale()
				frame.Position = UDim2.new(0.5, -frame.Size.X.Offset * sc / 2, 0.5, -frame.Size.Y.Offset * sc / 2)
			else
				frame.Position = mini.Position
			end
			mini.Visible = false
			frame.Visible = true
		end
	end

	function win.getState()
		local pos = (frame.Visible or topMini) and frame.AbsolutePosition or mini.AbsolutePosition
		return {
			x = pos.X, y = pos.Y,
			w = frame.Size.X.Offset, h = frame.Size.Y.Offset,
			minimized = not frame.Visible,
		}
	end

	function win.destroy()
		for _, c in ipairs(conns) do c:Disconnect() end
		frame:Destroy()
		mini:Destroy()
	end

	minBtn.MouseButton1Click:Connect(function() win.setMinimized(true) end)
	closeBtn.MouseButton1Click:Connect(function()
		if hostedTop then return win.setMinimized(true) end
		local function doClose()
			if opts.onClose then opts.onClose() end
			win.destroy()
		end
		if opts.confirmClose then
			X.confirm("Close the logger?", "Are you sure you want to close it? Your settings are saved. Run the script again to reopen it.", doClose)
		else
			doClose()
		end
	end)

	-- opening / resizing / rotating: the window is always pulled fully inside the screen
	do
		local keeping = false
		local function keepIn()
			if keeping or not frame.Parent or not frame.Visible then return end
			local vp = gui.AbsoluteSize
			local p, sz = frame.AbsolutePosition, frame.AbsoluteSize
			if vp.X < 50 or vp.Y < 50 or sz.X < 1 or sz.Y < 1 then return end
			local nx, ny = X.freeClamp(vp, p.X, p.Y, sz)
			if math.abs(nx - p.X) > 0.5 or math.abs(ny - p.Y) > 0.5 then
				keeping = true
				local pos = frame.Position
				frame.Position = UDim2.new(pos.X.Scale, pos.X.Offset + (nx - p.X), pos.Y.Scale, pos.Y.Offset + (ny - p.Y))
				keeping = false
			end
		end
		table.insert(conns, frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() task.defer(keepIn) end))
		table.insert(conns, frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(function() task.defer(keepIn) end))
		table.insert(conns, frame:GetPropertyChangedSignal("Visible"):Connect(function() task.defer(keepIn) end))
		task.defer(keepIn)
		task.delay(0.2, keepIn)
	end
	makeDraggable(frame, titleBar, nil, conns)
	if topMini then
		mini.MouseButton1Click:Connect(function() win.setMinimized(false) end)
	else
		makeDraggable(mini, mini, function() win.setMinimized(false) end, conns)
	end

	win.frame, win.content, win.mini = frame, content, mini
	if opts.startMinimized then win.setMinimized(true) end
	return win
end

function X.setGuiSize(name)
	if not X.GUI_FACTOR[name] then return end
	X.guiSize = name
	local sc = X.guiScale()
	local vp = X.viewSize()
	for _, o in ipairs(gui:GetChildren()) do
		local us = o:FindFirstChild("AVLScale")
		if us then
			us.Scale = sc
			if o:GetAttribute("WinCorner") then
				local w, h = o.Size.X.Offset, o.Size.Y.Offset
				local nw = math.min(w, math.max((vp.X - 16) / sc, 200))
				local nh = math.min(h, math.max(vp.Y * 0.8 / sc, 180))
				if nw ~= w or nh ~= h then o.Size = UDim2.fromOffset(nw, nh) end
				local pos = o.Position
				if pos.X.Scale == 0 and pos.Y.Scale == 0 then
					local sw, sh = o.Size.X.Offset * sc, o.Size.Y.Offset * sc
					local nx, ny = X.freeClamp(vp, pos.X.Offset, pos.Y.Offset, Vector2.new(sw, sh))
					if nx ~= pos.X.Offset or ny ~= pos.Y.Offset then o.Position = UDim2.fromOffset(nx, ny) end
				end
			end
		end
	end
end

-- auto fit: when the screen size changes (rotate the phone, resize the window) every GUI is scaled and pulled back inside
task.spawn(function()
	local last
	while Run.alive do
		task.wait(0.5)
		local okV, vp = pcall(X.viewSize)
		if okV and (not last or (vp - last).Magnitude > 2) then
			last = vp
			pcall(X.setGuiSize, X.guiSize)
		end
	end
end)

local KW, BI = {}, {}
for w in ("and break do else elseif end false for function if in local nil not or repeat return then true until while continue"):gmatch("%S+") do
	KW[w] = true
end
for w in (
	"game workspace script task math string table os print warn pairs ipairs pcall error type typeof tostring "
	.. "tonumber select next require loadstring getgenv setmetatable getmetatable rawget rawset unpack Instance "
	.. "CFrame Vector3 Vector2 Color3 Enum NumberRange NumberSequence NumberSequenceKeypoint ColorSequence "
	.. "ColorSequenceKeypoint UDim UDim2 TweenInfo RaycastParams Random BrickColor Ray Rect _G"
):gmatch("%S+") do
	BI[w] = true
end

local HL = { kw = "#f86d7c", str = "#adf195", num = "#ffc600", com = "#666666", bi = "#84d6f7", fn = "#fdfbac" }

local function highlightLine(line)
	local out, plain, i, n = {}, {}, 1, #line
	local function flushPlain()
		if #plain > 0 then
			out[#out + 1] = K.esc(table.concat(plain))
			plain = {}
		end
	end
	local function tok(color, text)
		flushPlain()
		out[#out + 1] = '<font color="' .. color .. '">' .. K.esc(text) .. "</font>"
	end

	while i <= n do
		local c = line:sub(i, i)
		if c == "-" and line:sub(i + 1, i + 1) == "-" then
			tok(HL.com, line:sub(i))
			break
		elseif c == '"' or c == "'" then
			local j = i + 1
			while j <= n do
				local d = line:sub(j, j)
				if d == "\\" then
					j += 2
				elseif d == c then
					break
				else
					j += 1
				end
			end
			tok(HL.str, line:sub(i, math.min(j, n)))
			i = j + 1
		elseif c:match("%d") or (c == "-" and line:sub(i + 1, i + 1):match("%d")
			and not (i > 1 and line:sub(i - 1, i - 1):match("[%w_%)%]]"))) then
			local s = line:match("^%-?%d[%d%.]*[eE][%-+]?%d+", i) or line:match("^%-?%d[%d%.]*", i)
			tok(HL.num, s)
			i += #s
		elseif c:match("[%a_]") then
			local w = line:match("^[%a_][%w_]*", i)
			if KW[w] then
				tok(HL.kw, w)
			elseif BI[w] then
				tok(HL.bi, w)
			elseif line:match("^%s*%(", i + #w) then
				tok(HL.fn, w)
			else
				plain[#plain + 1] = w
			end
			i += #w
		else
			plain[#plain + 1] = c
			i += 1
		end
	end
	flushPlain()
	return table.concat(out)
end

local CODE_TEXT_SIZE, LINE_H = 15, 18
local CHAR_W = 8
pcall(function()
	CHAR_W = TextService:GetTextSize("0000000000", CODE_TEXT_SIZE, Enum.Font.Code, Vector2.new(10000, 100)).X / 10
end)

local function splitLines(code)
	local out = {}
	for line in (code .. "\n"):gmatch("(.-)\r?\n") do out[#out + 1] = (line:gsub("\t", "    ")) end
	return out
end

local function createCodeView(parent, position, size)
	local view = {}
	local sf = Instance.new("ScrollingFrame")
	sf.Position, sf.Size = position, size
	sf.BackgroundColor3 = C.code
	sf.BorderSizePixel = 0
	sf.ScrollBarThickness = 16
	sf.ElasticBehavior = Enum.ElasticBehavior.Never
	sf.ScrollingEnabled = true
	sf.Active = true
	sf.CanvasSize = UDim2.new()
	sf.ScrollingDirection = Enum.ScrollingDirection.XY
	sf.Parent = parent
	view.frame = sf

	local lines, cache, pool = {}, {}, {}

	local function lineText(i)
		local c = cache[i]
		if not c then
			local ok, hl = pcall(highlightLine, lines[i])
			if not ok or type(hl) ~= "string" then
				hl = tostring(lines[i]):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
			end
			c = string.format('<font color="#6b6b6b">%5d</font>  %s', i, hl)
			cache[i] = c
		end
		return c
	end

	local function refresh()
		local total = #lines
		local first = math.max(math.floor(sf.CanvasPosition.Y / LINE_H), 0) + 1
		local visible = math.min(math.max(math.ceil(sf.AbsoluteSize.Y / LINE_H) + 2, 45), 120)
		while #pool < visible do
			local lbl = Instance.new("TextLabel")
			lbl.BackgroundTransparency = 1
			lbl.RichText = true
			lbl.TextWrapped = false
			lbl.Font = Enum.Font.Code
			lbl.TextSize = CODE_TEXT_SIZE
			lbl.TextColor3 = Color3.fromRGB(204, 204, 204)
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextYAlignment = Enum.TextYAlignment.Top
			lbl.Active = false
			lbl.Size = UDim2.fromOffset(sf.CanvasSize.X.Offset, LINE_H)
			lbl.Visible = false
			lbl.Parent = sf
			pool[#pool + 1] = lbl
		end
		for k, lbl in ipairs(pool) do
			local idx = first + k - 1
			if k <= visible and idx <= total then
				if lbl:GetAttribute("L") ~= idx then
					lbl:SetAttribute("L", idx)
					lbl.Text = lineText(idx)
					lbl.Position = UDim2.fromOffset(4, (idx - 1) * LINE_H + 4)
				end
				lbl.Visible = true
			else
				lbl.Visible = false
			end
		end
	end

	sf:GetPropertyChangedSignal("CanvasPosition"):Connect(refresh)
	sf:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)

	function view.setCode(code)
		view.code = code
		lines = splitLines(code)
		table.clear(cache)
		local maxLen = 0
		for _, l in ipairs(lines) do
			if #l > maxLen then maxLen = #l end
		end
		local w = (maxLen + 8) * CHAR_W + 40
		sf.CanvasSize = UDim2.fromOffset(w, #lines * LINE_H + 12)
		for _, lbl in ipairs(pool) do
			lbl:SetAttribute("L", nil)
			lbl.Size = UDim2.fromOffset(w, LINE_H)
		end
		sf.CanvasPosition = Vector2.zero
		refresh()
		task.defer(refresh)
		return #lines
	end

	function view.showRaw(code)
		for _, lbl in ipairs(pool) do lbl.Visible = false end
		if not view.rawBox then
			local tb = Instance.new("TextBox")
			tb.Size = UDim2.new(1, 0, 1, 0)
			tb.BackgroundColor3 = C.code
			tb.BorderSizePixel = 0
			tb.ClearTextOnFocus = false
			tb.MultiLine = true
			tb.TextEditable = false
			tb.TextWrapped = false
			tb.Font = Enum.Font.Code
			tb.TextSize = CODE_TEXT_SIZE
			tb.TextColor3 = Color3.fromRGB(204, 204, 204)
			tb.TextXAlignment = Enum.TextXAlignment.Left
			tb.TextYAlignment = Enum.TextYAlignment.Top
			tb.ZIndex = 5
			tb.Parent = parent
			view.rawBox = tb
		end
		view.rawBox.Position, view.rawBox.Size = sf.Position, sf.Size
		view.rawBox.Text = #code > 190000 and code:sub(1, 190000) or code
		view.rawBox.Visible = true
	end
	function view.hideRaw()
		if view.rawBox then view.rawBox.Visible = false end
	end

	return view
end

local function cycleQuality()
	local idx = table.find(QUALITIES, QUALITY) or 1
	QUALITY = QUALITIES[idx % #QUALITIES + 1]
	K.syncUI()
end

local viewerCount = 0
local function openViewer(titleText, variants, startIndex, toolId)
	viewerCount += 1
	local off = (viewerCount % 6) * 22
	local win = createWindow({
		title = titleText,
		size = Vector2.new(600, 440),
		pos = UDim2.new(0.5, -300 + off, 0.5, -220 + off),
		minSize = Vector2.new(340, 220),
		miniText = "{ }",
	})
	local content = win.content

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, -8, 0, 30)
	bar.Position = UDim2.new(0, 4, 0, 4)
	bar.BackgroundTransparency = 1
	bar.Parent = content

	local dropState = { open = false }
	local selBtn = K.newButton(bar, "v  Options", C.sel)
	selBtn.Size = UDim2.new(1, toolId and -388 or -302, 1, 0)
	selBtn.TextXAlignment = Enum.TextXAlignment.Left
	selBtn.TextTruncate = Enum.TextTruncate.AtEnd
	selBtn.TextSize = 15
	local selPad = Instance.new("UIPadding")
	selPad.PaddingLeft = UDim.new(0, 10)
	selPad.PaddingRight = UDim.new(0, 6)
	selPad.Parent = selBtn

	local qualityBtn = K.newButton(bar, "Quality: " .. QUALITY, C.btn)
	qualityBtn.Size = UDim2.new(0, 120, 1, 0)
	qualityBtn.Position = UDim2.new(1, -296, 0, 0)

	local runBtn = K.newButton(bar, "Run", C.green)
	runBtn.Size = UDim2.new(0, 64, 1, 0)
	runBtn.Position = UDim2.new(1, -172, 0, 0)

	local copyBtn = K.newButton(bar, "Copy", C.sel)
	copyBtn.Size = UDim2.new(0, 64, 1, 0)
	copyBtn.Position = UDim2.new(1, -64, 0, 0)

	local dlBtn = K.newButton(bar, "", C.green)
	dlBtn.Size = UDim2.new(0, 36, 1, 0)
	dlBtn.Position = UDim2.new(1, -102, 0, 0)
	if X.addIcon then
		X.addIcon(copyBtn, "copy", 14)
		X.addIcon(runBtn, "play", 14)
		X.addIcon(dlBtn, "download", 18)
	end
	if not (writefile and getcustomasset) then dlBtn.Text = "DL" end

	local view = createCodeView(content, UDim2.new(0, 4, 0, 38), UDim2.new(1, -8, 1, -68))

	local status = Instance.new("TextLabel")
	status.Position = UDim2.new(0, 6, 1, -26)
	status.Size = UDim2.new(1, -250, 0, 22)
	status.BackgroundTransparency = 1
	status.TextColor3 = C.sub
	status.Font = Th.font
	status.TextSize = 15
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.Text = ""
	status.Parent = content

	local function nav(label, xOff, fn)
		local b = K.newButton(content, label, C.btn)
		b.Size = UDim2.new(0, 46, 0, 24)
		b.Position = UDim2.new(1, xOff, 1, -27)
		b.TextSize = 14
		b.MouseButton1Click:Connect(function()
			local sf = view.frame
			local maxY = math.max(sf.CanvasSize.Y.Offset - sf.AbsoluteSize.Y, 0)
			local page = math.max(sf.AbsoluteSize.Y - 40, 40)
			sf.CanvasPosition = Vector2.new(sf.CanvasPosition.X, math.clamp(fn(sf.CanvasPosition.Y, page, maxY), 0, maxY))
		end)
	end
	nav("Top", -218, function() return 0 end)
	nav("PgUp", -168, function(y, page) return y - page end)
	nav("PgDn", -118, function(y, page) return y + page end)
	nav("End", -68, function(_, _, maxY) return maxY end)
	local current, token, currentIndex = nil, 0, startIndex or 1
	local tabButtonsV = {}

	local function show(i)
		currentIndex = i
		selBtn.Text = (dropState.open and "^  " or "v  ") .. variants[i].name
		token += 1
		local my = token
		current = nil
		for j, b in ipairs(tabButtonsV) do K.paint(b, j == i and C.sel or C.btn) end
		view.hideRaw()
		pcall(view.setCode, "")
		status.Text = "Generating..."
		local t0 = os.clock()
		task.spawn(function()
			local okGen, errGen = pcall(variants[i].get, function(code, err)
				if my ~= token or not view.frame.Parent then return end
				if not code then
					warn("[Logger] code generation failed: " .. tostring(err))
					status.Text = "Failed: " .. tostring(err)
					view.showRaw("-- Could not generate the code:\n-- " .. tostring(err) .. "\n-- Click the tab again or lower Quality to retry.")
					return
				end
				code = Clip.stamp(code)
				current = code
				view.hideRaw()
				local ok, n = pcall(view.setCode, code)
				if ok then
					status.Text = string.format("%d lines, %d characters (%.1fs)", n, #code, os.clock() - t0)
				else
					warn("[Logger] code view failed: " .. tostring(n))
					view.showRaw(code)
					status.Text = "Colored view failed (" .. tostring(n) .. ") - showing plain text. Copy still works."
				end
			end, function(text)
				if my == token and status.Parent then status.Text = text end
			end)
			if not okGen and my == token and status.Parent then
				warn("[Logger] generator error: " .. tostring(errGen))
				status.Text = "Failed: " .. tostring(errGen)
				view.showRaw("-- Generator error:\n-- " .. tostring(errGen))
			end
		end)
	end

	if toolId then
		local getBtn = K.newButton(bar, "GET tool", C.green)
		getBtn.Size = UDim2.new(0, 80, 1, 0)
		getBtn.Position = UDim2.new(1, -380, 0, 0)
		getBtn.MouseButton1Click:Connect(function()
			if not current then return K.flash(getBtn, "Wait...") end
			local base = current
			status.Text = "Looking for this animation's modules and models..."
			task.spawn(function()
				local okC, ctx = pcall(K.findAnimContext, toolId)
				if not okC then ctx = { modules = {}, models = {}, scripts = {} } end
				local okT, toolCode = pcall(K.buildToolCode, toolId, base, ctx, animLabel[toolId])
				if not status.Parent then return end
				if not okT then
					status.Text = "GET tool failed: " .. tostring(toolCode)
					return K.flash(getBtn, "Error")
				end
				token += 1
				current = toolCode
				view.hideRaw()
				if not pcall(view.setCode, toolCode) then view.showRaw(toolCode) end
				for _, tb in ipairs(tabButtonsV) do K.paint(tb, C.btn) end
				local loader = loadstring or load
				local fnT, errT = loader and loader(toolCode)
				local given = false
				if fnT then given = pcall(fnT) end
				if given then
					status.Text = string.format("Tool added to your backpack (%d module(s), %d model(s) found). The script is shown here if you want to Copy it.", #ctx.modules, #ctx.models)
					K.flash(getBtn, "Given!")
				else
					status.Text = "Could not give the tool: " .. tostring(errT or "your executor has no loadstring") .. " (the script is shown here - Copy it)"
					K.flash(getBtn, "Error")
				end
			end)
		end)
	end
	-- options bar: a button that slides a list open downward
	local TweenService = game:GetService("TweenService")
	local ROW_H, DROP_W = 28, 230

	local catcher = Instance.new("TextButton")
	catcher.Size = UDim2.new(1, 0, 1, 0)
	catcher.BackgroundTransparency = 1
	catcher.Text = ""
	catcher.AutoButtonColor = false
	catcher.ZIndex = 55
	catcher.Visible = false
	catcher.Parent = content

	local drop = Instance.new("Frame")
	drop.Name = "OptionsDrop"
	drop.Position = UDim2.new(0, 4, 0, 34)
	drop.Size = UDim2.new(0, DROP_W, 0, 0)
	drop.BackgroundColor3 = C.row2
	drop.BorderSizePixel = 1
	drop.BorderColor3 = C.outline
	drop.ClipsDescendants = true
	drop.Visible = false
	drop.ZIndex = 60
	drop.Parent = content

	local dropList = Instance.new("ScrollingFrame")
	dropList.Size = UDim2.new(1, 0, 1, 0)
	dropList.BackgroundTransparency = 1
	dropList.BorderSizePixel = 0
	dropList.ScrollBarThickness = 4
	dropList.ScrollBarImageColor3 = C.sub
	dropList.CanvasSize = UDim2.new()
	dropList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	dropList.ScrollingDirection = Enum.ScrollingDirection.Y
	dropList.ZIndex = 61
	dropList.Parent = drop
	local dropLayout = Instance.new("UIListLayout")
	dropLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dropLayout.Padding = UDim.new(0, 1)
	dropLayout.Parent = dropList

	local function styleRow(b)
		b.Size = UDim2.new(1, -6, 0, ROW_H)
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.ZIndex = 62
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 10)
		pad.Parent = b
	end

	local dropRows = #variants + (toolId and 1 or 0)
	local function setDrop(open)
		if open == dropState.open then return end
		dropState.open = open
		selBtn.Text = (open and "^  " or "v  ") .. variants[currentIndex].name
		catcher.Visible = open
		local want = dropRows * (ROW_H + 1) + 4
		local room = math.max(content.AbsoluteSize.Y - 44, ROW_H + 4)
		local goal = UDim2.new(0, DROP_W, 0, open and math.min(want, room) or 0)
		if open then drop.Visible = true end
		local tw = TweenService:Create(drop, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = goal })
		tw:Play()
		if not open then
			tw.Completed:Connect(function()
				if not dropState.open then drop.Visible = false end
			end)
		end
	end

	for i, v in ipairs(variants) do
		local b = K.newButton(dropList, v.name, C.btn)
		styleRow(b)
		b.LayoutOrder = i
		b.MouseButton1Click:Connect(function()
			setDrop(false)
			show(i)
		end)
		tabButtonsV[i] = b
	end

	local refreshMove = function() end
	if toolId then
		local moveBtn = K.newButton(dropList, "", C.btn)
		styleRow(moveBtn)
		moveBtn.LayoutOrder = 1000
		refreshMove = function()
			local rr = X.rootFor(toolId)
			if not rr then
				moveBtn.Text = "Move: none logged"
				K.paint(moveBtn, C.btn)
			elseif X.rootOn then
				moveBtn.Text = "Move: ON  (" .. X.rootShort(rr) .. ")"
				K.paint(moveBtn, C.green)
			else
				moveBtn.Text = "Move: OFF  (" .. X.rootShort(rr) .. ")"
				K.paint(moveBtn, C.btn)
			end
		end
		moveBtn.MouseButton1Click:Connect(function()
			if not X.rootFor(toolId) then
				status.Text = "No movement logged yet. Play the move while you dash or rise, then reopen this."
				return
			end
			X.rootOn = not X.rootOn
			refreshMove()
			setDrop(false)
			show(currentIndex)
		end)
		refreshMove()
	end

	selBtn.MouseButton1Click:Connect(function()
		refreshMove()
		setDrop(not dropState.open)
	end)
	catcher.MouseButton1Click:Connect(function() setDrop(false) end)

	qualityBtn.MouseButton1Click:Connect(function()
		cycleQuality()
		qualityBtn.Text = "Quality: " .. QUALITY
		show(currentIndex)
	end)

	runBtn.MouseButton1Click:Connect(function()
		if not current then return K.flash(runBtn, "Wait...") end
		local loader = loadstring or load
		local fn, cerr = loader(current)
		if not fn then
			status.Text = "Run failed to compile: " .. tostring(cerr)
			return K.flash(runBtn, "Error")
		end
		task.spawn(function()
			local ok, rerr = pcall(fn)
			if not ok then
				warn("[Logger] run error: " .. tostring(rerr))
				if status.Parent then status.Text = "Run error: " .. tostring(rerr) end
			end
		end)
		K.flash(runBtn, "Ran!")
	end)

	dlBtn.MouseButton1Click:Connect(function()
		if not current then return K.flash(dlBtn, "Wait...") end
		local nm = tostring(titleText or "Code"):gsub("[^%w_%-]+", "_")
		local var = variants[currentIndex] and variants[currentIndex].name or ""
		var = tostring(var):gsub("[^%w_%-]+", "_")
		if X.codeDownload then return X.codeDownload(Clip.stamp(current), nm .. "_" .. var:sub(1, 24), dlBtn, toolId) end
		X.saveScriptFile(Clip.stamp(current), nm .. "_" .. var:sub(1, 24), dlBtn)
	end)

	copyBtn.MouseButton1Click:Connect(function()
		if not current then return K.flash(copyBtn, "Wait...") end
		local code = current
		status.Text = "Copying..."
		task.spawn(function()
			task.wait()
			local okCall, copied, why = pcall(Clip.set, code)
			if okCall and copied then
				K.flash(copyBtn, "Copied!")
				status.Text = string.format("Copied %d characters.", #code)
			elseif okCall and why == "big" then
				local okW, path = X.writeScriptFile(Clip.stamp(code), tostring(titleText or "Code"):gsub("[^%w_%-]+", "_") .. "_big")
				status.Text = okW and ("Too big for the clipboard (" .. #code .. " characters). Saved to " .. tostring(path) .. " instead.")
					or "Too big for the clipboard. Use the download button."
				K.flash(copyBtn, "Saved")
			else
				status.Text = "Copy failed or no clipboard. Use the download button (right next to Run)."
			end
		end)
	end)

	show(currentIndex)
	return win
end

local savedWin = loaded and type(loaded.window) == "table" and loaded.window or {}
local viewport = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(900, 600)
local winW = math.clamp(tonumber(savedWin.w) or 560, 300, math.max(viewport.X - 10, 300))
local winH = math.clamp(tonumber(savedWin.h) or 340, 240, math.max(viewport.Y * 0.8, 240))
local winPos = UDim2.new(0.5, -winW / 2, 0.5, -winH / 2)
if tonumber(savedWin.x) and tonumber(savedWin.y) then
	winPos = UDim2.fromOffset(
		math.clamp(savedWin.x, 0, math.max(viewport.X - 80, 0)),
		math.clamp(savedWin.y, 0, math.max(viewport.Y - 50, 0))
	)
end

local saveSettings

local mainWin = createWindow({
	title = "Recorder ++  -  Animation Logger",
	size = Vector2.new(winW, winH),
	pos = winPos,
	minSize = Vector2.new(300, 260),
	miniText = "LOG",
	topMini = true,
	dexSide = true,
	startMinimized = savedWin.minimized == true and not (getgenv and getgenv().__RPP),
	confirmClose = true,
	onClose = function()
		if saveSettings then saveSettings() end
		gui:Destroy()
	end,
})
local content = mainWin.content
if mainWin.hosted then
	table.insert(Run.conns, content.DescendantAdded:Connect(function(o)
		Th.styleCorner(o)
		task.defer(dexSkin, o)
	end))
else
	mainWin.frame.BackgroundTransparency = 0.5
end
do
	local env0 = getgenv and getgenv() or _G
	env0.__RPP_Logger = { set = function(v) mainWin.setMinimized(not v) end, win = mainWin }
end

local statusLbl = Instance.new("TextLabel")
statusLbl.Position = UDim2.new(0, 8, 1, -24)
statusLbl.Size = UDim2.new(1, -30, 0, 20)
statusLbl.BackgroundTransparency = 1
statusLbl.TextColor3 = C.sub
statusLbl.Font = Th.font
statusLbl.TextSize = 15
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.TextTruncate = Enum.TextTruncate.AtEnd
statusLbl.Text = "Ready."
statusLbl.Parent = content

local outBox
local function out(text)
	text = tostring(text)
	if outBox then outBox.Text = #text > 150000 and text:sub(1, 150000) or text end
	local first = text:match("^[^\n]*") or text
	statusLbl.Text = #first > 140 and (first:sub(1, 140) .. "...") or first
end

local function toClip(text, what)
	text = Clip.stamp(text)
	local copied = Clip.set(text)
	if outBox then outBox.Text = #text > 150000 and text:sub(1, 150000) or text end
	statusLbl.Text = copied
		and string.format("Copied %s to the clipboard (%d characters).", what or "text", #text)
		or "No clipboard in this executor - the text is in the Console tab."
	return copied
end

-- the options (tabs) are one row on the TOP of the Recorder: swipe / mouse wheel to scroll the row
local tabBar = Instance.new("ScrollingFrame")
tabBar.Position = UDim2.new(0, 0, 0, 0)
tabBar.Size = UDim2.new(1, 0, 0, 34)
tabBar.BackgroundColor3 = C.title
tabBar.BackgroundTransparency = 0
tabBar:SetAttribute("NoCorner", true)
tabBar.BorderSizePixel = 0
tabBar.ScrollBarThickness = 0
tabBar.ScrollBarImageTransparency = 1
tabBar.CanvasSize = UDim2.new()
tabBar.AutomaticCanvasSize = Enum.AutomaticSize.X
tabBar.ScrollingDirection = Enum.ScrollingDirection.X
tabBar.ElasticBehavior = Enum.ElasticBehavior.Never
tabBar.Parent = content
local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 2)
tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.Parent = tabBar
do
	local tp = Instance.new("UIPadding")
	tp.PaddingLeft = UDim.new(0, 4)
	tp.PaddingRight = UDim.new(0, 4)
	tp.Parent = tabBar
	tabBar.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			local maxX = math.max(tabBar.AbsoluteCanvasSize.X - tabBar.AbsoluteWindowSize.X, 0)
			tabBar.CanvasPosition = Vector2.new(math.clamp(tabBar.CanvasPosition.X - input.Position.Z * 70, 0, maxX), 0)
		end
	end)
end

local TAB_DEFS = {
	{ "Anim", "Animations" }, { "Movement", "Movement" }, { "VFX", "VFX" }, { "SFX", "SFX" }, { "OBJ", "OBJ" }, { "Model", "Model" }, { "Search", "Search" }, { "Explorer", "Explorer" }, { "Saved", "Saved" }, { "Combos", "Combos" }, { "Cutscene", "Cutscene" }, { "NPC", "NPC Hit" }, { "Design", "Design Script" },
	{ "Filters", "Filters" }, { "Settings", "Settings" }, { "Console", "Console" },
}
local tabButtons, tabNames = {}, {}
for tabIdx, def in ipairs(TAB_DEFS) do
	local b = K.newButton(tabBar, def[2], C.title)
	b.AutomaticSize = Enum.AutomaticSize.X
	b.Size = UDim2.new(0, 0, 0, 28)
	b.BorderSizePixel = 0
	b.TextScaled = false
	b.TextSize = 14
	b.LayoutOrder = tabIdx
	b:SetAttribute("KeepSize", true)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = b
	local hl = Instance.new("Frame")
	hl.Name = "Hl"
	hl.Size = UDim2.new(1, 20, 0, 3)
	hl.Position = UDim2.new(0, -10, 1, -3)
	hl.BackgroundColor3 = Color3.fromRGB(0, 170, 255)
	hl.BorderSizePixel = 0
	hl.Visible = false
	hl:SetAttribute("NoCorner", true)
	hl.Parent = b
	tabButtons[def[1]] = b
	tabNames[def[1]] = def[2]
end

for _, n in ipairs({ "Explorer" }) do
	if tabButtons[n] then tabButtons[n].Visible = false end
end

local pageHost = Instance.new("Frame")
pageHost.Position = UDim2.new(0, 4, 0, 38)
pageHost.Size = UDim2.new(1, -8, 1, -66)
pageHost.BackgroundTransparency = 1
pageHost.Parent = content

local pages, lists = {}, {}
local function newPage(name)
	local p = Instance.new("Frame")
	p.Size = UDim2.new(1, 0, 1, 0)
	p.BackgroundTransparency = 1
	p.Visible = false
	p.Parent = pageHost
	pages[name] = p
	return p
end

local function newList(parent, position, size)
	local sf = Instance.new("ScrollingFrame")
	sf.Position = position
	sf.Size = size
	sf.BackgroundColor3 = C.code
	sf.BorderSizePixel = 0
	sf.ScrollBarThickness = 8
	sf.CanvasSize = UDim2.new()
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.Parent = parent
	if parent:IsDescendantOf(pageHost) then sf.BackgroundTransparency = 0.5 end
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = sf
	return sf
end

local function updateTabText(kind)
	if tabNames[kind] and (kind == "Anim" or kind == "VFX" or kind == "SFX" or kind == "OBJ" or kind == "Model") then
		local n = #queues[kind]
		tabButtons[kind].Text = n > 0 and string.format("%s (%d)", tabNames[kind], n) or tabNames[kind]
	end
end

local refreshAll
local searchBoxes, searchOf = {}, setmetatable({}, { __mode = "k" })

local filterTok = {}
local function applyFilter(kind)
	local box = searchBoxes[kind]
	if not box then return end
	filterTok[kind] = (filterTok[kind] or 0) + 1
	local my = filterTok[kind]
	task.delay(0.25, function()
		if filterTok[kind] ~= my then return end
		local f = box.Text:lower()
		for i, row in ipairs(queues[kind]) do
			if filterTok[kind] ~= my then return end
			local v = f == "" or (searchOf[row] or ""):find(f, 1, true) ~= nil
			if row.Visible ~= v then row.Visible = v end
			if i % 150 == 0 then task.wait() end
		end
	end)
end

local pauseButtons = {}
local function clearKind(kind)
	for _, b in ipairs(queues[kind]) do b:Destroy() end
	table.clear(queues[kind])
	table.clear(seenKeys[kind])
	table.clear(exportLog[kind])
	if kind == "Anim" then table.clear(entriesById) end
	if kind == "Model" and X.modelItems then table.clear(X.modelItems) end
	if X.fxList and X.fxList[kind] then X.fxList[kind], X.fxMap[kind] = {}, {} end
	updateTabText(kind)
end

-- download everything logged on a tab, or only the rows the search box picks, to a text file
function X.downloadLog(kind, pickedOnly, btn)
	local log = exportLog[kind]
	if not writefile then
		out("This executor cannot write files.")
		return K.flash(btn, "No file")
	end
	if #log == 0 then
		out("Nothing logged on the " .. kind .. " tab yet.")
		return K.flash(btn, "Empty")
	end
	local f = ""
	if pickedOnly then
		f = (searchBoxes[kind] and searchBoxes[kind].Text or ""):lower()
		if f == "" then
			out("Type something in the " .. kind .. " search box first. Picked = every row that matches your search.")
			return K.flash(btn, "Search first")
		end
	end
	local parts, n = {}, 0
	local dn = X.dn()
	local what = kind == "Anim" and "animation" or kind
	if dn then dn.count(what, 0, #log) end
	for _, e in ipairs(log) do
		if f == "" or ((e.title or "") .. " " .. (e.detail or "")):lower():find(f, 1, true) then
			n += 1
			if dn and n % 10 == 0 then dn.count(what, n, #log) end
			parts[#parts + 1] = string.format("==== [%d] %s ====", n, tostring(e.title or ""))
			if e.detail and e.detail ~= "" then parts[#parts + 1] = tostring(e.detail) end
			if e.copy and tostring(e.copy) ~= "" and tostring(e.copy) ~= tostring(e.title) then parts[#parts + 1] = "-- copy: " .. tostring(e.copy) end
			parts[#parts + 1] = ""
		end
	end
	if dn then dn.count(what, n, n) end
	if n == 0 then
		out("No " .. kind .. " row matches that search.")
		return K.flash(btn, "None")
	end
	local head = string.format("-- Instance X %s log, place %s, %s, %d entr%s%s\n\n", kind, tostring(game.PlaceId), os.date("%Y-%m-%d %H:%M:%S"), n, n == 1 and "y" or "ies",
		pickedOnly and (', search "' .. f .. '"') or "")
	pcall(function() if makefolder and isfolder and not isfolder("InstanceX") then makefolder("InstanceX") end end)
	local name = "InstanceX/Recorder_" .. kind .. (pickedOnly and "_picked_" or "_all_") .. tostring(game.PlaceId) .. "_" .. os.date("%H-%M-%S") .. ".txt"
	local ok, err = pcall(writefile, name, Clip.stamp(head .. table.concat(parts, "\n")))
	if ok then
		out(string.format("Saved %d %s entries to workspace/%s", n, kind, name))
		K.flash(btn, "Saved")
	else
		out("Could not save: " .. tostring(err))
		K.flash(btn, "Fail")
	end
end

local stopMineFn
local function makeLogPage(kind)
	local page = newPage(kind)

	local btns = {}
	if kind == "Anim" then
		btns[#btns + 1] = { "Stop Mine", 90, function(b) K.flash(b, stopMineFn() > 0 and "Stopped" or "None") end }
		btns[#btns + 1] = { "Combine", 76, function() X.cmbOpen() end }
	end
	btns[#btns + 1] = { "Pause", 68, "pause" }
	btns[#btns + 1] = { "Compact", 82, "compact" }
	btns[#btns + 1] = { "Clear", 58, function() clearKind(kind) end }
	btns[#btns + 1] = { "Copy All", 84, function(b)
		local lines = {}
		for _, e in ipairs(exportLog[kind]) do table.insert(lines, e.copy) end
		toClip(table.concat(lines, "\n"), "all " .. kind .. " entries")
		K.flash(b, "Done!")
	end }

	local search = Instance.new("TextBox")
	search.Size = UDim2.new(1, 0, 0, 28)
	search.BackgroundColor3 = C.code
	search.BorderSizePixel = 0
	search.PlaceholderText = "Search..."
	search.PlaceholderColor3 = C.sub
	search.Text = ""
	search.TextColor3 = C.text
	search.Font = Th.font
	search.TextSize = 16
	search.TextXAlignment = Enum.TextXAlignment.Left
	search.ClearTextOnFocus = false
	search.Parent = page
	local sp = Instance.new("UIPadding")
	sp.PaddingLeft = UDim.new(0, 6)
	sp.Parent = search
	searchBoxes[kind] = search
	search:GetPropertyChangedSignal("Text"):Connect(function() applyFilter(kind) end)

	local n = #btns
	local rowBtns = {}
	for i, def in ipairs(btns) do
		local b = K.newButton(page, def[1], C.btn)
		rowBtns[#rowBtns + 1] = b
		b.Size = UDim2.new(1 / n, -math.floor(4 * (n - 1) / n + 0.5), 0, 26)
		b.Position = UDim2.new((i - 1) / n, math.floor((i - 1) * 4 / n + 0.5), 0, 32)
		b.TextScaled = true
		local lim = Instance.new("UITextSizeConstraint")
		lim.MaxTextSize = 15
		lim.MinTextSize = 9
		lim.Parent = b
		if def[3] == "pause" then
			pauseButtons[#pauseButtons + 1] = b
			b.MouseButton1Click:Connect(function()
				paused = not paused
				K.syncUI()
			end)
		elseif def[3] == "compact" then
			X.compactButtons[#X.compactButtons + 1] = b
			b.MouseButton1Click:Connect(function() X.setCompact(not X.compact) end)
		else
			b.MouseButton1Click:Connect(function() def[3](b) end)
		end
	end

	local hasDL = kind == "VFX" or kind == "SFX" or kind == "OBJ" or kind == "Model"
	if hasDL then
		for i, d in ipairs({ { "Download picked (search)", true }, { "Download all", false } }) do
			local b = K.newButton(page, d[1], C.btn)
			b.Size = UDim2.new(0.5, -2, 0, 26)
			b.Position = UDim2.new((i - 1) * 0.5, (i - 1) * 2, 0, 62)
			b.TextScaled = true
			local lim = Instance.new("UITextSizeConstraint")
			lim.MaxTextSize = 15
			lim.MinTextSize = 9
			lim.Parent = b
			b.MouseButton1Click:Connect(function()
				X.pickFormat(b, kind, function(fmt) X.downloadKind(kind, d[2], b, fmt) end)
			end)
		end
	end

	lists[kind] = newList(page, UDim2.new(0, 0, 0, hasDL and 92 or 62), UDim2.new(1, 0, 1, hasDL and -92 or -62))
	if kind == "Anim" then X.animParts = { page = page, search = search, btns = rowBtns, list = lists[kind] } end
end
makeLogPage("Anim")
makeLogPage("VFX")
makeLogPage("SFX")
makeLogPage("OBJ")
makeLogPage("Model")

do
	local page = newPage("Filters")
	lists.Filters = newList(page, UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0))
end

do
	local page = newPage("Search")
	X.sScan = K.newButton(page, "Scan game", C.sel)
	X.sScan.Size = UDim2.new(0, 104, 0, 30)
	X.sScan.Position = UDim2.new(1, -104, 0, 0)
	X.sAuto = K.newButton(page, "Auto Capture", C.btn)
	X.sAuto.Size = UDim2.new(0, 124, 0, 30)
	X.sAuto.Position = UDim2.new(1, -232, 0, 0)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, -238, 0, 30)
	box.BackgroundColor3 = C.code
	box.BorderSizePixel = 0
	box.PlaceholderText = "Search every animation: name, id, path..."
	box.PlaceholderColor3 = C.sub
	box.Text = ""
	box.TextColor3 = C.text
	box.Font = Th.font
	box.TextSize = 16
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.ClearTextOnFocus = false
	box.Parent = page
	local bp = Instance.new("UIPadding")
	bp.PaddingLeft = UDim.new(0, 6)
	bp.Parent = box
	X.sBox = box
	X.cat, X.az = "All", false
	local chipBar = Instance.new("ScrollingFrame")
	chipBar.Position = UDim2.new(0, 0, 0, 34)
	chipBar.Size = UDim2.new(1, 0, 0, 30)
	chipBar.BackgroundTransparency = 1
	chipBar.BorderSizePixel = 0
	chipBar.ScrollBarThickness = 0
	chipBar.CanvasSize = UDim2.new()
	chipBar.AutomaticCanvasSize = Enum.AutomaticSize.X
	chipBar.ScrollingDirection = Enum.ScrollingDirection.X
	chipBar.Parent = page
	local chipLayout = Instance.new("UIListLayout")
	chipLayout.FillDirection = Enum.FillDirection.Horizontal
	chipLayout.Padding = UDim.new(0, 4)
	chipLayout.Parent = chipBar
	X.catBtns = {}
	local function paintCats()
		for name, b in pairs(X.catBtns) do K.paint(b, name == X.cat and C.sel or C.btn) end
		K.paint(X.azBtn, X.az and C.sel or C.btn)
		for kn, kb in pairs(X.kindBtns or {}) do K.paint(kb, kn == X.sKind and C.sel or C.btn) end
	end
	X.sKind = "Anim"
	X.kindBtns = {}
	for _, kn in ipairs({ "Anim", "VFX", "SFX", "OBJ", "Model" }) do
		local kb = K.newButton(chipBar, kn, C.btn)
		kb.Size = UDim2.new(0, #kn * 9 + 26, 0, 26)
		kb.TextSize = 14
		X.kindBtns[kn] = kb
		kb.MouseButton1Click:Connect(function()
			X.sKind = kn
			paintCats()
			X.sBox.PlaceholderText = kn == "Anim" and "Search every animation: name, id, path..." or ("Search every " .. kn .. ": name, id, path...")
			if X.db then X.render() end
		end)
	end
	for _, name in ipairs({ "All", "Cutscenes", "Movesets", "Attacks", "Hits", "Block", "Movement", "Emotes", "Other" }) do
		local b = K.newButton(chipBar, name, C.btn)
		b.Size = UDim2.new(0, #name * 9 + 22, 0, 26)
		b.TextSize = 14
		X.catBtns[name] = b
		b.MouseButton1Click:Connect(function()
			X.cat = name
			paintCats()
			if X.db then X.render() end
		end)
	end
	X.azBtn = K.newButton(chipBar, "A-Z", C.btn)
	X.azBtn.Size = UDim2.new(0, 48, 0, 26)
	X.azBtn.TextSize = 14
	X.azBtn.MouseButton1Click:Connect(function()
		X.az = not X.az
		paintCats()
		if X.db then X.render() end
	end)
	paintCats()
	local info = Instance.new("TextLabel")
	info.Position = UDim2.new(0, 4, 0, 96)
	info.Size = UDim2.new(1, -8, 0, 20)
	info.BackgroundTransparency = 1
	info.TextColor3 = C.sub
	info.Font = Th.font
	info.TextSize = 14
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextTruncate = Enum.TextTruncate.AtEnd
	info.Text = "Press Scan game to list every animation in this game."
	info.Parent = page
	X.sInfo = info
	do
		local defs = { { "Download shown", "shown" }, { "Download selected", "selected" }, { "Download all", "all" } }
		for i, dd in ipairs(defs) do
			local b = K.newButton(page, dd[1], i == 3 and C.sel or C.btn)
			b.Size = UDim2.new(1 / 3, -3, 0, 28)
			b.Position = UDim2.new((i - 1) / 3, (i - 1) * 2, 0, 64)
			b.TextScaled = true
			local lim = Instance.new("UITextSizeConstraint")
			lim.MaxTextSize = 15
			lim.MinTextSize = 9
			lim.Parent = b
			if dd[2] == "selected" then X.sSelBtn = b end
			b.MouseButton1Click:Connect(function() X.pickFormat(b, X.sKind, function(fmt) X.sDownload(dd[2], b, fmt) end) end)
		end
	end
	lists.Search = newList(page, UDim2.new(0, 0, 0, 120), UDim2.new(1, 0, 1, -120))

	X.sTok = 0
	box:GetPropertyChangedSignal("Text"):Connect(function()
		X.sTok += 1
		local my = X.sTok
		task.delay(0.35, function()
			if my == X.sTok and X.db then X.render() end
		end)
	end)
	box.FocusLost:Connect(function()
		if X.db then X.render() end
	end)
	X.sScan.MouseButton1Click:Connect(function() task.spawn(X.scan) end)
	X.sAuto.MouseButton1Click:Connect(function() X.autoCapture() end)
end

do
	local page = newPage("Saved")
	local function chip(text, x, w, key)
		local b = K.newButton(page, text, C.btn)
		b.Size = UDim2.new(0, w, 0, 28)
		b.Position = UDim2.new(0, x, 0, 0)
		b.TextSize = 14
		b.MouseButton1Click:Connect(function()
			X.svFilter = key
			X.svRender()
		end)
		return b
	end
	X.svChips = { all = chip("All", 0, 50, "all"), fav = chip("Favorites", 54, 92, "fav") }
	X.svMoreBtn = K.newButton(page, "More", C.btn)
	X.svMoreBtn.Size = UDim2.new(0, 52, 0, 28)
	X.svMoreBtn.Position = UDim2.new(0, 150, 0, 0)
	X.svMoreBtn.TextSize = 14
	X.svMoreBtn.MouseButton1Click:Connect(function()
		X.svMore = not X.svMore
		X.svRender()
	end)
	local box = Instance.new("TextBox")
	box.Position = UDim2.new(0, 206, 0, 0)
	box.Size = UDim2.new(1, -206, 0, 28)
	box.BackgroundColor3 = C.code
	box.BorderSizePixel = 0
	box.PlaceholderText = "Search saved..."
	box.PlaceholderColor3 = C.sub
	box.Text = ""
	box.TextColor3 = C.text
	box.Font = Th.font
	box.TextSize = 15
	box.ClearTextOnFocus = false
	box.Parent = page
	box:GetPropertyChangedSignal("Text"):Connect(function()
		X.svQuery = box.Text:lower()
		if X.svReady then X.svRender() end
	end)
	local info = Instance.new("TextLabel")
	info.Position = UDim2.new(0, 4, 0, 60)
	info.Size = UDim2.new(1, -8, 0, 20)
	info.BackgroundTransparency = 1
	info.TextColor3 = C.sub
	info.Font = Th.font
	info.TextSize = 13
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextTruncate = Enum.TextTruncate.AtEnd
	info.Text = ""
	info.Parent = page
	X.svInfo = info
	lists.Saved = newList(page, UDim2.new(0, 0, 0, 84), UDim2.new(1, 0, 1, -84))
	X.dsPage = newPage("Design")
	X.dsTabPage = X.dsPage
end

do
	local page = newPage("Combos")
	X.cmbPage = page
	local info = Instance.new("TextLabel")
	info.Position = UDim2.new(0, 4, 0, 34)
	info.Size = UDim2.new(1, -8, 0, 20)
	info.BackgroundTransparency = 1
	info.TextColor3 = C.sub
	info.Font = Th.font
	info.TextSize = 13
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextTruncate = Enum.TextTruncate.AtEnd
	info.Text = ""
	info.Parent = page
	X.cmbInfo = info
	lists.Combos = newList(page, UDim2.new(0, 0, 0, 58), UDim2.new(1, 0, 1, -58))
end

do
	local page = newPage("Cutscene")
	X.cutPage = page
	lists.Cutscene = newList(page, UDim2.new(0, 0, 0, 130), UDim2.new(1, 0, 1, -130))
end

do
	local page = newPage("Console")
	outBox = Instance.new("TextBox")
	outBox.Size = UDim2.new(1, 0, 1, 0)
	outBox.BackgroundColor3 = C.code
	outBox.BorderSizePixel = 0
	outBox.Text = "Console - copied scripts and messages appear here.\nSelect the text and copy it if your executor has no clipboard."
	outBox.TextColor3 = C.con
	outBox.Font = Enum.Font.Code
	outBox.TextSize = 15
	outBox.TextWrapped = true
	outBox.TextXAlignment = Enum.TextXAlignment.Left
	outBox.TextYAlignment = Enum.TextYAlignment.Top
	outBox.ClearTextOnFocus = false
	outBox.MultiLine = true
	outBox.Parent = page
end

local lastLogTab = "Anim"
local function setTab(name)
	if not pages[name] then name = "Anim" end
	currentTab = name
	if name == "Anim" or name == "VFX" or name == "SFX" or name == "OBJ" or name == "Model" then lastLogTab = name end
	for n, p in pairs(pages) do p.Visible = (n == name) end
	for n, b in pairs(tabButtons) do
		K.paint(b, n == name and C.btn or C.title)
		local hl = b:FindFirstChild("Hl")
		if hl then hl.Visible = n == name end
	end
	if name == "Saved" and X.svReady and X.svRender then pcall(X.svRender) end
	if name == "Combos" and X.cmbRender then pcall(X.cmbRender) end
	if name == "Cutscene" and X.cutRender then pcall(X.cutRender) end
	if name == "NPC" and X.npc and X.npc.render then pcall(X.npc.render) end
end
for name, b in pairs(tabButtons) do
	b.MouseButton1Click:Connect(function()
		setTab(name)
		if name == "Search" and not X.db and not X.scanning and X.scan then task.spawn(X.scan) end
	end)
end

function X.sfxOpen(snd)
	X.sfx = X.sfx or {}
	local S = X.sfx
	if S.win and S.win.frame and S.win.frame.Parent then
		if not S.win.frame.Visible then S.win.setMinimized(false) end
		if snd then S.load(snd) end
		return
	end
	S.looped = false
	local win = createWindow({
		title = "SFX Editor", size = Vector2.new(440, 215), pos = UDim2.new(0.5, -220, 0.5, -108),
		minSize = Vector2.new(320, 190), miniText = "SFX",
		onClose = function()
			if S.prev then pcall(function() S.prev:Destroy() end) S.prev = nil end
			S.win = nil
		end,
	})
	S.win = win
	local c = win.content
	local bar1 = X.mkBar(c, 6, 34)
	X.mkLabel(bar1, "Sound id", 60)
	S.id = X.mkBox(bar1, 250, "", "rbxassetid://...")
	local bar2 = X.mkBar(c, 44, 34)
	X.mkLabel(bar2, "Volume", 50)
	S.vol = X.mkBox(bar2, 50, "1", "")
	X.mkLabel(bar2, "Speed", 42)
	S.spd = X.mkBox(bar2, 50, "1", "")
	X.mkLabel(bar2, "Start", 36)
	S.start = X.mkBox(bar2, 50, "0", "")
	local bar3 = X.mkBar(c, 82, 34)
	S.loopBtn = X.mkTool(bar3, "Loop: off", 82, C.btn, function(b)
		S.looped = not S.looped
		b.Text = "Loop: " .. (S.looped and "on" or "off")
	end)
	X.mkTool(bar3, "Play", 56, C.green, function() S.play() end)
	X.mkTool(bar3, "Stop", 52, C.btn, function() S.stop() end)
	X.mkTool(bar3, "Apply", 60, C.sel, function(b) K.flash(b, S.apply() and "Applied" or "No sound") end)
	local bar4 = X.mkBar(c, 120, 34)
	X.mkTool(bar4, "Copy code", 90, C.sel, function(b) toClip(S.code(), "the SFX code"); K.flash(b, "Copied!") end)
	X.mkTool(bar4, "Playing now", 100, C.btn, function(b)
		for _, d in ipairs(game:GetDescendants()) do
			if d:IsA("Sound") and d.IsPlaying and d ~= S.prev then S.load(d) return end
		end
		K.flash(b, "None playing")
	end)
	X.mkTool(bar4, "New", 50, C.btn, function()
		S.src = nil
		S.id.Text, S.vol.Text, S.spd.Text, S.start.Text = "", "1", "1", "0"
		S.looped = false
		S.loopBtn.Text = "Loop: off"
		S.status.Text = "New sound (not linked to a game sound: use Play and Copy code)"
	end)
	S.status = Instance.new("TextLabel")
	S.status.Position = UDim2.new(0, 8, 0, 158)
	S.status.Size = UDim2.new(1, -16, 0, 34)
	S.status.BackgroundTransparency = 1
	S.status.Font = Th.font
	S.status.TextSize = 13
	S.status.TextColor3 = C.sub
	S.status.TextWrapped = true
	S.status.TextXAlignment = Enum.TextXAlignment.Left
	S.status.TextYAlignment = Enum.TextYAlignment.Top
	S.status.Text = "Empty. Hold a sound in the Explorer > Edit SFX, or press Playing now."
	S.status.Parent = c

	function S.load(snd)
		S.src = snd
		S.id.Text = snd.SoundId
		S.vol.Text = tostring(snd.Volume)
		S.spd.Text = tostring(snd.PlaybackSpeed)
		S.start.Text = tostring(snd.TimePosition)
		S.looped = snd.Looped
		S.loopBtn.Text = "Loop: " .. (S.looped and "on" or "off")
		S.status.Text = "Editing: " .. snd:GetFullName()
	end
	function S.read()
		return { id = S.id.Text, vol = tonumber(S.vol.Text) or 1, spd = tonumber(S.spd.Text) or 1, start = tonumber(S.start.Text) or 0, looped = S.looped }
	end
	function S.stop()
		if S.prev then pcall(function() S.prev:Destroy() end) S.prev = nil end
	end
	function S.play()
		S.stop()
		local d = S.read()
		local snd = Instance.new("Sound")
		snd.SoundId, snd.Volume, snd.PlaybackSpeed, snd.TimePosition, snd.Looped = d.id, d.vol, d.spd, d.start, d.looped
		snd.Parent = SoundService
		S.prev = snd
		snd:Play()
	end
	function S.apply()
		if not (S.src and S.src.Parent) then return false end
		local d = S.read()
		pcall(function()
			S.src.SoundId, S.src.Volume, S.src.PlaybackSpeed, S.src.TimePosition, S.src.Looped = d.id, d.vol, d.spd, d.start, d.looped
		end)
		return true
	end
	function S.code()
		local d = S.read()
		return string.format('local snd = Instance.new("Sound")\nsnd.SoundId = %q\nsnd.Volume = %s\nsnd.PlaybackSpeed = %s\nsnd.TimePosition = %s\nsnd.Looped = %s\nsnd.Parent = workspace\nsnd:Play()',
			d.id, tostring(d.vol), tostring(d.spd), tostring(d.start), tostring(d.looped))
	end
	if snd then S.load(snd) end
end

function X.newAnim(name)
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return out("Spawn your character first, then create the animation.") end
	local len = 1
	local joints, motors = {}, {}
	for _, m in ipairs(char:GetDescendants()) do
		if m:IsA("Motor6D") and m.Part0 and m.Part1 then
			local fr = { { 0, CFrame.new() }, { len / 2, CFrame.new() }, { len, CFrame.new() } }
			joints[#joints + 1] = { name = m.Name, part0 = m.Part0.Name, part1 = m.Part1.Name, frames = fr }
			motors[#motors + 1] = { name = m.Part1.Name, parent = m.Part0.Name, samples = fr }
		end
	end
	if #joints == 0 then return out("No joints found on your character.") end
	X.newAnimCount = (X.newAnimCount or 0) + 1
	local id = "custom_" .. os.time() .. "_" .. X.newAnimCount
	details[id] = {
		rig = hum.RigType.Name, length = len, looped = false, joints = joints, allMotors = motors,
		priorityValue = Enum.AnimationPriority.Action.Value, cache = {}, rawFrames = 3, source = "custom",
	}
	animInfo[id] = { priority = "Action", looped = false, speed = 1 }
	animLabel[id] = (name and name ~= "") and name or ("My animation " .. X.newAnimCount)
	X.lens[id] = len
	pcall(function() mainWin.setMinimized(false) end)
	X.aeOpen(id)
end

function X.animCreator(name)
	if X.ac and X.ac.win and X.ac.win.frame and X.ac.win.frame.Parent then
		if not X.ac.win.frame.Visible then X.ac.win.setMinimized(false) end
		return
	end
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return out("Spawn your character first, then create the animation.") end
	local rigName = hum.RigType.Name
	local S = { name = (name and name ~= "") and name or "My animation", conns = {}, ci = 1, mode = "rot", sel = nil, looped = false, defDt = 0.3 }
	local was = char.Archivable
	char.Archivable = true
	local okC, model = pcall(function() return char:Clone() end)
	char.Archivable = was
	if not okC or not model then return out("Could not copy your character.") end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("Humanoid") or d:IsA("ForceField") or d:IsA("Sound") then pcall(function() d:Destroy() end) end
	end
	local joints, all = {}, {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("JointInstance") and d.Part0 and d.Part1 then
			all[#all + 1] = d
			if d:IsA("Motor6D") then joints[#joints + 1] = d end
		end
	end
	local children, isChild, queue, order = {}, {}, {}, {}
	for _, j in ipairs(all) do
		children[j.Part0] = children[j.Part0] or {}
		table.insert(children[j.Part0], j)
		isChild[j.Part1] = true
	end
	for part in pairs(children) do if not isChild[part] then queue[#queue + 1] = part end end
	if #joints == 0 or #queue == 0 then model:Destroy() return out("This rig has no joints I can pose.") end
	local qi = 1
	while qi <= #queue and qi < 2000 do
		local part = queue[qi]
		qi += 1
		for _, j in ipairs(children[part] or {}) do
			order[#order + 1] = j
			queue[#queue + 1] = j.Part1
		end
	end
	local motorIdx, partJoint = {}, {}
	for k, m in ipairs(joints) do motorIdx[m] = k partJoint[m.Part1] = k end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true d.CanCollide = false end
	end
	model:PivotTo(CFrame.new(0, 0, 0))

	local function tfOf(p) return CFrame.new(p[4], p[5], p[6]) * CFrame.Angles(math.rad(p[1]), math.rad(p[2]), math.rad(p[3])) end
	local function fk(tfs)
		for _, j in ipairs(order) do
			local k = motorIdx[j]
			j.Part1.CFrame = j.Part0.CFrame * j.C0 * ((k and tfs[k]) or CFrame.new()) * j.C1:Inverse()
		end
	end
	local function newPose()
		local po = {}
		for k = 1, #joints do po[k] = { 0, 0, 0, 0, 0, 0 } end
		return po
	end
	local F = { { dt = 0, smooth = true, pose = newPose() } }
	local function poseTfs(po)
		local t = {}
		for k = 1, #joints do t[k] = tfOf(po[k]) end
		return t
	end
	local SMOOTH_STEPS = 8
	local function build()
		local t = 0
		for i, f in ipairs(F) do
			if i > 1 then t += math.max(f.dt, 0.02) end
			f.t = t
		end
		local length = math.max(F[#F].t, 0.5)
		local tracks = {}
		for k = 1, #joints do
			local list = {}
			for i, f in ipairs(F) do
				local cur = tfOf(f.pose[k])
				if i == 1 then
					list[1] = { 0, cur }
				else
					local prev, t0 = tfOf(F[i - 1].pose[k]), F[i - 1].t
					if f.smooth then
						for st = 1, SMOOTH_STEPS do
							local a = st / SMOOTH_STEPS
							list[#list + 1] = { t0 + (f.t - t0) * a, prev:Lerp(cur, a * a * (3 - 2 * a)) }
						end
					else
						list[#list + 1] = { f.t - 0.002, prev }
						list[#list + 1] = { f.t, cur }
					end
				end
			end
			if #F == 1 or list[#list][1] < length then list[#list + 1] = { length, list[#list][2] } end
			tracks[k] = list
		end
		return tracks, length
	end

	local win = createWindow({
		title = "Anim Creator - " .. S.name, size = Vector2.new(460, 590), pos = UDim2.new(0.5, -230, 0.5, -295),
		minSize = Vector2.new(340, 460), miniText = "ANIM",
		onClose = function()
			for _, cn in ipairs(S.conns) do pcall(function() cn:Disconnect() end) end
			if S.playConn then pcall(function() S.playConn:Disconnect() end) end
			pcall(function() model:Destroy() end)
			X.ac = nil
		end,
	})
	S.win = win
	X.ac = S
	local c = win.content
	local ctlH = 258
	local vp = Instance.new("ViewportFrame")
	vp.Position = UDim2.new(0, 6, 0, 6)
	vp.Size = UDim2.new(1, -12, 1, -(ctlH + 12))
	vp.BackgroundColor3 = C.code
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(180, 180, 180)
	vp.Parent = c
	model.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 50
	cam.Parent = vp
	vp.CurrentCamera = cam
	local bbCF, bbSize = model:GetBoundingBox()
	local focus, dist = bbCF.Position, math.max(bbSize.Magnitude * 1.05, 6)
	local yaw, pitch = math.pi, -0.15
	local function updCam() cam.CFrame = CFrame.new(focus) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, 0, dist) end
	updCam()

	local ctl = Instance.new("Frame")
	ctl.Position = UDim2.new(0, 0, 1, -ctlH)
	ctl.Size = UDim2.new(1, 0, 0, ctlH)
	ctl.BackgroundTransparency = 1
	ctl.Parent = c

	local sliders = {}
	local chipBtns = {}
	local tinted
	local frameLbl, timeBox, smoothBtn, modeRot, modeMove, selLbl
	local function curPose() return F[S.ci].pose end
	local function syncSliders()
		local p = S.sel and curPose()[S.sel]
		for i = 1, 3 do
			local sl = sliders[i]
			if S.mode == "rot" then sl.min, sl.max = -180, 180 else sl.min, sl.max = -3, 3 end
			sl.lbl.Text = (S.mode == "rot" and "Rot " or "Move ") .. ({ "X", "Y", "Z" })[i]
			sl.set(p and (S.mode == "rot" and p[i] or p[3 + i]) or 0, true)
		end
	end
	local function refreshPose() fk(poseTfs(curPose())) end
	local function showFrame()
		frameLbl.Text = string.format("Frame %d/%d", S.ci, #F)
		timeBox.Text = S.ci == 1 and "0" or tostring(F[S.ci].dt)
		smoothBtn.Text = "Smooth: " .. (F[S.ci].smooth and "ON" or "OFF")
		refreshPose()
		syncSliders()
	end
	local function select(k)
		if tinted then pcall(function() tinted.part.Color = tinted.color end) tinted = nil end
		S.sel = k
		if k then
			local part = joints[k].Part1
			tinted = { part = part, color = part.Color }
			part.Color = Color3.fromRGB(70, 150, 255)
			selLbl.Text = "Selected: " .. part.Name
		else
			selLbl.Text = "Tap a body part (or pick it below)"
		end
		for kk, b in pairs(chipBtns) do K.paint(b, kk == k and C.sel or C.btn) end
		syncSliders()
	end

	local drag
	local function pick(pt)
		local ray = cam:ViewportPointToRay(pt.X - vp.AbsolutePosition.X, pt.Y - vp.AbsolutePosition.Y)
		local best, bestT
		for part, k in pairs(partJoint) do
			if part.Parent then
				local cf = part.CFrame
				local o, d, h = cf:PointToObjectSpace(ray.Origin), cf:VectorToObjectSpace(ray.Direction), part.Size / 2
				local tmin, tmax, ok = -math.huge, math.huge, true
				for _, ax in ipairs({ "X", "Y", "Z" }) do
					local oo, dd, hh = o[ax], d[ax], h[ax]
					if math.abs(dd) < 1e-6 then
						if math.abs(oo) > hh then ok = false break end
					else
						local t1, t2 = (-hh - oo) / dd, (hh - oo) / dd
						if t1 > t2 then t1, t2 = t2, t1 end
						tmin, tmax = math.max(tmin, t1), math.min(tmax, t2)
						if tmin > tmax then ok = false break end
					end
				end
				if ok and tmax > 0 and (not bestT or tmin < bestT) then best, bestT = k, tmin end
			end
		end
		if best then select(best) end
	end
	vp.InputBegan:Connect(function(input)
		if K.isPress(input) then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			drag = { last = p, moved = 0 }
		end
	end)
	table.insert(S.conns, UserInputService.InputChanged:Connect(function(input)
		if drag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			local d = p - drag.last
			drag.last = p
			drag.moved += d.Magnitude
			if drag.moved > 8 then
				yaw -= d.X * 0.01
				pitch = math.clamp(pitch - d.Y * 0.01, -1.3, 1.3)
				updCam()
			end
		end
	end))
	table.insert(S.conns, UserInputService.InputEnded:Connect(function(input)
		if drag and K.isPress(input) then
			if drag.moved <= 8 then pick(drag.last) end
			drag = nil
		end
	end))
	local zin = K.newButton(c, "+", C.btn)
	zin.Position, zin.Size, zin.ZIndex = UDim2.new(1, -64, 0, 12), UDim2.new(0, 24, 0, 24), 5
	zin.MouseButton1Click:Connect(function() dist = math.max(dist * 0.85, 2) updCam() end)
	local zout = K.newButton(c, "-", C.btn)
	zout.Position, zout.Size, zout.ZIndex = UDim2.new(1, -36, 0, 12), UDim2.new(0, 24, 0, 24), 5
	zout.MouseButton1Click:Connect(function() dist = math.min(dist * 1.15, 60) updCam() end)

	local bar1 = X.mkBar(ctl, 0, 30)
	X.mkTool(bar1, "< Prev", 56, C.btn, function() S.ci = math.max(S.ci - 1, 1) showFrame() end)
	frameLbl = X.mkLabel(bar1, "Frame 1/1", 72)
	X.mkTool(bar1, "Next >", 56, C.btn, function() S.ci = math.min(S.ci + 1, #F) showFrame() end)
	X.mkTool(bar1, "+ Frame", 66, C.green, function()
		local po = {}
		for k, v in ipairs(curPose()) do po[k] = { v[1], v[2], v[3], v[4], v[5], v[6] } end
		table.insert(F, S.ci + 1, { dt = S.defDt, smooth = F[S.ci].smooth, pose = po })
		S.ci += 1
		showFrame()
	end)
	X.mkTool(bar1, "Delete", 56, C.danger, function()
		if #F <= 1 then return end
		table.remove(F, S.ci)
		S.ci = math.min(S.ci, #F)
		showFrame()
	end)
	local bar2 = X.mkBar(ctl, 32, 30)
	X.mkLabel(bar2, "Time s", 44)
	timeBox = X.mkBox(bar2, 46, "0", "")
	timeBox.FocusLost:Connect(function()
		local n = tonumber(timeBox.Text)
		if S.ci > 1 and n then
			F[S.ci].dt = math.max(n, 0.02)
			S.defDt = F[S.ci].dt
		end
		timeBox.Text = S.ci == 1 and "0" or tostring(F[S.ci].dt)
	end)
	smoothBtn = X.mkTool(bar2, "Smooth: ON", 92, C.btn, function()
		F[S.ci].smooth = not F[S.ci].smooth
		showFrame()
	end)
	X.mkTool(bar2, "Smooth all", 80, C.btn, function(b)
		for _, f in ipairs(F) do f.smooth = true end
		showFrame()
		K.flash(b, "Done")
	end)
	X.mkTool(bar2, "Loop: off", 70, C.btn, function(b)
		S.looped = not S.looped
		b.Text = "Loop: " .. (S.looped and "on" or "off")
	end)
	local playBtn
	local function stopPlay()
		if S.playConn then S.playConn:Disconnect() S.playConn = nil end
		if playBtn then playBtn.Text = "Play" end
		showFrame()
	end
	playBtn = X.mkTool(bar2, "Play", 50, C.green, function()
		if S.playConn then return stopPlay() end
		local tracks, length = build()
		local t0 = os.clock()
		playBtn.Text = "Stop"
		S.playConn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0
			if t > length then
				if S.looped then t = t % length else return stopPlay() end
			end
			local tfs = {}
			for k = 1, #joints do tfs[k] = K.aeEval(tracks[k], t) end
			fk(tfs)
		end)
	end)

	local bar3 = X.mkBar(ctl, 64, 30)
	for k, m in ipairs(joints) do
		chipBtns[k] = X.mkTool(bar3, m.Part1.Name, math.max(56, #m.Part1.Name * 8 + 14), C.btn, function() select(k) end)
	end
	local bar4 = X.mkBar(ctl, 96, 30)
	modeRot = X.mkTool(bar4, "Rotate", 62, C.sel, function()
		S.mode = "rot"
		K.paint(modeRot, C.sel) K.paint(modeMove, C.btn)
		syncSliders()
	end)
	modeMove = X.mkTool(bar4, "Move", 56, C.btn, function()
		S.mode = "move"
		K.paint(modeRot, C.btn) K.paint(modeMove, C.sel)
		syncSliders()
	end)
	X.mkTool(bar4, "Reset part", 78, C.btn, function()
		if S.sel then curPose()[S.sel] = { 0, 0, 0, 0, 0, 0 } showFrame() end
	end)
	X.mkTool(bar4, "Reset frame", 84, C.btn, function()
		F[S.ci].pose = newPose()
		showFrame()
	end)
	selLbl = Instance.new("TextLabel")
	selLbl.Position, selLbl.Size = UDim2.new(0, 10, 0, 128), UDim2.new(1, -20, 0, 16)
	selLbl.BackgroundTransparency = 1
	selLbl.Font, selLbl.TextSize, selLbl.TextColor3 = Th.font, 13, C.sub
	selLbl.TextXAlignment = Enum.TextXAlignment.Left
	selLbl.Text = "Tap a body part (or pick it below)"
	selLbl.Parent = ctl

	local function mkSlider(i, y)
		local sl = { min = -180, max = 180, value = 0 }
		local row = Instance.new("Frame")
		row.Position, row.Size, row.BackgroundTransparency = UDim2.new(0, 6, 0, y), UDim2.new(1, -12, 0, 22), 1
		row.Parent = ctl
		sl.lbl = Instance.new("TextLabel")
		sl.lbl.Size, sl.lbl.BackgroundTransparency = UDim2.new(0, 52, 1, 0), 1
		sl.lbl.Font, sl.lbl.TextSize, sl.lbl.TextColor3 = Th.font, 14, C.text
		sl.lbl.TextXAlignment = Enum.TextXAlignment.Left
		sl.lbl.Parent = row
		local track = Instance.new("Frame")
		track.Position, track.Size = UDim2.new(0, 56, 0.5, -3), UDim2.new(1, -122, 0, 6)
		track.BackgroundColor3, track.BorderSizePixel = C.btn, 0
		track.Parent = row
		local knob = Instance.new("Frame")
		knob.AnchorPoint, knob.Size = Vector2.new(0.5, 0.5), UDim2.new(0, 12, 0, 18)
		knob.BackgroundColor3, knob.BorderSizePixel = C.sel, 0
		knob.Position = UDim2.new(0.5, 0, 0.5, 0)
		knob.Parent = track
		local hit = Instance.new("TextButton")
		hit.Text, hit.AutoButtonColor, hit.BackgroundTransparency = "", false, 1
		hit.Position, hit.Size = UDim2.new(0, 50, 0, 0), UDim2.new(1, -116, 1, 0)
		hit.Parent = row
		local box = Instance.new("TextBox")
		box.Position, box.Size = UDim2.new(1, -56, 0, 1), UDim2.new(0, 56, 0, 20)
		box.BackgroundColor3, box.BorderSizePixel = C.code, 0
		box.Font, box.TextSize, box.TextColor3 = Th.font, 14, C.text
		box.ClearTextOnFocus = false
		box.Parent = row
		function sl.set(v, silent)
			v = math.clamp(v, sl.min, sl.max)
			sl.value = v
			knob.Position = UDim2.new((v - sl.min) / (sl.max - sl.min), 0, 0.5, 0)
			box.Text = string.format("%.1f", v)
			if not silent and S.sel then
				local p = curPose()[S.sel]
				p[S.mode == "rot" and i or 3 + i] = v
				refreshPose()
			end
		end
		local dragging = false
		local function fromInput(input)
			local a = math.clamp((input.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
			sl.set(sl.min + a * (sl.max - sl.min))
		end
		hit.InputBegan:Connect(function(input)
			if K.isPress(input) then dragging = true fromInput(input) end
		end)
		table.insert(S.conns, UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then fromInput(input) end
		end))
		table.insert(S.conns, UserInputService.InputEnded:Connect(function(input)
			if K.isPress(input) then dragging = false end
		end))
		box.FocusLost:Connect(function()
			local n = tonumber(box.Text)
			if n then sl.set(n) else sl.set(sl.value, true) end
		end)
		sliders[i] = sl
	end
	mkSlider(1, 148) mkSlider(2, 172) mkSlider(3, 196)

	local function commit()
		local tracks, length = build()
		local js, ms = {}, {}
		for k, m in ipairs(joints) do
			js[#js + 1] = { name = m.Name, part0 = m.Part0.Name, part1 = m.Part1.Name, frames = tracks[k] }
			ms[#ms + 1] = { name = m.Part1.Name, parent = m.Part0.Name, samples = tracks[k] }
		end
		if not S.id then
			X.newAnimCount = (X.newAnimCount or 0) + 1
			S.id = "custom_" .. os.time() .. "_" .. X.newAnimCount
		end
		local id = S.id
		details[id] = {
			rig = rigName, length = length, looped = S.looped, joints = js, allMotors = ms,
			priorityValue = Enum.AnimationPriority.Action.Value, cache = {}, rawFrames = #tracks[1], source = "custom",
		}
		animInfo[id] = { priority = "Action", looped = S.looped, speed = 1 }
		animLabel[id] = S.name
		X.lens[id] = length
		X.aeData[id] = nil
		X.aeOpen(id)
	end
	local openBtn = K.newButton(ctl, "Open in Anim Editor (edit more / preview / save)", C.green)
	openBtn.Position, openBtn.Size = UDim2.new(0, 6, 0, 224), UDim2.new(1, -12, 0, 28)
	openBtn.MouseButton1Click:Connect(function()
		stopPlay()
		local ok, e = pcall(commit)
		if not ok then out("Could not open the Anim Editor: " .. tostring(e)) end
	end)
	showFrame()
	select(nil)
end

do
	local Lg = (getgenv and getgenv() or _G).__RPP_Logger
	if Lg then
		local function lastId()
			local P = X.pv
			return (X.ed and X.ed.id) or (X.ae and X.ae.id) or (P and P.id) or (X.lastAnim and X.lastAnim.id)
		end
		Lg.openTab = function(name)
			pcall(function() mainWin.setMinimized(false) end)
			setTab(name)
		end
		Lg.openSaved = function() Lg.openTab("Saved") end
		Lg.openDesign = function() Lg.openTab("Design") end
		Lg.openVfx = function() if X.vfxEditorOpen then X.vfxEditorOpen() end end
		Lg.createAnim = function() X.prompt("Name your new animation", "My animation", function(name) X.animCreator(name) end) end
		Lg.openSfx = function() X.sfxOpen() end
		Lg.editSfx = function(list) pcall(function() mainWin.setMinimized(false) end) X.sfxOpen(list and list[1]) end
		Lg.editObjects = function(list) pcall(function() mainWin.setMinimized(false) end) X.vfxEditorOpen(list) end
		Lg.editAnimId = function(id) pcall(function() mainWin.setMinimized(false) end) X.aeOpen(id) end
		Lg.openLib = function() if X.libOpen then X.libOpen() end end
		Lg.openFx = function()
			local id = lastId()
			if id then X.edOpen(id) else out("Play an animation first (or pick one in the Animations tab), then open the FX Editor.") end
		end
		Lg.openAnim = function()
			local id = lastId()
			if id then X.aeOpen(id) else out("Play an animation first (or pick one in the Animations tab), then open the Anim Editor.") end
		end
		task.defer(function()
			local R = getgenv and getgenv().__RPP
			if R and R.ApplyTheme then pcall(R.ApplyTheme, Th.cur) end
		end)
	end
end

do
	local page = newPage("Settings")
	local sf = newList(page, UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0))
	local order = 0

	local function section(title)
		order += 1
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -6, 0, 30)
		l.BackgroundColor3 = C.title
		l.BorderSizePixel = 0
		l.LayoutOrder = order
		l.Text = title
		l.TextColor3 = C.text
		l.Font = Th.bold
		l.TextSize = 16
		l.TextXAlignment = Enum.TextXAlignment.Left
		local p = Instance.new("UIPadding")
		p.PaddingLeft = UDim.new(0, 8)
		p.Parent = l
		l.Parent = sf
	end

	local function row(label, desc, btnWidth)
		order += 1
		local r = Instance.new("Frame")
		r.Size = UDim2.new(1, -6, 0, 58)
		r.BackgroundColor3 = order % 2 == 0 and C.row1 or C.row2
		r.BorderSizePixel = 0
		r.LayoutOrder = order
		r.Parent = sf

		local t = Instance.new("TextLabel")
		t.Position = UDim2.new(0, 8, 0, 4)
		t.Size = UDim2.new(1, -(btnWidth + 20), 0, 22)
		t.BackgroundTransparency = 1
		t.Text = label
		t.TextColor3 = C.text
		t.Font = Th.bold
		t.TextSize = 16
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.Parent = r

		local d = Instance.new("TextLabel")
		d.Position = UDim2.new(0, 8, 0, 26)
		d.Size = UDim2.new(1, -(btnWidth + 20), 0, 30)
		d.BackgroundTransparency = 1
		d.Text = desc
		d.TextColor3 = C.sub
		d.Font = Th.font
		d.TextSize = 14
		d.TextXAlignment = Enum.TextXAlignment.Left
		d.TextWrapped = true
		d.TextYAlignment = Enum.TextYAlignment.Top
		d.Parent = r

		local b = K.newButton(r, "", C.btn)
		b.Size = UDim2.new(0, btnWidth, 0, 32)
		b.Position = UDim2.new(1, -(btnWidth + 8), 0, 13)
		return b, d
	end

	local function toggleRow(label, desc, get, set)
		local b = row(label, desc, 84)
		local function sync()
			b.Text = get() and "On" or "Off"
			K.paint(b, get() and C.sel or C.btn)
		end
		b.MouseButton1Click:Connect(function()
			set(not get())
			K.syncUI()
		end)
		syncFns[#syncFns + 1] = sync
		sync()
	end

	section("Appearance")
	do
		order += 1
		local holder = Instance.new("Frame")
		holder.Size = UDim2.new(1, -6, 0, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		holder.BackgroundColor3 = C.row2
		holder.BorderSizePixel = 0
		holder.LayoutOrder = order
		holder.Parent = sf
		local holderLayout = Instance.new("UIListLayout")
		holderLayout.Padding = UDim.new(0, 4)
		holderLayout.SortOrder = Enum.SortOrder.LayoutOrder
		holderLayout.Parent = holder
		local holderPad = Instance.new("UIPadding")
		holderPad.PaddingLeft = UDim.new(0, 8)
		holderPad.PaddingRight = UDim.new(0, 8)
		holderPad.PaddingTop = UDim.new(0, 6)
		holderPad.PaddingBottom = UDim.new(0, 8)
		holderPad.Parent = holder

		local cap = Instance.new("TextLabel")
		cap.Size = UDim2.new(1, 0, 0, 0)
		cap.AutomaticSize = Enum.AutomaticSize.Y
		cap.BackgroundTransparency = 1
		cap.LayoutOrder = 1
		cap.Text = "Colors and themes for every window are in the InstanceX menu (top center button) > Settings."
		cap.TextColor3 = C.sub
		cap.Font = Th.font
		cap.TextSize = 14
		cap.TextWrapped = true
		cap.TextXAlignment = Enum.TextXAlignment.Left
		cap.TextYAlignment = Enum.TextYAlignment.Top
		cap.Parent = holder

		do
			local RP = getgenv and getgenv().__RPP
			if RP then
				RP.RecGui = gui
				RP.RecApply = function(p)
					local base = Th.cur
					local wc = RP.WindowCorner
					local nt = { name = "Custom", font = base.font, bold = base.bold, corner = wc or base.corner, wcorner = wc or base.wcorner, c = {} }
					for role, col in pairs(C) do nt.c[role] = col end
					for role, col in pairs(p) do nt.c[role] = col end
					Th.byName.Custom = nt
					Th.apply("Custom")
					for _, o in ipairs(gui:GetDescendants()) do
						if o.Name == "Hl" and o:IsA("Frame") then o.BackgroundColor3 = nt.c.sel:Lerp(Color3.new(1, 1, 1), 0.25) end
					end
					pcall(function()
						setTab(currentTab)
						refreshAll()
						K.syncUI()
					end)
				end
			end
		end

		local cap2 = Instance.new("TextLabel")
		cap2.Size = UDim2.new(1, 0, 0, 0)
		cap2.AutomaticSize = Enum.AutomaticSize.Y
		cap2.BackgroundTransparency = 1
		cap2.LayoutOrder = 3
		cap2.Text = "GUI size - the windows and the letters. Big is the default. Pick Small or Tiny if the logger covers too much of the game. Applies instantly and is saved."
		cap2.TextColor3 = C.sub
		cap2.Font = Th.font
		cap2.TextSize = 14
		cap2.TextWrapped = true
		cap2.TextXAlignment = Enum.TextXAlignment.Left
		cap2.TextYAlignment = Enum.TextYAlignment.Top
		cap2.Parent = holder

		local grid2 = Instance.new("Frame")
		grid2.Size = UDim2.new(1, 0, 0, 0)
		grid2.AutomaticSize = Enum.AutomaticSize.Y
		grid2.BackgroundTransparency = 1
		grid2.LayoutOrder = 4
		grid2.Parent = holder
		local gl2 = Instance.new("UIGridLayout")
		gl2.CellSize = UDim2.new(1 / 3, -4, 0, 34)
		gl2.CellPadding = UDim2.new(0, 6, 0, 6)
		gl2.SortOrder = Enum.SortOrder.LayoutOrder
		gl2.Parent = grid2
		local sizeBtns = {}
		for i, it in ipairs({ { "big", "Big" }, { "small", "Small" }, { "tiny", "Tiny" } }) do
			local b = K.newButton(grid2, it[2], C.btn)
			b.LayoutOrder = i
			sizeBtns[it[1]] = b
			b.MouseButton1Click:Connect(function()
				X.setGuiSize(it[1])
				K.syncUI()
			end)
		end
		syncFns[#syncFns + 1] = function()
			for id, b in pairs(sizeBtns) do
				K.paint(b, id == X.guiSize and C.sel or C.btn)
			end
		end
	end

	section("What gets logged")
	toggleRow("Only my character", "ON: only you. OFF: every player and NPC around you is logged too.",
		function() return ownOnly end, function(v) ownOnly = v end)
	toggleRow("Log each move once", "ON: a move shows up one time. OFF: it is listed again every time it plays.",
		function() return uniqueOnly end, function(v) uniqueOnly = v end)
	toggleRow("Log move variants", "OFF (default): only the move you actually did. ON: also its variants (Slash2, SlashAlt, tracks played with no weight).",
		function() return X.variants end, function(v)
			X.variants = v
			table.clear(fxWindows.related)
		end)
	toggleRow("Only this move's own effects", "ON (default): effects and sounds must come from your character, near you. The hit on the other player is left out. OFF: anything within 60 studs counts.",
		function() return X.strict end, function(v) X.strict = v end)
	toggleRow("Log EVERYTHING during a move", "ON (default): every effect and sound that plays while an animation runs is attached to it, wherever it is (hits on enemies, projectiles, far away effects, sounds played by the game). OFF: only the move's own effects (see the option above).",
		function() return X.fxAll end, function(v) X.fxAll = v end)
	toggleRow("Log cutscenes", "ON (default): animations on other rigs are logged when they are a cutscene (named cutscene / cinematic / intro / outro..., or the game took over your camera). OFF: only your own character.",
		function() return X.cutscenes end, function(v) X.cutscenes = v end)
	toggleRow("Log movement", "ON (default): records how you moved (dash, rise...) while a move plays, so it can be replayed. OFF: no movement is logged and the \"Logged movement\" lines stop. Moves you already logged are kept.",
		function() return X.logMove end, function(v) X.logMove = v end)
	toggleRow("Auto-combine animations", "ON: when one of your animations starts right after another one ends (a move split into parts), they are joined into one animation (cut-off parts are trimmed) and listed in the Combos tab, not saved. Excluded animations are ignored. The gap, Combine recent and Save are in the Combos tab.",
		function() return X.combo ~= nil and X.combo.on end, function(v) if X.combo then X.combo.on = v end end)
	toggleRow("Pause logging", "ON: nothing new is added to the lists (same as the Pause button).",
		function() return paused end, function(v) paused = v end)
	toggleRow("Compact mode", "ON: one line per entry, only the main buttons.",
		function() return X.compact end, function(v) X.setCompact(v) end)

	section("Player filter")
	do
		local b = row("Player filter", "Only log this player (name or display name, part of it is fine). Empty = use \"Own character only\".", 170)
		local tb = Instance.new("TextBox")
		tb.Size = b.Size
		tb.Position = b.Position
		tb.BackgroundColor3 = C.code
		tb.BorderSizePixel = 0
		tb.PlaceholderText = "everyone"
		tb.PlaceholderColor3 = C.sub
		tb.Text = X.filter
		tb.TextColor3 = C.text
		tb.Font = Th.font
		tb.TextSize = 16
		tb.ClearTextOnFocus = false
		tb.Parent = b.Parent
		b:Destroy()
		tb.FocusLost:Connect(function()
			local t = tb.Text:gsub("^%s+", "")
			t = t:gsub("%s+$", "")
			X.filter = t
			K.syncUI()
		end)
		syncFns[#syncFns + 1] = function()
			if not tb:IsFocused() then tb.Text = X.filter end
		end

		order += 1
		local holder = Instance.new("Frame")
		holder.Size = UDim2.new(1, -6, 0, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		holder.BackgroundColor3 = C.row2
		holder.BorderSizePixel = 0
		holder.LayoutOrder = order
		holder.Parent = sf
		local hp = Instance.new("UIPadding")
		hp.PaddingLeft = UDim.new(0, 8)
		hp.PaddingRight = UDim.new(0, 8)
		hp.PaddingTop = UDim.new(0, 8)
		hp.PaddingBottom = UDim.new(0, 8)
		hp.Parent = holder
		local grid = Instance.new("Frame")
		grid.Size = UDim2.new(1, 0, 0, 0)
		grid.AutomaticSize = Enum.AutomaticSize.Y
		grid.BackgroundTransparency = 1
		grid.Parent = holder
		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.new(0.5, -3, 0, 30)
		gl.CellPadding = UDim2.new(0, 6, 0, 6)
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.Parent = grid

		local pbtns = {}
		local function rebuild()
			for _, c in ipairs(grid:GetChildren()) do
				if c:IsA("GuiButton") then c:Destroy() end
			end
			table.clear(pbtns)
			local list = { { label = "Everyone", name = "" } }
			for _, p in ipairs(Players:GetPlayers()) do
				list[#list + 1] = {
					label = p.DisplayName == p.Name and p.Name or (p.DisplayName .. " (@" .. p.Name .. ")"),
					name = p.Name,
				}
			end
			for i, it in ipairs(list) do
				if i > 41 then break end
				local pb = K.newButton(grid, it.label, C.btn)
				pb.LayoutOrder = i
				pb.TextTruncate = Enum.TextTruncate.AtEnd
				pb.MouseButton1Click:Connect(function()
					X.filter = it.name
					K.syncUI()
				end)
				pbtns[#pbtns + 1] = { pb, it.name }
			end
			K.syncUI()
		end
		syncFns[#syncFns + 1] = function()
			for _, it in ipairs(pbtns) do
				if it[1].Parent then K.paint(it[1], X.filter:lower() == it[2]:lower() and C.sel or C.btn) end
			end
		end
		table.insert(Run.conns, Players.PlayerAdded:Connect(function() task.defer(rebuild) end))
		table.insert(Run.conns, Players.PlayerRemoving:Connect(function() task.defer(rebuild) end))
		rebuild()
	end

	section("Effects and sounds")
	toggleRow("Catch Emit() / Play() calls + ground deformation", "ON: also catches particles and sounds the game fires by code, and real terrain deformation (shockwave craters, trenches). Needs an executor with hookmetamethod and the object logging option below. Takes effect next time you run the script. Also needed for Block to stop them.",
		function() return X.deep end, function(v) X.deep = v end)
	toggleRow("Include hidden emitters", "ON: also adds particle emitters on your character that wait for the animation to fire them (they have an EmitCount attribute).",
		function() return X.thorough end, function(v) X.thorough = v end)
	toggleRow("Guess related effects", "ON: Full-FX-CUTSCENE also adds effects and sounds found in the same tool / folder as the animation or named like it. It is a guess, so it can add too much. Variants are left out unless \"Log move variants\" is ON.",
		function() return X.guess end, function(v) X.guess = v end)
	toggleRow("Log spawned objects + cutscene camera", "ON: records swords, dummies and parts that appear while a move plays, and cutscene camera moves. They appear in the FX Editor and in Full-FX-CUTSCENE.",
		function() return X.objOn end, function(v) X.objOn = v end)
	toggleRow("Log 2D cutscenes / GUI", "ON: records full-screen images, flashes, black bars, titles and other GUI that pops up during a move or cutscene (needs the option above). They are replayed by Full-FX-CUTSCENE.",
		function() return X.gui2d end, function(v) X.gui2d = v end)
	do
		local b, d = row("Look-back time", "How many seconds of effects before a move is detected still count as part of that move.", 100)
		b.MouseButton1Click:Connect(function()
			local opts = { 1, 2, 3, 5, 8, 10 }
			local i = table.find(opts, X.pre) or 0
			X.pre = opts[i % #opts + 1]
			K.syncUI()
		end)
		syncFns[#syncFns + 1] = function() b.Text = X.pre .. " s" end
	end

	section("Lag protection")
	toggleRow("Auto-protect", "ON: if the logger makes the game lag, it switches off the busiest part and tells you. OFF: it never switches anything off.",
		function() return X.guardOn end, function(v) X.guardOn = v end)
	for _, k in ipairs(X.GUARD_ORDER) do
		toggleRow(X.GUARD[k], "On = logging this. If Auto-protect turned it off, switch it back on here (or tap the red bar at the top).",
			function() return not X.off[k] end,
			function(v)
				if v then
					X.guardBack(k)
				else
					X.off[k], X.offWhy[k] = true, "turned off by you"
					X.guardBanner()
				end
			end)
	end

	section("Window")
	do
		local presets = { { "Small", 360, 300 }, { "Medium", 440, 380 }, { "Large", 720, 760 }, { "Fit screen" } }
		local b = row("Window size", "Drag the grip in the bottom-right corner to resize freely, or cycle through presets.", 130)
		syncFns[#syncFns + 1] = function() b.Text = presets[X.sizeIdx][1] end
		b.MouseButton1Click:Connect(function()
			X.sizeIdx = X.sizeIdx % #presets + 1
			local p = presets[X.sizeIdx]
			local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(900, 600)
			local w = p[2] or (vp.X - 20)
			local h = p[3] or (vp.Y - 20)
			w, h = math.min(w, vp.X - 10), math.min(h, vp.Y - 10)
			if not mainWin.hosted then
				mainWin.frame.Size = UDim2.fromOffset(w, h)
				mainWin.frame.Position = UDim2.fromOffset(math.max((vp.X - w) / 2, 0), math.max((vp.Y - h) / 2, 0))
			end
			K.syncUI()
		end)
	end

	section("Animation frames")
	toggleRow("Prepare frames automatically", "ON: builds the frame-by-frame data of every new move in the background, so Copy is instant.",
		function() return detailedMode end, function(v) detailedMode = v end)
	do
		local b, d = row("Script size / quality", QUALITY_INFO[QUALITY], 100)
		b.MouseButton1Click:Connect(cycleQuality)
		syncFns[#syncFns + 1] = function()
			b.Text = QUALITY
			d.Text = QUALITY_INFO[QUALITY] .. " - changes the next script you copy / view"
		end
	end

	section("Export")
	do
		local b = row("Download log", "Save the whole log + generated scripts to a .txt in your workspace folder.", 100)
		b.Text = "Download"
		b.MouseButton1Click:Connect(function()
			local lines = { "ANIM / VFX / SFX LOG - " .. os.date("%Y-%m-%d %H:%M:%S"), "" }
			for _, kind in ipairs({ "Anim", "VFX", "SFX", "OBJ" }) do
				table.insert(lines, "=== " .. kind:upper() .. " ===")
				for i, e in ipairs(exportLog[kind]) do
					table.insert(lines, string.format("[%d] %s\n%s\n", i, e.title, e.detail))
				end
				table.insert(lines, "")
			end
			local text = table.concat(lines, "\n")
			local name = "AnimVFX_Log_" .. os.date("%Y%m%d_%H%M%S") .. ".txt"
			if writefile then
				local ok, err = pcall(writefile, name, text)
				out(ok and ("Saved " .. name .. " (in your executor's workspace folder)") or ("Save failed: " .. tostring(err)))
				K.flash(b, ok and "Saved!" or "Fail")
			else
				toClip(text, "the log")
				K.flash(b, "Copied!")
			end
		end)
	end

	section("Reset")
	do
		local b = row("Reset Filters tab", "Brings back everything you excluded or blocked (animations, VFX and SFX).", 100)
		b.Text = "Reset"
		b.MouseButton1Click:Connect(function()
			table.clear(excluded)
			table.clear(excludedVFX)
			table.clear(excludedSFX)
			table.clear(blocked)
			table.clear(blockedLogged)
			table.clear(X.blockV)
			table.clear(X.blockS)
			task.spawn(function() pcall(X.blockApply) end)
			refreshAll()
			K.flash(b, "Done!")
		end)
	end
	do
		local b = row("Reset window", "Put this window back in the middle of the screen at its default size.", 100)
		b.Text = "Reset"
		b.MouseButton1Click:Connect(function()
			if not mainWin.hosted then
				mainWin.frame.Size = UDim2.fromOffset(440, 380)
				mainWin.frame.Position = UDim2.new(0.5, -220, 0.5, -190)
			end
			K.flash(b, "Done!")
		end)
	end
end

syncFns[#syncFns + 1] = function()
	for _, b in ipairs(X.compactButtons) do K.paint(b, X.compact and C.sel or C.btn) end
end

syncFns[#syncFns + 1] = function()
	for _, b in ipairs(pauseButtons) do
		b.Text = paused and "Resume" or "Pause"
		K.paint(b, paused and C.sel or C.btn)
	end
end

local function rebuildFilters()
	local sf = lists.Filters
	for _, c in ipairs(sf:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end

	local order = 0
	local function header(text)
		order += 1
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -6, 0, 28)
		l.BackgroundColor3 = C.title
		l.BorderSizePixel = 0
		l.LayoutOrder = order
		l.Text = text
		l.TextColor3 = C.text
		l.Font = Th.bold
		l.TextSize = 16
		l.TextXAlignment = Enum.TextXAlignment.Left
		local p = Instance.new("UIPadding")
		p.PaddingLeft = UDim.new(0, 8)
		p.Parent = l
		l.Parent = sf
	end

	local function addRow(kindColor, title, subtitle, btnText, onClick)
		order += 1
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -6, 0, 52)
		row.BackgroundColor3 = order % 2 == 0 and C.row1 or C.row2
		row.BorderSizePixel = 0
		row.LayoutOrder = order
		row.Parent = sf

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -92, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.RichText = true
		lbl.TextWrapped = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextYAlignment = Enum.TextYAlignment.Top
		lbl.Font = Th.font
		lbl.TextSize = 16
		lbl.TextColor3 = C.text
		lbl.Text = string.format(
			'<font color="%s"><b>%s</b></font>\n<font color="%s">%s</font>',
			K.hex(kindColor), K.esc(title ~= "" and title or "(unnamed)"), K.hex(C.sub), K.esc(subtitle)
		)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingTop = UDim.new(0, 3)
		pad.Parent = lbl
		lbl.Parent = row

		local b = K.newButton(row, btnText, C.btn)
		b.Size = UDim2.new(0, 82, 0, 32)
		b.Position = UDim2.new(1, -88, 0, 10)
		b.MouseButton1Click:Connect(onClick)
	end

	local total = K.countKeys(excluded) + K.countKeys(excludedVFX) + K.countKeys(excludedSFX) + K.countKeys(blocked)
		+ K.countKeys(X.blockV) + K.countKeys(X.blockS)
	if total == 0 then
		header("Nothing excluded or blocked")
		return
	end

	order += 1
	local resetAll = K.newButton(sf, "Reset all (unexclude + unblock everything)", C.danger)
	resetAll.Size = UDim2.new(1, -6, 0, 32)
	resetAll.LayoutOrder = order
	resetAll.MouseButton1Click:Connect(function()
		table.clear(excluded)
		table.clear(excludedVFX)
		table.clear(excludedSFX)
		table.clear(blocked)
		table.clear(blockedLogged)
		table.clear(X.blockV)
		table.clear(X.blockS)
		task.spawn(function() pcall(X.blockApply) end)
		refreshAll()
	end)

	if K.countKeys(excluded) > 0 then
		header("Excluded animations (" .. K.countKeys(excluded) .. ")")
		for id in pairs(excluded) do
			addRow(C.anim, animLabel[id] or "", id, "Unexcl", function()
				excluded[id] = nil
				refreshAll()
			end)
		end
	end
	if K.countKeys(blocked) > 0 then
		header("Blocked animations (" .. K.countKeys(blocked) .. ")")
		for id in pairs(blocked) do
			addRow(C.anim, animLabel[id] or "", id, "Unblock", function()
				blocked[id] = nil
				blockedLogged[id] = nil
				refreshAll()
			end)
		end
	end
	if K.countKeys(X.blockV) > 0 then
		header("Blocked VFX (" .. K.countKeys(X.blockV) .. ")  -  switched off in-game, left out of every script")
		for key in pairs(X.blockV) do
			addRow(C.vfx, vfxLabel[key] or key, key, "Unblock", function() X.blockToggle("v", key) end)
		end
	end
	if K.countKeys(X.blockS) > 0 then
		header("Blocked SFX (" .. K.countKeys(X.blockS) .. ")  -  stopped in-game, left out of every script")
		for id in pairs(X.blockS) do
			addRow(C.sfx, sfxLabel[id] or "", id, "Unblock", function() X.blockToggle("s", id) end)
		end
	end
	if K.countKeys(excludedVFX) > 0 then
		header("Excluded VFX (" .. K.countKeys(excludedVFX) .. ")")
		for key in pairs(excludedVFX) do
			addRow(C.vfx, vfxLabel[key] or key, key, "Unexcl", function()
				excludedVFX[key] = nil
				refreshAll()
			end)
		end
	end
	if K.countKeys(excludedSFX) > 0 then
		header("Excluded SFX (" .. K.countKeys(excludedSFX) .. ")")
		for id in pairs(excludedSFX) do
			addRow(C.sfx, sfxLabel[id] or "", id, "Unexcl", function()
				excludedSFX[id] = nil
				refreshAll()
			end)
		end
	end
end

refreshAll = function()
	for i = #updaters, 1, -1 do
		if not updaters[i]() then table.remove(updaters, i) end
	end
	local ex = K.countKeys(excluded) + K.countKeys(excludedVFX) + K.countKeys(excludedSFX)
	local bl = K.countKeys(blocked) + K.countKeys(X.blockV) + K.countKeys(X.blockS)
	tabButtons.Filters.Text = (ex + bl) > 0 and string.format("Filters (%d/%d)", ex, bl) or "Filters"
	rebuildFilters()
end

local selectedRow

local function addEntry(kind, key, title, detail, copyText, actions, titleColor, meta)
	if not Run.alive or (paused and kind ~= "Search") then return end
	if uniqueOnly then
		if seenKeys[kind][key] then return end
		seenKeys[kind][key] = true
	end

	counter += 1

	local log = exportLog[kind]
	table.insert(log, { title = title, detail = detail, copy = copyText })
	if #log > MAX_EXPORT then table.remove(log, 1) end

	local base = counter % 2 == 0 and C.row1 or C.row2
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -6, 0, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.BackgroundColor3 = base
	row.BorderSizePixel = 0
	row.LayoutOrder = kind == "Search" and counter or -counter
	rowBase[row] = base
	searchOf[row] = (title .. " " .. detail):lower()
	row.Parent = lists[kind]
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.Padding = UDim.new(0, 4)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = row
	local rowPad = Instance.new("UIPadding")
	rowPad.PaddingBottom = UDim.new(0, 5)
	rowPad.Parent = row

	local label = Instance.new("TextButton")
	label.AutoButtonColor = false
	label.Size = UDim2.new(1, 0, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.RichText = true
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Font = Th.font
	label.TextSize = (kind == "Anim" and meta) and 14 or 16
	if kind == "Anim" and meta then label:SetAttribute("KeepSize", true) end
	label.TextColor3 = C.text
	label.LayoutOrder = 1
	local labelPad = Instance.new("UIPadding")
	labelPad.PaddingLeft = UDim.new(0, 6)
	labelPad.PaddingTop = UDim.new(0, 4)
	labelPad.Parent = label
	label.Parent = row

	label.MouseButton1Click:Connect(function()
		if selectedRow and selectedRow.Parent then selectedRow.BackgroundColor3 = rowBase[selectedRow] end
		selectedRow = row
		row.BackgroundColor3 = C.sel
		if kind == "Anim" and meta and X.animSelect then pcall(X.animSelect, key, actions, meta, title) end
	end)

		local lastExtra, badge
	local lineFrames = {}
	local function render(extra)
		lastExtra = extra
		local tcol = K.hex(titleColor and Th.remap(titleColor) or C.text)
		local ttl = K.esc(title) .. (badge and string.format('  <font color="#8fd3ff">[%s]</font>', K.esc(badge)) or "")
		local text
		if kind == "Anim" and meta and X.animCounts then
			local ns, nv, no, nm, nt = X.animCounts(key)
			text = string.format('<font color="%s"><b>%s</b></font>  <font color="%s">%.2fs</font>', tcol, K.esc(meta.name or title), K.hex(C.sub), tonumber(meta.len) or 0)
			text ..= string.format('\n<font color="%s">%s | %s | by %s</font>', K.hex(C.sub), K.esc(meta.loc or "?"), K.esc(meta.rig or "?"), K.esc(meta.who or title))
			text ..= string.format('\n<font color="#8fd3ff">%d sfx | %d vfx | %d obj | %d model | %d total</font>', ns, nv, no, nm, nt)
			if extra and not X.compact then
				local ex = tostring(extra):match("^[^\n]*") or ""
				if ex ~= "" then text ..= '\n<font color="#8fd3ff">' .. K.esc(ex) .. "</font>" end
			end
		elseif X.compact then
			local first = detail:match("^[^\n]*") or detail
			text = string.format('<font color="%s"><b>%s</b></font>  <font color="%s">%s</font>', tcol, ttl, K.hex(C.sub), K.esc(first))
		else
			text = string.format(
				'<font color="%s"><b>%s</b></font>\n<font color="%s">%s</font>',
								tcol, ttl, K.hex(C.sub), K.esc(detail)
			)
			if extra then
				text ..= string.format('\n<font color="#8fd3ff">%s</font>', K.esc(extra))
			end
		end
		label.TextWrapped = not X.compact
		label.TextTruncate = X.compact and Enum.TextTruncate.AtEnd or Enum.TextTruncate.None
		label.Text = text
		for ln, f in pairs(lineFrames) do f.Visible = (not X.compact) or ln == 1 end
	end
	render()
	table.insert(Th.rerender, function()
		if not label.Parent then return false end
		render(lastExtra)
		return true
	end)

	local btnHost = Instance.new("Frame")
	btnHost.Size = UDim2.new(1, -8, 0, 0)
	btnHost.AutomaticSize = Enum.AutomaticSize.Y
	btnHost.BackgroundTransparency = 1
	btnHost.LayoutOrder = 2
	btnHost.Parent = row
	local hostLayout = Instance.new("UIListLayout")
	hostLayout.Padding = UDim.new(0, 4)
	hostLayout.SortOrder = Enum.SortOrder.LayoutOrder
	hostLayout.Parent = btnHost
	local hostPad = Instance.new("UIPadding")
	hostPad.PaddingLeft = UDim.new(0, 6)
	hostPad.Parent = btnHost

	local groups, lineNos = {}, {}
	for _, a in ipairs(actions) do
		local ln = a.line or 1
		if not groups[ln] then
			groups[ln] = {}
			lineNos[#lineNos + 1] = ln
		end
		table.insert(groups[ln], a)
	end
	table.sort(lineNos)
	if kind == "Anim" and meta then lineNos = {} end

	for _, ln in ipairs(lineNos) do
		local list = groups[ln]
		local total = 0
		for _, a in ipairs(list) do total += (a.w or 1) end
		local gaps = 4 * (#list - 1)

		local lineFrame = Instance.new("Frame")
		lineFrame.Size = UDim2.new(1, 0, 0, 30)
		lineFrame.BackgroundTransparency = 1
		lineFrame.LayoutOrder = ln
		lineFrames[ln] = lineFrame
		lineFrame.Parent = btnHost
		local lineLayout = Instance.new("UIListLayout")
		lineLayout.FillDirection = Enum.FillDirection.Horizontal
		lineLayout.SortOrder = Enum.SortOrder.LayoutOrder
		lineLayout.Padding = UDim.new(0, 4)
		lineLayout.Parent = lineFrame

		for i, a in ipairs(list) do
			local frac = (a.w or 1) / total
			local b = K.newButton(lineFrame, a.text or "", a.color or C.btn)
			b.LayoutOrder = i
			b.Size = UDim2.new(frac, -gaps * frac, 1, 0)
			b.TextScaled = true
			local limit = Instance.new("UITextSizeConstraint")
			limit.MaxTextSize = 16
			limit.MinTextSize = 10
			limit.Parent = b

			if a.state then
				local function upd()
					if not b.Parent then return false end
					local txt, on = a.state()
					b.Text = txt
					K.paint(b, on and C.danger or Th.remap(a.color or C.btn))
					return true
				end
				upd()
				table.insert(updaters, upd)
			end

			b.MouseButton1Click:Connect(function()
				local ok, err = pcall(a.fn, b)
				if not ok then
					out("Error: " .. tostring(err))
					K.flash(b, "Fail")
				end
			end)
		end
	end

	render(lastExtra)

	local q = queues[kind]
	table.insert(q, row)
	if #q > (kind == "Search" and 8000 or MAX_ENTRIES) then
		table.remove(q, 1):Destroy()
	end
	updateTabText(kind)
	do
		local bx = searchBoxes[kind]
		if bx and bx.Text ~= "" then row.Visible = (searchOf[row] or ""):find(bx.Text:lower(), 1, true) ~= nil end
	end

		return {
		row = row,
		setExtra = function(extra) if label.Parent then render(extra) end end,
		setBadge = function(b) if label.Parent and b ~= badge then badge = b render(lastExtra) end end,
	}
end

local function act(text, fn, color, line, w)
	return { text = text, fn = fn, color = color, line = line, w = w }
end

local function copyAct(text, getText, what, line, w)
	return act(text, function(btn)
		toClip(getText(), what)
		K.flash(btn, "Copied!")
	end, nil, line, w)
end

local function runAct(runFn, line, w)
	return act("Run", function(btn)
		local ok, err = pcall(runFn)
		if not ok then out("Run failed: " .. tostring(err)) end
		K.flash(btn, ok and "Ran!" or "Fail")
	end, C.green, line, w)
end

local function extraFor(id)
	local parts = {}
	if details[id] then
		local ok, s = pcall(K.summaryFor, id)
		if ok then parts[#parts + 1] = s end
	elseif detailErr[id] then
		parts[#parts + 1] = "Frame-by-frame failed: " .. detailErr[id]
	end
	local fx = animFX[id]
	if fx and #fx > 0 then
		local v, s, o = 0, 0, 0
		for _, e in ipairs(fx) do
			if e.kind == "vfx" then v += 1 elseif e.kind == "sfx" then s += 1 elseif e.kind == "obj" or e.kind == "gui" then o += 1 end
		end
		parts[#parts + 1] = string.format("FX seen with this anim: %d VFX, %d SFX%s", v, s, o > 0 and (", " .. o .. " objects") or "")
	end
	return #parts > 0 and table.concat(parts, "\n") or nil
end

X.fxN = X.fxN or {}
local function badgeFor(id)
	local v, s, o = 0, 0, 0
	local fx = animFX[id]
	if fx and #fx > 0 then
		for _, e in ipairs(fx) do
			if e.kind == "vfx" then v += 1 elseif e.kind == "sfx" then s += 1 elseif e.kind == "obj" or e.kind == "gui" then o += 1 end
		end
	elseif X.fxN[id] then
		v, s = X.fxN[id].v, X.fxN[id].s
	else
		return nil
	end
	if o > 0 then return string.format("%d fx: %d vfx, %d sfx, %d obj", v + s + o, v, s, o) end
	return string.format("%d fx: %d vfx, %d sfx", v + s, v, s)
end

local function refreshExtra(id)
	local text = extraFor(id)
	local b = badgeFor(id)
	for _, ent in ipairs(entriesById[id] or {}) do
		if b and ent.setBadge then pcall(ent.setBadge, b) end
		if text then pcall(ent.setExtra, text) end
	end
end

local function sendProgress(id, text)
	for _, f in ipairs(progressListeners[id] or {}) do pcall(f, text) end
end

local function requestDetail(id, cb, progress)
	if details[id] then
		if cb then cb(true, details[id]) end
		return
	end
	local savedSrc = (X.skipSaved ~= id) and (X.eds.items[id] or X.kept[id]) or nil
	if savedSrc and X.edsApply then
		pcall(X.edsApply, id, savedSrc)
		if details[id] then
			if cb then cb(true, details[id]) end
			return
		end
	end
	if progress then
		progressListeners[id] = progressListeners[id] or {}
		table.insert(progressListeners[id], progress)
		progress("Waiting...")
	end
	local job = detailJobs[id]
	if job then
		if cb then table.insert(job, cb) end
		return
	end
	detailJobs[id] = { cb }
	table.insert(detailQueue, id)

	if detailWorking then return end
	detailWorking = true
	task.spawn(function()
		while #detailQueue > 0 do
			local nextId = table.remove(detailQueue, 1)
			local ok, res = pcall(K.captureDetail, nextId, function(t) sendProgress(nextId, t) end)
			local callbacks = detailJobs[nextId]
			detailJobs[nextId] = nil
			if ok then
				details[nextId] = res
				detailErr[nextId] = nil
				if X.origRemember then pcall(X.origRemember, nextId) end
				sendProgress(nextId, "Simplifying frames...")
				pcall(K.simplified, nextId)
			else
				detailErr[nextId] = tostring(res)
			end
			progressListeners[nextId] = nil
			refreshExtra(nextId)
			for _, f in ipairs(callbacks or {}) do pcall(f, ok, res) end
		end
		detailWorking = false
	end)
end

-- ===== Animations tab (Cobalt look): tabs on the left | logged animations in the middle | options on the right =====
function X.animCounts(id)
	local s, v, o, m = 0, 0, 0, 0
	local fx = animFX[id]
	if fx and #fx > 0 then
		for _, e in ipairs(fx) do
			local k = e.kind
			if k == "sfx" then s += 1 elseif k == "vfx" then v += 1 elseif k == "obj" or k == "gui" then o += 1 elseif k == "model" then m += 1 end
		end
	elseif X.fxN[id] then
		s, v = X.fxN[id].s or 0, X.fxN[id].v or 0
	end
	return s, v, o, m, s + v + o + m
end

function X.animBuild(P)
	local page, search, btns, list = P.page, P.search, P.btns, P.list
	local U = { id = nil }
	X.animUI = U

	local bar = Instance.new("Frame")
	bar.BackgroundTransparency = 1
	bar.Parent = page
	local bg = Instance.new("UIGridLayout")
	bg.CellSize = UDim2.new(1 / 3, -4, 0, 28)
	bg.CellPadding = UDim2.new(0, 4, 0, 4)
	bg.SortOrder = Enum.SortOrder.LayoutOrder
	bg.Parent = bar
	for i, b in ipairs(btns) do
		b.LayoutOrder = i
		b.Parent = bar
	end

	local right = Instance.new("Frame")
	right.BackgroundColor3 = C.code
	right.BorderSizePixel = 0
	right.Parent = page
	local rs = Instance.new("UIStroke")
	rs.Color = Color3.fromRGB(31, 31, 31)
	rs.Thickness = 1
	rs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rs.Parent = right

	local info = Instance.new("TextLabel")
	info.Position = UDim2.new(0, 10, 0, 8)
	info.Size = UDim2.new(1, -20, 0, 64)
	info.BackgroundTransparency = 1
	info.RichText = true
	info.TextColor3 = C.text
	info.Font = Th.font
	info.TextSize = 15
	info:SetAttribute("KeepSize", true)
	info.TextWrapped = true
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextYAlignment = Enum.TextYAlignment.Top
	info.Text = "Options\nTap an animation in the list to pick it."
	info.Visible = false -- no details, only the options
	info.Parent = right
	U.info = info

	local gridHost = Instance.new("ScrollingFrame")
	gridHost.Position = UDim2.new(0, 6, 0, 6)
	gridHost.Size = UDim2.new(1, -12, 1, -12)
	gridHost.BackgroundTransparency = 1
	gridHost.BorderSizePixel = 0
	gridHost.ScrollBarThickness = 4
	gridHost.CanvasSize = UDim2.new()
	gridHost.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridHost.ScrollingDirection = Enum.ScrollingDirection.Y
	gridHost.Parent = right
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(0.5, -4, 0, 36)
	gl.CellPadding = UDim2.new(0, 6, 0, 6)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = gridHost
	U.grid = gridHost

	local function styleBtn(b, primary)
		b.TextSize = 15
		b.TextWrapped = true
		b.Font = Th.font
		b:SetAttribute("KeepSize", true)
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(31, 31, 31)
		st.Thickness = 1
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = b
		if primary then
			K.paint(b, Color3.fromRGB(255, 255, 255))
			b.TextColor3 = Color3.fromRGB(0, 0, 0)
			b.TextTransparency = 0
		end
	end
	U.styleBtn = styleBtn

	local resetAll = K.newButton(gridHost, "Reset ALL FX", C.danger)
	resetAll.LayoutOrder = 1000
	resetAll:SetAttribute("Global", true)
	styleBtn(resetAll)
	resetAll.MouseButton1Click:Connect(function()
		X.confirm("Reset every anim FX?", "This clears the recorded VFX / SFX / objects and your FX edits of ALL logged animations.", function() X.resetAllFX() end, "Reset all")
	end)

	local function layout()
		local W, H = page.AbsoluteSize.X, page.AbsoluteSize.Y
		if W < 10 or H < 10 then return end
		search.Size = UDim2.new(1, 0, 0, 30)
		search.TextSize = 15
		if W >= 440 then
			local lw = math.floor(W * 0.52)
			search.Size = UDim2.fromOffset(lw, 30)
			bar.Position = UDim2.fromOffset(0, 34)
			bar.Size = UDim2.fromOffset(lw, 60)
			list.Position = UDim2.fromOffset(0, 98)
			list.Size = UDim2.fromOffset(lw, math.max(H - 98, 40))
			right.Position = UDim2.fromOffset(lw + 8, 0)
			right.Size = UDim2.fromOffset(W - lw - 8, H)
		else
			bar.Position = UDim2.fromOffset(0, 34)
			bar.Size = UDim2.new(1, 0, 0, 60)
			local rest = math.max(H - 98, 160)
			local lh = math.floor(rest * 0.5)
			list.Position = UDim2.fromOffset(0, 98)
			list.Size = UDim2.new(1, 0, 0, lh)
			right.Position = UDim2.fromOffset(0, 98 + lh + 6)
			right.Size = UDim2.new(1, 0, 0, rest - lh - 6)
		end
	end
	page:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	task.defer(layout)
end

function X.animSelect(id, actions, meta, title)
	local U = X.animUI
	if not U then return end
	U.id, U.actions, U.meta, U.title = id, actions, meta, title
	meta = meta or {}
	local ns, nv, no, nm, nt = X.animCounts(id)
	-- no details here: only the options are shown
	U.info.Visible = false
	U.grid.Position = UDim2.new(0, 6, 0, 6)
	U.grid.Size = UDim2.new(1, -12, 1, -12)
	U.info.Text = string.format("<b>%s</b>   %.2fs\n%s | %s | by %s\n%d sfx | %d vfx | %d obj | %d model | %d total",
		K.esc(tostring(meta.name or title or id)), tonumber(meta.len) or 0, K.esc(tostring(meta.loc or "?")), K.esc(tostring(meta.rig or "?")),
		K.esc(tostring(meta.who or "?")), ns, nv, no, nm, nt)

	for _, o in ipairs(U.grid:GetChildren()) do
		if o:IsA("GuiButton") and not o:GetAttribute("Global") then o:Destroy() end
	end
	local states = {}
	local function refreshStates()
		for _, st in ipairs(states) do
			if st.b.Parent then
				local ok, txt, on = pcall(st.a.state)
				if ok then
					st.b.Text = txt
					K.paint(st.b, on and C.danger or Th.remap(st.a.color or C.btn))
				end
			end
		end
	end
	for i, a in ipairs(actions) do
		local b = K.newButton(U.grid, a.text == "VIEW FULL CODE" and "View full code" or (a.text or ""), a.color or C.btn)
		b.LayoutOrder = i
		U.styleBtn(b, i == 1)
		if a.state then table.insert(states, { a = a, b = b }) end
		b.MouseButton1Click:Connect(function()
			local ok, err = pcall(a.fn, b)
			if not ok then
				out("Error: " .. tostring(err))
				K.flash(b, "Fail")
			end
			if #states > 0 then
				task.delay(0.15, refreshStates)
				task.delay(1.6, refreshStates)
			end
		end)
	end
	refreshStates()
end
X.animBuild(X.animParts)

local function requestRbxmx(id, cb)
	requestDetail(id, function(ok, res)
		if not ok then return cb(false, res) end
		local cached = rbxmxCache[id]
		if cached then return cb(true, cached.xml, cached.source) end
		local okX, xml = pcall(K.rbxmxFromCapture, "Anim_" .. (id:match("%d+") or "x"), res.looped, res.priorityValue, res.allMotors)
		if not okX then return cb(false, xml) end
		rbxmxCache[id] = { xml = xml, source = "captured" }
		cb(true, xml, "captured")
	end)
end

local FX_POST = 2.5
fxWindows.buf = {}
fxWindows.related = {}
fxWindows.pend = setmetatable({}, { __mode = "k" })
fxWindows.dflt = setmetatable({}, { __mode = "k" })

fxWindows.pos = function(inst)
	if inst:IsA("Model") then
		local okM, cf = pcall(inst.GetPivot, inst)
		if okM and cf then return cf.Position end
	elseif inst:IsA("Tool") or inst:IsA("Accoutrement") then
		local h = inst:FindFirstChild("Handle")
		if h and h:IsA("BasePart") then return h.Position end
	end
	local part = inst:IsA("BasePart") and inst or inst:FindFirstAncestorWhichIsA("BasePart")
	if part then return part.Position end
	local m = inst:FindFirstAncestorOfClass("Model")
	if m then
		local ok, p = pcall(m.GetPivot, m)
		if ok then return p.Position end
	end
	return nil
end

function X.noteBig(w, inst)
	local mag = 0
	if inst:IsA("BasePart") then
		mag = inst.Size.Magnitude
	elseif inst:IsA("Model") then
		local ok, _, sz = pcall(inst.GetBoundingBox, inst)
		if ok and sz then mag = sz.Magnitude end
	end
	if mag > 40 and #w.big < 12 then w.big[#w.big + 1] = inst end
end

local function insideBig(w, inst, pos)
	for i = 1, #w.big do
		local b = w.big[i]
		if b.Parent then
			if inst ~= b and inst:IsDescendantOf(b) then return true end
			if pos then
				local cf, size
				if b:IsA("BasePart") then
					cf, size = b.CFrame, b.Size
				elseif b:IsA("Model") then
					local ok, c2, s2 = pcall(b.GetBoundingBox, b)
					if ok then cf, size = c2, s2 end
				end
				if cf and size then
					local rel = cf:PointToObjectSpace(pos)
					if math.abs(rel.X) <= size.X / 2 + 3 and math.abs(rel.Y) <= size.Y / 2 + 3 and math.abs(rel.Z) <= size.Z / 2 + 3 then return true end
				end
			end
		end
	end
	return false
end

local function fxBelongs(inst, w, pos)
	if inst:IsDescendantOf(w.model) then return true end
	if w.looped and not w.cut then return false end
	if w.big and #w.big > 0 then
		if pos == nil then pos = fxWindows.pos(inst) end
		if insideBig(w, inst, pos) then return true end
	end
	if inst:IsA("GuiBase2d") then return w.model == lp.Character or w.cut == true end
	if X.fxAll then
		if w.cut then return true end
		if inst:IsA("Sound") then
			local okL, lp2 = pcall(function() return inst.Looped end)
			if okL and lp2 then return false end
		end
		local m = inst:FindFirstAncestorOfClass("Model")
		while m do
			if m ~= w.model then
				local pl = Players:GetPlayerFromCharacter(m)
				if pl then return false end
			end
			m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
		end
		if pos == nil then pos = fxWindows.pos(inst) end
		local root = w.model:FindFirstChild("HumanoidRootPart")
		if pos ~= nil and root and (pos - root.Position).Magnitude > 250 then return false end
		if pos == nil and inst:IsA("Sound") then
			local okT, tl = pcall(function() return inst.TimeLength end)
			if okT and tl > 12 then return false end
		end
		return true
	end
	if X.strict then
		local m = inst:FindFirstAncestorOfClass("Model")
		while m do
			if m ~= w.model and m:FindFirstChildOfClass("Humanoid") then return false end
			m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
		end
	end
	if pos == nil then pos = fxWindows.pos(inst) end
	if pos == nil then return (inst:IsA("Sound") or inst:IsA("PostEffect") or inst:IsA("Atmosphere")) and w.model == lp.Character end
	local root = w.model:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	local d = (pos - root.Position).Magnitude
	local isObj = inst:IsA("Model") or inst:IsA("BasePart") or inst:IsA("Tool") or inst:IsA("Accoutrement") or inst:IsA("Folder")
	local lim = X.strict and 16 or (isObj and 150 or 60)
	if d > lim then return false end
	local near = X.strict and 8 or 30
	for _, p in ipairs(Players:GetPlayers()) do
		local ch = p.Character
		local r = ch and ch ~= w.model and ch:FindFirstChild("HumanoidRootPart")
		if r then
			local od = (pos - r.Position).Magnitude
			if od < d and od < near then return false end
		end
	end
	return true
end

fxWindows.dur = function(inst, ev, since)
	if ev.kind ~= "vfx" or not ev.enabled or ev.dur then return end
	local function ended()
		if not ev.dur or fxWindows.dflt[ev] then
			ev.dur = math.max(os.clock() - since, 0.1)
			fxWindows.dflt[ev] = nil
		end
	end
	inst.Destroying:Connect(ended)
	pcall(function()
		inst:GetPropertyChangedSignal("Enabled"):Connect(function()
			if not inst.Enabled then ended() end
		end)
	end)
end

fxWindows.durSfx = function(inst, ev, since)
	if not ev.dur then
		task.spawn(function()
			for _ = 1, 40 do
				local ok, len = pcall(function() return inst.TimeLength end)
				if ok and len and len > 0 then
					if not ev.dur then
						local okL, looped = pcall(function() return inst.Looped end)
						if not (okL and looped) then
							local sp, pos = 1, 0
							pcall(function() sp = math.max(inst.PlaybackSpeed, 0.1) end)
							pcall(function() pos = math.min(inst.TimePosition, len) end)
							ev.dur = math.max((len - pos) / sp, 0.05)
						end
					end
					return
				end
				task.wait(0.1)
			end
		end)
	end
	local conns = {}
	local function done()
		for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
		local d = os.clock() - since
		if d > 0.05 and (not ev.dur or d < ev.dur or fxWindows.dflt[ev]) then
			ev.dur = d
			fxWindows.dflt[ev] = nil
		end
	end
	pcall(function() conns[#conns + 1] = inst.Stopped:Connect(done) end)
	pcall(function() conns[#conns + 1] = inst.Ended:Connect(done) end)
	pcall(function() conns[#conns + 1] = inst.Destroying:Connect(done) end)
end

function X.fxAlive(w)
	if w.looped and not w.cut then return false end
	for _, it in ipairs(w.live) do
		local inst, ev = it.inst, it.ev
		if inst and inst.Parent then
			if ev.kind == "vfx" then
				local ok, en = pcall(function() return inst.Enabled end)
				if ok and en == true and not ev.dur then return true end
			elseif ev.kind == "obj" then
				if not ev.dur and not inst:IsDescendantOf(w.model) and not inst:IsA("Tool") and not inst:IsA("Accoutrement") then return true end
			elseif ev.kind == "sfx" then
				local ok, pl = pcall(function() return inst.IsPlaying and not inst.Looped end)
				if ok and pl then return true end
			end
		end
	end
	return false
end

local function evKey(e)
	if e.kind == "cam" then return "cam|" .. tostring(e.segId or math.floor(e.t * 2 + 0.5)) end
	local id = ""
	for _, p in ipairs(e.props or {}) do
		if p[1] == "SoundId" or p[1] == "Texture" then
			id = p[2]
			break
		end
	end
	local bucket = (e.emit and not e.enabled) and 20 or 2
	local mk = ""
	if e.mount and e.mount.cf then
		local mp = e.mount.cf.Position
		mk = (e.mount.part or "w") .. "@" .. math.floor(mp.X + 0.5) .. "," .. math.floor(mp.Y + 0.5) .. "," .. math.floor(mp.Z + 0.5)
	end
	return string.format("%s|%s|%s|%s|%s|%d", e.kind, tostring(e.class), tostring(e.name), id, mk, math.floor(e.t * bucket + 0.5))
end

fxWindows.sig = function(e)
	local t = {}
	for _, p in ipairs(e.props or {}) do
		local n = p[1]
		if (e.kind == "vfx" and n ~= "Enabled") or n == "SoundId" or n == "PlaybackSpeed" then
			t[#t + 1] = tostring(p[2])
		end
	end
	return table.concat(t, ";")
end

-- combine two plays: for each effect keep the play that caught the most of it
fxWindows.best = function(old, new)
	local function group(list)
		local g = {}
		for _, e in ipairs(list or {}) do
			local key = table.concat({ tostring(e.kind), tostring(e.class), tostring(e.name), tostring(e.mount and e.mount.part), fxWindows.sig(e) }, "|")
			g[key] = g[key] or {}
			table.insert(g[key], e)
		end
		return g
	end
	local a, b = group(old), group(new)
	for key, list in pairs(b) do
		if not a[key] or #list >= #a[key] then a[key] = list end
	end
	local out = {}
	for _, list in pairs(a) do
		for _, e in ipairs(list) do out[#out + 1] = e end
	end
	return fxWindows.merge(out)
end

fxWindows.merge = function(...)
	local out, seen, ncam, near = {}, {}, 0, {}
	for i = 1, select("#", ...) do
		local list = select(i, ...)
		for _, e in ipairs(list or {}) do
			local sig = fxWindows.sig(e)
			local k = evKey(e) .. sig
			local isCam = e.kind == "cam"
			local id = ""
			for _, p in ipairs(e.props or {}) do
				if p[1] == "SoundId" or p[1] == "Texture" then id = tostring(p[2]) break end
			end
			local base = table.concat({ tostring(e.kind), tostring(e.class), tostring(e.name), id, tostring(e.mount and e.mount.part), sig }, "|")
			local at = e.mount and e.mount.cf and e.mount.cf.Position
			local window = (e.emit and not e.enabled) and 0.12 or 0.35
			local dupNear = false
			if not isCam then
				for _, o in ipairs(near[base] or {}) do
					if math.abs(o.t - (e.t or 0)) < window and (not at or not o.p or (o.p - at).Magnitude < 2) then dupNear = true break end
				end
			end
			if not seen[k] and not dupNear and (isCam and ncam < 16 or (not isCam and #out - ncam < 800)) and (not isCam or K.camKeep(e)) then
				seen[k] = true
				near[base] = near[base] or {}
				near[base][#near[base] + 1] = { t = e.t or 0, p = at }
				if isCam then ncam += 1 end
				local c = table.clone(e)
				local src = fxWindows.pend[e] or e
				if (not c.dur or fxWindows.dflt[e]) and src.dur then
					c.dur = src.dur
				elseif not c.dur or fxWindows.dflt[e] then
					fxWindows.pend[c] = src
					fxWindows.dflt[c] = true
				end
				if not c.dur then c.dur = c.kind == "sfx" and 3 or (c.kind == "obj" and 2.5 or (c.enabled and 1.5 or 1)) end
				if c.kind == "cam" and c.cam and #c.cam > 0 then c.dur = c.cam[#c.cam][1] end
				if c.kind == "gui" and c.gui then c.dur = math.max(c.gui.dur or 3, 0.3) end
				out[#out + 1] = c
			end
		end
	end
	table.sort(out, function(x, y) return x.t < y.t end)
	return out
end

fxWindows.rawFor = function(id)
	local old, rel, extra = animFX[id], fxWindows.related[id], nil
	for _, w in ipairs(fxWindows) do
		if w.id == id and #w.events > 0 and (not extra or #w.events > #extra) then extra = w.events end
	end
	if not old and not extra and not (rel and #rel > 0) then return nil end
	return fxWindows.merge(old or extra, rel)
end

fxWindows.liveFor = function(id)
	local src = X.fxEdit[id] or fxWindows.rawFor(id)
	if not src then return nil end
	local out = {}
	for _, e in ipairs(src) do
		if not e.off and not X.fxBlocked(e) then out[#out + 1] = e end
	end
	return #out > 0 and out or nil
end

fxWindows.durObj = function(inst, ev, since)
	local function ended()
		if not ev.dur or fxWindows.dflt[ev] then
			ev.dur = math.max(os.clock() - since, 0.1)
			fxWindows.dflt[ev] = nil
		end
	end
	inst.Destroying:Connect(ended)
	inst.AncestryChanged:Connect(function(_, parent)
		if not parent then ended() end
	end)
	if (ev.mount and ev.mount.part) or not ev._root0 then return end
	local root0 = ev._root0
	local path = { { 0, ev.rel } }
	ev.path = path
	task.spawn(function()
		local t0 = os.clock()
		while inst.Parent and not ev.dur and os.clock() - t0 < 10 and #path < 200 do
			task.wait(0.05)
			local pv = inst.Parent and K.objPivot(inst)
			if pv then
				local rel = root0:ToObjectSpace(pv)
				if (rel.Position - path[#path][2].Position).Magnitude > 0.2 or (rel.LookVector - path[#path][2].LookVector).Magnitude > 0.1 then path[#path + 1] = { os.clock() - t0, rel } end
			end
		end
	end)
end

-- a VFX / SFX that sits on something that moves on its own (a projectile, a summoned part): follow it
fxWindows.durHost = function(inst, ev, since, model)
	if (ev.kind ~= "vfx" and ev.kind ~= "sfx") or not ev.mount or ev.mount.part then return end
	local host = inst.Parent
	if not host then return end
	local isAtt = host:IsA("Attachment")
	local part = isAtt and host.Parent or host
	if not (part and part:IsA("BasePart")) then return end
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local root0 = root.CFrame
	local first = ev.mount.cf
	local path = { { 0, first } }
	ev.path = path
	task.spawn(function()
		local t0, last = os.clock(), first
		while inst.Parent and part.Parent and #path < 200 do
			if os.clock() - t0 > math.min(ev.dur or 10, 10) then break end
			task.wait(0.05)
			local hostCF = isAtt and (part.CFrame * host.CFrame) or part.CFrame
			local rel = root0:ToObjectSpace(hostCF)
			if (rel.Position - last.Position).Magnitude > 0.2 or (rel.LookVector - last.LookVector).Magnitude > 0.1 then
				path[#path + 1] = { os.clock() - t0, rel }
				last = rel
			end
		end
		if #path < 2 then ev.path = nil end
	end)
end

local function recordFX(kind, inst, extra, at)
	if kind == "sfx" and tostring(inst.SoundId):find("^rbxasset://sounds/") then return end
	if kind == "sfx" and X.blockS[inst.SoundId] then return end
	if kind == "vfx" and next(X.blockV) ~= nil then
		local okK, bk = pcall(X.vfxBlockKey, inst)
		if okK and bk and X.blockV[bk] then return end
	end
	local now = at or os.clock()
	local build = kind == "vfx" and K.buildVFXEvent or (kind == "obj" and K.buildObjEvent or (kind == "gui" and K.buildGuiEvent or K.buildSFXEvent))
	local function applyExtra(ev)
		if extra then
			for k, v in pairs(extra) do ev[k] = v end
		end
	end

	local root = K.getRoot()
	local pos = fxWindows.pos(inst)
	if root and (X.fxAll or kind == "gui" or (pos and (pos - root.Position).Magnitude < 150) or (pos == nil and kind == "sfx")) then
		local mdl = inst:FindFirstAncestorOfClass("Model") or lp.Character
		local ok, ev = pcall(build, inst, mdl, 0)
		if ok and ev then
			applyExtra(ev)
			fxWindows.dur(inst, ev, now)
			if kind == "obj" then fxWindows.durObj(inst, ev, now) end
			if kind == "sfx" then fxWindows.durSfx(inst, ev, now) end
			if kind == "vfx" or kind == "sfx" then pcall(fxWindows.durHost, inst, ev, now, mdl) end
			local buf = fxWindows.buf
			buf[#buf + 1] = { kind = kind, ev = ev, at = now, pos = pos, inst = inst }
			while #buf > 800 or (buf[1] and now - buf[1].at > X.pre + 3) do table.remove(buf, 1) end
		end
	end

	if #fxWindows == 0 then return end
	for _, w in ipairs(fxWindows) do
		if now >= w.opened and now <= w.finish and fxBelongs(inst, w, pos) then
			local ok, ev = pcall(build, inst, w.model, math.max(now - w.start, 0))
			if ok and ev then
				applyExtra(ev)
				pcall(function()
					local tr = w.track
					if tr.IsPlaying and not tr.Looped then ev.tp, ev.tpt = tr.TimePosition, ev.t end
				end)
				table.insert(w.events, ev)
				fxWindows.dur(inst, ev, now)
				if kind == "obj" then
					fxWindows.durObj(inst, ev, now)
					X.noteBig(w, inst)
				end
				if kind == "sfx" then fxWindows.durSfx(inst, ev, now) end
				if kind == "vfx" or kind == "sfx" then pcall(fxWindows.durHost, inst, ev, now, w.model) end
				if #w.live < 600 then w.live[#w.live + 1] = { inst = inst, ev = ev } end
			end
		end
	end
end

local function finalizeFX(w)
	if w.conn then pcall(function() w.conn:Disconnect() end) end
	if w.camConn then pcall(function() w.camConn:Disconnect() end) end
	for _, it in ipairs(w.live or {}) do
		local ev = it.ev
		if not ev.dur and it.inst and it.inst.Parent then
			ev.dur = math.max(os.clock() - (w.start + (ev.t or 0)), 0.3)
			fxWindows.dflt[ev] = true
		end
	end
	if #w.keys > 0 then
		local have = X.markers[w.id]
		if not have or #w.keys > #have then X.markers[w.id] = w.keys end
	end
	if #w.events == 0 then return end
	animFX[w.id] = fxWindows.best(animFX[w.id], fxWindows.merge(w.events))
	refreshExtra(w.id)
end

local function openFXWindow(id, animator, track)
	local model = animator:FindFirstAncestorOfClass("Model") or (animator.Parent and animator.Parent.Parent) or animator.Parent
	if not model or #fxWindows >= 20 then return end
	local now = os.clock()
	local len = math.min(math.max(track.Length, 0.5), 15)
	X.lens[id] = track.Length
	local into = 0
	pcall(function() into = math.clamp(track.TimePosition, 0, len) end)
	local w = {
		id = id, model = model, track = track, events = {}, keys = {},
		looped = track.Looped == true, cut = X.cutIds[id] == true,
		start = now - into,
		opened = now,
		finish = now + math.max(len - into, 0) + (X.fxAll and 6 or FX_POST),
		live = {}, big = {},
	}
	table.insert(fxWindows, w)
	X.lastAnim = { id = id, start = w.start }
	X.winLog[#X.winLog + 1] = { id = id, start = w.start, finish = w.finish }
	while #X.winLog > 16 do table.remove(X.winLog, 1) end
	if X.objOn then
		for _, sg in ipairs(X.camSegs) do
			if sg.start >= w.start - X.pre - 1 and sg.start <= w.finish then
				sg.attached = true
				local cl = table.clone(sg.ev)
				cl.t = math.max(sg.start - w.start, 0)
				table.insert(w.events, cl)
			end
		end
	end
	pcall(function()
		w.conn = track.KeyframeReached:Connect(function(name)
			w.keys[#w.keys + 1] = { name, os.clock() - w.start }
		end)
	end)

	for _, item in ipairs(fxWindows.buf) do
		if item.at >= w.start - 0.3 and item.at < now and fxBelongs(item.inst, w, item.pos) then
			local ev = table.clone(item.ev)
			ev.t = math.max(item.at - w.start, 0)
			table.insert(w.events, ev)
			fxWindows.pend[ev] = fxWindows.pend[item.ev] or item.ev
			w.live[#w.live + 1] = { inst = item.inst, ev = ev }
			if item.kind == "obj" then X.noteBig(w, item.inst) end
		end
	end

	local n = w.looped and 60 or 0
	for _, d in ipairs(model:GetDescendants()) do
		if n >= 60 then break end
		local cls = d.ClassName
		if d:GetAttribute("_LoggerClone") or d:GetAttribute("_Replay") then
		elseif cls == "Sound" then
			local okS, playing = pcall(function() return d.Playing and not d.Looped and d.SoundId ~= "" and not d.SoundId:find("^rbxasset://sounds/") and d.TimePosition <= into + 0.6 end)
			if okS and playing then
				local ok, ev = pcall(K.buildSFXEvent, d, model, 0)
				if ok and ev then
					n += 1
					table.insert(w.events, ev)
					fxWindows.durSfx(d, ev, now)
					w.live[#w.live + 1] = { inst = d, ev = ev }
				end
			end
		elseif VFX_CLASSES[cls] then
			local okE, en = pcall(function() return d.Enabled end)
			if okE and en and X.fxAll then
				local ok, ev = pcall(K.buildVFXEvent, d, model, 0)
				if ok and ev then
					n += 1
					fxWindows.dur(d, ev, now)
					table.insert(w.events, ev)
					w.live[#w.live + 1] = { inst = d, ev = ev }
				end
			elseif cls == "ParticleEmitter" and X.thorough and d:GetAttribute("EmitCount") then
				local ok, ev = pcall(K.buildVFXEvent, d, model, tonumber(d:GetAttribute("EmitDelay")) or 0)
				if ok and ev then
					n += 1
					table.insert(w.events, ev)
				end
			end
		end
	end

	task.spawn(function()
		while Run.alive do
			task.wait(0.25)
			local t = os.clock()
			if t >= w.finish then
				if t - w.start < 120 and X.fxAlive(w) then w.finish = t + 0.8 else break end
			end
		end
		task.wait(0.3)
		local i = table.find(fxWindows, w)
		if i then table.remove(fxWindows, i) end
		finalizeFX(w)
	end)
end

function X.inWindow()
	for _, w in ipairs(fxWindows) do
		if not (w.looped and not w.cut) then return true end
	end
	return false
end

function X.inCutscene()
	if X.camSeg then return true end
	for _, w in ipairs(fxWindows) do
		if w.cut then return true end
	end
	return false
end

function X.guiWatchStart()
	local pg = lp:WaitForChild("PlayerGui")
	local wired = setmetatable({}, { __mode = "k" })
	local pending = setmetatable({}, { __mode = "k" })
	local recent = setmetatable({}, { __mode = "k" })
	local nconn = 0
	local function keep(c)
		nconn += 1
		if nconn < 3000 then table.insert(Run.conns, c) end
		return c
	end
	local function mine(o)
		if o == gui or o:IsDescendantOf(gui) then return true end
		local sgA = o:IsA("ScreenGui") and o or o:FindFirstAncestorOfClass("ScreenGui")
		if sgA and (sgA:GetAttribute("_Replay") or sgA:GetAttribute("_LoggerClone")) then return true end
		return false
	end
	local function appeared(target)
		if not (X.gui2d and X.objOn) or pending[target] or not target.Parent then return end
		if mine(target) then return end
		local now = os.clock()
		local p = target.Parent
		for _ = 1, 8 do
			if not p or p == pg then break end
			if recent[p] and now - recent[p] < 1.5 then return end
			p = p.Parent
		end
		recent[target] = now
		pending[target] = true
		task.delay(0.3, function() pending[target] = nil end)
		task.defer(function()
			if not target.Parent then return end
			X.guiCache[target] = nil
			pcall(recordFX, "gui", target, nil, now)
		end)
	end
	local function wire(o, depth)
		if wired[o] then return end
		wired[o] = true
		keep(o:GetPropertyChangedSignal("Visible"):Connect(function()
			if o.Visible then appeared(o) end
		end))
		if depth < 3 then
			for _, ch in ipairs(o:GetChildren()) do
				if ch:IsA("GuiObject") then wire(ch, depth + 1) end
			end
			keep(o.ChildAdded:Connect(function(ch)
				if ch:IsA("GuiObject") then
					wire(ch, depth + 1)
					appeared(ch)
				end
			end))
		end
	end
	local function wireSg(sg, fresh)
		if not sg:IsA("ScreenGui") or wired[sg] then return end
		wired[sg] = true
		keep(sg:GetPropertyChangedSignal("Enabled"):Connect(function()
			if sg.Enabled then appeared(sg) end
		end))
		for _, ch in ipairs(sg:GetChildren()) do
			if ch:IsA("GuiObject") then wire(ch, 1) end
		end
		keep(sg.ChildAdded:Connect(function(ch)
			if ch:IsA("GuiObject") then
				wire(ch, 1)
				appeared(ch)
			end
		end))
		if fresh and sg.Enabled then appeared(sg) end
	end
	for _, sg in ipairs(pg:GetChildren()) do wireSg(sg, false) end
	keep(pg.ChildAdded:Connect(function(ch) wireSg(ch, true) end))
end
task.spawn(function() pcall(X.guiWatchStart) end)

local watched = {}

local function stopAnimId(id)
	local n = 0
	for animator in pairs(watched) do
		for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
			if tr.Animation and tr.Animation.AnimationId == id then
				tr:Stop(0)
				n += 1
			end
		end
	end
	return n
end

stopMineFn = function()
	local n = 0
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
			if ownTracks[tr] then
				tr:Stop(0)
				n += 1
			end
		end
	end
	if _G.StopRecreatedAnim then
		if pcall(_G.StopRecreatedAnim) then n += 1 end
		_G.StopRecreatedAnim = nil
	end
	return n
end

do
	local Lg = (getgenv and getgenv() or _G).__RPP_Logger
	if Lg then
		Lg.animCode = function(id, cb)
			requestDetail(id, function(ok, res)
				if not ok then return cb(false, res) end
				local okC, code = pcall(K.buildAnimCode, id)
				cb(okC, code)
			end)
		end
	end
end

local function openAnimViewer(id)
	local live = fxWindows.liveFor(id)
	local hasFX = live and #live > 0
	local function variant(name, mode, w)
		return { name = name, w = w, get = function(cb, setStatus)
			requestDetail(id, function(ok, res)
				if ok then
					local okC, code = pcall(K.buildAnimCode, id, mode)
					if okC then cb(code) else cb(nil, code) end
				else
					cb(nil, res)
				end
			end, setStatus)
		end }
	end
	openViewer("Anim - " .. (animLabel[id] or id), {
		variant("Frame by frame", nil, 112),
		variant("Full - VFX", "vfx", 84),
		variant("Full - SFX", "sfx", 84),
		variant("Full - FX", "fx", 78),
		variant("Full - Camera", "cam", 100),
		variant("Full - Objects", "obj", 100),
		variant("Full - GUI", "gui", 90),
		variant("Full-FX-Cutscenes", "cut", 138),
		variant("Full-Everything", "all", 122),
		variant("Loop (repeat forever)", "loop", 140),
		variant("Exact steps (no blend)", "exact", 140),
		{ name = "Move only", w = 90, get = function(cb)
			local ok, code = pcall(X.genMoveOnly, id)
			if ok then cb(code) else cb(nil, "No movement logged for this animation. Do the move (dash, rise...) while it plays, then reopen this.") end
		end },
		{ name = "Simple", w = 66, get = function(cb) cb(K.simpleCode(id)) end },
	}, hasFX and 4 or 1, id)
end

X.openAnimViewer = openAnimViewer

;(function()
-- ===== Instance X additions: icons, movement, save game =====
local IC = { sheets = {}, pending = {}, loaded = false }
X.icons = IC
local ICONS = { copy = 0, download = 1, save = 2, savegame = 3, play = 4, anim = 5, vfx = 6, sfx = 7, obj = 8, search = 9, npc = 10, move = 11, folder = 12, console = 13, settings = 14, convert = 15, check = 16, info = 17, tool = 18, design = 19, original = 20, saved = 2, filters = 14, explorer = 12, client = 4 }
local ATLAS_COLS = 6
local ATLAS_B64 = "iVBORw0KGgoAAAANSUhEUgAAAMAAAACACAYAAABdhGZrAAAdHklEQVR42u1dbWxb13l+3kta/kiTMFE2FGndkkMiyXKCsEiANRkKU5FSYIBo0RjiGAMGU6kk" ..
	"aykCM+6KFl0xUV1bdENTS+ma2JITSduPuQoKUZG3AgllSkDqDlg6SU0tS3RRSk3SH0WCSUsixTLvffeDlxJF8X7fS1HWfQAjCnl5zuXl836ec94XcOHChQsX" ..
	"uxNkdYDmNzhEhAEG/DonXGBG66UnaMLsnEcvcy0zHiVGNQM18rgfMCFNhF++9jjNmxk3nOQIA6cBhBx63hME9I41UaIS5y+FYCbm+yT78UP7vLfNTAd6lrab" ..
	"sJkY+4QVdDEQwQbnFggY/HwfdZddAMJJzuglf6EQjDVRwPBcKb6HRJzMk15l/DTtwfDoEXrHIPlHyqR1jhWTcLvnV0LNfNsUgCCAaS9R62xN//S2CsAp7iHG" ..
	"6VLvMaE3cJ5iRsYTrN6QUfKb/UzLJB+EhL/XIr88fo2UxZmWST5o4J66yvUjMiNWafOrGYH8f7PMqbrrbaHtFABinFR5r8XoeAJ2AFom+aCUxRkwDhiQsgMG" ..
	"hSBYRsfzSAXOrwc+SUKqLt0e3UY6+FTeM6xYveW++0tNpOl2hd/iA/gQj5OEIDMOSjdNm6cDfBPHATzv5P2qxkhJZqefl5Pzl4LEPFAz334kXdvfutOD4Iqz" ..
	"AC3j/BiW8T2ICDPjoNXxGKg5eplr3XyH7Y5UtHauLRXMxHxlnRVYVnlv0TEBOHqZa48m+fvhJJ8PJ/m8U+SXGCcNuTq6VBZOHkvyoy5pbSYjIbSy9lGqPt0e" ..
	"LOO0PSrvDTpnASScZKDaqW8VfosPSMCTDmmN6iwQPTrO3w6/xQdc6tqKsgbHgT6KM6G3UNszsMhAd6CP4o7FAE6SHwB4GY1kt+bfmv04SMs4A+C7Lm/tDUzl" ..
	"4Lh1rqZ/0HEhyKU6Y7dUDCAAD5XFbDMOtozzYy5n7YccHA/spHs2nAUaa6JTZrIUWtkIvQFv8fxbXCkd8QkzHgVwxaWsY8Gxf//eTx0zs3Kc6eQQSRiAiZSm" ..
	"BhZYQGvg3OYdCMKu/IkIn3WJWpnBsUPkBwC/PLa6BTh6mWsLA14ljWt3fpmAdxn6iVk8v6F8ucOxhotNwfGxufsvTBghqoP35NeOARzO9ij6j4Tpcs1FwLsu" ..
	"P8saHEd3TAygRf7wW3xg7BFaQW5B4k6D8ykuVNCdGKclNDKw33EBIIy73KxM+PvULflCh7rnofV5bQugAc+H8mY0RgTGVt4WwVDUBGOP0AoRhsuh/UcbyQ2A" ..
	"y4NlQUBDOVKjtlmAdUIq+P6SiOPhtzg99ghN2O2vjTbSlZZxBjOOO2EJCHiXfcb2BTmxl2YnzW/hac94CdHZ+7d3+7RpAVCOH1FNS/h25HUeFvfg3bEGet9u" ..
	"IQi/xdO8jEaBETQSGKsRnwjjruYvE/UZk/v33haphAM0lgWgVF6dgWpRwN9CBMJJNmRB9ECOMcbkf8Y+a2FeF7ZgaL7ugiNBb6aTQ5C0rynO9dsaA7hwoUgm" ..
	"otZ0rTPkly1Llx3X6LIA+WwPAatG/XECPrDzi+s5LljsKxs59qcG9zyA7mA3Mnd//4RTE8jaP6TDRw8ZsQKKFmA92yPgJSOEJuADCBjafkdU9eSQC1uDXQoZ" ..
	"XOxyRPubuVbRAuSzPa89QvMAvrWdj3isiRLhcW5lxoBOIRwaa6TBct6jpZXpHTp/uYJdJe3PAgIAQBIyZq2AoGxJ1rM9wXCK79luPTPWSINEaNVF/iaKwkU5" ..
	"gt1QOTI9pTQ6E3oD52ghcI4WmNBr1gp4C/zssmd7zAhBOLdOMGA3+Ymg28I48iNv8/xGg91yLW6V0v4MLGM/4usv7EecVxClwp0JOq3AjssCKVkCq5pfr4Wx" ..
	"BYzJSpvfQLBb1pVdBU0eD/TQuuWR/46bsQJCAYFWjceZ9mZ7zJLVLrenjCSMV+L8SkFuOYPdTdr/GQ6Ct2j/xUAf9RRfG+ijni2H4hmhzDMc1GcBdli2J08W" ..
	"u31+R0nImCTgmFpZyO2evxgHqm4LCQIaDlTdFtqOqnBbqkAIyvvJit9TqyDhwoULFy5cuHDhwoWL3QnF1cLaEfYDwPwxWtAzkNHrtVCf4HYi/ADA3RaH+gDA" ..
	"N6620MtGP7jYyc2Q0CjBwBliwgcsYOjPXjLXoyCP8Ft8AP+HZpIQtOuIKgEfsAdXxhroktkxIin2iRK6wIjkq3wTsMCEwUuNxuvz241gJuZbvflRF5giDJbv" ..
	"jxYYPJiuvdC9NW5WgEdAyCPob9Rg9Ho13PeffAcIP7GB/ECOPC/WJvh2Ix/KtHNUkhDWTX7CKgirYFSTpFzCW3f2YwlhSGi083w2A9UQEW5O8lNmx8iKiDMj" ..
	"VljingE/GPHmJPdstwCs3vxYvj8uuD/2A4jXptt7dAsAMY4Q6y+jbfR6Ney/gc8TsEfjx/wPr4DPClkcBOPnGkNWVbH+02uZdo6CoL+WKGG1yoPnqzx4Pi8E" ..
	"lrU14YtOkcRiEbKTKhamZbsFgJlPqpCmRbcAgBACGdDoRq9XgaRD63my6JwJ03tv/xW9C8YpO8a0Qv7PvJjrRiMw7Nl+7GDpFotWxacyrh/bD5X74y33t74X" ..
	"qDbB93oIf0GMJgaaIH+Zw6P8BwBvMpD0eJB8u5l+Z+Z6gyrqbtsfi44xrZD/vWf4YDaLM4biBRfbDm9F3pWEu7V2KUke9D34M+6QBBAIfbrGVMHvTnEY7JJf" ..
	"B9TK4SxW8v0Rb72/dQGYj9AfALwq/8PhUc4AwNWW0s3sjF5vyEQT7iFtAv6l5IXuJngsqJt9D+NxCUCgz9ju1p1Cftt27TJ6QAqbzNh4fX49qJlv60KuGrRP" ..
	"xcQfS9f2JZDrH9ClwKtB/TEAYwKMCQMPxtj16rjL7odIrD6mWQLvNrfn0hMUB9BbpO0XweiW37OZ/O0DyG3e82kQ8CQApGsvxImot1Dby393p2svxHW7QEyl" ..
	"t8wq5fuNXq+h3e9WCbTeJsbLEiG5Zx8WAODmJ/ALjCYAbSA8oPB99AXBHfq63+QtxW70+S812VefX5v8HNWpgSM1821d6doL3fM1/brvT1EARKm0Ni/I9Q9a" ..
	"uV7Dmty9ZYmOcQOE52b/B+fRTcXFMa4CuPrkMP/L1Sp0EuFHAKq2jOk0cmsB02DjW8tdWCH/OuI18+1BYh6cr7swakkAlDR2Qa5/0Mr1hiwA4waAv7zaQikA" ..
	"ePg877nxaYQkxoMAIBDerr4DqVcbKAvgJ/WjfI2An28SAnJWABh4dx/j+XvP00o5iULAB4KAcfYgnW8M3jLJB0lEjWTDQlqplV8d92RpZbgu3R6VuCT5hwrL" ..
	"rsjXDRRbAiZEaubbB/V0sfSaeOIhR6/PobrogcZ+E8mR/9AIf+kTwisA7ssf+2YA7y/jev1r/PTsUXpztoUu14/y1wj4sdKYthPRi7F7X6SVTAdHZBcp4TT5" ..
	"PQKGE4/TlkK/siC8A2A8cpkbRQnHzc6RFREHSndmV1EG+ZXhu2R3yRAkpiVsXU7RQf5NdxGtmW+HlhBoCsC2rA8UuEAMvH11KpfmPDTCXxIIb4Cwt4Sg3U8S" ..
	"kodHufFqC/3i8A28NFuFThAOl8MFCrxI07KwjgBAppNbA+ecq0wh7MF3E7LGb07yaQBRbDTbnhaAnteaaCjxOI0fvcxWysGb3tYhrwwbFgA5m0MaFkLH+WmO" ..
	"1sy3RdWyRhV5JpgKtLXAuIBukh4+z3sEwisy+dcAfCPL+EyW8RkGvglgTX7vlSMp9r56nEQGXi41Zlm+g4SBTCeHnBjbI2B49Ai9E0mxrznJU3LqL1hwSVAC" ..
	"BpuTPBVJse+1xy1tzPNZcAv9dn93/eTXB00LUO71gS8O8/4PCfvWzSGQBIAbn0YIwH3yg/2H2Rb654KP/VP9KIOAHwCo+eOHOAJgXPLgDY+0LgH7vjjM+//r" ..
	"OK2WUQhGMs9wQ9462OXz592erIiUTPxFAmIeT67JiCgiyLJQyNd84VYIjHWQf0ggmtASkFxVi74EYKYqhMPrAx97ijT1Gn4PAMwbGk7K4l+3qsWN88kkX8vi" ..
	"5pW/1f1lyAQVaU/KIqV1MNuQ6yPkmnuExzmWJ7/Xg+BYEyUSDbSQaKCFsSZKeD259wAEw+OGsyk7kvzp2gvRuZr+QYGoVZ38G1UtjJdHL8r3a+X5ldYHFAOg" ..
	"KlQXVgAWq3K+IBOkvFPInq3+4R6GJ7shdJz/rPdmwVgSqgG8t01CYIslYA/SskI4mU8QJBo2SoTkkWigpXCSYwyMMOM04MwqbYWQP6f2ZMgE1/V9DVsAUcJE" ..
	"Yc5f6xxA8fXaaYfNK7Ye5NqnCsCv118j/E3xx26KG6+xgBkA8Ir43CbySGW3AIVCMJCJsc/qQPlUZ97n93iUn23eJSqKD25B8q9nfQzHBoYtQLGm18rzGz4h" ..
	"5kF1YQaMgCcAzFbfgdT7y7gOwv0EfKd+lCEy/i0vEAR0y/HB/J/ejslrAAQRX95kK9R2hOb28euugl24YkysqzxMkFaQysS4obCoU5lQ8eVBaubbSm4jl0oU" ..
	"t867OCXWAHSlPi1ZgBLEse0cQM5kbNmz0/bkMHsmGyjLAp6WF8WqCPiBl/Cel/CeHPxWgXGDJDw92UDZJ4fZQ4SvbH6aKlssBLwkkMFCX4RVYgz5+3V3nskL" ..
	"gWlL0DLJ+YbiM3LAq2x9RVnzc/k6cDqNvA+v7OtztGa+LW7ZAhx6jSMCb9Tkv9qSW3Yykuc/PJoTX4lw7NpRfQtDLKCaNpPsgatV6ATwk9mj9ObhUW4E8Aog" ..
	"l2/fSLnNE+Ppq8dyZLxWha8CqC8eW2le+QxvOapgB2kVIwAa1C7S2r1JhEFmnAVwNpLiieI4IJJinyjiLACQYN7/L64yrdVvwEJVas2uo8UB7FxN/2Bdur2E" ..
	"JcBp6Kx+V9IC1Cb4dmK8YFvqjvGC7jO5JRasiPCjQ69xoyyIv7jnDhyWGE8w4wwzzkiEpj+5Aw/kyX8owU0S4Yd6xt4WMEKLp6zlsscaqQfADAN+UcRU+DK3" ..
	"RFLsj6TYH77MLaKIqXwe3iMggQqHICBSar9+XjiUCvIqWALdFraktNYn+CwRYsz478NrePTV4yQqDaCa5+9iof4LeJMIjzKjZzZCz2ndUP0o9xPQVuKtNQa+" ..
	"dvgGXlK6nyeH2XOtCl+VCD8sdaaYgQuzLdTu5A+p1ce2KEPWGzif2ypQqjq3Ypgkb4GIpNiXFTEB7TO+014PGkpli4zCQQtgawyRrr2g6z62WIAHR/hhEJ5l" ..
	"RpaBU2rkl1mlnOfvJsnDOMXATRCefXCEHzZjAWRUEfDj2SrM1Cf4uboxfqB+mD9VP8yfqhvjB+oTfGZ2L37NhF7FA/WVYgGshkkSjh+9zLWJBlq61ERBuZbo" ..
	"zLorwZgkQqvXg7vk14NZEalIynoW6laDt1iDXhVwngAPAz+8FqEpHVpMNc//9jF6uz7BvUT4O1HA+SeH+c81hKpaw2YdJuBHHgnI7wjySFDZObLps9siAAwM" ..
	"BfrsbdrBEs40v87Dl75M43I3nJJ+fiTFIdlK5IXAFktwywTVhf8zuxfPEvAwGL/HGrp1aiPNPP9+AV3MyBDw8OxePKsx5F0OMvHuSiW/qfL0Ao4fTfL3m1/n" ..
	"xmNJrinMFDW/zo0t4/xYooGWvB6EXEugYQEOj/BBAN+Rf43P0V58eHhUf4UPtWs/YaDAM/zO4RH+2dVj9I4CEd536ssS4Y+Vqvklwjgxmk3MUU0Cjmex0cVH" ..
	"ugmQAEgMtIwzEg10xUZLUOmH4qESTKtYAMILAG4vw/3dLs9V2qII+DoYVx1g41WW8PVKdXsuNdIYA5ftbDpCwKoou5RFloAsfLGIAtEXwYhWAvnJs/33sWuR" ..
	"6eBIprNyN59FUuxzXSAXLly4cOHChYtdDXIfgey7d3KIJAxg4xjfAgtoVeozm98NqlVJTu91SqiZ74gA0ojS+/kVz7pr7dG5Q862L61PtwdF8ElICDLBh4Iz" ..
	"yMRYYsKEl2jUTDM9M9UnTJB9S7UKwaW+/HA2kx8A/PJrOwKSwI/WXWt3JPium+84WTvfnskyTzEjxrndv8GCS4Lya/Es81TtfHumbr7D0GH6Un0H7EapPgbr" ..
	"6wD8xokQiItJUIwlEPVQ48XuW1AG/DpfMwSzmn9Dw/cl6tLtrXoOhchCALssQV2m0883sgMSpJAxorGfwYO1c21R2uttnQucW9DxsZPl+qELq1UUrANokh8A" ..
	"fGCOc/LEAFyUDXM1/YPEeE7PtXZZgrrrbSFpLTvFFs56MCEkrWWn6tPtQR2X+8r1PAutjNectuMoJ0+Ami7a1tC5VG8n+yVfuVeUv8/eXYxGYwqtZ7Oy9pFu" ..
	"DWnVEtRdbwtJElI2PQpflnmqPt3+BVsbbTMmvd7cglc2i0GQue5EFmIAjtppCUr1drJf8pV7RVVqTCGTXy5/QjMeFr7hpCWoy3T6JQkjdj+PLHOqLtNp22/r" ..
	"9SKar4KRFwRT49iVReLxE11gjukwZQtgaqUnLm7ShPneTl4iezVFURYjyzwl94qKbbophX38FiyD5ZiimPwHqm4LTQd6lurS7asS8ws6hcCQJeAb2QGQI+6I" ..
	"j29kB6BxEs4AluwYxIIFoCFquhgFAE6eGABzXKcf55fjjZI+YDH5g5mYL5iJ2fKD5Md20srY6RKWIr8cE/wYEI7l/gEP/PaZg3ZYgrp0e5TtPN9dIibIpXVt" ..
	"sCgiRvIn4LKi+WzdugWgpp+a0nQ5N8jw3he/QRIgmIk15AngUGC0TEW7HFlld6NWdsdKTKGo+a+1Pwag5rY7afhX9+YqmwFA9ubacTVVptcSMCt0frE1DuOz" ..
	"gC1HNENZERnLrpRpwqSiPoifnDVBfqOPjAB+aGXto5SjQiAgwhIGCfj8OvmF8u8qVCO/JOTcxI8/RE1duv2KLKWPSWDNuqdaQiC7h3ZYxnwJljuV4rD6dHvQ" ..
	"KTfXtADoXAfYgOh8ic3pQM9SMBMLrax9PAFw0EkhkLMzmt9db3bHTEyhh/wAIIGrwQgb/Y5qQiDCFmFf9hKF5KB3QkkIsswRwFypluIzx5EU++3JAhkhfxkx" ..
	"HehZOlB1WwigGQB5IfBt1/04tWKsl/xWoRgTSJbrly57iUIFml3xhBSxfXGG1SyQYDZDcasKQaaDz2v0CdOV3eES1diUYopykX+zEHwlXBSg3mkH+WVXKqWW" ..
	"ELEyV3OSubgyRaLBYPVBe7JAu9sS6IopCgivFFOUm/wbQkDND/+ho7DBn5YFWEbpEouGyK9zrvLHADsHeenfnvozerM7emOKgkC/4LtVHJR8ezPktwOLCgJ6" ..
	"p3E9tUOglhffyVCybHOH+q8IEg05Na8g0dCv7u0raOhHM2paB8ito8iCsGyN/KpzaZO/1Nlj5bPKO98CVBL5jWZ39JwHUMl2Xam71g67XSFBoqG5Q/1XNgem" ..
	"vMTKts2XZU7Vp9sbZMKH8gJhRvMTs+nf7lITlbSql57IWVytynU7zgLcqpp/uyxBKfLn3tBs3pEXguBsTf+0FbeHyUC/iN0cA+ghv1Jd+Tz01ojU/eMZXDE2" ..
	"KgR6LAEx3iXmHGEF4VE9C2Gq5AfgAQaz2u1Q1y2BHA+Y8vm9ZL6FrFENfwvEAEQVpfl1ZnecsgQC0S/n6y7849yhl8fmDr08Nlfb/y0BubZJZsmfd2d0FpTy" ..
	"ZZlTZslPjEWFVeByNvFY3BEWIK8R83+XQ8Pbm92x3xIAyJWA/+2pp0SRb6Rr+xJeT9Xwmrj2bbPkXyenQHHW14LUdKaHSYgpmNYekPN7keS5BivRAiwDuT0p" ..
	"xWSwS/PnxzZSOq/SYgIAqLve8U1RFC/mD8v/5r4X37FKfmD95NmkU9+JGJNyE+xSQWwcQC+cLa+4CEa3PFfFWYAeAF1Z5qma+TZHJsjK7iOT9Y6JVqs9mLUE" ..
	"ddc7XpUk6XtWfX5Fku71RnktOw1YWhkuqeBorzeqkeGJQaGzvJrvT4RWuUL2zo0B0rUX4kTU66R2lsfuTtdeiO/U7JCT5AeAucC5BUFAxPZsC1FI5+F4oxGi" ..
	"afIXW4BlB6Re6bZLkny+pl9RA+xmTAd6lmrm26eg3QnGEvnXheD+CxN119saJAkJGzhRvEmuYsi/2QIwRZSIaTv52a3eawS5/rf6zl1YJX+hEAhV3qCVmIAY" ..
	"k0KVN1ip5N9kAeQzun6XbpUFuVF0Wclf6A4BCNWl26MscZwpd1hIj6vJJMTm60oHvJVC/koLgl2UgMS0pLK1vuCH9AzPHjp/xYl7kLszDsorvxFihJjIB7Ds" ..
	"ktGMvJViwkuUmK117rSXneR34WLHIJzkSDjJEfdJuHDhwoULFy5cWI8p7BqIUyf8kPg0OF86mwbtrB2aibFPWEELCCG5zHUQG3tSpokwDcaEdACjgR57++BG" ..
	"UuwTGUfACDEjSIC/uIw3AQsMLBBhGoQJD2HS7ce7SwSAx586Cy61gGVdCGTin2YgrvMjSwT0SAfQa1UQIin2iyK62GTJEAIGPR50Wzm07aLCBYCTT01B6ZAz" ..
	"USs1Xhw0Tf5OjpKEszC3+3CJgdZAn7m9581vcAiEEVg/47rk9aAh0aB54MTFNkCwSP4ep8i/2MFn5Xo7ZgnoI2DEbMtSIktzb7oPUbS/2rKLbRYATv11EEon" ..
	"iKxq/g6Os8KeIAYmWUCABQQY2sv0JGEg08Exw9/PzvjI7cV2C1oAUYw65vZA5WCEgGjgHC0EztGC3pNYBJzNdHLIyH14PYjAnlNKy/JYLm4xF6hkLUY18vP4" ..
	"CdWmGpkY+2SfXxn71OvCK1kIkjCSienvkJ5ooGmvB0ECTB9IJ2DI60HQ9f8rF1b2AgUNuQHjJ6KQj9sptldaRVzL76ZVjGQ6uRUAiEvU5JQtRN6aQFovoe3D" ..
	"CmLQmU2KpDhP3GgkxTFRRIiBEBhBuYFE8dbkGTCWQJgmYMLjwUQ+DVowlotbSABMkV9+JQqgdYv2X9mIKRiYXHdxcmXLj8hvhIhV6sKrWAgCTmdi3KMnPZoV" ..
	"MRVO8qDHg16ZvAkYrGsfSXFQFHE6KyIKNw645QRgBjoOaGwl//pnN+OTIj9ZWZPDgoUwZAUYiGZFRMNJXgAwQcAEC1jwEBaLc/uRFPtFxudZQpBy1jGUFd3t" ..
	"5beyAEyUEgBOPrV5727po5wTW16Rikpm7zPZA0rDQlAucxU3NiT8AKIMRCEBWQDNSS62GIXXu7j1g2Ayf1TOQz0lXvWX0OT+TCf7S/r65uEzuzbgYpdbAE5F" ..
	"fcAnPojostAaqZcaLi6U0MwPGdHkVkASugDrlSFc7CILwOMnuiCu/i9Ezlgg/ww1/TSmpJnL+L39mc7K7xTpokIEoKANqhX0UtNPgxX0zbUEzs4CAYsu1Xao" ..
	"AOhug0rCc8hV9irM8MwA6IWHAiqaPx84zpTrSzOwGHhRPS/vrgS7MYAB8lMrNf67VZ96GgVxgOI6gNr9EkbhQTzwIk1nOjgCIFbyczq2UCQaaFrO48cZMFWf" ..
	"n4Ahjwdxdzt05YIskx8APBQoFdgagbz1eT3bwwICBesAftJYB2BgKNBH0VLjQkIUgB+E6byAaN1P4eptJMU+dyV4F1kA493f9y1ZvpN9SPAKetZr7xtdBxBK" ..
	"5/YD52gQJjI+7krwLrUAhslvcffnJm3dwfH1naCECSZsrOhq9JbV27xOLwqLsRKwABMrwYXHJosbPLuoQAHYTvIDuf1AWMECmahHWegy2S0AdsAVgArPAvEb" ..
	"J+LbSX4AkDepRU1JstY2ahculASAU1EfiLu2k/zrQtBHCRZg5iB9xOihFxcujO8FcpD8hYErA88Z/iC7pdVdmBAAahhcAlFrJZC/wBL0sIAGNrIYxbZup3BX" ..
	"gneTBaDGi4OqQlBG8hdYggkcgJ+Bbp2CYFsQ7K4E70IXSFEItoH8hYFxoI/iugTBix675nXPBO8OlEzNbTrFtY3kV4K8uhsn5Bo25Hv1yi1MbYfVlWAXOxCc" ..
	"ivpy+/8rF5lnOOhua3bhwoULk/h/I6KPkymeOjEAAAAASUVORK5CYII="

local function b64decode(data)
	local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local map = {}
	for i = 1, 64 do map[chars:byte(i)] = i - 1 end
	local out, n, buf, bits = {}, 0, 0, 0
	for i = 1, #data do
		local v = map[data:byte(i)]
		if v then
			buf = buf * 64 + v
			bits = bits + 6
			if bits >= 8 then
				bits = bits - 8
				local p = 2 ^ bits
				n = n + 1
				out[n] = string.char(math.floor(buf / p))
				buf = buf % p
			end
		end
	end
	return table.concat(out)
end

local function applyIcon(btn, key, size)
	local idx = ICONS[key]
	local sheet = IC.sheets[1]
	if not idx or not sheet or not btn or not btn.Parent then return end
	if btn:FindFirstChild("IxIcon") then return end
	local img = Instance.new("ImageLabel")
	img.Name = "IxIcon"
	img.BackgroundTransparency = 1
	img.Image = sheet
	img.ImageRectOffset = Vector2.new((idx % ATLAS_COLS) * 32, math.floor(idx / ATLAS_COLS) * 32)
	img.ImageRectSize = Vector2.new(32, 32)
	img.Size = UDim2.fromOffset(size, size)
	img.AnchorPoint = Vector2.new(0, 0.5)
	img.ZIndex = btn.ZIndex + 1
	img.Parent = btn
	local pad = btn:FindFirstChildOfClass("UIPadding")
	if not pad then
		pad = Instance.new("UIPadding")
		pad.Parent = btn
	end
	local newPad = pad.PaddingLeft.Offset + size + 5
	pad.PaddingLeft = UDim.new(0, newPad)
	-- UIPadding also moves the children, so cancel it: the icon sits 4px from the real left edge
	img.Position = UDim2.new(0, 4 - newPad, 0.5, 0)
	local hl = btn:FindFirstChild("Hl")
	if hl and hl:IsA("GuiObject") then
		hl.Position = UDim2.new(0, -newPad, hl.Position.Y.Scale, hl.Position.Y.Offset)
		hl.Size = UDim2.new(1, newPad + pad.PaddingRight.Offset, hl.Size.Y.Scale, hl.Size.Y.Offset)
	end
end

-- X.addIcon(button, "copy", 16): small icon on the left of a button.
-- The icons are built into the script (no extra files to download).
function X.addIcon(btn, key, size)
	size = size or 16
	if IC.sheets[1] then
		applyIcon(btn, key, size)
	else
		IC.pending[#IC.pending + 1] = { btn, key, size }
	end
end

task.spawn(function()
	if not (writefile and isfile and getcustomasset) then return end
	pcall(function()
		if makefolder and not (isfolder and isfolder("InstanceX")) then makefolder("InstanceX") end
	end)
	local path = "InstanceX/icons_v1.png"
	if not isfile(path) then
		local okD, data = pcall(b64decode, ATLAS_B64)
		if okD and #data > 100 then pcall(writefile, path, data) end
	end
	if isfile(path) then
		local ok, asset = pcall(getcustomasset, path)
		if ok and asset then IC.sheets[1] = asset end
	end
	IC.loaded = true
	for _, p in ipairs(IC.pending) do pcall(applyIcon, p[1], p[2], p[3]) end
	IC.pending = {}
end)

do
	local R0 = getgenv and getgenv().__RPP
	local M0 = R0 and R0.Main
	if M0 then
		M0.IconHook = X.addIcon
		for _, q in ipairs(M0.IconQ or {}) do pcall(X.addIcon, q[1], q[2], q[3]) end
		M0.IconQ = {}
	end
end
-- tab icons
for name, key in pairs({ Anim = "anim", VFX = "vfx", SFX = "sfx", OBJ = "obj", Model = "obj", Search = "search", Saved = "saved", NPC = "npc", Design = "design", Filters = "filters", Settings = "settings", Console = "console", Explorer = "explorer" }) do
	if tabButtons[name] then X.addIcon(tabButtons[name], key, 14) end
end

-- ===== file helpers =====
function X.writeScriptFile(code, nm, dir)
	if not writefile then return false, "this executor cannot write files" end
	nm = tostring(nm or "Script"):gsub("[^%w%-_ %.]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	nm = nm:gsub("%.lua$", ""):gsub("%.txt$", "")
	if nm == "" then nm = "Script" end
	dir = dir or "RecorderPP_Scripts"
	pcall(function()
		if makefolder and not (isfolder and isfolder(dir)) then makefolder(dir) end
	end)
	local path = dir .. "/" .. nm .. ".lua"
	if isfile then
		local n = 1
		while isfile(path) and n < 500 do
			n = n + 1
			path = dir .. "/" .. nm .. " (" .. n .. ").lua"
		end
	end
	local ok, err = pcall(writefile, path, code)
	if ok then return true, path end
	return false, tostring(err)
end

-- ===== movement =====
local MV = {}
X.mv = MV
local LOCO = { "idle", "walk", "run", "jump", "fall", "climb", "swim", "swimidle", "sit" }
local LOCO_SET = {}
for _, n in ipairs(LOCO) do LOCO_SET[n] = true end
local LOCO_WORDS = {
	{ "swimidle", "swimidle" }, { "swim", "swim" }, { "idle", "idle" }, { "walk", "walk" }, { "sprint", "run" },
	{ "run", "run" }, { "jump", "jump" }, { "fall", "fall" }, { "climb", "climb" }, { "sit", "sit" },
}

local function numOf(id)
	return tostring(id or ""):match("%d+")
end

local function hasAny(s, list)
	for _, w in ipairs(list) do
		if s:find(w, 1, true) then return true end
	end
	return false
end

-- returns "loco", slot  /  "auto", "wall"|"edge"  /  "tool"  /  nil
local function classify(name)
	local n = tostring(name or ""):lower()
	if n == "" then return nil end
	local okc, cat = pcall(K.animCat, { id = "", name = n, path = n })
	if not okc then cat = "Other" end
	if cat == "Hits" or cat == "Emotes" or cat == "Cutscenes" then return nil end
	if cat == "Attacks" or cat == "Movesets" or cat == "Block" then return "tool" end
	if n:find("wall", 1, true) and hasAny(n, { "climb", "run", "hang", "walk", "slide", "cling", "grab", "jump" }) then return "auto", "wall" end
	if hasAny(n, { "ledge", "edge", "mantle", "vault", "pullup", "pull up", "pull_up", "climbup", "climb up", "climb_up" }) then return "auto", "edge" end
	for _, w in ipairs(LOCO_WORDS) do
		if n:find(w[1], 1, true) then return "loco", w[2] end
	end
	if cat == "Movement" then return "tool" end
	return nil
end

function MV.scan(charArg)
	local res = { loco = {}, auto = {}, tools = {} }
	local seenAuto, seenTool = {}, {}
	local char = charArg or lp.Character
	local function addLoco(slot, id, name, src)
		local n = numOf(id)
		if not n or n == "0" or res.loco[slot] then return end
		res.loco[slot] = { id = id, name = name, src = src }
	end
	local function addAuto(kind, id, name, src)
		local n = numOf(id)
		if not n or n == "0" or seenAuto[n] then return end
		seenAuto[n] = true
		res.auto[#res.auto + 1] = { kind = kind, id = id, name = name, src = src }
	end
	local function addTool(id, name, src)
		local n = numOf(id)
		if not n or n == "0" or seenTool[n] then return end
		seenTool[n] = true
		res.tools[#res.tools + 1] = { id = id, name = name, src = src }
	end
	local function route(id, name, src)
		local group, slot = classify(name)
		if group == "loco" then addLoco(slot, id, name, src)
		elseif group == "auto" then addAuto(slot, id, name, src)
		elseif group == "tool" then addTool(id, name, src) end
	end

	-- 1. the Animate script (run, walk, idle, jump, fall, climb, ...)
	local animate = char and char:FindFirstChild("Animate")
	if animate then
		for _, folder in ipairs(animate:GetChildren()) do
			local slot = folder.Name:lower()
			if LOCO_SET[slot] then
				for _, a in ipairs(folder:GetChildren()) do
					if a:IsA("Animation") and a.AnimationId ~= "" then
						addLoco(slot, a.AnimationId, folder.Name, "Animate")
						break
					end
				end
			end
		end
	end
	-- 2. tracks playing right now
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
			if tr.Animation then route(tr.Animation.AnimationId, tr.Name, "playing") end
		end
	end
	-- 3. what the recorder logged from your character
	for id, lbl in pairs(animLabel) do
		local tn, owner = tostring(lbl):match("^(.-) / (.+)$")
		if tn and owner and (owner == lp.Name or (char and owner == char.Name)) then route(id, tn, "recorder") end
	end
	-- 4. animations inside your tools
	local function fromTools(container)
		if not container then return end
		for _, t in ipairs(container:GetChildren()) do
			if t:IsA("Tool") then
				for _, a in ipairs(t:GetDescendants()) do
					if a:IsA("Animation") and a.AnimationId ~= "" then
						addTool(a.AnimationId, (a.Name == "Animation" or a.Name == t.Name) and t.Name or (t.Name .. " " .. a.Name), "tool")
					end
				end
			end
		end
	end
	fromTools(lp:FindFirstChildOfClass("Backpack"))
	fromTools(char)
	-- 5. Animation objects stored in the game (wall climb, edge climb, dash, ...)
	local boxes = { game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer"), lp:FindFirstChild("PlayerScripts"), char }
	local count = 0
	for _, box in ipairs(boxes) do
		local okd, list = pcall(function() return box:GetDescendants() end)
		if okd then
			for _, a in ipairs(list) do
				count = count + 1
				if count % 2500 == 0 then task.wait() end
				if a:IsA("Animation") and a.AnimationId ~= "" then route(a.AnimationId, a.Name, "game") end
			end
		end
	end
	return res
end

local function cleanName(s)
	s = tostring(s or "Move"):gsub("[^%w _%-]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" then s = "Move" end
	return s:sub(1, 30)
end

function MV.idsOnly(scan)
	local L = { "-- Instance X | Movement animation ids on your character", "" }
	local function add(s) L[#L + 1] = s end
	add("-- Automatic movement (no button needed)")
	for _, slot in ipairs(LOCO) do
		local e = scan.loco[slot]
		if e then add(string.format("--   %-10s %s", slot, e.id)) end
	end
	for _, e in ipairs(scan.auto) do
		add(string.format("--   %-10s %s   (%s)", e.kind == "wall" and "wall climb" or "edge climb", e.id, e.name))
	end
	add("")
	add("-- Tools / moves")
	for _, e in ipairs(scan.tools) do add(string.format("--   %-18s %s", cleanName(e.name), e.id)) end
	add("")
	add("local IDS = {")
	for _, slot in ipairs(LOCO) do
		local e = scan.loco[slot]
		if e then add(string.format("\t%s = %q,", slot, tostring(e.id))) end
	end
	for _, e in ipairs(scan.auto) do add(string.format("\t[%q] = %q,", cleanName(e.name), tostring(e.id))) end
	for _, e in ipairs(scan.tools) do add(string.format("\t[%q] = %q,", cleanName(e.name), tostring(e.id))) end
	add("}")
	add("return IDS")
	return table.concat(L, "\n")
end

local MV_RUNTIME = [===[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local lp = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
if env.StopInstanceXMovement then pcall(env.StopInstanceXMovement) end

-- absolute time of every frame
for _, a in pairs(ANIMS) do
	local t = 0
	a.times = {}
	for i, f in ipairs(a.frames) do
		t = t + f[1]
		a.times[i] = t
	end
	a.len = math.max(a.times[#a.times] or 0, 0.05)
end

local conns, alive = {}, true
local char, hum, root, animate
local motors = {}
local take = false
local cur, shot
local pose = {}
local blendFrom, blendT = nil, 1
local lastEdge = 0
local detached, shotDisabled = {}, false

local function notify(text)
	print("[Instance X Movement] " .. text)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Movement", Text = text, Duration = 4 })
	end)
end

-- while one of your moves plays the game's Animator is taken off the character (it would overwrite the joints
-- every frame), and it is put back afterwards
local function detachAnimators()
	if not hum then return end
	for _, d in ipairs(hum:GetChildren()) do
		if d:IsA("Animator") then
			detached[#detached + 1] = d
			d.Parent = nil
		end
	end
end

local function reattachAnimators()
	if #detached == 0 or not hum or not hum.Parent then detached = {} return end
	for _, a in ipairs(hum:GetChildren()) do
		if a:IsA("Animator") then a:Destroy() end
	end
	for _, a in ipairs(detached) do a.Parent = hum end
	detached = {}
end

local function sample(a, t, out)
	local fr, times = a.frames, a.times
	local n = #fr
	if n == 0 then return end
	if t >= times[n] then
		for k, v in pairs(fr[n][2]) do out[k] = v end
		return
	end
	local i = 1
	while i < n and times[i + 1] <= t do i = i + 1 end
	local f1, f2 = fr[i], fr[i + 1]
	if not f2 or not SMOOTH then
		for k, v in pairs(f1[2]) do out[k] = v end
		return
	end
	local span = math.max(times[i + 1] - times[i], 1e-6)
	local al = math.clamp((t - times[i]) / span, 0, 1)
	for k, v in pairs(f2[2]) do
		local from = f1[2][k]
		out[k] = from and from:Lerp(v, al) or v
	end
end

local function speedOf()
	local v = root.AssemblyLinearVelocity
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

local function rayParams()
	local p = RaycastParams.new()
	p.FilterDescendantsInstances = { char }
	p.FilterType = Enum.RaycastFilterType.Exclude
	return p
end

local function wallHit()
	local md = hum.MoveDirection
	if md.Magnitude < 0.1 then return false end
	local r = workspace:Raycast(root.Position, md.Unit * 2.6, rayParams())
	return r ~= nil and math.abs(r.Normal.Y) < 0.35
end

local function edgeCheck()
	local md = hum.MoveDirection
	if md.Magnitude < 0.1 then return false end
	local dir = md.Unit
	local params = rayParams()
	local base = root.Position
	local wall = workspace:Raycast(base, dir * 2.4, params)
	if not wall or math.abs(wall.Normal.Y) > 0.35 then return false end
	local top = base + Vector3.new(0, 3.4, 0)
	if workspace:Raycast(top, dir * 2.4, params) then return false end
	local down = workspace:Raycast(top + dir * 1.8, Vector3.new(0, -4.2, 0), params)
	return down ~= nil and down.Position.Y > base.Y - 0.5
end

local S = Enum.HumanoidStateType
local function pick()
	local st = hum:GetState()
	if st == S.Dead or st == S.Physics or st == S.Ragdoll or st == S.FallingDown or st == S.PlatformStanding or st == S.GettingUp then
		return nil
	end
	if st == S.Seated then
		if SLOTS.sit then return SLOTS.sit, true end
		return nil
	end
	if st == S.Swimming then
		if speedOf() > 1 and SLOTS.swim then return SLOTS.swim, true end
		if SLOTS.swimidle then return SLOTS.swimidle, true end
		return nil
	end
	if st == S.Climbing then
		if SLOTS.climb then return SLOTS.climb, true end
		return nil
	end
	if st == S.Freefall or st == S.Jumping then
		if AUTO_WALL and wallHit() then return AUTO_WALL, true end
		if st == S.Jumping and SLOTS.jump then return SLOTS.jump, false end
		if SLOTS.fall then return SLOTS.fall, true end
		if SLOTS.jump then return SLOTS.jump, false end
		return nil
	end
	local sp = speedOf()
	if sp < 0.6 then
		if SLOTS.idle then return SLOTS.idle, true end
		return nil
	end
	if SLOTS.run and (sp >= RUN_FROM or not SLOTS.walk) then return SLOTS.run, true end
	if SLOTS.walk then return SLOTS.walk, true end
	if SLOTS.run then return SLOTS.run, true end
	return nil
end

local function snapshot()
	blendFrom = {}
	for k, v in pairs(pose) do blendFrom[k] = v end
	blendT = 0
end

local function startPlay(key, loop, once)
	local a = ANIMS[key]
	if not a or a.rig ~= hum.RigType.Name then return false end
	if cur and cur.key == key then
		cur.loop = loop
		return true
	end
	snapshot()
	cur = { key = key, a = a, t = 0, loop = loop, once = once }
	return true
end

-- stops the default / low priority animations so they do not fight ours.
-- returns true when the game itself is playing an Action animation (an attack, ...)
local function gameBusy()
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then return false end
	local busy = false
	for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
		local pv = tr.Priority.Value
		-- only a one-shot Action animation (an attack, ...) hands control back to the game;
		-- looping ones are the game's own idle / walk and are stopped like the rest
		if pv >= 2 and pv <= 5 and not tr.Looped then
			if tr.WeightCurrent > 0.05 then busy = true end
		elseif take then
			pcall(function() tr:Stop(0) end)
		end
	end
	return busy
end

local function setup(c)
	char = c
	hum = c:WaitForChild("Humanoid", 10)
	root = c:WaitForChild("HumanoidRootPart", 10)
	motors, cur, shot, pose, blendFrom, blendT = {}, nil, nil, {}, nil, 1
	if not hum or not root then return end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("Motor6D") and not motors[d.Name] then motors[d.Name] = d end
	end
	local active = false
	for _, key in pairs(SLOTS) do
		if ANIMS[key] and ANIMS[key].rig == hum.RigType.Name then active = true end
	end
	if AUTO_WALL and ANIMS[AUTO_WALL] and ANIMS[AUTO_WALL].rig == hum.RigType.Name then active = true end
	if AUTO_EDGE and ANIMS[AUTO_EDGE] and ANIMS[AUTO_EDGE].rig == hum.RigType.Name then active = true end
	take = TAKE_OVER and active
	animate = c:FindFirstChild("Animate")
	if take and animate then pcall(function() animate.Disabled = true end) end
	local wrong = 0
	for _, a in pairs(ANIMS) do
		if a.rig ~= hum.RigType.Name then wrong = wrong + 1 end
	end
	if wrong > 0 then
		notify(wrong .. " animation(s) were captured on another rig than your character (" .. hum.RigType.Name .. ") and cannot play - copy again with Convert to " .. hum.RigType.Name)
	end
end

local function startShot(a)
	snapshot()
	shot = { a = a, t = 0 }
	if animate and not take then
		shotDisabled = true
		pcall(function() animate.Disabled = true end)
	end
	detachAnimators()
end

local function endShot()
	reattachAnimators()
	if shotDisabled and animate then pcall(function() animate.Disabled = false end) end
	shotDisabled = false
end

local function makeTool(def)
	local tool = Instance.new("Tool")
	tool.Name = def.name
	tool.ToolTip = def.name
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	local function trigger()
		if not alive or not hum or hum.Health <= 0 or shot then return end
		local a = ANIMS[def.key]
		if not a then return end
		if a.rig ~= hum.RigType.Name then
			notify(def.name .. " was captured on " .. tostring(a.rig) .. " but your character is " .. hum.RigType.Name)
			return
		end
		startShot(a)
	end
	tool.Activated:Connect(trigger)
	-- one tap on the hotbar plays it (phones): the tool is put away again right after
	tool.Equipped:Connect(function()
		trigger()
		task.defer(function()
			pcall(function() if hum and tool.Parent == char then hum:UnequipTools() end end)
		end)
	end)
	return tool
end

local function giveTools()
	local bp = lp:FindFirstChildOfClass("Backpack") or lp:WaitForChild("Backpack", 10)
	if not bp then return end
	for _, def in ipairs(TOOLS) do
		if not bp:FindFirstChild(def.name) and not (char and char:FindFirstChild(def.name)) then
			local tl = makeTool(def)
			tl.Parent = bp
		end
	end
end

local function resetPose()
	for name in pairs(pose) do
		local m = motors[name]
		if m then m.Transform = CFrame.new() end
	end
	pose = {}
end

table.insert(conns, RunService.Heartbeat:Connect(function(dt)
	if not alive or not hum or not hum.Parent or not root or not root.Parent then return end
	if hum.Health <= 0 then return end
	local busy = gameBusy()

	if shot then
		shot.t = shot.t + dt
		if shot.t > shot.a.len then
			shot = nil
			endShot()
		else
			detachAnimators()
		end
	end

	if not shot then
		if busy or not take then
			cur = nil
			if next(pose) then resetPose() end
			return
		end
		if cur and cur.once and cur.t < cur.a.len then
			-- finish the edge climb
		else
			local st = hum:GetState()
			if AUTO_EDGE and (st == S.Freefall or st == S.Jumping) and os.clock() - lastEdge > 1.5 and edgeCheck() then
				if startPlay(AUTO_EDGE, false, true) then lastEdge = os.clock() end
			else
				local key, loop = pick()
				if key then
					if not startPlay(key, loop, false) then cur = nil end
				else
					cur = nil
				end
			end
		end
	end

	local play = shot or cur
	if not play then
		if next(pose) then resetPose() end
		return
	end
	if play == cur then
		cur.t = cur.t + dt
		if cur.loop and cur.t > cur.a.len then cur.t = cur.t % cur.a.len end
	end

	local out = {}
	sample(play.a, play.t, out)
	if blendT < 1 then
		blendT = math.min(blendT + dt / math.max(BLEND, 0.01), 1)
		for k, v in pairs(out) do
			local f = blendFrom and blendFrom[k]
			if f then out[k] = f:Lerp(v, blendT) end
		end
		if blendFrom then
			for k, f in pairs(blendFrom) do
				if out[k] == nil then out[k] = f:Lerp(CFrame.new(), blendT) end
			end
		end
	end
	for name, cf in pairs(out) do
		local m = motors[name]
		if m then m.Transform = cf end
	end
	for name in pairs(pose) do
		if out[name] == nil and motors[name] then motors[name].Transform = CFrame.new() end
	end
	pose = out
end))

table.insert(conns, lp.CharacterAdded:Connect(function(c)
	task.spawn(function()
		setup(c)
		giveTools()
	end)
end))

env.StopInstanceXMovement = function()
	alive = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	for _, m in pairs(motors) do pcall(function() m.Transform = CFrame.new() end) end
	pcall(reattachAnimators)
	if animate then pcall(function() animate.Disabled = false end) end
	env.StopInstanceXMovement = nil
end

task.spawn(function()
	setup(lp.Character or lp.CharacterAdded:Wait())
	giveTools()
	local nTools = 0
	for _ in ipairs(TOOLS) do nTools = nTools + 1 end
	notify("Movement loaded" .. (nTools > 0 and (" - tap a tool in your hotbar to play it (" .. nTools .. ")") or ""))
end)
]===]

function MV.build(scan, opts, want, fails, cb)
	local head, body = {}, {}
	local function h(s) head[#head + 1] = s end
	local function b(s) body[#body + 1] = s end
	local emitted = {}
	local rigSeen = {}
	local function data(idStr)
		local n = numOf(idStr)
		if emitted[n] ~= nil then return emitted[n] end
		local raw = want[n]
		local d = raw and details[raw]
		if not d then emitted[n] = false return false end
		local okS, c = pcall(K.simplified, raw)
		if not okS or not c or not c.joints or not c.joints[1] then emitted[n] = false return false end
		local joints, rig = c.joints, d.rig
		if opts.target and opts.target ~= rig then
			local okC, conv = pcall(X.convert, joints, rig, opts.target)
			if okC and conv and conv[1] then joints, rig = conv, opts.target end
		end
		rigSeen[rig] = true
		local base = joints[1].frames
		b(string.format("ANIMS[%q] = { rig = %q, looped = %s, frames = {", n, tostring(rig), tostring(d.looped and true or false)))
		for i = 1, #base do
			local dt = i > 1 and (base[i][1] - base[i - 1][1]) or 0
			local parts = {}
			for _, j in ipairs(joints) do
				local f = j.frames[i]
				if f then parts[#parts + 1] = string.format("[%q]=%s", j.name, K.cfStr(f[2])) end
			end
			b(string.format("{%s,{%s}},", K.num(dt), table.concat(parts, ",")))
		end
		b("} }")
		emitted[n] = true
		return true
	end

	local slots, wallKey, edgeKey = {}, nil, nil
	local tools, usedNames = {}, {}
	if opts.loco then
		for _, slot in ipairs(LOCO) do
			local e = scan.loco[slot]
			if e and data(e.id) then slots[#slots + 1] = string.format("%s = %q", slot, numOf(e.id)) end
		end
		for _, e in ipairs(scan.auto) do
			if data(e.id) then
				if e.kind == "wall" and not wallKey then wallKey = numOf(e.id)
				elseif e.kind == "edge" and not edgeKey then edgeKey = numOf(e.id)
				else tools[#tools + 1] = { name = cleanName(e.name), id = e.id } end
			end
		end
	end
	if opts.tools then
		for _, e in ipairs(scan.tools) do tools[#tools + 1] = { name = cleanName(e.name), id = e.id } end
	end
	local toolLines = {}
	for _, t in ipairs(tools) do
		if data(t.id) then
			local nm = t.name
			local k = 1
			while usedNames[nm] do
				k = k + 1
				nm = t.name .. " " .. k
			end
			usedNames[nm] = true
			toolLines[#toolLines + 1] = string.format("\t{ name = %q, key = %q },", nm, numOf(t.id))
		end
	end

	h("-- Instance X | Movement animations of your character (frame by frame)")
	h("-- Works in other games: no AnimationId is needed and no popup is shown.")
	h("-- Frame by frame data is below the ids. Run it once; it stays active until you rejoin")
	h("-- (stop it with getgenv().StopInstanceXMovement()).")
	h("")
	h("-- ===== ANIMATION IDS ON YOUR CHARACTER =====")
	if opts.loco then
		h("-- Automatic (no button needed):")
		for _, slot in ipairs(LOCO) do
			local e = scan.loco[slot]
			if e then h(string.format("--   %-10s %s", slot, tostring(e.id))) end
		end
		for _, e in ipairs(scan.auto) do
			h(string.format("--   %-10s %s   (%s)", e.kind == "wall" and "wall climb" or "edge climb", tostring(e.id), e.name))
		end
	end
	if opts.tools then
		h("-- Tools / moves (each one becomes a Backpack tool):")
		for _, e in ipairs(scan.tools) do h(string.format("--   %-18s %s", cleanName(e.name), tostring(e.id))) end
	end
	local rigs = {}
	for r in pairs(rigSeen) do rigs[#rigs + 1] = r end
	table.sort(rigs)
	h("-- Rig of the data below: " .. (#rigs > 0 and table.concat(rigs, ", ") or "none") .. " (it only plays on a character with the same rig; use the Convert to R6 / R15 options otherwise)")
	local nf = 0
	for n, why in pairs(fails) do
		nf = nf + 1
		if nf <= 8 then h(string.format("-- could not capture %s: %s", n, tostring(why):sub(1, 80))) end
	end
	if #body == 0 then return cb(nil, "No animation could be captured. Try again with Quality: Medium or Low, or play the movements first with the recorder open.") end
	h("")
	h("local ANIMS = {}")
	for _, l in ipairs(body) do h(l) end
	h("local SLOTS = { " .. table.concat(slots, ", ") .. " }")
	h("local AUTO_WALL = " .. (wallKey and string.format("%q", wallKey) or "nil"))
	h("local AUTO_EDGE = " .. (edgeKey and string.format("%q", edgeKey) or "nil"))
	h("local TOOLS = {")
	for _, l in ipairs(toolLines) do h(l) end
	h("}")
	h("local TAKE_OVER = " .. tostring((#slots > 0 or wallKey ~= nil or edgeKey ~= nil) and true or false))
	h("local SMOOTH = " .. tostring(opts.smooth and true or false))
	h("local BLEND = 0.12 -- seconds to blend between two animations")
	h("local RUN_FROM = 20 -- speed (studs/s) where run replaces walk (only when you have both)")
	h("")
	h(MV_RUNTIME)
	cb(table.concat(head, "\n"))
end

-- ===== frame by frame animations for a copied character / transformation =====
local COPY_RT = [==[
-- ===== animation player for the copy (frame by frame, no animation ids needed) =====
do
local RunService = game:GetService("RunService")
local model = n[1]
local jointsOf = {}
for _, d in ipairs(model:GetDescendants()) do
	if d:IsA("Motor6D") then
		if d.Part1 then
			local k = d.Part1.Name
			jointsOf[k] = jointsOf[k] or {}
			table.insert(jointsOf[k], d)
		end
	elseif d:IsA("Bone") then
		jointsOf[d.Name] = jointsOf[d.Name] or {}
		table.insert(jointsOf[d.Name], d)
	end
end
-- joints only move on a free assembly: keep just the roots anchored
for _, d in ipairs(model:GetDescendants()) do
	if d:IsA("BasePart") then d.Anchored = false end
end
for _, d in ipairs(model:GetDescendants()) do
	if d:IsA("BasePart") then
		local isRoot = d.Name == "HumanoidRootPart" or d.Name == "RootPart" or d == model.PrimaryPart
		local lonely = false
		pcall(function() lonely = #d:GetConnectedParts(false) == 0 end)
		if isRoot or lonely then
			d.Anchored = true
		else
			d.CanCollide = false
			d.Massless = true
		end
	end
end
local hum = model:FindFirstChildOfClass("Humanoid")
if hum then pcall(function() hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end) end

local function prep(a)
	if a.times then return end
	local t = 0
	a.times = {}
	for i, f in ipairs(a.frames) do
		t = t + f[1]
		a.times[i] = t
	end
	a.len = math.max(a.times[#a.times] or 0, 0.05)
end

local function sample(a, t, out)
	local fr, times = a.frames, a.times
	local cnt = #fr
	if cnt == 0 then return end
	if t >= times[cnt] then
		for k, v in pairs(fr[cnt][2]) do out[k] = v end
		return
	end
	local i = 1
	while i < cnt and times[i + 1] <= t do i = i + 1 end
	local f1, f2 = fr[i], fr[i + 1]
	if not f2 then
		for k, v in pairs(f1[2]) do out[k] = v end
		return
	end
	local span = math.max(times[i + 1] - times[i], 1e-6)
	local al = math.clamp((t - times[i]) / span, 0, 1)
	for k, v in pairs(f2[2]) do
		local from = f1[2][k]
		out[k] = from and from:Lerp(v, al) or v
	end
end

local active = {}
local base = {}
local function play(group, key, loop)
	local a = ANIMS[key]
	if not a then return end
	prep(a)
	active[group] = { a = a, t = 0, loop = (loop == nil) and a.looped or loop }
end
local function stop(group)
	if group then active[group] = nil else active = {} end
end

local conn
conn = RunService.Heartbeat:Connect(function(dt)
	if not model.Parent then
		conn:Disconnect()
		return
	end
	local out = {}
	for g, st in pairs(active) do
		st.t = st.t + dt
		if st.t > st.a.len then
			if st.loop then
				st.t = st.t % st.a.len
			elseif base[g] and ANIMS[base[g]] and ANIMS[base[g]] ~= st.a then
				-- a one-shot move ended: back to the idle that loops
				local b = ANIMS[base[g]]
				prep(b)
				active[g] = { a = b, t = 0, loop = true }
			else
				active[g] = nil
			end
		end
		local cur = active[g]
		if cur then sample(cur.a, math.min(cur.t, cur.a.len), out) end
	end
	for name, list in pairs(jointsOf) do
		local cf = out[name] or CFrame.new()
		for _, j in ipairs(list) do j.Transform = cf end
	end
end)

local gui
do
	local okP, parent = pcall(function() return (gethui and gethui()) or game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui", 5) end)
	gui = Instance.new("ScreenGui")
	gui.Name = "CopyAnimPlayer"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	if okP and parent then gui.Parent = parent end
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 230, 0, 270)
	frame.Position = UDim2.new(1, -240, 0.5, -135)
	frame.BackgroundColor3 = Color3.fromRGB(32, 32, 32)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = gui
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0, 0)
	fc.Parent = frame
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -30, 0, 24)
	title.Position = UDim2.new(0, 8, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "Copy animations"
	title.TextColor3 = Color3.fromRGB(235, 235, 235)
	title.Font = Enum.Font.SourceSansBold
	title.TextSize = 16
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = frame
	local close = Instance.new("TextButton")
	close.Size = UDim2.new(0, 24, 0, 24)
	close.Position = UDim2.new(1, -26, 0, 0)
	close.BackgroundTransparency = 1
	close.Text = "x"
	close.TextColor3 = Color3.fromRGB(235, 235, 235)
	close.Font = Enum.Font.SourceSansBold
	close.TextSize = 16
	close.Parent = frame
	close.MouseButton1Click:Connect(function() gui:Destroy() end)
	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -12, 1, -58)
	list.Position = UDim2.new(0, 6, 0, 26)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 5
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = frame
	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 3)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = list
	local order = 0
	local function add(cls, props)
		local o = Instance.new(cls)
		order = order + 1
		o.LayoutOrder = order
		for k, v in pairs(props) do o[k] = v end
		o.Parent = list
		return o
	end
	for _, g in ipairs(GROUPS) do
		add("TextLabel", { Size = UDim2.new(1, -6, 0, 18), BackgroundTransparency = 1, Text = g.name, TextColor3 = Color3.fromRGB(150, 200, 255),
			Font = Enum.Font.SourceSansBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left })
		for _, it in ipairs(g.items) do
			local b = add("TextButton", { Size = UDim2.new(1, -6, 0, 22), BackgroundColor3 = Color3.fromRGB(55, 55, 55), BorderSizePixel = 0,
				Text = it.name, TextColor3 = Color3.fromRGB(235, 235, 235), Font = Enum.Font.SourceSans, TextSize = 14 })
			b.MouseButton1Click:Connect(function() play(g.name, it.key) end)
		end
	end
	local stopAll = Instance.new("TextButton")
	stopAll.Size = UDim2.new(1, -12, 0, 24)
	stopAll.Position = UDim2.new(0, 6, 1, -30)
	stopAll.BackgroundColor3 = Color3.fromRGB(120, 55, 55)
	stopAll.BorderSizePixel = 0
	stopAll.Text = "Stop all"
	stopAll.TextColor3 = Color3.fromRGB(235, 235, 235)
	stopAll.Font = Enum.Font.SourceSansBold
	stopAll.TextSize = 14
	stopAll.Parent = frame
	stopAll.MouseButton1Click:Connect(function() stop() end)
end

local function isMoveName(nm)
	nm = nm:lower()
	for _, w in ipairs({ "walk", "run", "sprint", "fall", "jump", "climb", "swim", "land", "death", "dead" }) do
		if nm:find(w, 1, true) then return true end
	end
	return false
end
for _, g in ipairs(GROUPS) do
	local pick
	for _, it in ipairs(g.items) do
		if it.name:lower():find("idle", 1, true) then pick = it break end
	end
	if not pick then
		-- nothing is called idle: take a looping animation that is not a walk / run / fall style move
		for _, it in ipairs(g.items) do
			local a = ANIMS[it.key]
			if a and a.looped and not isMoveName(it.name) then pick = it break end
		end
	end
	if not pick and g.name == "Character" then pick = g.items[1] end
	if pick then
		base[g.name] = pick.key
		play(g.name, pick.key, true)
	end
end

model.Destroying:Connect(function()
	pcall(function() conn:Disconnect() end)
	pcall(function() gui:Destroy() end)
end)
local genvC = (getgenv and getgenv()) or _G
genvC.InstanceXCopy = { model = model, play = play, stop = stop, groups = GROUPS, gui = gui }
end
]==]

-- groups: the character + every rig inside it (transformation, armor, spider legs ...), each with its animations
function MV.charAnim(char, opts, cb, setStatus)
	local groups, byName, seen = {}, {}, {}
	local total = 0
	local function addItem(gname, label, id)
		local n = numOf(id)
		if not n or n == "0" or total >= 90 then return end
		local gk = gname .. "|" .. n
		if seen[gk] then return end
		seen[gk] = true
		local g = byName[gname]
		if not g then
			g = { name = gname, items = {} }
			byName[gname] = g
			groups[#groups + 1] = g
		end
		total += 1
		g.items[#g.items + 1] = { name = cleanName(label), id = id, n = n }
	end
	local okS, scan = pcall(MV.scan, char)
	if not okS then scan = { loco = {}, auto = {}, tools = {} } end
	for _, slot in ipairs(LOCO) do
		local e = scan.loco[slot]
		if e then addItem("Character", slot, e.id) end
	end
	for _, e in ipairs(scan.auto) do addItem("Character", e.name, e.id) end
	for _, e in ipairs(scan.tools) do addItem("Moves", e.name, e.id) end

	-- rigs inside the character: the top model under the character that holds the animator / animation
	local rigNames = {}
	local function topOf(inst)
		local cur = inst
		while cur and cur.Parent ~= char do cur = cur.Parent end
		return cur
	end
	for _, c in ipairs(char:GetChildren()) do
		if c:IsA("Model") then rigNames[c.Name] = true end
	end
	local function groupOf(inst)
		local top = topOf(inst)
		if top and top:IsA("Model") then return top.Name end
		return "Character"
	end
	local function labelFor(a)
		local lbl = animLabel[a.AnimationId]
		local tn = lbl and tostring(lbl):match("^(.-) / ")
		if tn and tn ~= "" then return tn end
		if a.Name:match("^_?MA_%d+$") or a.Name == "Animation" then return "Anim " .. (numOf(a.AnimationId) or "?"):sub(-6) end
		return a.Name
	end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Animation") and d.AnimationId ~= "" and not d:FindFirstAncestorOfClass("Tool") then
			local animate = char:FindFirstChild("Animate")
			if not (animate and d:IsDescendantOf(animate)) then addItem(groupOf(d), labelFor(d), d.AnimationId) end
		elseif d:IsA("Animator") then
			local okT, tracks = pcall(d.GetPlayingAnimationTracks, d)
			if okT then
				for _, tr in ipairs(tracks) do
					if tr.Animation and tr.Animation.AnimationId ~= "" then addItem(groupOf(d), tr.Name, tr.Animation.AnimationId) end
				end
			end
		end
	end
	for id, lbl in pairs(animLabel) do
		local tn, owner = tostring(lbl):match("^(.-) / (.+)$")
		if tn and owner and rigNames[owner] then addItem(owner, tn, id) end
	end
	if total == 0 then return cb(nil, "no animations found on this character") end

	local queue = {}
	for _, g in ipairs(groups) do
		for _, it in ipairs(g.items) do
			if not queue[it.n] then queue[#queue + 1] = it end
			queue[it.n] = it
		end
	end
	local data, fails, i = {}, {}, 0
	local function finish()
		local out, kept = {}, 0
		out[#out + 1] = "-- ===== frame by frame animations (Instance X) ====="
		out[#out + 1] = "local ANIMS = {}"
		for _, it in ipairs(queue) do
			local d = data[it.n]
			if d then
				kept += 1
				out[#out + 1] = string.format("ANIMS[%q] = { looped = %s, frames = {", it.n, tostring(d.looped))
				for _, l in ipairs(d.frames) do out[#out + 1] = l end
				out[#out + 1] = "} }"
			end
		end
		if kept == 0 then
			local why = next(fails) and tostring(select(2, next(fails))) or "nothing could be captured"
			return cb(nil, why)
		end
		out[#out + 1] = "local GROUPS = {"
		for _, g in ipairs(groups) do
			local rows = {}
			for _, it in ipairs(g.items) do
				if data[it.n] then rows[#rows + 1] = string.format("\t\t{ name = %q, key = %q },", it.name, it.n) end
			end
			if #rows > 0 then
				out[#out + 1] = string.format("\t{ name = %q, items = {", g.name)
				for _, r in ipairs(rows) do out[#out + 1] = r end
				out[#out + 1] = "\t} },"
			end
		end
		out[#out + 1] = "}"
		out[#out + 1] = COPY_RT
		local nf = 0
		for n, why in pairs(fails) do
			nf += 1
			if nf <= 6 then table.insert(out, 2, string.format("-- could not capture %s: %s", n, tostring(why):sub(1, 70))) end
		end
		cb(table.concat(out, "\n"), nil, kept)
	end
	local function nextOne()
		i += 1
		if i > #queue then return finish() end
		local it = queue[i]
		if setStatus then setStatus(string.format("Capturing animation %d/%d ...", i, #queue)) end
		local okP, res, why = pcall(X.poseData, it.id)
		if okP and res then
			data[it.n] = res
			return nextOne()
		end
		-- not downloadable here: fall back to the recorded / played joints of a normal avatar
		requestDetail(it.id, function(ok, r)
			if ok then
				local okSi, c = pcall(K.simplified, it.id)
				if okSi and c and c.joints and c.joints[1] then
					local base = c.joints[1].frames
					local lines = {}
					for k = 1, #base do
						local dt = k > 1 and (base[k][1] - base[k - 1][1]) or 0
						local parts = {}
						for _, j in ipairs(c.joints) do
							local f = j.frames[k]
							if f then parts[#parts + 1] = string.format("[%q]=%s", j.part1, K.cfStr(f[2])) end
						end
						lines[#lines + 1] = string.format("{%s,{%s}},", K.num(dt), table.concat(parts, ","))
					end
					data[it.n] = { looped = details[it.id] and details[it.id].looped and true or false, frames = lines }
				else
					fails[it.n] = "could not read the frames"
				end
			else
				fails[it.n] = (okP and why) or tostring(r)
			end
			nextOne()
		end)
	end
	task.spawn(nextOne)
end

do
	local Lg = ((getgenv and getgenv()) or _G).__RPP_Logger
	if Lg then Lg.charAnim = MV.charAnim end
end

function MV.gen(scan, opts, cb, setStatus)
	local want, order = {}, {}
	local function need(id)
		local n = numOf(id)
		if n and n ~= "0" and not want[n] then
			want[n] = id
			order[#order + 1] = n
		end
	end
	if opts.loco then
		for _, slot in ipairs(LOCO) do
			if scan.loco[slot] then need(scan.loco[slot].id) end
		end
		for _, e in ipairs(scan.auto) do need(e.id) end
	end
	if opts.tools then
		for _, e in ipairs(scan.tools) do need(e.id) end
	end
	if #order == 0 then
		return cb(nil, "Nothing found. Run, jump and climb, use your moves with the recorder open, then open this again.")
	end
	local fails, i = {}, 0
	local function nextOne()
		i = i + 1
		if i > #order then return MV.build(scan, opts, want, fails, cb) end
		local n = order[i]
		if setStatus then setStatus(string.format("Capturing %d/%d ...", i, #order)) end
		requestDetail(want[n], function(ok, res)
			if not ok then fails[n] = tostring(res) end
			nextOne()
		end, function(t)
			if setStatus then setStatus(string.format("%d/%d: %s", i, #order, tostring(t))) end
		end)
	end
	nextOne()
end

function MV.open(scan)
	local function variant(name, opts)
		return { name = name, get = function(cb, setStatus) MV.gen(scan, opts, cb, setStatus) end }
	end
	openViewer("Movement - my character", {
		variant("Movement + tools (frame by frame)", { loco = true, tools = true, smooth = true }),
		variant("Movement only", { loco = true, tools = false, smooth = true }),
		variant("Tools / moves only (tools)", { loco = false, tools = true, smooth = true }),
		variant("Exact steps (no blending)", { loco = true, tools = true, smooth = false }),
		variant("Convert to R6", { loco = true, tools = true, smooth = true, target = "R6" }),
		variant("Convert to R15", { loco = true, tools = true, smooth = true, target = "R15" }),
		{ name = "Animation ids only", get = function(cb) cb(MV.idsOnly(scan)) end },
	}, 1)
end

function MV.run()
	task.spawn(function()
		local ok, scan = pcall(MV.scan)
		if not ok then
			warn("[Instance X] movement scan failed: " .. tostring(scan))
			return
		end
		MV.open(scan)
	end)
end

do
	local page = newPage("Movement")
	local msg = Instance.new("TextLabel")
	msg.BackgroundTransparency = 1
	msg.Position = UDim2.new(0, 8, 0, 8)
	msg.Size = UDim2.new(1, -16, 0, 96)
	msg.TextWrapped = true
	msg.TextXAlignment = Enum.TextXAlignment.Left
	msg.TextYAlignment = Enum.TextYAlignment.Top
	msg.TextColor3 = C.sub
	msg.Font = Th.font
	msg.TextSize = 15
	msg.Text = "Shows every movement animation of your character (run, walk, jump, climb, wall climb, edge climb...) and your tools / moves in the code viewer, with frame by frame code that works in other games. Tip: use your movements with the recorder open first so custom ones are found."
	msg.Parent = page
	local btn = K.newButton(page, "Show my movement animations", C.green)
	btn.Position = UDim2.new(0, 8, 0, 112)
	btn.Size = UDim2.new(1, -16, 0, 34)
	btn.TextSize = 16
	btn.MouseButton1Click:Connect(MV.run)
	X.addIcon(btn, "move", 20)
	if tabButtons.Movement then X.addIcon(tabButtons.Movement, "move", 14) end
end

-- ===== save game =====
local SG = {}
X.sg = SG
local SG_RUNTIME = [===[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local lp = Players.LocalPlayer
local env0 = (getgenv and getgenv()) or _G
local BASEENV = (getfenv and getfenv()) or env0
if not game:IsLoaded() then game.Loaded:Wait() end

local REG, MODS = {}, {}
local function numOf(id) return tostring(id or ""):match("%d+") end

-- ===== animations (frame by frame) =====
for _, a in pairs(ANIMS) do
	local t = 0
	a.times = {}
	for i, f in ipairs(a.frames) do
		t = t + f[1]
		a.times[i] = t
	end
	a.len = math.max(a.times[#a.times] or 0, 0.05)
end

local function sample(a, t, out)
	local fr, times = a.frames, a.times
	local n = #fr
	if n == 0 then return end
	if t >= times[n] then
		for k, v in pairs(fr[n][2]) do out[k] = v end
		return
	end
	local i = 1
	while i < n and times[i + 1] <= t do i = i + 1 end
	local f1, f2 = fr[i], fr[i + 1]
	if not f2 then
		for k, v in pairs(f1[2]) do out[k] = v end
		return
	end
	local span = math.max(times[i + 1] - times[i], 1e-6)
	local al = math.clamp((t - times[i]) / span, 0, 1)
	for k, v in pairs(f2[2]) do
		local from = f1[2][k]
		out[k] = from and from:Lerp(v, al) or v
	end
end

local Tracks, serial = {}, 0
local motors, rigName, driven = {}, "R15", {}

local function refreshChar(c)
	motors = {}
	driven = {}
	if not c then return end
	local hum = c:WaitForChild("Humanoid", 10)
	if hum then rigName = hum.RigType.Name end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("Motor6D") and not motors[d.Name] then motors[d.Name] = d end
	end
end
task.spawn(function() refreshChar(lp.Character or lp.CharacterAdded:Wait()) end)
lp.CharacterAdded:Connect(function(c) task.spawn(refreshChar, c) end)

local function newSignal()
	local be = Instance.new("BindableEvent")
	return {
		Event = be.Event,
		Connect = function(_, f) return be.Event:Connect(f) end,
		Once = function(_, f) return be.Event:Once(f) end,
		Wait = function() return be.Event:Wait() end,
		Fire = function(_, ...) be:Fire(...) end,
	}
end

local function makeTrack(key, animInst)
	local a = ANIMS[key]
	local tr = {
		Animation = animInst, Name = animInst and animInst.Name or key, Length = a.len, Looped = a.looped,
		IsPlaying = false, Priority = Enum.AnimationPriority.Action, Speed = 1, TimePosition = 0,
		WeightCurrent = 1, WeightTarget = 1, _a = a, _t = 0, _order = 0,
	}
	tr.Stopped, tr.Ended, tr.DidLoop, tr.KeyframeReached = newSignal(), newSignal(), newSignal(), newSignal()
	function tr:GetMarkerReachedSignal() return newSignal() end
	function tr:GetTimeOfKeyframe() return 0 end
	function tr:Play(_, weight, speed)
		if speed then self.Speed = speed end
		if weight then self.WeightTarget = weight end
		self.IsPlaying = true
		self._t, self.TimePosition = 0, 0
		serial = serial + 1
		self._order = serial
		Tracks[self] = true
	end
	function tr:Stop()
		if Tracks[self] then
			Tracks[self] = nil
			self.IsPlaying = false
			self.Stopped:Fire()
			self.Ended:Fire()
		end
	end
	function tr:AdjustSpeed(s) self.Speed = s end
	function tr:AdjustWeight(w) self.WeightTarget = w end
	function tr:Destroy() self:Stop() end
	return tr
end

RunService.Heartbeat:Connect(function(dt)
	if not next(Tracks) then
		if next(driven) then
			for name in pairs(driven) do
				local m = motors[name]
				if m then m.Transform = CFrame.new() end
			end
			driven = {}
		end
		return
	end
	local list = {}
	for t in pairs(Tracks) do list[#list + 1] = t end
	table.sort(list, function(x, y)
		local px, py = x.Priority.Value, y.Priority.Value
		if px ~= py then return px < py end
		return x._order < y._order
	end)
	local out = {}
	for _, t in ipairs(list) do
		t._t = t._t + dt * t.Speed
		if t._t >= t._a.len then
			if t.Looped then
				t._t = t._t % t._a.len
				t.DidLoop:Fire()
			else
				t:Stop()
			end
		end
		if t.IsPlaying then
			t.TimePosition = t._t
			if t._a.rig == rigName then sample(t._a, t._t, out) end
		end
	end
	for name, cf in pairs(out) do
		local m = motors[name]
		if m then m.Transform = cf end
	end
	for name in pairs(driven) do
		if out[name] == nil and motors[name] then motors[name].Transform = CFrame.new() end
	end
	driven = out
end)

env0.IX_PlayAnim = function(id)
	local k = numOf(id)
	if k and ANIMS[k] then
		local t = makeTrack(k, nil)
		t:Play()
		return t
	end
end

-- LoadAnimation calls for known animations play the frame by frame copy instead
if next(ANIMS) and hookmetamethod and getnamecallmethod then
	pcall(function()
		local old
		local function hook(self, ...)
			local m = getnamecallmethod()
			if m == "LoadAnimation" then
				local a = ...
				if typeof(a) == "Instance" and a.ClassName == "Animation" then
					local k = numOf(a.AnimationId)
					if k and ANIMS[k] then return makeTrack(k, a) end
				end
			end
			return old(self, ...)
		end
		old = hookmetamethod(game, "__namecall", newcclosure and newcclosure(hook) or hook)
	end)
end

-- ===== structures =====
local function rootContainer(key)
	if key == "Workspace" then return workspace end
	if key == "ReplicatedStorage" or key == "ReplicatedFirst" then return game:GetService(key) end
	if key == "StarterGui" then return lp:WaitForChild("PlayerGui") end
	if key == "StarterPack" then return lp:WaitForChild("Backpack") end
	if key == "PlayerScripts" then return lp:WaitForChild("PlayerScripts") end
	if key == "CharacterScripts" then return lp.Character or lp.CharacterAdded:Wait() end
	return nil
end

if LIGHT and LIGHT ~= "" then
	local f = loadstring(LIGHT)
	if f then pcall(f) end
end

-- every mesh is loaded at the same time first (once per mesh, however many parts use it)
do
	local IS = game:GetService("InsertService")
	local MES = env0.__IX_MESHES
	if not MES then
		MES = {}
		env0.__IX_MESHES = MES
	end
	local seen, list = {}, {}
	for _, job in ipairs(JOBS) do
		for id in job.code:gmatch('mk%("MeshPart", "([^"]+)"%)') do
			if not seen[id] then
				seen[id] = true
				list[#list + 1] = id
			end
		end
	end
	local DCF, DRF = Enum.CollisionFidelity.Default, Enum.RenderFidelity.Automatic
	local total, nextI, running = #list, 1, 0
	for _ = 1, math.min(32, total) do
		running = running + 1
		task.spawn(function()
			while true do
				local i = nextI
				if i > total then break end
				nextI = i + 1
				local id = list[i]
				local key = id .. "|" .. tostring(DCF) .. "|" .. tostring(DRF)
				if MES[key] == nil then
					local ok, m = pcall(function() return IS:CreateMeshPartAsync(id, DCF, DRF) end)
					MES[key] = (ok and m) or false
				end
			end
			running = running - 1
		end)
	end
	local t0 = os.clock()
	while running > 0 and os.clock() - t0 < 120 do task.wait() end
end

local GUINAMES = {}
local lastY = os.clock()
for i, job in ipairs(JOBS) do
	local parent
	if job.parent == 0 then parent = rootContainer(job.root) else parent = REG[job.parent] end
	if job.gname then GUINAMES[job.gname] = true end
	local fn, err = loadstring(job.code)
	if fn then
		local ok, res = pcall(fn, parent)
		if ok and typeof(res) == "Instance" then REG[job.id] = res end
		if not ok then warn("[Instance X] part " .. i .. ": " .. tostring(res)) end
	else
		warn("[Instance X] part " .. i .. " did not compile: " .. tostring(err))
	end
	if os.clock() - lastY > 0.1 then
		task.wait()
		lastY = os.clock()
	end
end
pcall(function()
	for _, g in ipairs(lp:WaitForChild("PlayerGui"):GetChildren()) do
		if g:IsA("ScreenGui") and GUINAMES[g.Name] then g.ResetOnSpawn = false end
	end
end)

-- ===== scripts =====
local function childAt(parent, name, idx, isS)
	local n = 0
	for _, c in ipairs(parent:GetChildren()) do
		if c.Name == name and (c:GetAttribute("IX_Script") == true) == isS then
			n = n + 1
			if n == idx then return c end
		end
	end
	return nil
end

local orphans
local function placeholder(def)
	local parent = rootContainer(def.root)
	if parent then
		for i = 1, #def.path - 1 do
			local e = def.path[i]
			parent = childAt(parent, e[1], e[2], e[3])
			if not parent then break end
		end
	end
	if not parent then
		if not orphans then
			orphans = Instance.new("Folder")
			orphans.Name = "IX_Orphans"
			orphans.Parent = game:GetService("ReplicatedStorage")
		end
		parent = orphans
	end
	local ph = Instance.new(def.class == "ModuleScript" and "ModuleScript" or "LocalScript")
	ph.Name = def.name
	ph:SetAttribute("IX_Script", true)
	pcall(function() ph.Disabled = true end)
	ph.Parent = parent
	return ph
end

local function makeEnv(ph)
	return setmetatable({
		script = ph,
		require = function(x)
			local m = MODS[x]
			if m then
				if not m.done then
					m.done = true
					local ok, r = pcall(m.fn)
					if ok then m.val = r else warn("[Instance X] module " .. tostring(m.name) .. ": " .. tostring(r)) end
				end
				return m.val
			end
			return BASEENV.require(x)
		end,
	}, { __index = BASEENV, __newindex = BASEENV })
end

local queue = {}
for _, def in ipairs(SCRIPTS) do
	local ph = placeholder(def)
	local fn = loadstring(def.src, "=" .. def.name)
	if fn then
		if setfenv then pcall(setfenv, fn, makeEnv(ph)) end
		if def.class == "ModuleScript" then
			MODS[ph] = { fn = fn, name = def.name }
		elseif def.run then
			queue[#queue + 1] = { fn = fn, name = def.name }
		end
	else
		warn("[Instance X] script " .. def.name .. " did not compile")
	end
end
local lastQ = os.clock()
for _, q in ipairs(queue) do
	task.spawn(function()
		local ok, e = pcall(q.fn)
		if not ok then warn("[Instance X] " .. q.name .. ": " .. tostring(e)) end
	end)
	if os.clock() - lastQ > 0.1 then
		task.wait()
		lastQ = os.clock()
	end
end
]===]

local function genvT() return (getgenv and getgenv()) or _G end

local function longStr(s)
	s = tostring(s)
	if s:find("\0", 1, true) then s = (s:gsub("[^\1-\255]", "")) end
	local n = 0
	while s:find("]" .. string.rep("=", n) .. "]", 1, true) do n = n + 1 end
	local eq = string.rep("=", n)
	return "[" .. eq .. "[\n" .. s .. "]" .. eq .. "]"
end

local function cleanFile(s)
	s = tostring(s or ""):gsub("[^%w%-_ %.]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" then s = "Game" end
	return s:sub(1, 60)
end

function SG.gameName()
	local ok, info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId) end)
	if ok and info and info.Name then return cleanFile(info.Name) end
	return "Game_" .. tostring(game.PlaceId)
end

function SG.saveOriginal(name, setStatus, done)
	local R = genvT().__RPP
	local save = R and R.Main and R.Main.saveinstance
	local native = saveinstance or (syn and syn.saveinstance) or genvT().saveinstance
	if not save and not native then return done(false, "this executor has no saveinstance") end
	local args = {
		Decompile = true, DecompileTimeout = 10, DecompileIgnore = { "Chat", "CoreGui", "CorePackages" },
		NilInstances = false, RemovePlayerCharacters = true, SavePlayers = false, MaxThreads = 3,
		ShowStatus = true, IgnoreDefaultProps = true, IsolateStarterPlayer = true,
	}
	args.ProgressCallback = function(d, t) setStatus(string.format("Saving %s/%s ...", tostring(d), tostring(t))) end
	task.spawn(function()
		local ok, res
		if save then
			ok, res = pcall(save, game, name, args)
		else
			local a2 = {}
			for k, v in pairs(args) do a2[k] = v end
			a2.Object, a2.FileName, a2.FilePath = game, name, name
			ok, res = pcall(native, a2)
			if not ok then ok, res = pcall(native, game, name, args) end
		end
		if ok then done(true, tostring(res or name)) else done(false, tostring(res)) end
	end)
end

local FX_PROPS = {
	Sky = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "CelestialBodiesShown", "StarCount", "SunAngularSize", "MoonAngularSize", "SunTextureId", "MoonTextureId" },
	Atmosphere = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" },
	BloomEffect = { "Enabled", "Intensity", "Size", "Threshold" },
	BlurEffect = { "Enabled", "Size" },
	ColorCorrectionEffect = { "Enabled", "Brightness", "Contrast", "Saturation", "TintColor" },
	SunRaysEffect = { "Enabled", "Intensity", "Spread" },
	DepthOfFieldEffect = { "Enabled", "FarIntensity", "FocusDistance", "InFocusRadius", "NearIntensity" },
}
local LIGHT_PROPS = { "Ambient", "Brightness", "ColorShift_Bottom", "ColorShift_Top", "OutdoorAmbient", "ClockTime", "GeographicLatitude", "ExposureCompensation", "FogColor", "FogEnd", "FogStart", "GlobalShadows", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ShadowSoftness" }

local function lit(v)
	local t = typeof(v)
	if t == "number" then
		if v ~= v or math.abs(v) == math.huge then return nil end
		return K.num(v)
	elseif t == "string" then return string.format("%q", v)
	elseif t == "boolean" then return tostring(v)
	elseif t == "Color3" then return string.format("Color3.new(%s,%s,%s)", K.num(v.R), K.num(v.G), K.num(v.B))
	elseif t == "Vector3" then return string.format("Vector3.new(%s,%s,%s)", K.num(v.X), K.num(v.Y), K.num(v.Z))
	elseif t == "EnumItem" then return tostring(v) end
	return nil
end

local function lightingCode()
	local Lt = game:GetService("Lighting")
	local o = {
		'local Lighting = game:GetService("Lighting")',
		"local function P(o, k, v) pcall(function() o[k] = v end) end",
		'for _, c in ipairs(Lighting:GetChildren()) do if c:IsA("Sky") or c:IsA("Atmosphere") or c:IsA("PostEffect") then c:Destroy() end end',
	}
	for _, p in ipairs(LIGHT_PROPS) do
		local ok, v = pcall(function() return Lt[p] end)
		local s = ok and lit(v)
		if s then o[#o + 1] = string.format("P(Lighting, %q, %s)", p, s) end
	end
	for _, c in ipairs(Lt:GetChildren()) do
		local list = FX_PROPS[c.ClassName]
		if list then
			o[#o + 1] = string.format("do local o = Instance.new(%q) o.Name = %q", c.ClassName, c.Name)
			for _, p in ipairs(list) do
				local ok, v = pcall(function() return c[p] end)
				local s = ok and lit(v)
				if s then o[#o + 1] = string.format("P(o, %q, %s)", p, s) end
			end
			o[#o + 1] = "o.Parent = Lighting end"
		end
	end
	return table.concat(o, "\n")
end

local function tryDecompile(s)
	if not decompile then return nil end
	local done, src = false, nil
	task.spawn(function()
		local ok, r = pcall(decompile, s)
		if ok and type(r) == "string" then src = r end
		done = true
	end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < 8 do task.wait(0.05) end
	return src
end

local function pathOf(inst, rootInst)
	local chain, cur = {}, inst
	while cur and cur ~= rootInst do
		table.insert(chain, 1, cur)
		cur = cur.Parent
	end
	local out = {}
	for _, c in ipairs(chain) do
		local isS = c:IsA("LuaSourceContainer")
		local idx, n = 1, 0
		local par = c.Parent
		if par then
			for _, sib in ipairs(par:GetChildren()) do
				if sib.Name == c.Name and sib:IsA("LuaSourceContainer") == isS then
					n = n + 1
					if sib == c then idx = n break end
				end
			end
		end
		out[#out + 1] = string.format("{%q,%d,%s}", c.Name, idx, tostring(isS))
	end
	return "{" .. table.concat(out, ",") .. "}"
end

function SG.buildClient(L, name, setStatus, opts)
	opts = opts or {}
	local svc = opts.Services or {}
	local lastY = os.clock()
	local sliceT = opts.SafeMode == false and 0.022 or 0.008
	local function yieldIf()
		if os.clock() - lastY > sliceT then
			task.wait()
			lastY = os.clock()
		end
	end
	local Plrs = game:GetService("Players")
	local chars = {}
	for _, p in ipairs(Plrs:GetPlayers()) do
		if p.Character then chars[#chars + 1] = p.Character end
	end
	local function isChar(inst)
		for _, c in ipairs(chars) do
			if inst == c or inst:IsDescendantOf(c) then return true end
		end
		return false
	end
	local SP = game:GetService("StarterPlayer")
	local roots = {
		{ key = "Workspace", inst = workspace, kind = "world" },
		{ key = "ReplicatedStorage", inst = game:GetService("ReplicatedStorage"), kind = "world" },
		{ key = "ReplicatedFirst", inst = game:GetService("ReplicatedFirst"), kind = "world" },
		{ key = "StarterGui", inst = game:GetService("StarterGui"), kind = "gui" },
		{ key = "StarterPack", inst = game:GetService("StarterPack"), kind = "pack" },
		{ key = "PlayerScripts", inst = SP:FindFirstChild("StarterPlayerScripts"), kind = "scripts" },
		{ key = "CharacterScripts", inst = SP:FindFirstChild("StarterCharacterScripts"), kind = "scripts" },
	}

	do
		local FL = { Workspace = "Workspace", ReplicatedStorage = "ReplicatedStorage", ReplicatedFirst = "ReplicatedFirst", StarterGui = "StarterGui", StarterPack = "StarterPack", PlayerScripts = "StarterPlayer", CharacterScripts = "StarterPlayer" }
		for _, r in ipairs(roots) do
			if svc[FL[r.key]] == false then r.inst = nil end
		end
	end

	-- 1. plan the structure parts
	setStatus("Planning structures ...")
	local jobs = {}
	local MAXC = 1200
	local function plan(inst, parentId, rootKey, allowChar)
		if inst:IsA("Terrain") or inst:IsA("Camera") or inst:IsA("LuaSourceContainer") then return end
		if rootKey == "Workspace" and isChar(inst) and not allowChar then return end
		if opts.SkipFn then
			local okF, sk = pcall(opts.SkipFn, inst)
			if okF and sk then return end
		end
		if not (inst:IsA("BasePart") or inst:IsA("Model") or inst:IsA("Folder")) then return end
		local n = #inst:GetDescendants() + 1
		local id = #jobs + 1
		local split = opts.PickAnc and opts.PickAnc[inst] and not inst:IsA("BasePart")
		if (n <= MAXC or inst:IsA("BasePart")) and not split then
			jobs[id] = { id = id, parent = parentId, root = rootKey, inst = inst, full = true }
		else
			jobs[id] = { id = id, parent = parentId, root = rootKey, inst = inst, full = false }
			for _, ch in ipairs(inst:GetChildren()) do plan(ch, id, rootKey) end
		end
		yieldIf()
	end
	for _, r in ipairs(roots) do
		if r.inst and r.kind == "world" then
			for _, ch in ipairs(r.inst:GetChildren()) do
				plan(ch, 0, r.key)
				-- my own body is skipped, but a transformation / armor / extra models on it are copied
				if r.key == "Workspace" and opts.SaveTransform ~= false and ch == lp.Character and X.isRigTop then
					for _, c in ipairs(ch:GetChildren()) do
						if X.isRigTop(c) then plan(c, 0, r.key, true) end
					end
				end
			end
		end
	end

	-- 2. code of each part
	local parts = {}
	local total = #jobs
	for i, job in ipairs(jobs) do
		if os.clock() - lastY > sliceT then
			setStatus(string.format("Structures %d/%d ...", i, total))
			task.wait()
			lastY = os.clock()
		end
		local ok, code = pcall(L.structCodeMulti, { job.inst }, job.inst.Name, { maxNodes = job.full and 3000 or 1 })
		if ok and code then
			code = code:gsub("local KEEP_POSITION = false", "local KEEP_POSITION = true", 1)
			code = code:gsub("top%.Parent = workspace", "top.Parent = PARENT", 1)
			parts[#parts + 1] = string.format("{ id = %d, root = %q, parent = %d, code = %s },", job.id, job.root, job.parent, longStr("local PARENT = ...\n" .. code))
		end
	end
	local sg = roots[4].inst
	local guiList, seenG = {}, {}
	if sg then
		for _, g in ipairs(sg:GetChildren()) do
			if g:IsA("ScreenGui") then guiList[#guiList + 1] = g seenG[g.Name] = true end
		end
	end
	if opts.SaveGuis ~= false then
		pcall(function()
			local SKIPG = { Chat = true, BubbleChat = true, PlayerList = true, Backpack = true, EmotesMenu = true, TouchGui = true, ControlGui = true, RobloxGui = true, Intro = true, TopbarStandard = true, ExperienceChat = true, Freecam = true }
			local R0 = genvT().__RPP
			local mine = R0 and R0.RecGui
			local pg = Plrs.LocalPlayer:FindFirstChildOfClass("PlayerGui")
			for _, g in ipairs(pg and pg:GetChildren() or {}) do
				if g:IsA("ScreenGui") and g ~= mine and not seenG[g.Name] and not SKIPG[g.Name]
					and not g.Name:find("_DPP_", 1, true) and not g.Name:find("InstanceX", 1, true) and not g.Name:find("Recorder", 1, true) then
					guiList[#guiList + 1] = g
					seenG[g.Name] = true
				end
			end
		end)
	end
	if #guiList > 0 then
		local gid = #jobs
		for _, g in ipairs(guiList) do
			if g:IsA("ScreenGui") then
				local o = { desc = true, place = false, hui = false, compact = true }
				local ok, code = pcall(function()
					local nodes, meta = L.buildNodes(g, o)
					return L.codeFrom(nodes, meta, o)
				end)
				if ok and code then
					gid = gid + 1
					parts[#parts + 1] = string.format("{ id = %d, root = \"StarterGui\", parent = 0, gname = %q, code = %s },", gid, g.Name, longStr(code))
				end
				yieldIf()
			end
		end
		jobs.guiEnd = gid
	end
	local pk = roots[5].inst
	local toolList, seenT = {}, {}
	local function addTool(tl)
		if tl:IsA("Tool") and not seenT[tl.Name] then
			seenT[tl.Name] = true
			toolList[#toolList + 1] = tl
		end
	end
	if pk then for _, tl in ipairs(pk:GetChildren()) do addTool(tl) end end
	if opts.SaveBackpack ~= false then
		pcall(function()
			local lpl = Plrs.LocalPlayer
			local bp = lpl:FindFirstChildOfClass("Backpack")
			for _, tl in ipairs(bp and bp:GetChildren() or {}) do addTool(tl) end
			if lpl.Character then
				for _, tl in ipairs(lpl.Character:GetChildren()) do addTool(tl) end
			end
		end)
	end
	if #toolList > 0 and L.toolCode then
		local gid = (jobs.guiEnd or #jobs)
		for _, tl in ipairs(toolList) do
			if tl:IsA("Tool") then
				local ok, code = pcall(L.toolCode, tl)
				if ok and type(code) == "string" then
					gid = gid + 1
					parts[#parts + 1] = string.format("{ id = %d, root = \"StarterPack\", parent = 0, code = %s },", gid, longStr(code))
				end
				yieldIf()
			end
		end
	end

	-- 3. scripts
	local scripts, animIds, animOrder, skippedScripts = {}, {}, {}, 0
	local pend = {}
	local function noteAnim(id)
		local n = tostring(id or ""):match("%d+")
		if n and n ~= "0" and not animIds[n] and #animOrder < 80 then
			animIds[n] = id
			animOrder[#animOrder + 1] = n
		end
	end
	-- M1 (basic attack combo): these go first and are never cut by the animation limit
	local function isM1Name(s)
		s = tostring(s or ""):lower()
		return s:find("m1", 1, true) or s:find("combo", 1, true) or s:find("punch", 1, true) or s:find("basic attack", 1, true)
			or s:find("light attack", 1, true) or s:find("swing", 1, true) or s:find("slash", 1, true)
	end
	local function noteM1(id)
		local n = tostring(id or ""):match("%d+")
		if not n or n == "0" then return end
		if not animIds[n] and #animOrder < 120 then
			animIds[n] = id
			table.insert(animOrder, 1, n)
		end
	end
	if opts.M1 ~= false and X.m1 then
		for _, id in ipairs(X.m1) do noteM1(id) end
	end
	local scanned = 0
	for _, r in ipairs(roots) do
		if r.inst and r.kind ~= "pack" then
			local okd, list = pcall(function() return r.inst:GetDescendants() end)
			if okd then
				for _, d in ipairs(list) do
					scanned = scanned + 1
					if scanned % 3000 == 0 then task.wait() end
					if d:IsA("Animation") then
						if opts.M1 ~= false and (isM1Name(d.Name) or (d.Parent and isM1Name(d.Parent.Name))) then noteM1(d.AnimationId) else noteAnim(d.AnimationId) end
					end
					if d:IsA("LuaSourceContainer") and not isChar(d) and d.Name ~= "PlayerModule" and d.Name ~= "RbxCharacterSounds" and not d:FindFirstAncestor("PlayerModule") then
						local cls = d.ClassName
						local run = false
						if cls == "LocalScript" then
							run = (not d.Disabled) and (r.kind == "gui" or r.kind == "scripts" or r.key == "ReplicatedFirst")
						elseif cls == "Script" then
							local okc, rc = pcall(function() return d.RunContext == Enum.RunContext.Client and not d.Disabled end)
							run = okc and rc
						end
						if cls == "ModuleScript" or run then
							pend[#pend + 1] = { d = d, cls = cls, root = r, run = run }
						end
					end
				end
			end
		end
	end
	do
		local total, nextI, doneN, running = #pend, 1, 0, 0
		local nWorkers = opts.SafeMode == false and 6 or 3
		for _ = 1, math.min(nWorkers, total) do
			running = running + 1
			task.spawn(function()
				while true do
					local i = nextI
					if i > total then break end
					nextI = i + 1
					local e = pend[i]
					if opts.Decompile ~= false then e.src = tryDecompile(e.d) end
					doneN = doneN + 1
					if doneN % 4 == 0 then setStatus(string.format("Decompiling scripts %d/%d ...", doneN, total)) end
				end
				running = running - 1
			end)
		end
		while running > 0 do task.wait(0.1) end
		for _, e in ipairs(pend) do
			local src = e.src
			if src and src ~= "" then
				for id in src:gmatch("AnimationId%s*=%s*[\"']([^\"']+)[\"']") do noteAnim(id) end
				if opts.M1 ~= false then
					for pos, aid in src:gmatch("()rbxassetid://(%d+)") do
						if isM1Name(src:sub(math.max(1, pos - 90), pos - 1)) then noteM1("rbxassetid://" .. aid) end
					end
				end
				scripts[#scripts + 1] = string.format("{ class = %q, name = %q, root = %q, run = %s, path = %s, src = %s },",
					e.cls, e.d.Name, e.root.key, tostring(e.run), pathOf(e.d, e.root.inst), longStr(src))
			else
				skippedScripts = skippedScripts + 1
			end
		end
	end
	local mine = {}
	if lp.Character then mine[#mine + 1] = lp.Character end
	local bpk = lp:FindFirstChildOfClass("Backpack")
	if bpk then mine[#mine + 1] = bpk end
	for _, c in ipairs(mine) do
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("Animation") then
				if opts.M1 ~= false and (isM1Name(d.Name) or (d.Parent and isM1Name(d.Parent.Name))) then noteM1(d.AnimationId) else noteAnim(d.AnimationId) end
			end
		end
	end

	-- 4. animations -> frame by frame
	local animLines, animOk = {}, 0
	local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
	local targetRig = hum and hum.RigType.Name or "R15"
	for i, n in ipairs(opts.Anims == false and {} or animOrder) do
		setStatus(string.format("Animations %d/%d ...", i, #animOrder))
		local raw = animIds[n]
		local finished = false
		local okc = false
		requestDetail(raw, function(ok) okc = ok finished = true end)
		local t0 = os.clock()
		while not finished and os.clock() - t0 < 25 do task.wait(0.1) end
		local d = okc and details[raw]
		if d then
			local okS, c = pcall(K.simplified, raw)
			if okS and c and c.joints and c.joints[1] then
				local joints, rig = c.joints, d.rig
				if rig ~= targetRig then
					local okC, conv = pcall(X.convert, joints, rig, targetRig)
					if okC and conv and conv[1] then joints, rig = conv, targetRig end
				end
				local base = joints[1].frames
				animLines[#animLines + 1] = string.format("ANIMS[%q] = { rig = %q, looped = %s, frames = {", n, tostring(rig), tostring(d.looped and true or false))
				for fi = 1, #base do
					local dt = fi > 1 and (base[fi][1] - base[fi - 1][1]) or 0
					local ps = {}
					for _, j in ipairs(joints) do
						local f = j.frames[fi]
						if f then ps[#ps + 1] = string.format("[%q]=%s", j.name, K.cfStr(f[2])) end
					end
					animLines[#animLines + 1] = string.format("{%s,{%s}},", K.num(dt), table.concat(ps, ","))
				end
				animLines[#animLines + 1] = "} }"
				animOk = animOk + 1
			end
		end
	end

	-- 5. put the file together
	setStatus("Writing the file ...")
	local out = {}
	local function add(s) out[#out + 1] = s end
	add("-- Instance X | Save game (client usable): " .. name)
	add(string.format("-- %d structure parts, %d scripts, %d animations (frame by frame).", #parts, #scripts, animOk))
	add("-- Client side only: server scripts, terrain and anything the server owns are not included.")
	if skippedScripts > 0 then add(string.format("-- %d script(s) could not be decompiled and were skipped.", skippedScripts)) end
	add("local ANIMS = {}")
	for _, l in ipairs(animLines) do add(l) end
	add("local LIGHT = " .. longStr(svc.Lighting == false and "" or lightingCode()))
	add("local JOBS = {")
	for _, p in ipairs(parts) do add(p) end
	add("}")
	add("local SCRIPTS = {")
	for _, s in ipairs(scripts) do add(s) end
	add("}")
	if opts.RemoteLogs then
		pcall(function()
			local RR = genvT().__RPP
			local t = RR and RR.SpyExport and RR.SpyExport("module")
			if t then
				add("-- Remote Spy data saved with the copy")
				add("local REMOTE_LOG = " .. longStr(t))
			end
		end)
	end
	add(SG_RUNTIME)
	return table.concat(out, "\n")
end

function SG.saveClient(name, setStatus, done, opts)
	local L = genvT().__RPP_Copy
	if not (L and L.structCodeMulti and L.buildNodes and L.codeFrom) then
		return done(false, "The Copy module is not loaded yet, wait a moment and try again")
	end
	task.spawn(function()
		local ok, res = pcall(SG.buildClient, L, name, setStatus, opts)
		if not ok then return done(false, tostring(res)) end
		local okw, path = X.writeScriptFile(res, name .. "_ClientUsable", "InstanceX_Saves")
		if okw then done(true, path) else done(false, path) end
	end)
end

function SG.open()
	if SG.win and SG.win.frame and SG.win.frame.Parent then
		pcall(function() SG.win.setMinimized(false) end)
		return
	end
	local win = createWindow({
		title = "Save Game",
		size = Vector2.new(330, 292),
		pos = UDim2.new(0.5, -165, 0.5, -146),
		minSize = Vector2.new(280, 260),
		miniText = "SAVE",
	})
	SG.win = win
	local content = win.content
	local function mkLabel(text, y, h, size, color)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.new(0, 8, 0, y)
		l.Size = UDim2.new(1, -16, 0, h)
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = Enum.TextYAlignment.Top
		l.TextColor3 = color or C.sub
		l.Font = Th.font
		l.TextSize = size or 13
		l.Text = text
		l.Parent = content
		return l
	end
	mkLabel("File name", 6, 18, 14, C.text)
	local box = Instance.new("TextBox")
	box.Position = UDim2.new(0, 8, 0, 26)
	box.Size = UDim2.new(1, -16, 0, 30)
	box.BackgroundColor3 = C.title
	box.TextColor3 = C.text
	box.Font = Th.font
	box.TextSize = 16
	box.ClearTextOnFocus = false
	box.PlaceholderText = "name of the file"
	box.Text = SG.gameName()
	box.BorderSizePixel = 0
	box.Parent = content
	local b1 = K.newButton(content, "Save client usable", C.green)
	b1.Position = UDim2.new(0, 8, 0, 64)
	b1.Size = UDim2.new(1, -16, 0, 34)
	b1.TextSize = 16
	X.addIcon(b1, "client", 18)
	mkLabel("Scripts, structures, GUIs and animations (frame by frame) as one client script. No server code.", 100, 38)
	local b2 = K.newButton(content, "Save original", C.sel)
	b2.Position = UDim2.new(0, 8, 0, 146)
	b2.Size = UDim2.new(1, -16, 0, 34)
	b2.TextSize = 16
	X.addIcon(b2, "original", 18)
	mkLabel("Everything as the game has it (.rbxl), through saveinstance.", 182, 32)
	local status = mkLabel("", 218, 60, 13, C.text)

	local busy = false
	local function run(kind)
		if busy then return end
		busy = true
		local nm = cleanFile(box.Text)
		status.Text = "Starting ..."
		local fn = kind == "client" and SG.saveClient or SG.saveOriginal
		local ok, err = pcall(fn, nm, function(t) if status.Parent then status.Text = t end end, function(okDone, info)
			busy = false
			if status.Parent then
				status.Text = okDone and ("Saved: " .. tostring(info) .. "  (in your executor's workspace folder)") or ("Failed: " .. tostring(info))
			end
		end)
		if not ok then
			busy = false
			status.Text = "Failed: " .. tostring(err)
		end
	end
	b1.MouseButton1Click:Connect(function() run("client") end)
	b2.MouseButton1Click:Connect(function() run("original") end)
end

do
	local Lg = genvT().__RPP_Logger
	if Lg then
		Lg.saveClient = SG.saveClient
		Lg.openSaveGame = function()
			local R0 = genvT().__RPP
			local app = R0 and R0.Main and R0.Main.MenuApps and R0.Main.MenuApps["Game Copy"]
			if app then app.Enable() else SG.open() end
		end
	end
end

end)()

X.RIG_R6 = {
	{ "RootJoint", "HumanoidRootPart", "Torso" }, { "Neck", "Torso", "Head" },
	{ "Right Shoulder", "Torso", "Right Arm" }, { "Left Shoulder", "Torso", "Left Arm" },
	{ "Right Hip", "Torso", "Right Leg" }, { "Left Hip", "Torso", "Left Leg" },
}
X.RIG_R15 = {
	{ "Root", "HumanoidRootPart", "LowerTorso" }, { "Waist", "LowerTorso", "UpperTorso" }, { "Neck", "UpperTorso", "Head" },
	{ "RightShoulder", "UpperTorso", "RightUpperArm" }, { "RightElbow", "RightUpperArm", "RightLowerArm" }, { "RightWrist", "RightLowerArm", "RightHand" },
	{ "LeftShoulder", "UpperTorso", "LeftUpperArm" }, { "LeftElbow", "LeftUpperArm", "LeftLowerArm" }, { "LeftWrist", "LeftLowerArm", "LeftHand" },
	{ "RightHip", "LowerTorso", "RightUpperLeg" }, { "RightKnee", "RightUpperLeg", "RightLowerLeg" }, { "RightAnkle", "RightLowerLeg", "RightFoot" },
	{ "LeftHip", "LowerTorso", "LeftUpperLeg" }, { "LeftKnee", "LeftUpperLeg", "LeftLowerLeg" }, { "LeftAnkle", "LeftLowerLeg", "LeftFoot" },
}
X.RC6 = {
	RootJoint = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	Neck = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	["Right Shoulder"] = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	["Right Hip"] = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	["Left Shoulder"] = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
	["Left Hip"] = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
}
X.R6TO15 = { RootJoint = "Root", Neck = "Neck", ["Right Shoulder"] = "RightShoulder", ["Left Shoulder"] = "LeftShoulder", ["Right Hip"] = "RightHip", ["Left Hip"] = "LeftHip" }
X.convCache = {}

function X.rigOfJoints(joints)
	local r6, r15 = 0, 0
	for _, j in ipairs(joints or {}) do
		if X.RC6[j.name] and j.name ~= "Neck" then r6 += 1 end
		for _, d in ipairs(X.RIG_R15) do
			if d[1] == j.name and d[1] ~= "Neck" then r15 += 1 end
		end
	end
	if r6 > r15 then return "R6" end
	if r15 > 0 then return "R15" end
	return nil
end

function X.rigOfRec(rec)
	return X.rigOfJoints(rec.joints) or rec.rig
end

function X.convert(joints, src, dst)
	if src == dst then return joints end
	local times = joints[1].frames
	local n = #times
	local byName = {}
	for _, j in ipairs(joints) do byName[j.name] = j end
	local I = CFrame.new()
	local function get(name, i)
		local j = byName[name]
		local f = j and j.frames[i]
		return f and f[2] or nil
	end
	local out = {}
	local function emit(def, fn)
		local frames, moved = {}, false
		for i = 1, n do
			local cf = fn(i) or I
			if K.cfDiffers(cf, I) then moved = true end
			frames[i] = { times[i][1], cf }
		end
		if moved then out[#out + 1] = { name = def[1], part0 = def[2], part1 = def[3], frames = frames } end
	end
	if src == "R6" then
		for _, d6 in ipairs(X.RIG_R6) do
			local name15 = X.R6TO15[d6[1]]
			local def15
			for _, d in ipairs(X.RIG_R15) do
				if d[1] == name15 then def15 = d end
			end
			local rc = X.RC6[d6[1]]
			emit(def15, function(i)
				local cf = get(d6[1], i)
				return cf and (rc * cf * rc:Inverse()) or nil
			end)
		end
	else
		for _, d6 in ipairs(X.RIG_R6) do
			local rc = X.RC6[d6[1]]
			emit(d6, function(i)
				local cf
				if d6[1] == "RootJoint" then
					local a, b = get("Root", i), get("Waist", i)
					if not a and not b then return nil end
					cf = (a or I) * (b or I)
				else
					cf = get(X.R6TO15[d6[1]], i)
					if not cf then return nil end
				end
				return rc:Inverse() * cf * rc
			end)
		end
	end
	if #out == 0 then error("nothing to convert: no " .. src .. " joint of this animation moves") end
	return out
end

function X.recFromSequenceAny(id, ks)
	local names = {}
	for _, d in ipairs(ks:GetDescendants()) do
		if d:IsA("Pose") then names[d.Name] = true end
	end
	local rigName
	if names["Torso"] or names["Right Arm"] or names["Left Arm"] then
		rigName = "R6"
	elseif names["UpperTorso"] or names["RightUpperArm"] or names["LowerTorso"] then
		rigName = "R15"
	else
		error("cannot tell which rig this animation is for")
	end
	local fake = Instance.new("Model")
	local parts = {}
	local function part(nm)
		if not parts[nm] then
			local p = Instance.new("Part")
			p.Name = nm
			p.Parent = fake
			parts[nm] = p
		end
		return parts[nm]
	end
	for _, d in ipairs(rigName == "R6" and X.RIG_R6 or X.RIG_R15) do
		local m = Instance.new("Motor6D")
		m.Name = d[1]
		m.Part0 = part(d[2])
		m.Part1 = part(d[3])
		m.Parent = fake
	end
	local ok, rec = pcall(function()
		local raw = K.rawFromSequence(ks, fake)
		local r = K.buildRecord(id, raw, rigName)
		r.source = "keyframes"
		return r
	end)
	fake:Destroy()
	if not ok then error(rec) end
	return rec
end

function X.convSource(id, cb)
	if details[id] then return cb(true, details[id]) end
	if X.eds.items[id] or X.kept[id] then
		pcall(X.edsApply, id, X.eds.items[id] or X.kept[id])
		if details[id] then return cb(true, details[id]) end
	end
	if X.convCache[id] then return cb(true, X.convCache[id]) end
	task.spawn(function()
		local ok, rec = pcall(function()
			local ks = K.fetchOriginalSequence(id)
			if not ks then error("no keyframes") end
			return X.recFromSequenceAny(id, ks)
		end)
		if ok and rec then
			X.convCache[id] = rec
			return cb(true, rec)
		end
		requestDetail(id, function(ok2, res) cb(ok2, res) end)
	end)
end

function X.convLabel(id)
	local rec = details[id] or X.convCache[id]
	local src = rec and X.rigOfRec(rec)
	if not src then
		local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
		src = hum and hum.RigType.Name or "R15"
	end
	return src == "R6" and "To R15" or "To R6"
end

function X.convCode(id, rec, target)
	local src = X.rigOfRec(rec)
	if not src then error("cannot tell which rig this animation is for") end
	local dst = target or (src == "R6" and "R15" or "R6")
	local joints = X.convert(rec.joints, src, dst)
	local simp = K.simplifyJoints(joints, QUALITY_TOL[QUALITY] or 0)
	local note = string.format("Converted from %s to %s (rotations carried over; %s)", src, dst,
		dst == "R15" and "elbows, knees, wrists and ankles stay straight" or "forearms and shins cannot bend on R6")
	return K.genDetailedCode(id, dst, rec.length, rec.looped, simp, nil, note), dst
end

function X.convCopy(id, btn, target)
	local orig = btn and btn.Text or ""
	local function done(t)
		if btn and btn.Parent then
			btn.Text = t
			task.delay(1.5, function() if btn.Parent then btn.Text = orig end end)
		end
	end
	if btn then btn.Text = "Working..." end
	X.convSource(id, function(ok, rec)
		if not ok then
			out("Rig convert failed: " .. tostring(rec))
			return done("Fail")
		end
		local okC, code, dst = pcall(X.convCode, id, rec, target)
		if not okC then
			out("Rig convert failed: " .. tostring(code))
			return done("Fail")
		end
		toClip(code, "the " .. tostring(dst) .. " version")
		done("Copied!")
	end)
end

X.CUT_PLAIN = { "cutscene", "cut scene", "cut_scene", "cinematic", "cinema" }
X.CUT_WORD = { "intro", "outro", "ending", "opening", "scene", "scenes", "trailer", "finale", "cam", "camera", "ultimate", "finisher", "domain" }
X.forceCut = setmetatable({}, { __mode = "k" })
X.pendCut = {}
X.cutIds = {}
function X.isCutText(h)
	for _, w in ipairs(X.CUT_PLAIN) do
		if h:find(w, 1, true) then return true end
	end
	for _, w in ipairs(X.CUT_WORD) do
		if h:find("%f[%a]" .. w .. "%f[%A]") then return true end
	end
	return false
end

function X.camCut()
	local cam = workspace.CurrentCamera
	if not (X.cutscenes and cam) then return false end
	if X.camActive(cam) then
		X.camLastOn = os.clock()
		return true
	end
	return os.clock() - (X.camLastOn or -10) < 0.6
end

function X.isCutscene(animator, track)
	if not X.cutscenes then return false end
	if X.forceCut[track] then return true end
	local parts = { tostring(track.Name) }
	pcall(function() parts[#parts + 1] = animator:GetFullName() end)
	pcall(function() if track.Animation then parts[#parts + 1] = track.Animation:GetFullName() end end)
	if X.isCutText(table.concat(parts, " "):lower()) then return true end
	return X.camCut()
end

function X.isVariantTrack(animator, track)
	if X.variants then return false end
	local okW, wt = pcall(function() return track.WeightTarget end)
	if okW and wt <= 0.02 then return true end
	local okS, sp = pcall(function() return track.Speed end)
	if okS and sp == 0 then return true end
	local now, name = os.clock(), tostring(track.Name):lower()
	local g = X.lead[animator]
	if g and now - g.t < 0.35 then
		local a = g.name
		if a ~= name and (name:sub(1, #a) == a or a:sub(1, #name) == name) then return true end
		return false
	end
	X.lead[animator] = { t = now, name = name }
	return false
end

function X.resetFX(id, btn)
	animFX[id] = nil
	X.fxN[id] = nil
	X.fxEdit[id] = nil
	fxWindows.related[id] = nil
	if X.markers then X.markers[id] = nil end
	for _, w in ipairs(fxWindows) do
		if w.id == id then w.events, w.live, w.keys = {}, {}, {} end
	end
	if X.ed and X.ed.id == id then
		X.ed.events, X.ed.dirty, X.ed.sel = {}, false, nil
		pcall(X.edRefresh)
	end
	for _, ent in ipairs(entriesById[id] or {}) do
		if ent.setBadge then pcall(ent.setBadge, "0 fx: reset") end
		if ent.setExtra then pcall(ent.setExtra, "FX cleared. Play the move again to record its VFX / SFX / objects fresh.") end
	end
	if btn then K.flash(btn, "FX reset") end
	out("FX of this animation cleared. Play the move again to record it fresh.")
end

function X.resetAllFX()
	local ids, n = {}, 0
	for id in pairs(animFX) do ids[id] = true end
	for id in pairs(X.fxEdit) do ids[id] = true end
	for id in pairs(entriesById) do ids[id] = true end
	for id in pairs(ids) do
		pcall(X.resetFX, id)
		n += 1
	end
	out(string.format("FX of %d animation(s) cleared. Play the moves again to record them fresh.", n))
end

X.logOut = out

local function logAnim(animator, track)
	if not Run.alive or ownTracks[track] then return end
	local anim = track.Animation
	local id = anim and anim.AnimationId or ""
	if id == "" or id == "?" then id = "(no id: " .. track.Name .. ")" end
	if excluded[id] then return end
	local cut = false
	if not X.passes(animator) then
		cut = X.isCutscene(animator, track)
		if not cut then
			X.pendCut[#X.pendCut + 1] = { animator = animator, track = track, t = os.clock() }
			while #X.pendCut > 24 do table.remove(X.pendCut, 1) end
			if not X.hiddenHint then
				X.hiddenHint = true
				local mdl = animator:FindFirstAncestorOfClass("Model")
				out(string.format('Some animations are hidden by "Own character only" / the player filter (e.g. %s on %s). Turn it off in Settings if a move you expect is missing.', track.Name, mdl and mdl.Name or "?"))
			end
			return
		end
	end
	if X.isVariantTrack(animator, track) then return end
	if blocked[id] then
		if blockedLogged[id] then return end
		blockedLogged[id] = true
	end

	animInfo[id] = animInfo[id] or { priority = track.Priority.Name, looped = track.Looped, speed = track.Speed }

	local owner = animator:FindFirstAncestorOfClass("Model")
	local ownerName = owner and owner.Name or animator.Parent and animator.Parent.Name or "?"
	animLabel[id] = track.Name .. " / " .. ownerName
	if X.m1Click and lp.Character and animator:IsDescendantOf(lp.Character) and not track.Looped then
		local pv = track.Priority.Value
		local dtc = os.clock() - X.m1Click
		local fromHum = animator.Parent and animator.Parent:IsA("Humanoid")
		if fromHum then
			-- the normal body: not counted while a transformation is visible (its M1 may be on cooldown)
			if dtc < 0.7 and pv >= 2 and pv <= 5 and not X.m1RigVisible then X.m1Add(id) end
		elseif dtc < 1.3 and pv >= 1 and pv <= 5 then
			X.m1Add(id)
		end
	end
	if cut and owner and owner ~= lp.Character then task.defer(X.keepRig, id, owner) end
	pcall(function() X.animInstOf[id] = track.Animation end)
	local detail = string.format(
		"%s\nTrack: %s | Len: %.2fs | Prio: %s | Loop: %s | Speed: %.2f",
		id, track.Name, track.Length, track.Priority.Name, tostring(track.Looped), track.Speed
	)

	if cut then
		X.cutIds[id] = true
		detail = detail .. "\nCutscene animation (played on another rig)"
	end
	openFXWindow(id, animator, track)
	pcall(X.recordRoot, id, animator, track)
	if cut then X.camForceUntil = os.clock() + math.min(math.max(track.Length, 1), 60) + 3 end

	local function frameButton(text, withFX, w)
		return act(text, function(btn)
			if withFX and X.guess then X.prepareFX({ id = id, name = track.Name, inst = anim }) end
			if details[id] then
				local ok, code = pcall(K.buildAnimCode, id, withFX)
				if not ok then error(code) end
				toClip(code, "the frame-by-frame script")
				K.flash(btn, "Copied!")
				return
			end
			btn.Text = "Working..."
			requestDetail(id, function(ok, res)
				if not btn.Parent then return end
				if ok then
					local okC, code = pcall(K.buildAnimCode, id, withFX)
					if okC then
						toClip(code, "the frame-by-frame script")
						local fx = fxWindows.liveFor(id)
						btn.Text = (withFX and not (fx and #fx > 0)) and "No FX seen" or "Copied!"
					else
						out("Failed: " .. tostring(code))
						btn.Text = "Fail"
					end
				else
					out("Frame-by-frame failed: " .. tostring(res))
					btn.Text = "Fail"
				end
				task.delay(1.5, function()
					if btn.Parent then btn.Text = text end
				end)
			end, function(t) if btn.Parent then btn.Text = t:sub(1, 16) end end)
		end, C.sel, 1, w)
	end

	local actions = {
		frameButton("Copy", false, 1),
		frameButton("Full-FX-CUTSCENE", "cut", 2.2),
		runAct(function() K.playAnim(id) end, 1, 0.9),
		act("VIEW FULL CODE", function() openAnimViewer(id) end, C.sel, 1, 2.2),
		copyAct("Code", function() return K.simpleCode(id) end, "the AnimationId script", 2),
		copyAct("ID", function() return id end, "the AnimationId", 2),
		act("Preview", function() X.pvOpen(id, { id = id, name = track.Name, inst = anim }) end, C.green, 3),
		act("FX Editor", function() X.edOpen(id) end, C.sel, 3),
		act("Reset FX", function(btn) X.resetFX(id, btn) end, C.btn, 3),
		act("Anim Editor", function() X.aeOpen(id) end, C.sel, 3),
		{ line = 3, color = C.sel, state = function() return X.convLabel(id), false end, fn = function(btn) X.convCopy(id, btn) end },
		act("Stop", function(btn)
			K.flash(btn, stopAnimId(id) > 0 and "Stopped" or "None")
		end, nil, 2),
		{ line = 2, color = C.green, state = function() local r = X.sv.map[id] return r and "Saved (tap to remove)" or "Save", r ~= nil end,
			fn = function(btn)
				if X.sv.map[id] then
					X.svToggle(id)
					refreshAll()
				else
					X.saveAllBtn(id, btn)
					task.delay(1.5, refreshAll)
				end
			end },
		{ line = 2, color = C.btn, state = function() local r = X.sv.map[id] return (r and r.fav) and "Unfav" or "Fav", r ~= nil and r.fav == true end,
			fn = function()
				X.svFav(id, animLabel[id] or track.Name)
				refreshAll()
			end },
		{ line = 2, color = C.btn, state = function() return blocked[id] and "Unblock" or "Block", blocked[id] end,
			fn = function()
				blocked[id] = not blocked[id] or nil
				if blocked[id] then
					stopAnimId(id)
				else
					blockedLogged[id] = nil
				end
				refreshAll()
			end },
		{ line = 2, color = C.btn, state = function() return excluded[id] and "Unexcl" or "Excl", excluded[id] end,
			fn = function()
				excluded[id] = not excluded[id] or nil
				refreshAll()
			end },
		act("RBXMX", function(btn)
			btn.Text = "Working..."
			requestRbxmx(id, function(ok, xml, source)
				if not btn.Parent then return end
				if not ok then
					out("RBXMX failed: " .. tostring(xml))
					btn.Text = "Fail"
				else
					local fileName = "Anim_" .. (id:match("%d+") or "x") .. ".rbxmx"
					local howTo = 'game:GetObjects(getcustomasset("' .. fileName .. '"))[1]'
					if writefile and pcall(writefile, fileName, xml) then
						out(string.format("Saved %s (%s)\nLoad: %s", fileName, source, howTo))
						btn.Text = "Saved!"
					else
						toClip(xml, "the rbxmx")
						btn.Text = "Copied!"
					end
				end
				task.delay(1.5, function()
					if btn.Parent then btn.Text = "RBXMX" end
				end)
			end)
		end, nil, 2),
	}

	local meta = { name = track.Name, len = track.Length, who = (owner and owner == lp.Character) and (ownerName .. " (you)") or ownerName, loc = "?", rig = "?" }
	pcall(function()
		if owner then
			meta.loc = owner.Parent and owner.Parent.Name or "?"
			local h0 = owner:FindFirstChildOfClass("Humanoid")
			if h0 then meta.rig = (h0.RigType == Enum.HumanoidRigType.R15) and "R15" or "R6" end
		end
	end)
	local ent = addEntry("Anim", id, ownerName, detail, id, actions, C.anim, meta)
	if ent then
		entriesById[id] = entriesById[id] or {}
		table.insert(entriesById[id], ent)
		refreshExtra(id)
		if not details[id] and detailedMode and not blocked[id] then
			requestDetail(id)
		end
	end
end

local function blockIfNeeded(track)
	if not Run.alive or ownTracks[track] then return end
	local anim = track.Animation
	if anim and blocked[anim.AnimationId] then track:Stop(0) end
end

local function watchAnimator(animator)
	if watched[animator] then return end
	local seen = {}
	watched[animator] = seen
	local function onPlayed(track)
		if not Run.alive then return end
		X.animStamp = os.clock()
		blockIfNeeded(track)
		if seen[track] then return end
		seen[track] = true
		if not paused then X.timed("anim", logAnim, animator, track) end
	end
	animator.AnimationPlayed:Connect(onPlayed)
	local hum = animator.Parent
	if hum and hum:IsA("Humanoid") then pcall(function() hum.AnimationPlayed:Connect(onPlayed) end) end
end

local acc = 0
table.insert(Run.conns, RunService.Heartbeat:Connect(function(dt)
	if not Run.alive then return end
	acc += dt
	local slow = acc >= POLL_RATE
	if slow then acc = 0 end
	local all = next(blocked) ~= nil
	for animator, seen in pairs(watched) do
		if not animator.Parent then
			watched[animator] = nil
		else
			if slow then X.fastAnim[animator] = (X.passes(animator) or X.camCut()) or nil end
			if slow or all or X.fastAnim[animator] then
				local current = {}
				for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
					current[track] = true
					blockIfNeeded(track)
					if not seen[track] and not paused then
						seen[track] = true
						X.animStamp = os.clock()
						X.timed("anim", logAnim, animator, track)
					elseif not seen[track] then
						seen[track] = true
					end
				end
				for t in pairs(seen) do
					if not current[t] then seen[t] = nil end
				end
			end
		end
	end
end))

-- Bridge for the Pose recorder / download formats. They load as their own chunk (Main.PoseSrc), so a problem there can never stop the recorder from loading.
X.L = {
	out = out, toClip = toClip, act = act, runAct = runAct, copyAct = copyAct, addEntry = addEntry, entriesById = entriesById,
	refreshExtra = refreshExtra, refreshAll = function() if refreshAll then refreshAll() end end, openAnimViewer = openAnimViewer,
	openFXWindow = openFXWindow, fxWindows = fxWindows, details = details, animLabel = animLabel, requestRbxmx = requestRbxmx,
	C = C, K = K, lp = lp,
}
;(getgenv and getgenv() or _G).__IX_X = X

local function describeVFX(inst)
	local c = inst.ClassName
	local function col(v) return string.format("%d,%d,%d", v.R * 255, v.G * 255, v.B * 255) end
	if c == "ParticleEmitter" then
		return inst.Texture, string.format(
			"Texture: %s\nRate: %s | Lifetime: %.1f-%.1f | Speed: %.1f-%.1f | Color: %s",
			inst.Texture, inst.Rate, inst.Lifetime.Min, inst.Lifetime.Max,
			inst.Speed.Min, inst.Speed.Max, col(inst.Color.Keypoints[1].Value)
		)
	elseif c == "Beam" then
		return inst.Texture, string.format("Texture: %s\nWidth: %.1f-%.1f | Segments: %d", inst.Texture, inst.Width0, inst.Width1, inst.Segments)
	elseif c == "Trail" then
		return inst.Texture, string.format("Texture: %s\nLifetime: %.2f | MinLength: %.2f", inst.Texture, inst.Lifetime, inst.MinLength)
	elseif c == "Fire" or c == "Smoke" then
		return "", string.format("Size: %.1f | Color: %s", inst.Size, col(inst.Color))
	elseif c == "Explosion" then
		return "", string.format("BlastRadius: %.1f | BlastPressure: %.0f", inst.BlastRadius, inst.BlastPressure)
	elseif c == "Highlight" then
		return "", string.format("Fill: %s | Outline: %s", col(inst.FillColor), col(inst.OutlineColor))
	elseif c:find("Light") then
		return "", string.format("Brightness: %.1f | Range: %.1f | Color: %s", inst.Brightness, inst.Range, col(inst.Color))
	end
	return "", ""
end

function X.vfxBlockKey(inst)
	local ok, texture = pcall(describeVFX, inst)
	if not ok then return nil end
	return inst.ClassName .. "|" .. inst.Name .. "|" .. tostring(texture)
end

function X.vfxEnforce(inst)
	if next(X.blockV) == nil then return end
	if inst:GetAttribute("_LoggerClone") or inst:GetAttribute("_Replay") then return end
	local key = X.vfxBlockKey(inst)
	if not key or not X.blockV[key] then return end
	pcall(function()
		if inst:IsA("Explosion") then
			inst:Destroy()
			return
		end
		if inst.Enabled then X.vfxOff[inst] = true end
		inst.Enabled = false
		if inst:IsA("ParticleEmitter") then inst:Clear() end
	end)
end

function X.blockApply()
	for _, d in ipairs(workspace:GetDescendants()) do
		if VFX_CLASSES[d.ClassName] then
			X.vfxEnforce(d)
		elseif d:IsA("Sound") and X.blockS[d.SoundId] and d.Playing and not d:GetAttribute("_Replay") then
			pcall(function() d:Stop() end)
		end
	end
	for inst in pairs(X.vfxOff) do
		local key = inst.Parent and X.vfxBlockKey(inst)
		if key and not X.blockV[key] then
			X.vfxOff[inst] = nil
			pcall(function() inst.Enabled = true end)
		elseif not inst.Parent then
			X.vfxOff[inst] = nil
		end
	end
end

function X.blockToggle(kind, key, label)
	local set = kind == "v" and X.blockV or X.blockS
	set[key] = (not set[key]) or nil
	if label and label ~= "" then (kind == "v" and vfxLabel or sfxLabel)[key] = label end
	task.spawn(function() pcall(X.blockApply) end)
	refreshAll()
	if X.ed then pcall(X.edRefresh) end
end

function X.nearMine(inst)
	if X.filter ~= "" then return false end
	local now = os.clock()
	local active = false
	for _, w in ipairs(fxWindows) do
		if w.model == lp.Character and now >= w.opened - 0.2 and now <= w.finish then
			active = true
			break
		end
	end
	if not active then return false end
	local m = inst:FindFirstAncestorOfClass("Model")
	while m do
		local pl = Players:GetPlayerFromCharacter(m)
		if pl and pl ~= lp then return false end
		m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
	end
	local root = K.getRoot()
	if not root then return false end
	local pos = fxWindows.pos(inst)
	if pos == nil then return true end
	return (pos - root.Position).Magnitude < 90
end

X.fxList = { VFX = {}, SFX = {}, OBJ = {} }
X.fxMap = { VFX = {}, SFX = {}, OBJ = {} }
function X.fxAdd(kind, key, item)
	local m = X.fxMap[kind]
	local e = m[key]
	if e then
		e.inst = item.inst
		return
	end
	item.at = os.clock()
	item.key = key
	m[key] = item
	local l = X.fxList[kind]
	l[#l + 1] = item
	if #l > 32000 then
		-- drop the oldest 2000 so a long session cannot eat all memory
		for i = 1, 2000 do
			local old = l[i]
			if old and old.key then m[old.key] = nil end
		end
		X.fxList[kind] = table.move(l, 2001, #l, 1, {})
	end
end

local function logVFX(inst, extra, at)
	if not Run.alive then return end
	X.vfxEnforce(inst)
	recordFX("vfx", inst, extra, at)
	if extra then
		local now = os.clock()
		if now - (X.lastRow[inst] or 0) < 0.5 then return end
		X.lastRow[inst] = now
	end

	if not (X.passes(inst) or X.nearMine(inst)) then return end
	local ok, texture, detail = pcall(describeVFX, inst)
	if not ok then return end
	local path = K.shortPath(inst)
	local key = inst.ClassName .. "|" .. inst.Name .. "|" .. tostring(texture)
	if excludedVFX[key] then return end
	vfxLabel[key] = inst.ClassName .. ": " .. inst.Name
	X.fxAdd("VFX", key, { inst = inst, name = inst.Name, path = path, id = tostring(texture), hay = (inst.ClassName .. " " .. inst.Name .. " " .. path .. " " .. tostring(texture)):lower() })

	local okSpec, spec = pcall(K.buildVFXEvent, inst, inst:FindFirstAncestorOfClass("Model"), 0)
	if okSpec and spec then
		vfxSpec[key] = spec
		if X.fxMap.VFX[key] then X.fxMap.VFX[key].spec = spec end
	end
	local function script() return K.genStandaloneFX({ vfxSpec[key] }, "VFX " .. vfxLabel[key]) end

	local copyText = (texture ~= "" and texture) or (inst.ClassName .. " @ " .. path)
	local actions = {
		act("Copy", function(btn)
			if not vfxSpec[key] then return K.flash(btn, "No data") end
			toClip(script(), "the VFX script")
			K.flash(btn, "Copied!")
		end, C.sel, 1, 1),
		runAct(function()
			if not vfxSpec[key] then error("no data captured") end
			K.runEvents({ vfxSpec[key] }, "VFX " .. vfxLabel[key])
		end, 1, 0.9),
		act("VIEW FULL CODE", function()
			if not vfxSpec[key] then error("no data captured") end
			openViewer("VFX - " .. vfxLabel[key], {
				{ name = "Script", get = function(cb) cb(script()) end },
			}, 1)
		end, C.sel, 1, 2.2),
		copyAct("ID", function() return copyText end, "the texture id", 2),
		{ line = 2, color = C.btn, state = function() return excludedVFX[key] and "Unexcl" or "Excl", excludedVFX[key] end,
			fn = function()
				excludedVFX[key] = not excludedVFX[key] or nil
				refreshAll()
			end },
		{ line = 2, color = C.btn, state = function() return X.blockV[key] and "Unblock" or "Block", X.blockV[key] end,
			fn = function() X.blockToggle("v", key, vfxLabel[key]) end },
		act("To library", function(btn)
			if not vfxSpec[key] then return K.flash(btn, "No data") end
			X.libSave({ vfxSpec[key] }, vfxLabel[key], btn)
		end, C.green, 2),
		act("Edit", function(btn)
			if inst.Parent ~= nil then return X.vfxEd.open({ inst }) end
			if not vfxSpec[key] then return K.flash(btn, "Gone") end
			X.vfxEd.fromEvents({ table.clone(vfxSpec[key]) })
		end, C.sel, 2),
	}
	addEntry("VFX", (tostring(texture) == "" and (key .. "|" .. tostring(detail)) or key), inst.ClassName .. ": " .. inst.Name, path .. "\n" .. detail, copyText, actions, C.vfx)
end

local function watchVFX(inst)
	if not VFX_CLASSES[inst.ClassName] then return end
	if inst:GetAttribute("_LoggerClone") or inst:GetAttribute("_Replay") then return end
	logVFX(inst)
	if inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail")
		or inst:IsA("Fire") or inst:IsA("Smoke") or inst:IsA("Light") or inst:IsA("Sparkles") or inst:IsA("Highlight") or inst:IsA("PostEffect") then
		inst:GetPropertyChangedSignal("Enabled"):Connect(function()
			if inst.Enabled then logVFX(inst) end
		end)
	end
end

function X.hasVisualKids(d)
	for _, k in ipairs(d:GetChildren()) do
		local cn = k.ClassName
		if cn == "Attachment" or cn == "ParticleEmitter" or cn == "Decal" or cn == "Texture" or cn == "SpecialMesh" or cn == "SurfaceAppearance"
			or cn == "PointLight" or cn == "SpotLight" or cn == "Fire" or cn == "Smoke" or cn == "Highlight" or cn == "Sparkles" then
			return true
		end
	end
	return false
end

function X.objOk(d)
	if d:GetAttribute("_LoggerClone") or d:GetAttribute("_Replay") then return false end
	if d:IsA("Terrain") or d:IsA("Camera") then return false end
	local p = d.Parent
	while p and p ~= workspace do
		if X.objSeen[p] or p:GetAttribute("_Replay") or p:GetAttribute("_LoggerClone") then return false end
		p = p.Parent
	end
	if not p then return false end
	local rigPart = X.rigOn ~= false and X.isRigTop(d)
	if not (d:IsA("Tool") or d:IsA("Accoutrement") or rigPart) then
		if d:IsA("Model") and Players:GetPlayerFromCharacter(d) then return false end
		local m = d:FindFirstAncestorOfClass("Model")
		while m do
			if Players:GetPlayerFromCharacter(m) then return false end
			m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
		end
	end
	if d:IsA("BasePart") then
		if d.Transparency >= 1 and not X.hasVisualKids(d) then return false end
		local mag = d.Size.Magnitude
		if mag > 300 then
			if mag > 8000 then return false end
			local root = K.getRoot()
			if not root then return false end
			local mat = d.Material
			local glowy = mat == Enum.Material.Neon or mat == Enum.Material.ForceField or mat == Enum.Material.Glass
			if d.Anchored and d.CanCollide and d.Transparency < 0.2 and not glowy then return false end
			if (d.Position - root.Position).Magnitude > math.max(80, mag * 0.75) then return false end
		end
	elseif d:IsA("Model") then
		if not d:FindFirstChildWhichIsA("BasePart", true) then return false end
	end
	return true
end

-- loose parts of a transformation (a transformation built from many parts placed straight in the character) are saved as ONE object
function X.watchRigLoose(d)
	if X.rigPend then X.rigPend[d] = true return end
	X.rigPend = { [d] = true }
	local now = os.clock()
	task.delay(0.8, function()
		local set = X.rigPend
		X.rigPend = nil
		if not Run.alive or not set then return end
		local m = Instance.new("Model")
		m.Name = "TransformParts"
		local n = 0
		for part in pairs(set) do
			if part.Parent and n < 300 then
				local okC, cl = pcall(function()
					local was = part.Archivable
					part.Archivable = true
					local c = part:Clone()
					part.Archivable = was
					return c
				end)
				if okC and cl then cl.Parent = m n += 1 end
			end
		end
		if n == 0 then m:Destroy() return end
		m:SetAttribute("_LoggerClone", true)
		local cam = workspace.CurrentCamera
		m.Parent = cam or workspace
		pcall(recordFX, "obj", m, nil, now)
		pcall(X.logObj, m)
		task.delay(1, function() pcall(function() m:Destroy() end) end)
	end)
end

function X.watchObj(d)
	if not Run.alive or not X.objOn or not d.Parent then return end
	if d:IsA("BasePart") and d.Transparency >= 1 and not X.hasVisualKids(d) then
		-- spawned invisible (a fade in): look again in a moment instead of dropping it
		X.objLate = X.objLate or setmetatable({}, { __mode = "k" })
		if not X.objLate[d] then
			X.objLate[d] = true
			task.delay(0.3, function()
				if Run.alive and d.Parent and d.Transparency < 1 then
					X.objLate[d] = nil
					X.watchObj(d)
				end
			end)
		end
		return
	end
	if not X.objOk(d) then return end
	if d:IsA("BasePart") and X.rigOn ~= false and X.isRigTop(d) then return X.watchRigLoose(d) end
	local now = os.clock()
	if now - (X.objT or 0) > 1 then X.objT, X.objN = now, 0 end
	X.objN += 1
	if X.objN > 200 then return end
	X.objSeen[d] = true
	task.spawn(function()
		if not d:IsA("BasePart") then
			local count, stable, waited = #d:GetDescendants(), 0, 0
			while waited < 1.5 and stable < 0.3 and Run.alive do
				task.wait(0.1)
				waited += 0.1
				if not d.Parent then return end
				local c = #d:GetDescendants()
				if c == count then stable += 0.1 else count, stable = c, 0 end
			end
		end
		if not Run.alive then return end
		local target = d
		if not d.Parent then
			-- a fast ground effect (shockwave, crater decal) that already finished and destroyed itself:
			-- the instance is still readable through this reference, so clone it and log the clone
			local okC, cl = pcall(function()
				local was = d.Archivable
				d.Archivable = true
				local c = d:Clone()
				d.Archivable = was
				return c
			end)
			if not okC or not cl then return end
			cl:SetAttribute("_LoggerClone", true)
			cl.Parent = workspace.CurrentCamera or workspace
			target = cl
			task.delay(1, function() pcall(function() if cl.Parent then cl:Destroy() end end) end)
		end
		pcall(recordFX, "obj", target, nil, now)
		pcall(X.logObj, target)
	end)
end

-- ===== Model tab: every model / mesh / part / union that shows up while an animation plays =====
X.modelItems = {}
X.modelOn = true

-- big games: a download holds at most PART_LIMIT entries; press download again for the next part
X.PART_LIMIT = 10000
X.parts = {}
function X.takePart(key, list, limit)
	local total = #list
	if total <= limit then
		X.parts[key] = nil
		return list, 1, 1, 1, total
	end
	local parts = math.ceil(total / limit)
	local st = X.parts[key]
	if not st or st.total ~= total then
		st = { next = 1, total = total }
		X.parts[key] = st
	end
	local part = st.next
	local ia = (part - 1) * limit + 1
	local ib = math.min(part * limit, total)
	local slice = table.move(list, ia, ib, 1, {})
	if part >= parts then X.parts[key] = nil else st.next = part + 1 end
	return slice, part, parts, ia, ib
end

function X.dn()
	local R = (getgenv and getgenv() or _G).__RPP
	return R and R.Main and R.Main.DownloadNote
end

-- runs fn on every item with several workers at once; they share one bigger time slice per frame, so long lists finish much faster
function X.parallelMap(items, fn, workers)
	local n = #items
	local nextI, running = 0, 0
	local frameStart = os.clock()
	local function worker()
		while true do
			nextI += 1
			local i = nextI
			if i > n then break end
			pcall(fn, items[i], i)
			if os.clock() - frameStart > 0.035 then
				task.wait()
				frameStart = os.clock()
			end
		end
		running -= 1
	end
	for _ = 1, math.min(workers or 6, math.max(n, 1)) do
		running += 1
		task.spawn(worker)
	end
	while running > 0 do task.wait() end
end

-- file names: All_VFX_from_<game name>  /  12_VFX_from_<game name>
function X.gameName()
	if X.gname then return X.gname end
	local nm
	pcall(function() nm = game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId).Name end)
	if not nm or nm == "" then pcall(function() nm = game.Name end) end
	local clean = tostring(nm or "Game"):gsub("[^%w%s%-_]", "")
	clean = clean:gsub("%s+", "_"):sub(1, 40)
	if clean == "" or clean:match("^_+$") then clean = "Game" end
	X.gname = clean
	return clean
end
function X.fileBase(kind, count, isAll)
	pcall(function() if makefolder and isfolder and not isfolder("InstanceX") then makefolder("InstanceX") end end)
	return string.format("InstanceX/%s_%s_from_%s", isAll and "All" or tostring(count), kind, X.gameName())
end
function X.uniquePath(base, ext)
	local path = base .. ext
	if isfile then
		local n = 2
		while true do
			local okF, has = pcall(isfile, path)
			if not (okF and has) then break end
			path = string.format("%s (%d)%s", base, n, ext)
			n += 1
		end
	end
	return path
end

function X.modelDownload(insts, label, btn, noIds, kind, isAll, asPlace)
	local R = (getgenv and getgenv() or _G).__RPP
	local save = R and R.Main and R.Main.saveinstance
	if not save then
		out("Model download needs the Instance X saver (still loading?).")
		return btn and K.flash(btn, "No saver")
	end
	if not writefile then
		out("This executor cannot write files.")
		return btn and K.flash(btn, "No file")
	end
	local part, parts, ia, ib, fullN = 1, 1, 1, #insts, #insts
	if #insts > 1 then
		insts, part, parts, ia, ib = X.takePart("m|" .. tostring(kind or label) .. "|" .. tostring(isAll), insts, X.PART_LIMIT)
	end
	local target, capped = nil, false
	if #insts == 1 and not asPlace then
		target = insts[1]
	else
		target = Instance.new("Folder")
		target.Name = asPlace and "Workspace" or "InstanceX_Models"
		local n = 0
		local use = {}
		for i, it in ipairs(insts) do
			if i > X.PART_LIMIT then capped = true break end
			use[#use + 1] = it
		end
		local clones = {}
		local dn, doneN = X.dn(), 0
		local what = kind or "model"
		if dn then dn.count(what, 0, #use) end
		X.parallelMap(use, function(it, i)
			local was = it.Archivable
			it.Archivable = true
			clones[i] = it:Clone()
			it.Archivable = was
			doneN += 1
			if dn and doneN % 5 == 0 then dn.count(what, doneN, #use) end
		end, 6)
		for i = 1, #use do
			if clones[i] then
				clones[i].Parent = target
				n += 1
			end
		end
		if n == 0 then
			out("Nothing to download (those objects are gone from the game).")
			return btn and K.flash(btn, "Empty")
		end
	end
	local safe = tostring(label):gsub("[^%w_%-]", "_"):sub(1, 40)
	pcall(function() if makefolder and isfolder and not isfolder("InstanceX") then makefolder("InstanceX") end end)
	local name
	if kind then
		local pth = X.uniquePath(X.fileBase(kind, #insts, isAll) .. (noIds and "_noids" or "") .. (asPlace and "_place" or "") .. (parts > 1 and ("_part" .. part .. "of" .. parts) or ""), asPlace and ".rbxlx" or ".rbxmx")
		name = pth:sub(1, #pth - 6)
	else
		name = "InstanceX/Model_" .. safe .. (noIds and "_noid_" or "_") .. os.date("%H-%M-%S")
	end
	if btn then K.flash(btn, "Saving...") end
	task.spawn(function()
		local ok, res = pcall(save, target, name, { ForceBuiltin = true, Decompile = false, IgnoreDefaultProps = true, RemovePlayerCharacters = false, SafeMode = false, Turbo = true, NoAssetIds = noIds == true, PlaceWrap = asPlace == true })
		if #insts > 1 or asPlace then pcall(function() target:Destroy() end) end
		out(ok and ("Saved " .. tostring(res or name) .. (parts > 1 and string.format(" - part %d of %d (entries %d-%d of %d). %s", part, parts, ia, ib, fullN, part < parts and "Download again for the next part." or "That was the last part.") or "")) or ("Could not save: " .. tostring(res)))
		if btn then K.flash(btn, ok and "Saved" or "Fail") end
	end)
end

function X.downloadModels(pickedOnly, btn, fmt)
	return X.downloadKind("Model", pickedOnly, btn, fmt or "rbxmx_noid")
end

-- small chooser next to the clicked download button: list or RBXMX
function X.pickFormat(anchor, kind, cb)
	if kind == "Anim" then return cb("list") end
	local opts = { { kind == "Model" and "List (.txt)" or "List + usable script (.lua)", "list" } }
	if kind == "OBJ" or kind == "Model" then
		opts[#opts + 1] = { "RBXMX - usable (no IDs)", "rbxmx_noid" }
		opts[#opts + 1] = { "RBXMX - full (with IDs)", "rbxmx" }
		opts[#opts + 1] = { "Place file - usable (no IDs)", "rbxlx_noid" }
		opts[#opts + 1] = { "Place file - full (with IDs)", "rbxlx" }
	else
		opts[#opts + 1] = { "RBXMX", "rbxmx" }
		opts[#opts + 1] = { "Place file (.rbxlx)", "rbxlx" }
	end
	local gui = anchor:FindFirstAncestorWhichIsA("ScreenGui")
	if not gui then return cb(opts[1][2]) end
	if X.fmtPop then pcall(function() X.fmtPop:Destroy() end) X.fmtPop = nil end
	local W, H = 230, 6 + #opts * 30
	local f = Instance.new("Frame")
	f.Name = "IXFormat"
	f.BackgroundColor3 = Color3.fromRGB(36, 36, 36)
	f.BorderSizePixel = 0
	f.ZIndex = 900
	f.Active = true
	f.Size = UDim2.fromOffset(W, H)
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(80, 80, 80)
	st.Parent = f
	local conn
	local function close()
		if conn then conn:Disconnect() conn = nil end
		pcall(function() f:Destroy() end)
		if X.fmtPop == f then X.fmtPop = nil end
	end
	for i, o in ipairs(opts) do
		local b = K.newButton(f, o[1], i == 1 and C.btn or C.sel)
		b.Position = UDim2.fromOffset(5, 3 + (i - 1) * 30)
		b.Size = UDim2.fromOffset(W - 10, 26)
		b.ZIndex = 901
		b.MouseButton1Click:Connect(function()
			close()
			cb(o[2])
		end)
	end
	local inset = gui.IgnoreGuiInset and Vector2.zero or game:GetService("GuiService"):GetGuiInset()
	local ap, as = anchor.AbsolutePosition - inset, anchor.AbsoluteSize
	local view = gui.AbsoluteSize
	local x = math.clamp(ap.X, 0, math.max(0, view.X - W))
	local y = ap.Y - H - 2
	if y < 0 then y = ap.Y + as.Y + 2 end
	y = math.clamp(y, 0, math.max(0, view.Y - H))
	f.Position = UDim2.fromOffset(x, y)
	f.Parent = gui
	X.fmtPop = f
	conn = game:GetService("UserInputService").InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			local fp, fs = f.AbsolutePosition, f.AbsoluteSize
			if not (pos.X >= fp.X and pos.X <= fp.X + fs.X and pos.Y >= fp.Y and pos.Y <= fp.Y + fs.Y) then close() end
		end
	end)
end

-- public / private check for a sound id: public when Roblox hands out the asset's info
X.accessCache = {}
function X.soundAccess(idStr)
	local n = tostring(idStr or ""):match("%d+")
	if not n then return "PRIVATE" end
	if X.accessCache[n] then return X.accessCache[n] end
	local Market = game:GetService("MarketplaceService")
	local res
	for _ = 1, 2 do
		local ok, info = pcall(Market.GetProductInfo, Market, tonumber(n), Enum.InfoType.Asset)
		if ok and type(info) == "table" then res = "PUBLIC" break end
		local msg = tostring(info):lower()
		if msg:find("throttl") or msg:find("too many") or msg:find("http") then task.wait(1) else res = "PRIVATE" break end
	end
	res = res or "UNKNOWN"
	if res ~= "UNKNOWN" then X.accessCache[n] = res end
	task.wait(0.12)
	return res
end

-- checks many sound ids at once (16 workers); anything not answered within a minute is left as UNKNOWN
function X.soundAccessBatch(ids, onProgress)
	local seen, queue = {}, {}
	for _, id in ipairs(ids) do
		local n = tostring(id or ""):match("%d+")
		if n and not seen[n] and not X.accessCache[n] then
			seen[n] = true
			queue[#queue + 1] = n
		end
	end
	local total = #queue
	if total == 0 then return end
	local Market = game:GetService("MarketplaceService")
	local qi, running, finished = 0, 0, 0
	local function worker()
		while true do
			qi += 1
			local n = queue[qi]
			if not n then break end
			local res
			for attempt = 1, 3 do
				local ok, info = pcall(Market.GetProductInfo, Market, tonumber(n), Enum.InfoType.Asset)
				if ok and type(info) == "table" then res = "PUBLIC" break end
				local msg = tostring(info):lower()
				if msg:find("throttl") or msg:find("too many") or msg:find("http") then task.wait(0.5 * attempt) else res = "PRIVATE" break end
			end
			if res then X.accessCache[n] = res end
			finished += 1
			if onProgress and finished % 25 == 0 then onProgress(finished, total) end
		end
		running -= 1
	end
	for _ = 1, math.min(16, total) do
		running += 1
		task.spawn(worker)
	end
	local t0 = os.clock()
	while running > 0 and os.clock() - t0 < 60 do task.wait(0.1) end
end

-- list file:  SFX | NAME | LOCATION | ID | PUBLIC or PRIVATE   /   VFX | NAME | LOCATION | ID
function X.writeList(kind, list, btn, tag)
	if btn then K.flash(btn, "Working...") end
	task.spawn(function()
		local isAll = tag == "all" or tag == "search_all"
		local gname = X.gameName()
		local full = list
		local part, parts, pa, pb
		list, part, parts, pa, pb = X.takePart(kind .. "|" .. tostring(tag), full, X.PART_LIMIT)
		local usable = kind == "VFX" or kind == "SFX" or kind == "OBJ"
		local idTitle = (kind == "VFX" or kind == "SFX") and "ID" or "MESH IDS"
		local function cell(v, n)
			v = tostring(v):gsub("%s+", " ")
			if #v > n then v = v:sub(1, n - 2) .. ".." end
			return v .. string.rep(" ", n - #v)
		end
		local nw, lw = 4, 8
		for _, it in ipairs(list) do
			nw = math.max(nw, math.min(#tostring(it.name or ""), 30))
			lw = math.max(lw, math.min(#tostring(it.path or ""), 56))
		end
		local bar = "-- " .. string.rep("=", 78)
		local thin = "-- " .. string.rep("-", 78)
		local lines = {
			bar,
			string.format("--  Instance X  %s  from  %s", kind, gname),
			string.format("--  place %s    %s    %d entr%s", tostring(game.PlaceId), os.date("%Y-%m-%d %H:%M:%S"), #list, #list == 1 and "y" or "ies"),
			bar,
			string.format("--  %3s  %s  %s  %s", "#", cell("NAME", nw), cell("LOCATION", lw), idTitle),
			thin,
		}
		for i, it in ipairs(list) do
			local id = (tostring(it.id or ""):gsub("%c", " "))
			if id == "" and kind ~= "VFX" and kind ~= "SFX" then id = "-" end
			lines[#lines + 1] = string.format("--  %3d  %s  %s  %s", i, cell(it.name or "", nw), cell(it.path or "", lw), id)
		end
		if parts > 1 then table.insert(lines, 4, string.format("--  part %d of %d   (entries %d-%d of %d)", part, parts, pa, pb, #full)) end
		lines[#lines + 1] = bar
		if usable then
			lines[#lines + 1] = "--  SCRIPT   rebuilds every effect from its properties and replays them in the order they were seen"
			lines[#lines + 1] = "--           (works on the client in any game, no original instance needed)"
			lines[#lines + 1] = bar
			lines[#lines + 1] = ""
		end

		-- usable version: every effect rebuilt from its properties (same script as the Copy button), replayed in the order and spacing it was seen
		local script
		if usable then
			local function specOf(it)
				if it.spec then return it.spec end
				if not it.inst then return nil end
				local ok, sp
				if kind == "VFX" then
					ok, sp = pcall(K.buildVFXEvent, it.inst, it.inst:FindFirstAncestorOfClass("Model"), 0)
				elseif kind == "SFX" then
					ok, sp = pcall(K.buildSFXEvent, it.inst, nil, 0)
				else
					ok, sp = pcall(K.buildObjEvent, it.inst, nil, 0)
				end
				return ok and sp or nil
			end
			local sorted = {}
			for i, it in ipairs(list) do
				it.order = it.at or i
				sorted[#sorted + 1] = it
			end
			table.sort(sorted, function(x, y) return x.order < y.order end)
			if #sorted > 10000 then
				for i = #sorted, 10001, -1 do sorted[i] = nil end
			end
			-- several effects are built at the same time
			local specs = {}
			local dn, doneN = X.dn(), 0
			if dn then dn.count(kind, 0, #sorted) end
			X.parallelMap(sorted, function(it, i)
				specs[i] = specOf(it)
				doneN += 1
				if dn and doneN % 5 == 0 then dn.count(kind, doneN, #sorted) end
			end, 6)
			if dn then dn.count(kind, #sorted, #sorted) end
			local events, tcur, prev = {}, 0, nil
			for i, it in ipairs(sorted) do
				local sp = specs[i]
				if sp then
					if prev then tcur = tcur + math.min(math.max(it.order - prev, 0), 1.5) end
					prev = it.order
					local e = table.clone(sp)
					e.t = tcur
					events[#events + 1] = e
				end
			end
			if #events > 0 then
				local okG, code = pcall(K.genStandaloneFX, events, string.format("%s  %s  (%d effects, replayed in order)", kind, gname, #events))
				if okG then script = code end
			end
		end

		local text = table.concat(lines, "\n")
		if script then text = text .. "\n\n" .. script end
		local base = X.fileBase(kind, #list, isAll) .. (parts > 1 and ("_part" .. part .. "of" .. parts) or "")
		local path = X.uniquePath(base, usable and ".lua" or ".txt")
		local ok, err = pcall(writefile, path, Clip.stamp(text))
		out(ok and string.format("Saved %d %s entries to workspace/%s%s", #list, kind, path, (usable and not script) and " (list only: nothing could be rebuilt)" or "") or ("Could not save: " .. tostring(err)))
		if ok and parts > 1 then
			local note = string.format("Part %d of %d saved (entries %d-%d of %d). %s", part, parts, pa, pb, #full, part < parts and "Press download again for the next part." or "That was the last part.")
			out(note)
			local dn = X.dn()
			if dn then task.delay(1.2, function() dn.say(note) end) end
		end
		if btn then K.flash(btn, ok and "Saved" or "Fail") end
	end)
end

function X.pickItems(kind, pickedOnly)
	local f = ""
	if pickedOnly then
		f = (searchBoxes[kind] and searchBoxes[kind].Text or ""):lower()
		if f == "" then return nil, "Type something in the " .. kind .. " search box first. Picked = every row that matches your search." end
	end
	local src = {}
	if kind == "Model" then
		for _, it in pairs(X.modelItems) do src[#src + 1] = it end
	else
		src = X.fxList[kind] or {}
	end
	local list = {}
	for _, it in ipairs(src) do
		if f == "" or it.hay:find(f, 1, true) then list[#list + 1] = it end
	end
	return list, nil, f
end

function X.downloadKind(kind, pickedOnly, btn, fmt)
	if fmt == nil or kind == "Anim" then return X.downloadLog(kind, pickedOnly, btn) end
	if not writefile then
		out("This executor cannot write files.")
		return K.flash(btn, "No file")
	end
	local list, why, f = X.pickItems(kind, pickedOnly)
	if not list then
		out(why)
		return K.flash(btn, "Search first")
	end
	if #list == 0 then
		out("No " .. kind .. " " .. (pickedOnly and "matches that search." or "logged yet."))
		return K.flash(btn, "None")
	end
	if fmt == "list" then return X.writeList(kind, list, btn, pickedOnly and "picked" or "all") end
	local insts = {}
	for _, it in ipairs(list) do
		if it.inst then insts[#insts + 1] = it.inst end
	end
	X.modelDownload(insts, kind .. (pickedOnly and ("_picked_" .. f) or "_all"), btn, fmt == "rbxmx_noid" or fmt == "rbxlx_noid", kind, not pickedOnly, fmt == "rbxlx" or fmt == "rbxlx_noid")
end

-- one logged entry: list line or RBXMX
function X.entryDownload(fmt, kind, insts, name, path, id, btn)
	if fmt == "list" then
		return X.writeList(kind, { { name = name, path = path, id = id or "", inst = insts and insts[1] } }, btn, (tostring(name):gsub("[^%w_%-]", "_")))
	end
	X.modelDownload(insts, name, btn, fmt == "rbxmx_noid" or fmt == "rbxlx_noid", kind, false, fmt == "rbxlx" or fmt == "rbxlx_noid")
end

-- spawn a copy in front of you (only you see it) so you can look at it
function X.runModel(inst, btn)
	if not inst then return end
	local okC, cl = pcall(function()
		local was = inst.Archivable
		inst.Archivable = true
		local c = inst:Clone()
		inst.Archivable = was
		return c
	end)
	if not okC or not cl then return btn and K.flash(btn, "Gone") end
	pcall(function() if X.runClone then X.runClone:Destroy() end end)
	X.runClone = cl
	cl:SetAttribute("_LoggerClone", true)
	local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
	local cf = hrp and (hrp.CFrame * CFrame.new(0, 2, -10)) or CFrame.new(0, 10, 0)
	pcall(function()
		if cl:IsA("BasePart") then
			cl.CFrame = cf
		elseif cl:IsA("Model") then
			cl:PivotTo(cf)
		else
			local h = cl:FindFirstChild("Handle") or cl:FindFirstChildWhichIsA("BasePart", true)
			if h then h.CFrame = cf end
		end
	end)
	for _, x in ipairs(cl:GetDescendants()) do
		if x:IsA("BasePart") then x.Anchored = true x.CanCollide = false end
	end
	if cl:IsA("BasePart") then cl.Anchored = true cl.CanCollide = false end
	cl.Parent = workspace
	if btn then K.flash(btn, "Spawned") end
end

function X.watchModel(d)
	if not Run.alive or paused or not d.Parent then return end
	if os.clock() - (X.animStamp or -100) > 6 then return end
	if d:GetAttribute("_LoggerClone") or d:GetAttribute("_Replay") then return end
	local now = os.clock()
	if now - (X.modelT or 0) > 1 then X.modelT, X.modelN = now, 0 end
	X.modelN += 1
	if X.modelN > 120 then return end
	local isGroup = d:IsA("Model") or d:IsA("Tool") or d:IsA("Accoutrement")
	if not isGroup then
		-- a loose part: when it sits inside a model, that model logs it
		local anc = d.Parent
		while anc and anc ~= workspace do
			if anc:IsA("Model") or anc:IsA("Tool") or anc:IsA("Accoutrement") then return end
			anc = anc.Parent
		end
	elseif d:IsA("Model") then
		if Players:GetPlayerFromCharacter(d) then return end
		local up = d:FindFirstAncestorOfClass("Model")
		if up and Players:GetPlayerFromCharacter(up) then return end
	end
	task.wait(0.35)
	if not Run.alive then return end
	local target = d
	if not d.Parent then
		local okC, cl = pcall(function()
			local was = d.Archivable
			d.Archivable = true
			local c = d:Clone()
			d.Archivable = was
			return c
		end)
		if not okC or not cl then return end
		target = cl
	end
	local parts, seenMesh, meshList = 0, {}, {}
	local list = target:IsA("BasePart") and { target } or target:GetDescendants()
	for i, x in ipairs(list) do
		if i > 1500 then break end
		if x:IsA("BasePart") then parts += 1 end
		local id
		if x:IsA("MeshPart") or x:IsA("SpecialMesh") or x:IsA("FileMesh") then
			local okM, v = pcall(function() return x.MeshId end)
			if okM then id = v end
		end
		if id and id ~= "" and not seenMesh[id] and #meshList < 6 then
			seenMesh[id] = true
			meshList[#meshList + 1] = id
		end
	end
	if parts == 0 then return end
	local sizeTxt = ""
	pcall(function()
		local sz = target:IsA("BasePart") and target.Size or target:GetExtentsSize()
		sizeTxt = string.format(", size %.1f x %.1f x %.1f", sz.X, sz.Y, sz.Z)
	end)
	local cls = d.ClassName
	local label = (isGroup and cls or ("3D " .. cls)) .. ": " .. d.Name
	local okP, path = pcall(K.shortPath, d)
	path = okP and path or d.Name
	local detail = string.format("%s\n%d part(s), %s%s", path, parts, cls, sizeTxt)
	if #meshList > 0 then detail ..= "\nMesh: " .. table.concat(meshList, ", ") end
	local key = "model|" .. cls .. "|" .. d.Name .. "|" .. parts .. "|" .. (meshList[1] or "")
	X.modelCount = (X.modelCount or 0) + 1
	if X.modelCount > 8000 then
		table.clear(X.modelItems)
		X.modelCount = 0
	end
	X.modelItems[key] = { inst = target, name = d.Name, path = path, id = table.concat(meshList, ", "), hay = (label .. " " .. detail):lower() }
	local actions = {
		act("Download", function(btn) X.pickFormat(btn, "Model", function(fmt) X.entryDownload(fmt, "Model", { target }, d.Name, path, meshList[1], btn) end) end, C.green, 1, 1.4),
		act("Run", function(btn) X.runModel(target, btn) end, C.sel, 1, 1),
		copyAct("Path", function() return path end, "the path", 1),
		copyAct("Name", function() return d.Name end, "the name", 1),
	}
	if meshList[1] then actions[#actions + 1] = copyAct("Mesh ID", function() return meshList[1] end, "the mesh id", 2) end
	addEntry("Model", key, label, detail, d.Name, actions, Color3.fromRGB(235, 165, 70))
end

X.OBJ_COLOR = Color3.fromRGB(235, 165, 70)

function X.logObj(d)
	local okS, ev = pcall(K.buildObjEvent, d, nil, 0)
	if not okS or not ev or not ev.spec then return end
	local nparts = #ev.spec.parts
	local key = "obj|" .. d.ClassName .. "|" .. d.Name .. "|" .. nparts
	local label = (ev.dummy and "Dummy: " or "Object: ") .. d.Name
	X.fxAdd("OBJ", key, { inst = d, name = d.Name, path = K.shortPath(d), id = "", spec = ev, hay = (label .. " " .. K.shortPath(d)):lower() })
	local function script() return K.genStandaloneFX({ ev }, "OBJ " .. d.Name) end
	local detail = string.format("%s\n%d part(s), %s%s", K.shortPath(d), nparts, d.ClassName, ev.dummy and ", has a Humanoid" or "")
	local actions = {
		act("Copy", function(btn)
			toClip(script(), "the object script")
			K.flash(btn, "Copied!")
		end, C.sel, 1, 1),
		runAct(function() K.runEvents({ ev }, "OBJ " .. d.Name) end, 1, 0.9),
		act("VIEW FULL CODE", function()
			openViewer("OBJ - " .. d.Name, { { name = "Script", get = function(cb) cb(script()) end } }, 1)
		end, C.sel, 1, 2.2),
		act("To library", function(btn) X.libSave({ ev }, label, btn) end, C.green, 2),
	}
	addEntry("OBJ", key, label, detail, d.Name, actions, X.OBJ_COLOR)
end

function X.logCam(seg)
	if X.cut and X.cut.opt and X.cut.opt.auto then return end
	local ev = seg.ev
	local pts = ev.cam and #ev.cam or 0
	if pts < 2 then return end
	local dur = ev.cam[pts][1] or 0
	if not ev.dur or ev.dur <= 0 then ev.dur = dur end
	local key = "cam|" .. math.floor(seg.start * 10)
	local function script() return K.genStandaloneFX({ ev }, "Cutscene camera") end
	local detail = string.format("Cutscene camera | %d points | %.1fs\nThe game took over your camera (Scriptable / fixed / looking at something that is not you).", pts, dur)
	local actions = {
		act("Copy", function(btn)
			toClip(script(), "the cutscene camera script")
			K.flash(btn, "Copied!")
		end, C.sel, 1, 1),
		runAct(function() K.runEvents({ ev }, "Cutscene camera") end, 1, 0.9),
		act("VIEW FULL CODE", function()
			openViewer("Cutscene camera", { { name = "Script", get = function(cb) cb(script()) end } }, 1)
		end, C.sel, 1, 2.2),
		act("To library", function(btn) X.libSave({ ev }, "Cutscene camera " .. string.format("%.1fs", dur), btn) end, C.green, 2),
	}
	addEntry("OBJ", key, string.format("CAMERA: cutscene %.1fs", dur), detail, "cutscene camera", actions, Color3.fromRGB(190, 125, 235))
end

function X.camActive(c)
	if workspace:GetAttribute("_ReplayCam") then return false end
	local ct = c.CameraType
	if ct == Enum.CameraType.Scriptable or ct == Enum.CameraType.Fixed or ct == Enum.CameraType.Watch
		or ct == Enum.CameraType.Attach or ct == Enum.CameraType.Track then
		return true
	end
	local subj, ch = c.CameraSubject, lp.Character
	if subj ~= nil and ch ~= nil and not subj:IsDescendantOf(ch) then return true end
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if root then
		local dist = (c.CFrame.Position - root.Position).Magnitude
		if dist > 200 then return true end
		local okZ, maxZ = pcall(function() return lp.CameraMaxZoomDistance end)
		if okZ and type(maxZ) == "number" and dist > maxZ + 12 then return true end
	end
	return false
end

function X.camAttachFinal(seg, wl)
	local ev = seg.ev
	local segId = math.floor(seg.start * 100)
	local shift = math.max(wl.start - seg.start, 0)
	local cl = table.clone(ev)
	cl.segId = segId
	if shift > 0 then
		local pts = {}
		for _, pt in ipairs(ev.cam) do
			if pt[1] >= shift then pts[#pts + 1] = { pt[1] - shift, pt[2], pt[3] } end
		end
		if #pts < 2 then return end
		cl.cam = pts
		cl.t = 0
	else
		cl.t = seg.start - wl.start
	end
	cl.dur = cl.cam[#cl.cam][1]
	local out = {}
	for _, e in ipairs(animFX[wl.id] or {}) do
		if not (e.kind == "cam" and e.segId == segId) then out[#out + 1] = e end
	end
	animFX[wl.id] = fxWindows.merge(out, { cl })
	pcall(refreshExtra, wl.id)
end

function X.camEnd(seg)
	X.camSeg = nil
	X.camIdle = nil
	seg.endT = seg.endT or os.clock()
	if not K.camKeep(seg.ev) then return end
	pcall(X.logCam, seg)
	local hit = false
	for _, wl in ipairs(X.winLog) do
		if seg.start <= wl.finish + 1.5 and seg.endT >= wl.start - 1 then
			X.camAttachFinal(seg, wl)
			hit = true
		end
	end
	if hit then
		seg.attached = true
		return
	end
	local la = X.lastAnim
	if la and seg.start >= la.start - (X.pre + 2) and seg.start - la.start < 12 then
		X.camAttachFinal(seg, { id = la.id, start = la.start })
		seg.attached = true
	end
end

function X.camStep()
	local c = workspace.CurrentCamera
	if not c then return end
	local ch = lp.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if root then X.lastRootCF = root.CFrame end
	local rootCF = (root and root.CFrame) or X.lastRootCF
	if not rootCF then return end
	local now = os.clock()
	local seg = X.camSeg
	local forced = X.camForceUntil ~= nil and now < X.camForceUntil
	if X.camActive(c) or forced then
		X.camIdle = nil
		if not seg then
			seg = { start = now, rootCF = rootCF, ev = { kind = "cam", name = "Cutscene camera", t = 0, props = {}, cam = {}, dur = 0, segId = math.floor(now * 100), forced = forced or nil } }
			X.camSeg = seg
			X.camLastOn = now
			for _, pc in ipairs(X.pendCut) do
				if now - pc.t < 6 then
					X.forceCut[pc.track] = true
					task.defer(logAnim, pc.animator, pc.track)
				end
			end
			X.pendCut = {}
			table.insert(X.camSegs, seg)
			while #X.camSegs > 12 do table.remove(X.camSegs, 1) end
			for _, w in ipairs(fxWindows) do
				if now <= w.finish then
					seg.attached = true
					local cl = table.clone(seg.ev)
					cl.t = math.max(now - w.start, 0)
					table.insert(w.events, cl)
				end
			end
		end
		if forced then seg.ev.forced = true end
		local dt = now - seg.start
		local pts = seg.ev.cam
		local last = pts[#pts]
		if dt < 150 and #pts < 2600 and (not last or dt - last[1] >= 0.04) then
			pts[#pts + 1] = { dt, seg.rootCF:ToObjectSpace(c.CFrame), c.FieldOfView }
		end
	elseif seg then
		X.camIdle = X.camIdle or now
		if now - X.camIdle >= 0.5 then
			seg.endT = X.camIdle
			X.camEnd(seg)
		end
	end
end

local function logSFX(s, at)
	if not Run.alive or s.SoundId == "" then return end
	recordFX("sfx", s, nil, at)
	do
		local now = os.clock()
		if now - (X.lastRow[s] or 0) < 0.15 then return end
		X.lastRow[s] = now
	end

	if not (X.passes(s) or X.nearMine(s)) then return end
	local id = s.SoundId
	if excludedSFX[id] then return end
	sfxLabel[id] = s.Name
	X.fxAdd("SFX", id, { inst = s, name = s.Name, path = K.shortPath(s), id = id, hay = (s.Name .. " " .. K.shortPath(s) .. " " .. id):lower() })

	local okSpec, spec = pcall(K.buildSFXEvent, s, nil, 0)
	if okSpec and spec then
		sfxSpec[id] = spec
		if X.fxMap.SFX[id] then X.fxMap.SFX[id].spec = spec end
	end
	local function script() return K.genStandaloneFX({ sfxSpec[id] }, "SFX " .. (sfxLabel[id] or id)) end

	local detail = string.format(
		"%s\n%s\nVolume: %.2f | Speed: %.2f | Loop: %s | Length: %.2fs",
		K.shortPath(s), id, s.Volume, s.PlaybackSpeed, tostring(s.Looped), s.TimeLength
	)
	local actions = {
		act("Copy", function(btn)
			if not sfxSpec[id] then return K.flash(btn, "No data") end
			toClip(script(), "the SFX script")
			K.flash(btn, "Copied!")
		end, C.sel, 1, 1),
		runAct(function()
			if not sfxSpec[id] then error("no data captured") end
			K.runEvents({ sfxSpec[id] }, "SFX " .. (sfxLabel[id] or id))
		end, 1, 0.9),
		act("VIEW FULL CODE", function()
			if not sfxSpec[id] then error("no data captured") end
			openViewer("SFX - " .. (sfxLabel[id] or id), {
				{ name = "Script", get = function(cb) cb(script()) end },
			}, 1)
		end, C.sel, 1, 2.2),
		copyAct("ID", function() return id end, "the sound id", 2),
		{ line = 2, color = C.btn, state = function() return excludedSFX[id] and "Unexcl" or "Excl", excludedSFX[id] end,
			fn = function()
				excludedSFX[id] = not excludedSFX[id] or nil
				refreshAll()
			end },
		{ line = 2, color = C.btn, state = function() return X.blockS[id] and "Unblock" or "Block", X.blockS[id] end,
			fn = function() X.blockToggle("s", id, sfxLabel[id]) end },
		act("To library", function(btn)
			if not sfxSpec[id] then return K.flash(btn, "No data") end
			X.libSave({ sfxSpec[id] }, sfxLabel[id] or id, btn)
		end, C.green, 2),
	}
	addEntry("SFX", id, s.Name, detail, id, actions, C.sfx)
end

local hookedSounds = setmetatable({}, { __mode = "k" })
local function hookSound(s, fromAdded)
	if hookedSounds[s] then return end
	hookedSounds[s] = true
	local last = 0
	local function onPlay()
		if s:GetAttribute("_LoggerClone") or s:GetAttribute("_Replay") then return end
		if X.blockS[s.SoundId] then pcall(function() s:Stop() end) end
		local now = os.clock()
		if now - last < 0.05 then return end
		last = now
		logSFX(s)
	end
	s.Played:Connect(onPlay)
	s:GetPropertyChangedSignal("Playing"):Connect(function()
		if s.Playing then onPlay() end
	end)
	s:GetPropertyChangedSignal("SoundId"):Connect(function()
		if s.Playing and s.SoundId ~= "" then
			last = 0
			onPlay()
		end
	end)
	if fromAdded and s.Playing then task.defer(onPlay) end
end

X.PAGE = 30

X.keyNote = function(id)
	local list = X.markers[id]
	if not list or #list == 0 then return "" end
	local parts, seen = {}, {}
	for _, k in ipairs(list) do
		local key = k[1] .. string.format("%.2f", k[2])
		if not seen[key] and #parts < 12 then
			seen[key] = true
			parts[#parts + 1] = string.format("%s@%.2fs", tostring(k[1]), k[2])
		end
	end
	return " | Keyframes: " .. table.concat(parts, ", ")
end

X.FXOK = {
	ParticleEmitter = true, Fire = true, Smoke = true, Sparkles = true,
	PointLight = true, SpotLight = true, SurfaceLight = true, Highlight = true,
}

function X.relatedFX(e)
	local out, seen = {}, {}
	local function strip(s) return (tostring(s):lower():gsub("[^%w]", "")) end
	local ownName = strip(e.name)
	local sib = {}
	if not X.variants and e.inst and e.inst.Parent then
		for _, a in ipairs(e.inst.Parent:GetChildren()) do
			if a:IsA("Animation") and a ~= e.inst then
				local n = strip(a.Name)
				if n ~= "" and n ~= ownName then sib[#sib + 1] = n end
			end
		end
	end
	local function hayOf(d)
		local hay, p = strip(d.Name), d.Parent
		for _ = 1, 3 do
			if p and p ~= game then
				hay = hay .. " " .. strip(p.Name)
				p = p.Parent
			end
		end
		return hay
	end
	local function isVariant(d)
		if X.variants then return false end
		local hay = hayOf(d)
		for _, n in ipairs(sib) do
			if hay:find(n, 1, true) then return true end
		end
		if ownName ~= "" then
			local a, b = hay:find(ownName, 1, true)
			if a and hay:sub(b + 1, b + 1):match("%d") then return true end
		end
		return false
	end
	local function consider(d)
		if #out >= 60 or seen[d] then return end
		seen[d] = true
		if isVariant(d) then return end
		local cls = d.ClassName
		if cls == "Sound" then
			if d.SoundId == "" then return end
			local ok, ev = pcall(K.buildSFXEvent, d, nil, 0)
			if ok and ev then
				ev.pos = true
				out[#out + 1] = ev
			end
		elseif X.FXOK[cls] then
			local ok, ev = pcall(K.buildVFXEvent, d, nil, tonumber(d:GetAttribute("EmitDelay")) or 0)
			if ok and ev then
				ev.mount = { cf = CFrame.new() }
				out[#out + 1] = ev
			end
		end
	end

	local roots = {}
	local inst = e.inst
	if inst then
		local c = inst:FindFirstAncestorWhichIsA("Tool") or inst:FindFirstAncestorOfClass("Model")
		if c then roots[#roots + 1] = c end
		local p = inst.Parent
		if p and p.Parent and p.Parent ~= game and p ~= c then roots[#roots + 1] = p end
	end
	for _, r in ipairs(roots) do
		local n = 0
		for _, d in ipairs(r:GetDescendants()) do
			n += 1
			if n > 3000 then break end
			consider(d)
		end
	end

	local full = tostring(e.name or ""):lower():gsub("[^%w]", "")
	local tokens = {}
	if #full >= 3 then tokens[1] = full end
	if X.variants then
		for w in tostring(e.name or ""):gmatch("%u?%l+") do
			if #w >= 5 then tokens[#tokens + 1] = w:lower() end
		end
	end
	if #tokens > 0 then
		local rs = game:GetService("ReplicatedStorage")
		local n = 0
		for _, d in ipairs(rs:GetDescendants()) do
			n += 1
			if n > 40000 then break end
			if d.ClassName == "Sound" or X.FXOK[d.ClassName] then
				local hay, p = d.Name:lower(), d.Parent
				for _ = 1, 3 do
					if p and p ~= rs then
						hay = hay .. " " .. p.Name:lower()
						p = p.Parent
					end
				end
				for _, t in ipairs(tokens) do
					if hay:find(t, 1, true) then
						consider(d)
						break
					end
				end
			end
		end
	end
	pcall(X.relatedExtra, e, out)
	return out
end

function X.relatedExtra(e, out)
	local full = (tostring(e.name or ""):lower():gsub("[^%w]", ""))
	if #full < 3 then return end
	local roots = { game:GetService("ReplicatedStorage"), game:GetService("StarterGui"), lp:FindFirstChild("PlayerGui"), game:GetService("ReplicatedFirst") }
	local taken = {}
	local function under(d)
		local p = d.Parent
		for _ = 1, 8 do
			if not p then return false end
			if taken[p] then return true end
			p = p.Parent
		end
		return false
	end
	local n = 0
	for _, r in ipairs(roots) do
		for _, d in ipairs(r:GetDescendants()) do
			n += 1
			if n > 60000 or #out >= 60 then return end
			local cls = d.ClassName
			if (cls == "Model" or cls == "ScreenGui" or cls == "Frame" or cls == "ImageLabel" or cls == "CanvasGroup")
				and not under(d) and not d:IsDescendantOf(gui) and not d:GetAttribute("_Replay") then
				local hay = (d.Name:lower():gsub("[^%w]", ""))
				local p = d.Parent
				for _ = 1, 2 do
					if p and p ~= game and p ~= r then
						hay = hay .. " " .. (p.Name:lower():gsub("[^%w]", ""))
						p = p.Parent
					end
				end
				if hay:find(full, 1, true) then
					local ev
					if cls == "Model" then
						local ok, r2 = pcall(K.buildObjEvent, d, nil, 0)
						if ok and r2 then
							ev = r2
							ev.mount, ev.path, ev.rel = nil, nil, CFrame.new(0, 0, -5)
						end
					else
						local ok, r2 = pcall(X.snapshotGui, d, true)
						if ok and r2 then ev = r2 end
					end
					if ev then
						taken[d] = true
						out[#out + 1] = ev
					end
				end
			end
		end
	end
end

function X.prepareFX(e)
	if fxWindows.related[e.id] then return end
	local ok, list = pcall(X.relatedFX, e)
	fxWindows.related[e.id] = (ok and list) or {}
end

function X.captureRun(id)
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then return false end
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
	if not ok or not track then return false end
	ownTracks[track] = true
	local waited = 0
	while track.Length == 0 and waited < 4 do waited += RunService.Heartbeat:Wait() end
	if track.Length == 0 then return false end
	openFXWindow(id, animator, track)
	track:Play()
	task.wait(track.Length + FX_POST + 0.6)
	pcall(function() track:Stop(0.1) end)
	local list = animFX[id]
	return true, list and #list or 0
end

function X.capture(id, btn, done)
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hum and hum:FindFirstChildOfClass("Animator")) then error("no animator on your character") end
	local label = btn.Text
	btn.Text = "Recording..."
	task.spawn(function()
		local ok = X.captureRun(id)
		if btn.Parent then btn.Text = ok and "Done" or "Fail" end
		task.delay(1.5, function() if btn.Parent then btn.Text = label end end)
		if done then pcall(done) end
	end)
end

function X.autoCapture()
	if X.auto then
		X.auto.stop = true
		X.sAuto.Text = "Stopping..."
		return
	end
	if not X.matches or #X.matches == 0 then
		X.sInfo.Text = "Scan the game and search first - Auto Capture records the animations in the list."
		return
	end
	local list = {}
	for _, e in ipairs(X.matches) do
		if not animFX[e.id] and #list < 300 then list[#list + 1] = e end
	end
	if #list == 0 then
		X.sInfo.Text = "Every animation in this list already has a recording."
		return
	end
	X.confirm(
		"Start Auto Capture?",
		string.format("This plays %d animations on your character one after another (about %d seconds) and records the VFX / SFX the game triggers. Narrow the list with the search box first if you only want some.", #list, #list * 4),
		function() X.autoRun(list) end,
		"Start"
	)
end

function X.autoRun(list)
	local A = { stop = false, played = 0, withFX = 0 }
	X.auto = A
	X.sAuto.Text = "Stop"
	task.spawn(function()
		for i, e in ipairs(list) do
			if A.stop or not Run.alive then break end
			X.sInfo.Text = string.format("Auto capture %d/%d: %s", i, #list, e.name)
			local ok, n = X.captureRun(e.id)
			if ok then
				A.played += 1
				if n and n > 0 then A.withFX += 1 end
			end
		end
		X.auto = nil
		if X.sAuto.Parent then X.sAuto.Text = "Auto Capture" end
		if Run.alive then
			X.sInfo.Text = string.format("Auto capture %s: %d played, %d recorded FX.", A.stop and "stopped" or "finished", A.played, A.withFX)
		end
	end)
end

function X.searchActions(e)
	local id = e.id
	local function frameBtn(text, withFX, w)
		return act(text, function(btn)
			local function finish()
				if withFX then X.prepareFX(e) end
				local okC, code = pcall(K.buildAnimCode, id, withFX)
				if okC then
					toClip(code, "the frame-by-frame script")
					btn.Text = "Copied!"
				else
					out("Failed: " .. tostring(code))
					btn.Text = "Fail"
				end
				task.delay(1.5, function() if btn.Parent then btn.Text = text end end)
			end
			if details[id] then return finish() end
			btn.Text = "Working..."
			requestDetail(id, function(ok, res)
				if not btn.Parent then return end
				if ok then
					finish()
				else
					out("Frame-by-frame failed: " .. tostring(res))
					btn.Text = "Fail"
					task.delay(1.5, function() if btn.Parent then btn.Text = text end end)
				end
			end, function(t) if btn.Parent then btn.Text = t:sub(1, 16) end end)
		end, C.sel, 1, w)
	end
	return {
		frameBtn("Copy", false, 1),
		frameBtn("Full-FX-CUTSCENE", "cut", 2.2),
		act("Preview", function() X.pvOpen(id, e) end, C.green, 1, 1),
		act("VIEW FULL CODE", function()
			X.prepareFX(e)
			openAnimViewer(id)
		end, C.sel, 1, 2.2),
		act("Capture", function(btn) X.capture(id, btn) end, nil, 2),
		act("FX Editor", function() X.prepareFX(e) X.edOpen(id) end, C.sel, 2),
		act("Save all", function(btn) X.saveAllBtn(id, btn) end, C.green, 2),
		{ line = 2, color = C.sel, state = function() return X.convLabel(id), false end, fn = function(btn) X.convCopy(id, btn) end },
		runAct(function() K.playAnim(id) end, 2, 1),
		copyAct("Code", function() return K.simpleCode(id) end, "the AnimationId script", 2),
		copyAct("ID", function() return id end, "the AnimationId", 2),
		{ line = 2, color = C.btn, state = function() local r = X.sv.map[id] return r and "Saved" or "Save", r ~= nil end,
			fn = function()
				X.svToggle(id, e.name)
				refreshAll()
			end },
		{ line = 2, color = C.btn, state = function() local r = X.sv.map[id] return (r and r.fav) and "Unfav" or "Fav", r ~= nil and r.fav == true end,
			fn = function()
				X.svFav(id, e.name)
				refreshAll()
			end },
	}
end

do
	local rawAddEntry = addEntry
	addEntry = function(kind, ...)
		local cat = (kind == "Anim" and "anim") or (kind == "VFX" and "vfx") or (kind == "SFX" and "sfx")
		if cat and X.off[cat] then return end
		return rawAddEntry(kind, ...)
	end
end

function X.addRow(e)
	local id = e.id
	animLabel[id] = animLabel[id] or e.name
	animInfo[id] = animInfo[id] or { priority = "Action", looped = false, speed = 1 }
	local detail = id .. "\n" .. e.path
	if #e.alt > 0 then detail = detail .. "\nAlso named: " .. table.concat(e.alt, ", ") end
	local ent = addEntry("Search", id, e.name, detail, id, X.searchActions(e), C.anim)
	X.sKeyRow(ent, e)
	if ent then
		entriesById[id] = entriesById[id] or {}
		table.insert(entriesById[id], ent)
		refreshExtra(id)
	end
end

function X.fxEventOf(e)
	local inst = e.inst
	if not inst and not e.ev then return nil end
	local okB, ev
	if e.ev then
		okB, ev = true, table.clone(e.ev)
	elseif e.kind == "VFX" then
		okB, ev = pcall(K.buildVFXEvent, inst, nil, 0)
	else
		okB, ev = pcall(K.buildSFXEvent, inst, nil, 0)
	end
	if okB and ev and e.kind == "VFX" then
		if ev.class == "Beam" or ev.class == "Trail" then
			ev.att0 = { cf = CFrame.new(-3, 1, -4) }
			ev.att1 = { cf = CFrame.new(3, 1, -4) }
			ev.mount = ev.att0
		else
			ev.mount = { cf = CFrame.new(0, 1, -4) }
		end
		ev.dur = ev.dur or 2
	end
	if not (okB and ev) then return nil end
	ev.t = 0
	return ev
end

function X.addFxRow(e)
	local isV = e.kind == "VFX"
	local title = isV and (e.class .. ": " .. e.name) or e.name
	local detail = e.path .. "\n" .. ((e.id ~= "" and e.id) or "(no id)") .. ((e.count or 1) > 1 and ("\nFound " .. e.count .. " times in the game") or "")
	local function ev()
		local x = X.fxEventOf(e)
		if not x then error("could not read this effect (it may have been removed from the game)") end
		return x
	end
	local function script() return K.genStandaloneFX({ ev() }, title) end
	local actions = {
		act("Copy", function(btn)
			toClip(script(), "the script")
			K.flash(btn, "Copied!")
		end, C.sel, 1, 1),
		runAct(function() K.runEvents({ ev() }, title) end, 1, 0.9),
		act("VIEW FULL CODE", function()
			openViewer(title, { { name = "Script", get = function(cb) cb(script()) end } }, 1)
		end, C.sel, 1, 2.2),
		copyAct("ID", function() return e.id ~= "" and e.id or e.name end, "the id", 2),
		act("To FX editor", function(btn)
			local E = X.ed
			if not E then return K.flash(btn, "Open FX editor") end
			local x = ev()
			X.edChange(function()
				table.insert(E.events, x)
				E.sel = x
			end)
			K.flash(btn, "Added")
		end, C.green, 2),
		act("To library", function(btn)
			local okE, x = pcall(ev)
			if not okE then return K.flash(btn, "Fail") end
			X.libSave({ x }, title, btn)
		end, C.green, 2),
		isV and act("Edit VFX", function(btn)
			if e.inst and e.inst.Parent ~= nil then return X.vfxEd.open({ e.inst }) end
			local okE, x = pcall(ev)
			if not okE then return K.flash(btn, "Gone") end
			X.vfxEd.fromEvents({ x })
		end, C.sel, 2) or nil,
	}
	local ent = addEntry("Search", "fx|" .. e.key, title, detail, e.id, actions, isV and C.vfx or C.sfx)
	X.sKeyRow(ent, e)
end

function X.addObjRow(e)
	local isM = e.kind == "Model"
	local title = e.class .. ": " .. e.name
	local detail = e.path .. "\n" .. ((e.id ~= "" and e.id) or (isM and "(model)" or "(no mesh id)")) .. ((e.count or 1) > 1 and ("\nFound " .. e.count .. " times in the game") or "")
	local actions = {
		act("Download", function(btn) X.pickFormat(btn, e.kind, function(fmt) X.entryDownload(fmt, e.kind, { e.inst }, e.name, e.path, e.id, btn) end) end, C.green, 1, 1.4),
		act("Run", function(btn) X.runModel(e.inst, btn) end, C.sel, 1, 1),
		copyAct("Path", function() return e.path end, "the path", 1),
		copyAct("Name", function() return e.name end, "the name", 1),
	}
	if e.id ~= "" then actions[#actions + 1] = copyAct("Mesh ID", function() return e.id end, "the mesh id", 2) end
	local ent = addEntry("Search", "obj|" .. e.key, title, detail, e.id ~= "" and e.id or e.name, actions, Color3.fromRGB(235, 165, 70))
	X.sKeyRow(ent, e)
end

-- tap a search row to pick it, tap again to drop it; "Download selected" saves what is picked
X.sSel = {}
X.rowE = setmetatable({}, { __mode = "k" })
function X.sCount()
	local n = 0
	for _ in pairs(X.sSel) do n += 1 end
	if X.sSelBtn then X.sSelBtn.Text = n > 0 and ("Download selected (" .. n .. ")") or "Download selected" end
end
function X.sKeyRow(ent, e)
	local row = ent and ent.row
	if not row then return end
	X.rowE[row] = e
	if X.sSel[e] then row.BackgroundColor3 = C.sel end
	local lbl = row:FindFirstChildOfClass("TextButton")
	if not lbl then return end
	lbl.MouseButton1Click:Connect(function()
		X.sSel[e] = (not X.sSel[e]) or nil
		for _, r in ipairs(queues.Search) do
			local ee = X.rowE[r]
			if ee then r.BackgroundColor3 = X.sSel[ee] and C.sel or rowBase[r] end
		end
		X.sCount()
	end)
end

function X.dbFor(kind)
	if kind == "VFX" then return X.dbV or {} end
	if kind == "SFX" then return X.dbS or {} end
	if kind == "OBJ" then return X.dbO or {} end
	if kind == "Model" then return X.dbM or {} end
	return X.db or {}
end

function X.kindWord(kind)
	if kind == "Anim" then return "animations" end
	if kind == "OBJ" then return "objects" end
	if kind == "Model" then return "models" end
	return kind .. " effects"
end

-- download what is shown, what is picked, or everything of this kind (straight from the scan, nothing has to be drawn first)
function X.sDownload(mode, btn, fmt)
	if not writefile then
		out("This executor cannot write files.")
		return K.flash(btn, "No file")
	end
	if not X.db then
		out("Press Scan game first.")
		return K.flash(btn, "Scan first")
	end
	local kind = X.sKind
	local list = {}
	if mode == "all" then
		list = X.dbFor(kind)
	elseif mode == "shown" then
		list = X.matches or {}
	else
		for _, e in ipairs(X.dbFor(kind)) do
			if X.sSel[e] then list[#list + 1] = e end
		end
	end
	if #list == 0 then
		out(mode == "selected" and "Tap rows to pick them first." or "Nothing to download.")
		return K.flash(btn, "None")
	end
	if kind ~= "Anim" then
		if fmt and fmt ~= "list" then
			local insts = {}
			for _, e in ipairs(list) do
				if e.inst and e.inst.Parent then insts[#insts + 1] = e.inst end
			end
			if #insts == 0 then
				out("Those objects are not in the game right now, so there is nothing to put in an RBXMX. Use List instead.")
				return K.flash(btn, "Gone")
			end
			return X.modelDownload(insts, "search_" .. kind .. "_" .. mode, btn, fmt == "rbxmx_noid" or fmt == "rbxlx_noid", kind, mode == "all", fmt == "rbxlx" or fmt == "rbxlx_noid")
		end
		return X.writeList(kind, list, btn, "search_" .. mode)
	end
	local lines = { string.format("-- Instance X search Anim (%s), place %s, %s, %d entries", mode, tostring(game.PlaceId), os.date("%Y-%m-%d %H:%M:%S"), #list), "" }
	for i, e in ipairs(list) do
		lines[#lines + 1] = string.format("[%d] %s\n%s\n%s\n", i, tostring(e.name), tostring(e.id or ""), tostring(e.path or ""))
	end
	pcall(function() if makefolder and isfolder and not isfolder("InstanceX") then makefolder("InstanceX") end end)
	local name = "InstanceX/Search_Anim_" .. mode .. "_" .. tostring(game.PlaceId) .. "_" .. os.date("%H-%M-%S") .. ".txt"
	local ok, err = pcall(writefile, name, Clip.stamp(table.concat(lines, "\n")))
	out(ok and string.format("Saved %d Anim entries to workspace/%s", #list, name) or ("Could not save: " .. tostring(err)))
	K.flash(btn, ok and "Saved" or "Fail")
end

function X.more()
	local list = lists.Search
	local old = list:FindFirstChild("MoreBtn")
	if old then old:Destroy() end
	local to = math.min(X.shown + X.PAGE, #X.matches)
		local adder = X.sKind == "Anim" and X.addRow or ((X.sKind == "OBJ" or X.sKind == "Model") and X.addObjRow or X.addFxRow)
	local firstNew = X.shown + 1
	for i = X.shown + 1, to do adder(X.matches[i]) end
	if X.sKind == "Anim" and to >= firstNew then
		X.fxToken = (X.fxToken or 0) + 1
		local my, list = X.fxToken, X.matches
		task.spawn(function()
			for i = firstNew, to do
				if my ~= X.fxToken or not Run.alive then return end
				local e = list[i]
				if e and not X.fxN[e.id] and not animFX[e.id] then
					pcall(X.prepareFX, e)
					local rel = fxWindows.related[e.id] or {}
					local v, s = 0, 0
					for _, ev in ipairs(rel) do
						if ev.kind == "vfx" then v += 1 else s += 1 end
					end
					X.fxN[e.id] = { v = v, s = s }
				end
				if e then pcall(refreshExtra, e.id) end
				task.wait(0.02)
			end
		end)
	end
	X.shown = to
	local total = #X.dbFor(X.sKind)
	X.sInfo.Text = string.format("%d of %d %s match%s - showing %d", #X.matches, total, X.kindWord(X.sKind),
		(X.sKind == "Anim" and X.cat ~= "All") and (" (" .. X.cat .. ")") or "", X.shown)
	if X.shown < #X.matches then
		local b = K.newButton(list, string.format("Show more (%d left)", #X.matches - X.shown), C.btn)
		b.Name = "MoreBtn"
		b.Size = UDim2.new(1, -6, 0, 34)
		b.LayoutOrder = 1000000
		b.MouseButton1Click:Connect(X.more)
	end
end

function X.render()
	if not X.db then
		X.sInfo.Text = "Press Scan game to list every animation in this game."
		return
	end
	local tokens = {}
	for w in X.sBox.Text:lower():gmatch("%S+") do tokens[#tokens + 1] = w end
	local matches = {}
	local src = X.dbFor(X.sKind)
	X.rTok = (X.rTok or 0) + 1
	local rmy = X.rTok
	for i, e in ipairs(src) do
		if i % 4000 == 0 then
			task.wait()
			if X.rTok ~= rmy then return end
		end
		local ok = true
		for _, t in ipairs(tokens) do
			if not e.hay:find(t, 1, true) then
				ok = false
				break
			end
		end
		if ok and X.sKind == "Anim" and X.cat ~= "All" then
			e.cat = e.cat or K.animCat(e)
			ok = e.cat == X.cat
		end
		if ok then matches[#matches + 1] = e end
	end
	if X.az then table.sort(matches, function(a, b) return tostring(a.name):lower() < tostring(b.name):lower() end) end
	X.matches, X.shown = matches, 0
	clearKind("Search")
	X.more()
end

function X.scan()
	if X.scanning then return end
	X.scanning = true
	X.sScan.Text = "Scanning..."
	X.sInfo.Text = "Scanning the whole game for animations..."
	local db, byId, count = {}, {}, 0
	local dbV, dbS, byV, byS = {}, {}, {}, {}
	local dbO, dbM, byO, byM = {}, {}, {}, {}
	local prefV, prefS, seenI = {}, {}, {}
	local CAP = 200000
	local FXC = { ParticleEmitter = true, Beam = true, Trail = true, Fire = true, Smoke = true, Sparkles = true,
		PointLight = true, SpotLight = true, SurfaceLight = true, Highlight = true, Explosion = true }
	local function addFx(d)
		local tex = ""
		pcall(function() tex = tostring(d.Texture) end)
		local sig = ""
		local plist = VFX_PROPS[d.ClassName]
		if plist then
			for i = 1, #plist do
				local okP, v = pcall(function() return d[plist[i]] end)
				if okP then sig = sig .. tostring(v) .. "," end
			end
		end
		pcall(function() sig = sig .. tostring(d:GetAttribute("EmitCount")) end)
		prefV[d.ClassName .. "|" .. d.Name .. "|" .. tex] = true
		local key = d.ClassName .. "|" .. d.Name .. "|" .. tex .. "|" .. sig
		local e = byV[key]
		if e then
			e.count += 1
			return
		end
		if #dbV >= CAP then return end
		e = { key = key, kind = "VFX", class = d.ClassName, name = d.Name, id = tex, path = d:GetFullName(), inst = d, count = 1 }
		byV[key] = e
		dbV[#dbV + 1] = e
	end
	local OBJC = { MeshPart = true, UnionOperation = true, Part = true, WedgePart = true, CornerWedgePart = true, TrussPart = true, SpawnLocation = true }
	local MODC = { Model = true, Tool = true, Accoutrement = true, Accessory = true }
	local function addObj(d)
		if #dbO >= CAP then return end
		local mesh, tex = "", ""
		if d.ClassName == "MeshPart" then
			mesh, tex = tostring(d.MeshId), tostring(d.TextureID)
		end
		local sz = d.Size
		local key = d.ClassName .. "|" .. d.Name .. "|" .. mesh .. "|" .. tex .. "|" .. string.format("%.1f,%.1f,%.1f", sz.X, sz.Y, sz.Z)
		local e = byO[key]
		if e then
			e.count += 1
			return
		end
		e = { key = key, kind = "OBJ", class = d.ClassName, name = d.Name, id = mesh, path = d:GetFullName(), inst = d, count = 1 }
		byO[key] = e
		dbO[#dbO + 1] = e
	end
	local function addModel(d)
		if #dbM >= CAP then return end
		local key = d.ClassName .. "|" .. d.Name .. "|" .. #d:GetChildren()
		local e = byM[key]
		if e then
			e.count += 1
			return
		end
		e = { key = key, kind = "Model", class = d.ClassName, name = d.Name, id = "", path = d:GetFullName(), inst = d, count = 1 }
		byM[key] = e
		dbM[#dbM + 1] = e
	end
	local function addSnd(d)
		local id = d.SoundId
		if id == "" or id:find("^rbxasset://sounds/") or #dbS >= CAP then return end
		prefS[id] = true
		local okK, key = pcall(function() return id .. "|" .. d.Name .. "|" .. tostring(d.Volume) .. "|" .. tostring(d.PlaybackSpeed) .. "|" .. tostring(d.Looped) end)
		if not okK then key = id .. "|" .. d.Name end
		local e = byS[key]
		if e then
			e.count += 1
			return
		end
		e = { key = key, kind = "SFX", class = "Sound", name = d.Name, id = id, path = d:GetFullName(), inst = d, count = 1 }
		byS[key] = e
		dbS[#dbS + 1] = e
	end
	local function addValueSnd(id, name, path)
		if prefS[id] or #dbS >= CAP then return end
		prefS[id] = true
		local snd = Instance.new("Sound")
		snd.Name = name
		snd.SoundId = id
		local e = { key = "val|" .. id, kind = "SFX", class = "Sound", name = name, id = id, path = path, inst = snd, count = 1 }
		byS["val|" .. id] = e
		dbS[#dbS + 1] = e
	end
	local function add(id, name, path, inst)
		if type(id) ~= "string" or id == "" or not id:find("%d") or id == "rbxassetid://0" then return end
		local e = byId[id]
		if e then
			if name ~= e.name and #e.alt < 8 and not table.find(e.alt, name) then e.alt[#e.alt + 1] = name end
			if not e.inst and inst then e.inst = inst end
			return
		end
		e = { id = id, name = (name ~= "" and name) or "(unnamed)", path = path or "?", inst = inst, alt = {} }
		byId[id] = e
		db[#db + 1] = e
	end
	local function visit(list)
		for _, d in ipairs(list) do
			count += 1
			if count % 2000 == 0 then task.wait() end
			local cn = d.ClassName
			if cn == "Animation" then
				if not seenI[d] then
					seenI[d] = true
					pcall(function() add(d.AnimationId, d.Name, d:GetFullName(), d) end)
				end
			elseif FXC[cn] then
				if not seenI[d] then
					seenI[d] = true
					pcall(addFx, d)
				end
			elseif cn == "Sound" then
				if not seenI[d] then
					seenI[d] = true
					pcall(addSnd, d)
				end
			elseif OBJC[cn] then
				if not seenI[d] then
					seenI[d] = true
					pcall(addObj, d)
				end
			elseif MODC[cn] then
				if not seenI[d] then
					seenI[d] = true
					pcall(addModel, d)
				end
			elseif cn == "StringValue" or cn == "NumberValue" or cn == "IntValue" then
				pcall(function()
					local path = d:GetFullName()
					local low = path:lower()
					local isSnd = low:find("sound", 1, true) or low:find("sfx", 1, true) or low:find("audio", 1, true) or low:find("music", 1, true)
					if not (isSnd or X.isCutText(low)) then return end
					local v = d.Value
					local id
					if type(v) == "number" and v >= 100000 then
						id = "rbxassetid://" .. math.floor(v)
					elseif type(v) == "string" then
						id = v:match("rbxassetid://%d+") or (v:match("^%d%d%d%d%d%d+$") and ("rbxassetid://" .. v)) or nil
					end
					if id then
						if isSnd then addValueSnd(id, d.Name, path) else add(id, d.Name, path, nil) end
					end
				end)
			end
		end
	end
	local ok, err = pcall(function()
		local done = false
		if getinstances then done = pcall(function() visit(getinstances()) end) end
		if not done then visit(game:GetDescendants()) end
		if getnilinstances then
			pcall(function()
				for _, n in ipairs(getnilinstances()) do
					if n.ClassName == "Animation" and not seenI[n] then
						seenI[n] = true
						add(n.AnimationId, n.Name, "(nil) " .. n.Name, n)
					end
					visit({ n })
					pcall(function() visit(n:GetDescendants()) end)
				end
			end)
		end
		for id, label in pairs(animLabel) do add(id, label, "(seen playing in this session)", nil) end
		for key, spec in pairs(vfxSpec) do
			if not prefV[key] and #dbV < CAP then
				local cls, nm, tx = tostring(key):match("^([^|]*)|([^|]*)|(.*)$")
				dbV[#dbV + 1] = { key = "log|" .. key, kind = "VFX", class = cls or "?", name = nm or tostring(key), id = tx or "",
					path = "(seen playing in this session)", ev = spec, count = 1 }
			end
		end
		for sid, spec in pairs(sfxSpec) do
			if not prefS[sid] and #dbS < CAP then
				dbS[#dbS + 1] = { key = "log|" .. sid, kind = "SFX", class = "Sound", name = sfxLabel[sid] or "Sound", id = sid,
					path = "(seen playing in this session)", ev = spec, count = 1 }
			end
		end
		for _, e in ipairs(db) do
			e.hay = (e.name .. " " .. e.path .. " " .. e.id .. " " .. table.concat(e.alt, " ")):lower()
		end
		table.sort(db, function(a, b) return a.name:lower() < b.name:lower() end)
		for _, list in ipairs({ dbV, dbS, dbO, dbM }) do
			for _, e in ipairs(list) do e.hay = (e.name .. " " .. e.class .. " " .. e.id .. " " .. e.path):lower() end
			table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
		end
	end)
	X.scanning = false
	if X.sScan.Parent then X.sScan.Text = "Rescan" end
	if not ok then
		X.sInfo.Text = "Scan failed: " .. tostring(err)
		return
	end
	X.db, X.dbV, X.dbS = db, dbV, dbS
	X.dbO, X.dbM = dbO, dbM
	X.sSel = {}
	X.sCount()
	X.render()
end

X.speeds = { 0.25, 0.5, 1, 1.5, 2 }

function X.pvStatus(text)
	local P = X.pv
	if P and P.status and P.status.Parent then P.status.Text = text end
end

function X.pvWatch(on, P)
	P = P or X.pv
	local cam = workspace.CurrentCamera
	if not P or not cam then return end
	if on then
		P.oldSubject = cam.CameraSubject
		cam.CameraSubject = P.hum
		P.watching = true
	else
		local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
		cam.CameraSubject = (P.oldSubject and P.oldSubject.Parent) and P.oldSubject or hum
		P.watching = false
	end
end

function X.pvPlace()
	local P, root = X.pv, K.getRoot()
	if not P or not root or not P.rig.Parent then return end
	P.rig:PivotTo(root.CFrame * CFrame.new(0, 0, -7) * CFrame.Angles(0, math.pi, 0))
end

function X.pvClose()
	local P = X.pv
	X.pv = nil
	if not P then return end
	P.gen = (P.gen or 0) + 1
	P.playing, P.paused = false, false
	pcall(X.v3Close)
	pcall(X.tpFxClear)
	pcall(function() if P.track then P.track:Stop(0) end end)
	pcall(function() if P.watching then X.pvWatch(false, P) end end)
	pcall(function() P.rig:Destroy() end)
	pcall(function() P.win.destroy() end)
end

function X.runOn(events, title, rig)
	if not loadstring then error("loadstring is not available in this executor") end
	local nocam = {}
	for _, e in ipairs(events) do
		if e.kind ~= "cam" then nocam[#nocam + 1] = e end
	end
	local code = K.genStandaloneFX(nocam, title)
	code = code:gsub("local lp = Players%.LocalPlayer", "local lp = { Character = (getgenv and getgenv() or _G).__AVL_PreviewRig }", 1)
	code = code:gsub("local ok, err = pcall%(playFX, e%)", function()
		return "if (getgenv and getgenv() or _G).__AVL_Gen ~= __GEN then return end\n\t\t\tlocal ok, err = pcall(playFX, e)"
	end, 1)
	code = "local __GEN = (getgenv and getgenv() or _G).__AVL_Gen\n" .. code
	local fn, err = loadstring(code)
	if not fn then error(err) end
	local env = (getgenv and getgenv()) or _G
	env.__AVL_PreviewRig = rig
	fn()
end

function X.tpBump()
	local env = (getgenv and getgenv()) or _G
	env.__AVL_Gen = (env.__AVL_Gen or 0) + 1
end

function X.tpEach(fn)
	local P = X.pv
	local function visit(root)
		if root:GetAttribute("_Replay") then
			fn(root)
			for _, d in ipairs(root:GetDescendants()) do fn(d) end
		end
	end
	for _, c in ipairs(workspace:GetChildren()) do visit(c) end
	for _, c in ipairs(SoundService:GetChildren()) do visit(c) end
	if P and P.rig.Parent then
		for _, d in ipairs(P.rig:GetDescendants()) do visit(d) end
	end
end

function X.tpFxClear()
	X.tpBump()
	local function kill(o)
		if o:GetAttribute("_Replay") then pcall(function() o:Destroy() end) end
	end
	for _, c in ipairs(workspace:GetChildren()) do kill(c) end
	for _, c in ipairs(SoundService:GetChildren()) do kill(c) end
	local P = X.pv
	if P and P.rig.Parent then
		for _, d in ipairs(P.rig:GetDescendants()) do kill(d) end
	end
end

function X.tpFreeze(on)
	X.tpEach(function(o)
		if o:IsA("ParticleEmitter") then
			pcall(function() o.TimeScale = on and 0 or 1 end)
		elseif o:IsA("Sound") then
			pcall(function()
				if on then o:Pause() else o:Resume() end
			end)
		end
	end)
end

function X.fxFrom(rig, id, t, sp, withActive, onlyActive)
	local list = fxWindows.liveFor(id)
	if not list then return 0 end
	sp = math.max(sp or 1, 0.05)
	local scaled = {}
	for _, e in ipairs(list) do
		local burst = e.emit and not e.enabled
		local et, dur = e.t or 0, e.dur or (burst and 0 or 1)
		local c
		if et >= t - 1e-4 then
			if not onlyActive then
				c = table.clone(e)
				c.t = (et - t) / sp
				if c.dur then c.dur = c.dur / sp end
			end
		elseif burst then
			if withActive and onlyActive and t - et <= 0.3 then
				c = table.clone(e)
				c.t = 0
			end
		elseif withActive and et + dur > t then
			c = table.clone(e)
			c.t = 0
			c.dur = (et + dur - t) / sp
		end
		if c then scaled[#scaled + 1] = c end
	end
	if #scaled == 0 then return 0 end
	local ok, err = pcall(X.runOn, scaled, "Preview", rig)
	if not ok then X.pvStatus("FX failed: " .. tostring(err)) end
	return #scaled
end

function X.tpFxFrom(P, t, withActive, onlyActive)
	if P.fx then X.fxFrom(P.rig, P.id, t, P.speed, withActive, onlyActive) end
end

function X.tpLen(P)
	local L = X.edLength(P.id) or 0
	if L <= 0 and P.track then
		local okL, tl = pcall(function() return P.track.Length end)
		if okL and tl then L = tl end
	end
	local last = 0
	if P.fx then
		for _, e in ipairs(fxWindows.liveFor(P.id) or {}) do
			last = math.max(last, (e.t or 0) + math.min(e.dur or 0.3, 4))
		end
	end
	return math.max(L, last, 0.1)
end

function X.pvLoad(P)
	if P.track and P.trackFor == P.id then return true end
	pcall(function() if P.track then P.track:Stop(0) end end)
	P.track, P.trackFor = nil, nil
	local anim = Instance.new("Animation")
	anim.AnimationId = P.id
	local ok, track = pcall(function() return P.animator:LoadAnimation(anim) end)
	if not ok or not track then return false end
	ownTracks[track] = true
	local waited = 0
	while track.Length == 0 and waited < 4 do waited += RunService.Heartbeat:Wait() end
	if track.Length == 0 then return false end
	track.Looped = false
	P.track, P.trackFor = track, P.id
	return true
end

function X.tpPose(P, t)
	if not P.rig.Parent then return end
	local d = details[P.id]
	if d and d.joints and #d.joints > 0 then
		local old = X.aeData[P.id]
		if old and old.d ~= d then X.aeData[P.id] = nil end
		local okA, A = pcall(X.aeInit, P.id)
		if okA and A then
			X.aePose(A, math.min(t, A.len), true)
			return
		end
	end
	local tr = P.track
	if tr and P.trackFor == P.id then
		pcall(function()
			if not tr.IsPlaying then tr:Play(0, 1, 0) end
			tr:AdjustSpeed(0)
			tr.TimePosition = math.clamp(t, 0, math.max(tr.Length - 0.001, 0))
		end)
	elseif not P.loading then
		P.loading = true
		task.spawn(function()
			X.pvLoad(P)
			P.loading = false
			if X.pv == P then X.tpPose(P, P.t or 0) end
		end)
	end
end

function X.tpStatus(P)
	if not (P.status and P.status.Parent) then return end
	local list = fxWindows.liveFor(P.id)
	local fxText = "FX off"
	if P.fx then
		fxText = (list and #list > 0) and (#list .. " FX events") or "no FX recorded yet (play it in-game or press Capture)"
	end
	X.pvStatus(string.format(
		"%s\n%.2fs at %sx | loop %s | %s\nDrag the bar to move the dummy and the effects to that point. Pause holds them there.",
		tostring(P.id), P.len or 0, tostring(P.speed), P.loop and "on" or "off", fxText
	))
end

function X.tpHeads(P, skip)
	local len = math.max(P.len or X.tpLen(P), 0.01)
	local t = P.t or 0
	local fr = math.clamp(t / len, 0, 1)
	local txt = string.format("%.2fs / %.2fs", t, len)
	local scrubs = {}
	if P.scrub then scrubs[#scrubs + 1] = P.scrub end
	if X.v3 and X.v3.scrub and X.v3.id == P.id then scrubs[#scrubs + 1] = X.v3.scrub end
	for _, S in ipairs(scrubs) do
		if S.frame.Parent then
			S.line.Position = UDim2.new(fr, -1, 0, 0)
			S.fill.Size = UDim2.new(fr, 0, 1, 0)
			S.lbl.Text = txt
		end
	end
	local E = X.ed
	if E and E.id == P.id then pcall(X.edMoveHead, E, t) end
	local A = X.ae
	if A and A.id == P.id and skip ~= "ae" and not A.playing then
		A.head = math.clamp(t, 0, A.len)
		pcall(X.aeMoveHead, A, true)
	end
end

function X.tpUI(P)
	local txt = P.playing and "Pause" or (P.paused and "Resume" or "Play")
	local col = P.playing and C.danger or C.green
	local function set(b)
		if b and b.Parent then
			b.Text = txt
			K.paint(b, col)
		end
	end
	set(P.ui and P.ui.pause)
	local E = X.ed
	if E and E.id == P.id and E.ui then set(E.ui.play) end
	local V = X.v3
	if V and V.id == P.id and V.ui then set(V.ui.play) end
end

function X.tpPlay(P, from, keep)
	if not (P and P.rig.Parent) then return end
	P.gen = (P.gen or 0) + 1
	local my = P.gen
	P.len = X.tpLen(P)
	local t = from or P.t or 0
	if t >= P.len - 0.02 then
		t = 0
		keep = false
	end
	P.t = t
	P.playing, P.paused = true, false
	if keep then
		X.tpFreeze(false)
		X.tpFxFrom(P, t, false, false)
	else
		X.tpFxClear()
		X.tpFxFrom(P, t, true, false)
	end
	X.tpPose(P, t)
	X.tpHeads(P)
	X.tpUI(P)
	X.tpStatus(P)
	task.spawn(function()
		local last, lenT = os.clock(), os.clock()
		while P.gen == my and P.rig.Parent and X.pv == P do
			RunService.RenderStepped:Wait()
			if P.gen ~= my then break end
			local now = os.clock()
			local dt = now - last
			last = now
			if not P.dragging then
				if now - lenT > 0.5 then
					lenT = now
					P.len = X.tpLen(P)
				end
				local nt = P.t + dt * P.speed
				if nt >= P.len then
					if P.loop then
						nt = 0
						X.tpFxClear()
						X.tpFxFrom(P, 0, true, false)
					else
						P.t = P.len
						X.tpPose(P, P.len)
						X.tpHeads(P)
						P.playing = false
						X.tpUI(P)
						break
					end
				end
				P.t = nt
				X.tpPose(P, nt)
				X.tpHeads(P)
			end
		end
	end)
end

function X.tpPause(P)
	if not P or not P.playing then return end
	P.gen += 1
	P.playing, P.paused = false, true
	X.tpBump()
	X.tpFreeze(true)
	X.tpUI(P)
end

function X.tpHalt(P)
	if not P then return end
	P.gen = (P.gen or 0) + 1
	if P.playing or P.paused then
		P.playing, P.paused = false, false
		pcall(X.tpFreeze, false)
		pcall(X.tpFxClear)
		pcall(X.tpUI, P)
	end
end

function X.tpToggle(P)
	if not P then return end
	if P.playing then
		X.tpPause(P)
	elseif P.paused then
		X.tpPlay(P, P.t, true)
	else
		X.tpPlay(P, P.t, false)
	end
end

function X.tpHold(P)
	X.tpFxClear()
	X.tpFxFrom(P, P.t, true, true)
	local my, t = P.gen, P.t
	task.delay(0.4, function()
		if X.pv == P and P.gen == my and P.paused and not P.playing and P.t == t then X.tpFreeze(true) end
	end)
end

function X.tpSeek(P, t, final)
	if not (P and P.rig.Parent) then return end
	P.len = P.len or X.tpLen(P)
	t = math.clamp(t, 0, P.len)
	P.t = t
	X.tpPose(P, t)
	X.tpHeads(P)
	if not final then return end
	if P.playing then
		X.tpPlay(P, t, false)
	else
		P.paused = true
		X.tpHold(P)
		X.tpUI(P)
	end
end

function X.tpEnsure(id)
	local P = X.pv
	if P and P.rig.Parent then
		if P.id ~= id then
			X.tpHalt(P)
			P.id, P.t, P.len, P.trackFor = id, 0, nil, nil
			P.len = X.tpLen(P)
			X.tpStatus(P)
			X.tpHeads(P)
		end
		return P
	end
	local ok, err = pcall(X.pvOpen, id, nil, true)
	if not ok then
		out("Preview failed: " .. tostring(err))
		return nil
	end
	return X.pv
end

function X.mkScrub(parent, pos, size)
	local f = Instance.new("Frame")
	f.Position, f.Size = pos, size
	f.BackgroundColor3 = C.code
	f.BorderSizePixel = 0
	f.Active = true
	f.Parent = parent
	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.BackgroundColor3 = C.sel
	fill.BackgroundTransparency = 0.55
	fill.BorderSizePixel = 0
	fill:SetAttribute("NoCorner", true)
	fill.Parent = f
	local line = Instance.new("Frame")
	line.Size = UDim2.new(0, 2, 1, 0)
	line.BackgroundColor3 = Color3.fromRGB(255, 90, 90)
	line.BorderSizePixel = 0
	line.ZIndex = 3
	line:SetAttribute("NoCorner", true)
	line.Parent = f
	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.new(0, 6, 0, 0)
	lbl.Size = UDim2.new(1, -12, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = C.text
	lbl.Font = Th.font
	lbl.TextSize = 13
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.ZIndex = 2
	lbl.Text = "drag to move the red line"
	lbl.Parent = f
	f.InputBegan:Connect(function(input)
		if not K.isPress(input) then return end
		local P = X.pv
		if not (P and P.rig.Parent) then return end
		P.dragging = true
		local function setFrom(pos2)
			local rel = math.clamp((pos2.X - f.AbsolutePosition.X) / math.max(f.AbsoluteSize.X, 1), 0, 1)
			X.tpSeek(P, rel * (P.len or X.tpLen(P)), false)
		end
		setFrom(input.Position)
		local conn = UserInputService.InputChanged:Connect(function(i2)
			if isMove(i2) then setFrom(i2.Position) end
		end)
		input.Changed:Connect(function()
			if input.UserInputState ~= Enum.UserInputState.End then return end
			conn:Disconnect()
			P.dragging = false
			X.tpSeek(P, P.t, true)
		end)
	end)
	return { frame = f, fill = fill, line = line, lbl = lbl }
end

function X.pvPlay()
	local P = X.pv
	if not P or not P.rig.Parent then return end
	P.gen += 1
	local my = P.gen
	task.spawn(function()
		local d = details[P.id]
		if not (d and d.joints and #d.joints > 0) and not X.pvLoad(P) then
			return X.pvStatus("Could not load this animation on the preview rig (not allowed / invalid id).")
		end
		if my ~= P.gen or X.pv ~= P then return end
		X.tpPlay(P, 0, false)
	end)
end

function X.pvOpen(id, e, noPlay)
	if e and (e.search or X.guess) then X.prepareFX(e) end
	local P = X.pv
	if P and P.rig.Parent then
		if P.id ~= id then
			X.tpHalt(P)
			P.id, P.t, P.len, P.trackFor = id, 0, nil, nil
		end
		if not noPlay then X.pvPlay() else X.tpStatus(P) end
		return
	end
	X.pvClose()
	local char, root = lp.Character, K.getRoot()
	if not (char and root) then error("no character") end
	local wasArch = char.Archivable
	char.Archivable = true
	local rig = char:Clone()
	char.Archivable = wasArch
	if not rig then error("could not clone your character") end
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		else
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
			if d:IsA("Animator") or d:IsA("Sound") or VFX_CLASSES[d.ClassName] then d:SetAttribute("_LoggerClone", true) end
		end
	end
	local hum = rig:FindFirstChildOfClass("Humanoid")
	local rroot = rig:FindFirstChild("HumanoidRootPart")
	if not hum or not rroot then
		rig:Destroy()
		error("clone has no humanoid")
	end
	rroot.Anchored = true
	pcall(function() hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end)
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator:SetAttribute("_LoggerClone", true)
		animator.Parent = hum
	end
	rig:SetAttribute("_LoggerClone", true)
	rig.Name = "AnimPreview"
	rig.Parent = workspace

	local win = createWindow({
		title = "Live Preview",
		size = Vector2.new(380, 304),
		pos = UDim2.new(1, -400, 0, 70),
		minSize = Vector2.new(330, 260),
		miniText = "PV",
		onClose = function() X.pvClose() end,
	})
	P = { id = id, rig = rig, hum = hum, animator = animator, loop = false, speed = 1, fx = true, token = 0, win = win,
		gen = 0, t = 0, playing = false, paused = false, ui = {} }
	X.pv = P

	local grid = Instance.new("Frame")
	grid.Size = UDim2.new(1, -12, 0, 142)
	grid.Position = UDim2.new(0, 6, 0, 6)
	grid.BackgroundTransparency = 1
	grid.Parent = win.content
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(1 / 3, -6, 0, 42)
	gl.CellPadding = UDim2.new(0, 6, 0, 8)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	local function mk(text, order, color, fn)
		local b = K.newButton(grid, text, color or C.btn)
		b.LayoutOrder = order
		b.MouseButton1Click:Connect(function()
			local okF, errF = pcall(fn, b)
			if not okF then out("Preview: " .. tostring(errF)) end
		end)
		return b
	end
	mk("Replay", 1, C.sel, function() X.pvPlay() end)
	mk("Loop: Off", 2, C.btn, function(b)
		P.loop = not P.loop
		b.Text = P.loop and "Loop: On" or "Loop: Off"
		K.paint(b, P.loop and C.sel or C.btn)
		X.tpStatus(P)
	end)
	mk("Speed: 1x", 3, C.btn, function(b)
		local i = table.find(X.speeds, P.speed) or 3
		P.speed = X.speeds[i % #X.speeds + 1]
		b.Text = "Speed: " .. tostring(P.speed) .. "x"
		if P.playing then X.tpPlay(P, P.t, false) else X.tpStatus(P) end
	end)
	mk("FX: On", 4, C.sel, function(b)
		P.fx = not P.fx
		b.Text = P.fx and "FX: On" or "FX: Off"
		K.paint(b, P.fx and C.sel or C.btn)
		if not P.fx then X.tpFxClear() end
		P.len = X.tpLen(P)
		if P.playing then X.tpPlay(P, P.t, false) end
		X.tpStatus(P)
	end)
	mk("Move to me", 5, C.btn, function() X.pvPlace() end)
	mk("Watch: Off", 6, C.btn, function(b)
		X.pvWatch(not P.watching, P)
		b.Text = P.watching and "Watch: On" or "Watch: Off"
		K.paint(b, P.watching and C.sel or C.btn)
	end)
	P.ui.pause = mk("Play", 7, C.green, function() X.tpToggle(P) end)
	mk("3D View", 8, C.sel, function() X.v3Open(P.id) end)
	mk("Save", 9, C.green, function(b) X.edsSave(P.id, b) end)

	P.scrub = X.mkScrub(win.content, UDim2.new(0, 6, 0, 154), UDim2.new(1, -12, 0, 26))

	local status = Instance.new("TextLabel")
	status.Position = UDim2.new(0, 8, 0, 186)
	status.Size = UDim2.new(1, -16, 1, -192)
	status.BackgroundTransparency = 1
	status.TextColor3 = C.sub
	status.Font = Th.font
	status.TextSize = 14
	status.TextWrapped = true
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.TextYAlignment = Enum.TextYAlignment.Top
	status.Text = id
	status.Parent = win.content
	P.status = status

	X.pvPlace()
	P.len = X.tpLen(P)
	X.tpHeads(P)
	if noPlay then X.tpStatus(P) else X.pvPlay() end
end

X.ROWH = 44

function X.edLength(id)
	local L = X.lens[id]
	if not L or L <= 0 then L = details[id] and details[id].length end
	return L or 0
end

function X.copyAnim(id, withFX, btn, text)
	text = text or btn.Text
	local function restore()
		task.delay(1.5, function() if btn.Parent then btn.Text = text end end)
	end
	local function finish()
		local okC, code = pcall(K.buildAnimCode, id, withFX)
		if okC then
			toClip(code, "the frame-by-frame script")
			btn.Text = "Copied!"
		else
			out("Failed: " .. tostring(code))
			btn.Text = "Fail"
		end
		restore()
	end
	if details[id] then return finish() end
	btn.Text = "Working..."
	requestDetail(id, function(ok, res)
		if not btn.Parent then return end
		if ok then
			finish()
		else
			out("Frame-by-frame failed: " .. tostring(res))
			btn.Text = "Fail"
			restore()
		end
	end, function(t) if btn.Parent then btn.Text = t:sub(1, 16) end end)
end

function X.evSection(e)
	if e.kind == "sfx" then return "sfx" end
	if e.kind == "obj" or e.kind == "gui" then return "obj" end
	if e.kind == "cam" then return "cam" end
	return "vfx"
end

function X.kc(k)
	if k == "vfx" then return C.vfx end
	if k == "sfx" then return C.sfx end
	if k == "obj" then return Color3.fromRGB(235, 165, 70) end
	return Color3.fromRGB(190, 125, 235)
end

function X.evLines(e)
	if e.kind == "gui" then
		local g = e.gui or {}
		return "2D GUI  " .. tostring(e.name), string.format("%d element%s  |  %d change%s  |  %.1fs", #(g.nodes or {}) - 1, #(g.nodes or {}) == 2 and "" or "s", #(g.keys or {}), #(g.keys or {}) == 1 and "" or "s", e.dur or g.dur or 3)
	elseif e.kind == "obj" then
		local n = e.spec and #e.spec.parts or 0
		local how = (e.mount and e.mount.part) and ("attached to " .. e.mount.part) or ((e.path and #e.path >= 2) and "moves" or "placed")
		return (e.dummy and "DUMMY  " or "OBJECT  ") .. tostring(e.name) .. "  (" .. tostring(e.class) .. ")",
			string.format("%d part%s  |  %s  |  %.1fs", n, n == 1 and "" or "s", how, e.dur or 2.5)
	elseif e.kind == "cam" then
		return "CAMERA  " .. tostring(e.name), string.format("cutscene camera  |  %d points  |  %.1fs", e.cam and #e.cam or 0, e.dur or 0)
	end
	local tag = X.fxBlocked(e) and "[BLOCKED]  " or ""
	if e.kind == "sfx" then
		local sid = ""
		for _, p in ipairs(e.props or {}) do
			if p[1] == "SoundId" then sid = tostring(p[2]):gsub('"', "") end
		end
		return tag .. "SFX  " .. tostring(e.name), string.format("%s  |  %.1fs", sid, e.dur or 3)
	end
	local detail
	if e.emit and not e.enabled then
		detail = string.format("burst x%d", e.emit)
	else
		detail = string.format("on for %.1fs", e.dur or 1.5)
	end
	return tag .. "VFX  " .. tostring(e.class) .. "  " .. tostring(e.name), detail
end

function X.mkBox(parent, w, text, placeholder)
	local tb = Instance.new("TextBox")
	tb.Size = UDim2.new(0, w, 0, 28)
	tb.BackgroundColor3 = C.code
	tb.BorderSizePixel = 0
	tb.Text = text or ""
	tb.PlaceholderText = placeholder or ""
	tb.PlaceholderColor3 = C.sub
	tb.TextColor3 = C.text
	tb.Font = Th.font
	tb.TextSize = 15
	tb.ClearTextOnFocus = false
	tb.Parent = parent
	return tb
end

function X.mkLabel(parent, text, w)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(0, w, 0, 28)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = C.sub
	l.Font = Th.font
	l.TextSize = 14
	l.Parent = parent
	return l
end

function X.mkBar(parent, y, h)
	local sf = Instance.new("ScrollingFrame")
	sf.Position = UDim2.new(0, 6, 0, y)
	sf.Size = UDim2.new(1, -12, 0, h)
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.ScrollBarThickness = 3
	sf.ScrollingDirection = Enum.ScrollingDirection.X
	sf.CanvasSize = UDim2.new()
	sf.AutomaticCanvasSize = Enum.AutomaticSize.X
	sf.Parent = parent
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.Padding = UDim.new(0, 4)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = sf
	return sf
end

function X.mkTool(bar, text, w, color, fn)
	local b = K.newButton(bar, text, color or C.btn)
	b.Size = UDim2.new(0, w, 0, 28)
	b.TextSize = 14
	b.MouseButton1Click:Connect(function()
		local ok, err = pcall(fn, b)
		if not ok then out("Error: " .. tostring(err)) end
	end)
	return b
end

function X.mkPopup(parent, y, h)
	local f = Instance.new("ScrollingFrame")
	f.Position = UDim2.new(0, 6, 0, y)
	f.Size = UDim2.new(1, -12, 0, h)
	f.BackgroundColor3 = C.win
	f.BorderSizePixel = 1
	f.BorderColor3 = C.outline
	f.ZIndex = 20
	f.Visible = false
	f.Active = true
	f.ScrollBarThickness = 4
	f.CanvasSize = UDim2.new()
	f.AutomaticCanvasSize = Enum.AutomaticSize.Y
	f.ScrollingDirection = Enum.ScrollingDirection.Y
	f.Parent = parent
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.Wraps = true
	l.Padding = UDim.new(0, 4)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = f
	local pd = Instance.new("UIPadding")
	pd.PaddingLeft, pd.PaddingRight, pd.PaddingTop, pd.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4), UDim.new(0, 4), UDim.new(0, 4)
	pd.Parent = f
	return f
end

function X.mkPopTool(pop, text, w, color, fn)
	local b = X.mkTool(pop, text, w, color, function(btn)
		pop.Visible = false
		fn(btn)
	end)
	b.ZIndex = 21
	return b
end

-- clear every effect of one kind (or all of them) from the FX editor of the open animation
function X.edDeleteKind(kind)
	local E = X.ed
	if not E then return end
	local function isModel(e) return e.kind == "model" or (e.kind == "obj" and tostring(e.class) == "Model") end
	local n = 0
	X.edChange(function()
		for i = #E.events, 1, -1 do
			local e = E.events[i]
			local k = tostring(e.kind)
			local drop
			if kind == "all" then drop = k ~= "cam"
			elseif kind == "model" then drop = isModel(e)
			elseif kind == "obj" then drop = (k == "obj" or k == "gui") and not isModel(e)
			else drop = k == kind end
			if drop then
				table.remove(E.events, i)
				n += 1
			end
		end
		E.sel = nil
	end)
	out(n > 0 and string.format("Deleted %d %s effect(s) from this animation. Undo brings them back.", n, kind) or ("No " .. kind .. " effects in this animation."))
end

X.LANEH = 20

function X.edSnap(E)
	local s = {}
	for i, e in ipairs(E.events) do s[i] = { e = e, t = e.t, dur = e.dur, off = e.off } end
	return s
end

function X.edRestore(E, s)
	local list = {}
	for i, r in ipairs(s) do
		r.e.t, r.e.dur, r.e.off = r.t, r.dur, r.off
		list[i] = r.e
	end
	E.events = list
end

function X.edPush(E)
	table.insert(E.undo, X.edSnap(E))
	if #E.undo > 60 then table.remove(E.undo, 1) end
	E.redo = {}
end

function X.edCommit()
	local E = X.ed
	if E then
		X.fxEdit[E.id] = E.events
		E.dirty = true
	end
end

function X.edRebase(E, before)
	local A = X.aeData and X.aeData[E.id]
	if not (A and A.baseFxMap and A.clips and #A.clips > 0) then return end
	local okL, starts, ends = pcall(X.aeLayout, A.clips)
	if not okL or not starts then return end
	for _, e in ipairs(E.events) do
		local b, r = before[e], A.baseFxMap[e]
		if b and r and (b.t ~= e.t or b.dur ~= e.dur or b.off ~= e.off) then
			r.off = e.off
			for i, c in ipairs(A.clips) do
				if e.t >= starts[i] - 1e-4 and e.t <= ends[i] + 1e-4 then
					local u = (e.t - starts[i]) * c.speed
					if e.dur then r.dur = e.dur * c.speed end
					if c.rev then
						local dur0 = (e.emit and not e.enabled) and 0 or (r.dur or 0)
						r.t = math.max(c.b - u - dur0, c.a)
					else
						r.t = c.a + u
					end
					break
				end
			end
		end
	end
end

function X.deepCopy(v, depth)
	if type(v) ~= "table" or (depth or 0) > 8 then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = X.deepCopy(x, (depth or 0) + 1) end
	return out
end

function X.edChange(fn)
	local E = X.ed
	if not E then return end
	X.edPush(E)
	local before = {}
	for _, e in ipairs(E.events) do before[e] = { t = e.t, dur = e.dur, off = e.off } end
	fn()
	pcall(X.edRebase, E, before)
	X.edCommit()
	X.edRefresh()
end

function X.edUndo()
	local E = X.ed
	if not E or #E.undo == 0 then return end
	table.insert(E.redo, X.edSnap(E))
	X.edRestore(E, table.remove(E.undo))
	X.edCommit()
	X.edRefresh()
end

function X.edRedo()
	local E = X.ed
	if not E or #E.redo == 0 then return end
	table.insert(E.undo, X.edSnap(E))
	X.edRestore(E, table.remove(E.redo))
	X.edCommit()
	X.edRefresh()
end

function X.edClose()
	local E = X.ed
	X.ed = nil
	if E then pcall(function() E.win.destroy() end) end
end

function X.edReset()
	local E = X.ed
	if not E then return end
	X.edPush(E)
	X.fxEdit[E.id] = nil
	E.dirty = false
	E.sel = nil
	E.events = fxWindows.rawFor(E.id) or {}
	if #E.events == 0 then
		local it = X.eds.items[E.id]
		if it and it.fxOrig and #it.fxOrig > 0 then
			local list = {}
			for i, e in ipairs(it.fxOrig) do list[i] = X.dec(e) end
			E.events = list
			X.fxEdit[E.id] = list
		end
	end
	X.edRefresh()
end

function X.edRevertSaved()
	local E = X.ed
	if not E then return end
	local src = X.eds.items[E.id] or X.kept[E.id]
	if not (src and src.fx) then return out("This animation has no saved effects yet (press Save).") end
	X.edPush(E)
	local list = {}
	for i, e in ipairs(src.fx) do list[i] = X.dec(e) end
	X.fxEdit[E.id] = list
	E.events = list
	E.dirty = true
	E.sel = nil
	X.edRefresh()
end

function X.edSync(id)
	local E = X.ed
	if not E or E.id ~= id then return end
	if X.fxEdit[id] then E.events = X.fxEdit[id] end
	X.edRefresh()
end

function X.edVisible()
	local E = X.ed
	local vis = {}
	local q = (E.query or ""):lower()
	for _, e in ipairs(E.events) do
		local isSfx = e.kind == "sfx"
		local hideBlocked = not E.showBlocked and (e.kind == "vfx" or isSfx) and e ~= E.sel and X.fxBlocked(e)
		if hideBlocked then
			-- blocked FX stay out of the list (on every animation) until "Blocked: Shown" is pressed
		elseif E.filter == "all" or X.evSection(e) == E.filter then
			if q == "" then
				vis[#vis + 1] = e
			else
				local title, detail = X.evLines(e)
				local hay = title .. " " .. detail .. " " .. tostring(e.name) .. " " .. tostring(e.class or "") .. " " .. tostring(e.kind)
				for _, pr in ipairs(e.props or {}) do hay = hay .. " " .. tostring(pr[2]) end
				hay = hay:lower()
				local all = true
				for w in q:gmatch("%S+") do
					if not hay:find(w, 1, true) then
						all = false
						break
					end
				end
				if all then vis[#vis + 1] = e end
			end
		end
	end
	return vis
end

function X.edScrollTo(idx)
	local E = X.ed
	if E and E.list.Parent then E.list.CanvasPosition = Vector2.new(0, math.max((idx - 1) * (X.ROWH + 4) - 40, 0)) end
end

function X.edRefresh()
	local E = X.ed
	if not E then return end
	if E.rq then return end
	E.rq = true
	task.defer(function()
		E.rq = nil
		if X.ed ~= E or not Run.alive then return end
		X.edDraw()
		X.edList()
		X.edPanel()
	end)
end

function X.edSelect(e)
	local E = X.ed
	if not E then return end
	E.sel = e
		X.edRefresh()
	task.defer(function()
		if X.ed ~= E then return end
		local idx = table.find(X.edVisible(), e)
		if idx then X.edScrollTo(idx) end
		local x = e.t * E.pps
		local cur = E.tl.CanvasPosition
		if x < cur.X or x > cur.X + E.tl.AbsoluteWindowSize.X - 40 then
			E.tl.CanvasPosition = Vector2.new(math.max(x - 40, 0), cur.Y)
		end
	end)
end

function X.edLayout()
	local E = X.ed
	if not E then return end
	local y = 78
	E.tl.Position = UDim2.new(0, 6, 0, y)
	E.tl.Size = UDim2.new(1, -12, 0, E.tlH)
	y += E.tlH + 4
	E.panel.Position = UDim2.new(0, 6, 0, y)
	E.panel.Size = UDim2.new(1, -12, 0, 66)
	y += 70
	E.info.Position = UDim2.new(0, 8, 0, y)
	E.info.Size = UDim2.new(1, -16, 0, 18)
	y += 20
	E.fbar.Position = UDim2.new(0, 6, 0, y)
	E.fbar.Size = UDim2.new(1, -12, 0, 30)
	y += 34
	E.list.Position = UDim2.new(0, 6, 0, y)
	E.list.Size = UDim2.new(1, -12, 1, -(y + 6))
end

function X.edDraw()
	local E = X.ed
	if not E or not E.tl.Parent then return end
	table.sort(E.events, function(a, b) return a.t < b.t end)
		local keepPos = E.tl.CanvasPosition
	E.drawX = keepPos.X
	local viewL = keepPos.X - 500
	local viewR = keepPos.X + math.max(E.tl.AbsoluteWindowSize.X, 900) + 500
	for _, c in ipairs(E.tl:GetChildren()) do c:Destroy() end

	local len = X.edLength(E.id)
	local last = 0
	for _, e in ipairs(E.events) do last = math.max(last, e.t + math.min(e.dur or 0.3, 4)) end
	local T = math.max(len, last, 1) + 0.5
	local pps = E.pps
	local W = T * pps + 20
	local LH = X.LANEH

	local SEC = {
		{ "vfx", "VISUAL EFFECTS", true },
		{ "sfx", "SOUNDS", true },
		{ "obj", "SPAWNED OBJECTS (swords, dummies, parts...)", false },
		{ "cam", "CUTSCENE CAMERA", false },
	}
	local lanes, place, count = {}, {}, {}
	for _, sc in ipairs(SEC) do
		lanes[sc[1]] = {}
		count[sc[1]] = 0
	end
	for _, e in ipairs(E.events) do
		local k = X.evSection(e)
		count[k] += 1
		local x = e.t * pps
		local w = (e.emit and not e.enabled) and 14 or (e.dur or (k == "sfx" and 1 or 0.5)) * pps
		w = math.clamp(w, 14, 360)
		local ln = lanes[k]
		local lane
		for i = 1, #ln do
			if x >= ln[i] + 2 then
				lane = i
				break
			end
		end
		if not lane then lane = #ln + 1 end
		ln[lane] = x + w
		place[e] = { x = x, w = w, lane = lane }
	end
	local top, order, y = {}, {}, 12
	for _, sc in ipairs(SEC) do
		local k = sc[1]
		if sc[3] or count[k] > 0 then
			local n = math.max(#lanes[k], 1)
			top[k] = y + 16
			order[#order + 1] = { k, sc[2], n }
			y = top[k] + n * LH + 8
		end
	end
	local H = y + 4
	E.tl.CanvasSize = UDim2.fromOffset(W, H)

	local function box(x, yy, w, h, color, tr)
		local f = Instance.new("Frame")
		f.Position = UDim2.fromOffset(x, yy)
		f.Size = UDim2.fromOffset(w, h)
		f.BackgroundColor3 = color
		f.BackgroundTransparency = tr or 0
		f.BorderSizePixel = 0
		f:SetAttribute("NoCorner", true)
		f.Parent = E.tl
		return f
	end
	local function text(x, yy, w, str, color, size)
		local l = Instance.new("TextLabel")
		l.Position = UDim2.fromOffset(x, yy)
		l.Size = UDim2.fromOffset(w, 14)
		l.BackgroundTransparency = 1
		l.Text = str
		l.TextColor3 = color
		l.Font = Th.font
		l.TextSize = size or 12
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Parent = E.tl
		return l
	end

	for i, o in ipairs(order) do
		local k, label, n = o[1], o[2], o[3]
		box(0, top[k] - 2, W, n * LH + 4, (i % 2 == 1) and C.row1 or C.row2)
		for l = 1, n - 1 do box(0, top[k] + l * LH - 1, W, 1, C.outline, 0.6) end
		local extra = (n > 1) and ("  -  " .. n .. " rows (overlapping events)") or ""
		text(4, top[k] - 15, 520, string.format("%s (%d)%s", label, count[k], extra), X.kc(k), 11)
	end

	do
		local strip = Instance.new("TextButton")
		strip.AutoButtonColor = false
		strip.Text = ""
		strip.BackgroundTransparency = 1
		strip.Position = UDim2.fromOffset(0, 0)
		strip.Size = UDim2.fromOffset(W, 16)
		strip.ZIndex = 6
		strip:SetAttribute("NoCorner", true)
		strip.Parent = E.tl
		strip.InputBegan:Connect(function(input)
			if not K.isPress(input) then return end
			local P = X.tpEnsure(E.id)
			if not P then return end
			P.dragging = true
			E.tl.ScrollingEnabled = false
			local function setFrom(pos)
				local x = (pos.X - E.tl.AbsolutePosition.X) / X.guiScale() + E.tl.CanvasPosition.X
				X.tpSeek(P, math.max(x, 0) / E.pps, false)
			end
			setFrom(input.Position)
			local conn = UserInputService.InputChanged:Connect(function(i2)
				if isMove(i2) then setFrom(i2.Position) end
			end)
			input.Changed:Connect(function()
				if input.UserInputState ~= Enum.UserInputState.End then return end
				conn:Disconnect()
				P.dragging = false
				if E.tl.Parent then E.tl.ScrollingEnabled = true end
				X.tpSeek(P, P.t, true)
			end)
		end)
	end
	local step = pps >= 240 and 0.25 or (pps >= 100 and 0.5 or 1)
	for i = 0, math.floor(T / step) do
		local x = i * step * pps
		box(x, 0, 1, 10, C.outline)
		text(x + 3, 0, 44, string.format("%gs", i * step), C.sub, 11)
	end
	if len > 0 then
		local endLine = box(len * pps, 0, 2, H, C.anim)
		endLine.ZIndex = 2
		text(len * pps + 4, H - 14, 80, "anim end", C.anim, 11).ZIndex = 2
	end

		for _, e in ipairs(E.events) do
		local k = X.evSection(e)
		local p = place[e]
		if p.x + p.w < viewL or p.x > viewR then continue end
		local m = Instance.new("TextButton")
		m.AutoButtonColor = false
		m.Position = UDim2.fromOffset(p.x, top[k] + (p.lane - 1) * LH + 1)
		m.Size = UDim2.fromOffset(p.w, LH - 3)
		m.BackgroundColor3 = X.kc(k)
		m.BackgroundTransparency = e.off and 0.75 or 0
		m.BorderSizePixel = 0
		m.Text = p.w >= 40 and ((e == E.sel and "> " or "") .. tostring(e.name)) or ""
		m.TextColor3 = Color3.fromRGB(15, 15, 15)
		m.Font = Th.font
		m.TextSize = 12
		m.TextTruncate = Enum.TextTruncate.AtEnd
		m.ZIndex = (e == E.sel) and 5 or 3
		m:SetAttribute("NoCorner", true)
		m.InputBegan:Connect(function(input)
			if not K.isPress(input) then return end
			local startX, lastX, moved = input.Position.X, input.Position.X, false
			E.tl.ScrollingEnabled = false
			local conn
			conn = UserInputService.InputChanged:Connect(function(i2)
				if not isMove(i2) then return end
				lastX = i2.Position.X
				if math.abs(lastX - startX) > 6 then moved = true end
				if moved then m.Position = UDim2.fromOffset(math.max(p.x + (lastX - startX) / X.guiScale(), 0), m.Position.Y.Offset) end
			end)
			input.Changed:Connect(function()
				if input.UserInputState ~= Enum.UserInputState.End then return end
				conn:Disconnect()
				if E.tl.Parent then E.tl.ScrollingEnabled = true end
				if moved then
					local nt = math.max(math.floor((p.x + (lastX - startX) / X.guiScale()) / pps / 0.05 + 0.5) * 0.05, 0)
					E.sel = e
					X.edChange(function() e.t = nt end)
				else
					X.edSelect(e)
				end
			end)
		end)
		m.Parent = E.tl
	end
	E.tl.CanvasPosition = keepPos
	X.edMoveHead(E, (X.pv and X.pv.id == E.id) and X.pv.t or (E.head or 0))
end

function X.edMoveHead(E, t)
	if not E.tl or not E.tl.Parent then return end
	E.head = t
	if not (E.headLine and E.headLine.Parent) then
		local h = Instance.new("Frame")
		h.Size = UDim2.new(0, 2, 1, 0)
		h.BackgroundColor3 = Color3.fromRGB(255, 90, 90)
		h.BorderSizePixel = 0
		h.ZIndex = 9
		h:SetAttribute("NoCorner", true)
		h.Parent = E.tl
		E.headLine = h
	end
	E.headLine.Position = UDim2.fromOffset(t * E.pps - 1, 0)
	E.headLine.Size = UDim2.new(0, 2, 0, math.max(E.tl.CanvasSize.Y.Offset, E.tl.AbsoluteSize.Y))
	if E.timeLbl and E.timeLbl.Parent then E.timeLbl.Text = string.format("%.2fs", t) end
	local P = X.pv
	if P and P.playing and not P.dragging then
		local cur, w = E.tl.CanvasPosition, E.tl.AbsoluteWindowSize.X
		local x = t * E.pps
		if x > cur.X + w - 30 or x < cur.X then E.tl.CanvasPosition = Vector2.new(math.max(x - 40, 0), cur.Y) end
	end
end

function X.edPanel()
	local E = X.ed
	if not E or not E.panel.Parent then return end
	for _, c in ipairs(E.panel:GetChildren()) do c:Destroy() end
	local e = E.sel
	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.new(0, 8, 0, 2)
	lbl.Size = UDim2.new(1, -16, 0, 22)
	lbl.BackgroundTransparency = 1
	lbl.RichText = true
	lbl.Font = Th.font
	lbl.TextSize = 15
	lbl.TextColor3 = C.sub
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Parent = E.panel
	if not e or not table.find(E.events, e) then
		E.sel = nil
		lbl.Text = "Tap a block on the timeline (or a row below) to edit it. Drag a block to move it in time."
		return
	end
	local title, detail = X.evLines(e)
	local isSfx = e.kind == "sfx"
	lbl.Text = string.format('<font color="%s"><b>%s</b></font>   %s', K.hex(X.kc(X.evSection(e))), K.esc(title), K.esc(detail))

	local bar = X.mkBar(E.panel, 28, 34)
	local function ch(fn) return function() X.edChange(fn) end end
	local tog = X.mkTool(bar, e.off and "OFF" or "ON", 48, e.off and C.danger or C.green, ch(function() e.off = (not e.off) or nil end))

	X.mkLabel(bar, "Start", 36)
	X.mkTool(bar, "-", 28, C.btn, ch(function() e.t = math.max(e.t - 0.05, 0) end))
	local tb = X.mkBox(bar, 62, string.format("%.2f", e.t))
	tb.FocusLost:Connect(function()
		local v = tonumber(tb.Text)
		if v then X.edChange(function() e.t = math.clamp(v, 0, 120) end) else tb.Text = string.format("%.2f", e.t) end
	end)
	X.mkTool(bar, "+", 28, C.btn, ch(function() e.t = e.t + 0.05 end))

	if e.kind ~= "cam" and not (e.emit and not e.enabled) then
		X.mkLabel(bar, "Length", 44)
		X.mkTool(bar, "-", 28, C.btn, ch(function() e.dur = math.max((e.dur or 1) - 0.1, 0.1) end))
		local db = X.mkBox(bar, 62, string.format("%.2f", e.dur or 1))
		db.FocusLost:Connect(function()
			local v = tonumber(db.Text)
			if v then X.edChange(function() e.dur = math.clamp(v, 0.05, 60) end) else db.Text = string.format("%.2f", e.dur or 1) end
		end)
		X.mkTool(bar, "+", 28, C.btn, ch(function() e.dur = (e.dur or 1) + 0.1 end))
	end

	if e.kind == "vfx" or e.kind == "sfx" then
		local bt, bk = X.fxKey(e)
		local isB = X.fxBlocked(e)
		X.mkTool(bar, isB and "Unblock" or "Block always", isB and 72 or 96, isB and C.danger or C.btn, function()
			X.blockToggle(bt, bk, tostring(e.name))
		end)
	end
	X.mkTool(bar, "To lib", 60, C.green, function(b)
		X.libSave({ e }, nil, b)
	end)
	X.mkTool(bar, "Duplicate", 76, C.btn, ch(function()
		local c = X.deepCopy(e)
		c.t = e.t + 0.1
		table.insert(E.events, c)
		E.sel = c
	end))
	X.mkTool(bar, "Delete", 60, C.danger, ch(function()
		local i = table.find(E.events, e)
		if i then table.remove(E.events, i) end
		E.sel = nil
	end))
end

function X.edList()
	local E = X.ed
	if not E or not E.list.Parent then return end
	local keep = E.list.CanvasPosition
	for _, c in ipairs(E.list:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end

	local off, cnt = 0, { vfx = 0, sfx = 0, obj = 0, cam = 0 }
	for _, e in ipairs(E.events) do
		if e.off then off += 1 end
		local k = X.evSection(e)
		cnt[k] += 1
	end

	local vis = X.edVisible()
	for i, e in ipairs(vis) do
		if i > 150 then break end
		local isSfx = e.kind == "sfx"
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -6, 0, X.ROWH)
		row.BackgroundColor3 = (e == E.sel) and C.sel or (i % 2 == 1 and C.row1 or C.row2)
		row.BorderSizePixel = 0
		row.LayoutOrder = i
		row.Parent = E.list

		local stripe = Instance.new("Frame")
		stripe.Size = UDim2.new(0, 4, 1, 0)
		stripe.BackgroundColor3 = X.kc(X.evSection(e))
		stripe.BorderSizePixel = 0
		stripe:SetAttribute("NoCorner", true)
		stripe.Parent = row

		local tog = K.newButton(row, e.off and "OFF" or "ON", e.off and C.danger or C.green)
		tog.Position = UDim2.new(0, 10, 0.5, -14)
		tog.Size = UDim2.new(0, 46, 0, 28)
		tog.TextSize = 14
		tog.MouseButton1Click:Connect(function()
			X.edChange(function() e.off = (not e.off) or nil end)
		end)

		local title, detail = X.evLines(e)
		local lbl = Instance.new("TextButton")
		lbl.AutoButtonColor = false
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.new(0, 62, 0, 0)
		lbl.Size = UDim2.new(1, -140, 1, 0)
		lbl.RichText = true
		lbl.Font = Th.font
		lbl.TextSize = 14
		lbl.TextColor3 = e.off and C.sub or C.text
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Text = string.format('<b>%s</b>\n<font color="%s">%s</font>', K.esc(title), K.hex(C.sub), K.esc(detail))
		lbl.Parent = row
		lbl.MouseButton1Click:Connect(function() X.edSelect(e) end)

		local tm = K.newButton(row, string.format("%.2fs", e.t), C.btn)
		tm.Position = UDim2.new(1, -72, 0.5, -14)
		tm.Size = UDim2.new(0, 66, 0, 28)
		tm.TextSize = 14
		tm.MouseButton1Click:Connect(function() X.edSelect(e) end)
	end
	E.list.CanvasPosition = keep

	if #E.events == 0 then
		E.info.Text = "Nothing recorded for this animation yet. Play it in-game, press Capture, or use the Search tab."
	else
		E.info.Text = string.format(
			'%d events (%d off)  |  <font color="%s">%d VFX</font>  <font color="%s">%d SFX</font>  <font color="%s">%d OBJ</font>  <font color="%s">%d CAM</font>  |  %s%s',
			#E.events, off, K.hex(C.vfx), cnt.vfx, K.hex(C.sfx), cnt.sfx, K.hex(X.kc("obj")), cnt.obj, K.hex(X.kc("cam")), cnt.cam,
			E.dirty and "edited - Copy / Preview / Run use your edits" or "live recording",
			#vis > 150 and "  |  showing the first 150 (use the filter / search to narrow)" or ""
		)
	end
end

function X.edBulk()
	local E = X.ed
	if not E then return end
	if E.bulk then pcall(function() E.bulk.destroy() end) end
	local win = createWindow({
		title = "Bulk edit - " .. K.animName(E.id),
		size = Vector2.new(440, 230),
		pos = UDim2.new(0.5, -220, 0.5, -115),
		minSize = Vector2.new(300, 200),
		miniText = "BK",
	})
	E.bulk = win
	local c = win.content
	local kinds = { "all", "vfx", "sfx", "obj", "cam" }
	local kindI = 1
	local bar1 = X.mkBar(c, 6, 34)
	X.mkLabel(bar1, "Name contains", 100)
	local nameBox = X.mkBox(bar1, 220, "", "slash, hit  (commas = several names)")
	local bar2 = X.mkBar(c, 46, 34)
	X.mkLabel(bar2, "Time from", 70)
	local fromBox = X.mkBox(bar2, 56, "", "0")
	X.mkLabel(bar2, "to", 22)
	local toBox = X.mkBox(bar2, 56, "", "end")
	local info = Instance.new("TextLabel")
	info.Position = UDim2.new(0, 10, 0, 126)
	info.Size = UDim2.new(1, -20, 0, 24)
	info.BackgroundTransparency = 1
	info.TextColor3 = C.sub
	info.Font = Th.font
	info.TextSize = 15
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.Parent = c

	local function matches(e)
		local k = kinds[kindI]
		if k ~= "all" and X.evSection(e) ~= k then return false end
		local q = nameBox.Text:lower()
		if q:match("%S") then
			local hay = (tostring(e.name) .. " " .. tostring(e.class or "")):lower()
			local hit = false
			for part in q:gmatch("[^,]+") do
				part = part:match("^%s*(.-)%s*$")
				if part ~= "" and hay:find(part, 1, true) then
					hit = true
					break
				end
			end
			if not hit then return false end
		end
		local a, b = tonumber(fromBox.Text), tonumber(toBox.Text)
		if a and e.t < a - 1e-6 then return false end
		if b and e.t > b + 1e-6 then return false end
		return true
	end
	local function refresh()
		if not info.Parent then return end
		local n = 0
		for _, e in ipairs(E.events) do
			if matches(e) then n += 1 end
		end
		info.Text = string.format("%d of %d events match", n, #E.events)
	end
	for _, box in ipairs({ nameBox, fromBox, toBox }) do
		box:GetPropertyChangedSignal("Text"):Connect(refresh)
	end
	X.mkTool(bar2, "Type: All", 90, C.btn, function(b)
		kindI = kindI % #kinds + 1
		b.Text = "Type: " .. kinds[kindI]:upper():gsub("^ALL$", "All")
		refresh()
	end)

	local bar3 = X.mkBar(c, 86, 34)
	X.mkTool(bar3, "Turn OFF", 84, C.danger, function()
		X.edChange(function()
			for _, e in ipairs(E.events) do
				if matches(e) then e.off = true end
			end
		end)
		refresh()
	end)
	X.mkTool(bar3, "Turn ON", 76, C.green, function()
		X.edChange(function()
			for _, e in ipairs(E.events) do
				if matches(e) then e.off = nil end
			end
		end)
		refresh()
	end)
	X.mkTool(bar3, "Delete", 70, C.danger, function()
		X.edChange(function()
			local keep = {}
			for _, e in ipairs(E.events) do
				if matches(e) then
					if E.sel == e then E.sel = nil end
				else
					keep[#keep + 1] = e
				end
			end
			E.events = keep
		end)
		refresh()
	end)
	X.mkTool(bar3, "Close", 60, C.btn, function() win.destroy() end)
	refresh()
end

function X.edAdd()
	local E = X.ed
	if not E then return end
	if E.addWin then pcall(function() E.addWin.destroy() end) end
	local win = createWindow({
		title = "Add FX / OBJ - " .. K.animName(E.id),
		size = Vector2.new(470, 290),
		pos = UDim2.new(0.5, -235, 0.5, -145),
		minSize = Vector2.new(320, 250),
		miniText = "+",
	})
	E.addWin = win
	local c = win.content
	local TYPES = {
		{ "SFX: sound", "sfx", "Sound id", "Volume", "1" },
		{ "VFX: particle burst", "particle", "Texture id", "Emit", "20" },
		{ "VFX: light flash", "light", "(none)", "Brightness", "3" },
		{ "OBJ: block", "block", "(none)", "Transp.", "0" },
		{ "OBJ: ball", "ball", "(none)", "Transp.", "0" },
		{ "OBJ: cylinder", "cylinder", "(none)", "Transp.", "0" },
		{ "OBJ: wedge", "wedge", "(none)", "Transp.", "0" },
	}
	local ti = 1
	local bar0 = X.mkBar(c, 6, 34)
	local typeBtn
	local bar1 = X.mkBar(c, 46, 34)
	X.mkLabel(bar1, "Start", 40)
	local startBox = X.mkBox(bar1, 60, "0")
	X.mkLabel(bar1, "Length", 50)
	local lenBox = X.mkBox(bar1, 60, "2")
	local bar2 = X.mkBar(c, 86, 34)
	local idLbl = X.mkLabel(bar2, "Sound id", 76)
	local idBox = X.mkBox(bar2, 250, "", "number or rbxassetid://...")
	local bar3 = X.mkBar(c, 126, 34)
	X.mkLabel(bar3, "Color", 44)
	local colBox = X.mkBox(bar3, 110, "255,255,255")
	local amtLbl = X.mkLabel(bar3, "Volume", 76)
	local amtBox = X.mkBox(bar3, 60, "1")
	local bar4 = X.mkBar(c, 166, 34)
	X.mkLabel(bar4, "Size", 36)
	local sizeBox = X.mkBox(bar4, 110, "2,2,2")
	X.mkLabel(bar4, "Offset", 50)
	local offBox = X.mkBox(bar4, 110, "0,0,-5")
	local hint = Instance.new("TextLabel")
	hint.Position = UDim2.new(0, 10, 0, 244)
	hint.Size = UDim2.new(1, -20, 0, 36)
	hint.BackgroundTransparency = 1
	hint.TextColor3 = C.sub
	hint.Font = Th.font
	hint.TextSize = 13
	hint.TextWrapped = true
	hint.TextXAlignment = Enum.TextXAlignment.Left
	hint.TextYAlignment = Enum.TextYAlignment.Top
	hint.Text = "Offset = x,y,z from your character (z -5 = in front). Size: objects use x,y,z; particles use the first number; lights use it as range."
	hint.Parent = c

	local function setType(i)
		ti = i
		local t = TYPES[i]
		typeBtn.Text = t[1]
		idLbl.Text = t[3]
		amtLbl.Text = t[4]
		amtBox.Text = t[5]
		if t[2] == "light" then sizeBox.Text = "16,16,16" elseif t[2] == "particle" then sizeBox.Text = "1.5,1.5,1.5" else sizeBox.Text = "2,2,2" end
		if t[2] == "sfx" then lenBox.Text = "3" elseif t[2] == "light" then lenBox.Text = "0.5" elseif t[2] == "particle" then lenBox.Text = "1.5" else lenBox.Text = "2.5" end
	end
	typeBtn = X.mkTool(bar0, TYPES[1][1], 190, C.sel, function() setType(ti % #TYPES + 1) end)
	setType(1)

	local function num(box, d) return tonumber(box.Text) or d end
	local function v3(box, a, b, cc)
		local x, y, z = tostring(box.Text):match("^%s*(%-?[%d%.]+)%s*,%s*(%-?[%d%.]+)%s*,%s*(%-?[%d%.]+)%s*$")
		if x then return tonumber(x) or a, tonumber(y) or b, tonumber(z) or cc end
		local one = tonumber(box.Text)
		if one then return one, one, one end
		return a, b, cc
	end
	local function color()
		local r, g, b = v3(colBox, 255, 255, 255)
		return Color3.fromRGB(math.clamp(r, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255))
	end
	local function asset(txt)
		local d = tostring(txt):match("%d+")
		return d and ("rbxassetid://" .. d) or ""
	end

	local bar5 = X.mkBar(c, 206, 34)
	X.mkTool(bar5, "Add to timeline", 130, C.green, function()
		local kind = TYPES[ti][2]
		local T = math.max(num(startBox, 0), 0)
		local L = math.max(num(lenBox, 2), 0.1)
		local ox, oy, oz = v3(offBox, 0, 0, -5)
		local ev
		if kind == "sfx" then
			local id = asset(idBox.Text)
			if id == "" then return out("Add: type a sound id first.") end
			ev = { kind = "sfx", name = "Custom sound", t = T, dur = L, custom = true, props = {
				{ "SoundId", string.format("%q", id) }, { "Volume", K.g(num(amtBox, 1)) },
				{ "PlaybackSpeed", "1" }, { "Looped", "false" },
			} }
		elseif kind == "particle" then
			local tex = asset(idBox.Text)
			if tex == "" then tex = "rbxasset://textures/particles/sparkles_main.dds" end
			local sz = v3(sizeBox, 1.5, 1.5, 1.5)
			ev = { kind = "vfx", class = "ParticleEmitter", name = "Custom particles", t = T, dur = L, enabled = false, custom = true,
				emit = math.floor(num(amtBox, 20)), mount = { cf = CFrame.new(ox, oy, oz) }, props = {
					{ "Texture", string.format("%q", tex) }, { "Color", K.lit(ColorSequence.new(color())) },
					{ "Size", K.lit(NumberSequence.new(sz)) }, { "Lifetime", K.lit(NumberRange.new(0.5, 1)) },
					{ "Speed", K.lit(NumberRange.new(4, 9)) }, { "SpreadAngle", K.lit(Vector2.new(360, 360)) },
					{ "LightEmission", "1" }, { "Rate", "0" },
				} }
		elseif kind == "light" then
			local rng = v3(sizeBox, 16, 16, 16)
			ev = { kind = "vfx", class = "PointLight", name = "Custom light", t = T, dur = L, enabled = true, custom = true,
				mount = { cf = CFrame.new(ox, oy, oz) }, props = {
					{ "Brightness", K.g(num(amtBox, 3)) }, { "Color", K.lit(color()) }, { "Range", K.g(rng) },
				} }
		else
			local sx, sy, sz = v3(sizeBox, 2, 2, 2)
			local props = {
				{ "Size", K.lit(Vector3.new(sx, sy, sz)) }, { "Color", K.lit(color()) },
				{ "Material", "Enum.Material.Neon" }, { "Transparency", K.g(math.clamp(num(amtBox, 0), 0, 1)) },
			}
			local cls = "Part"
			if kind == "ball" then
				props[#props + 1] = { "Shape", "Enum.PartType.Ball" }
			elseif kind == "cylinder" then
				props[#props + 1] = { "Shape", "Enum.PartType.Cylinder" }
			elseif kind == "wedge" then
				cls = "WedgePart"
			end
			ev = { kind = "obj", class = cls, name = "Custom " .. kind, t = T, dur = L, props = {}, custom = true,
				rel = CFrame.new(ox, oy, oz),
				spec = { parts = { { cls = cls, name = kind, rel = CFrame.new(), props = props, kids = {} } } } }
		end
		X.edChange(function()
			table.insert(E.events, ev)
			E.sel = ev
		end)
		out(string.format("Added \"%s\" at %.2fs. Edit or move it on the timeline.", ev.name, T))
	end)
	X.mkTool(bar5, "Close", 60, C.btn, function() win.destroy() end)
end

function X.edOpen(id)
	X.edClose()
	local list = X.fxEdit[id] or fxWindows.rawFor(id) or {}
	local win = createWindow({
		title = "FX Editor - " .. K.animName(id),
		size = Vector2.new(480, 400),
		pos = UDim2.new(0.5, -240, 0.5, -200),
		minSize = Vector2.new(300, 260),
		miniText = "FX",
		onClose = function() X.ed = nil end,
	})
	local E = {
		id = id, win = win, events = list, sel = nil, pps = 140, dirty = X.fxEdit[id] ~= nil,
		undo = {}, redo = {}, filter = "all", query = "", tlH = 120,
	}
	X.ed = E
	E.ui = {}
	local content = win.content

	local bar = X.mkBar(content, 6, 34)
	X.mkTool(bar, "Copy Everything", 120, C.sel, function(b) X.copyAnim(id, "all", b, "Copy Everything") end)
	X.mkTool(bar, "Preview", 68, C.green, function() X.pvOpen(id) end)
	E.ui.play = X.mkTool(bar, "Play", 66, C.green, function()
		local P = X.tpEnsure(id)
		if P then X.tpToggle(P) end
	end)
	X.mkTool(bar, "To start", 64, C.btn, function()
		local P = X.tpEnsure(id)
		if P then X.tpSeek(P, 0, true) end
	end)
	X.mkTool(bar, "Save", 54, C.green, function(b) X.edsSave(id, b) end)
	X.mkTool(bar, "Undo", 54, C.btn, function() X.edUndo() end)
	X.mkTool(bar, "Redo", 54, C.btn, function() X.edRedo() end)
	X.mkTool(bar, "Reset", 56, C.btn, function() X.edReset() end)
	X.mkTool(bar, "Saved", 56, C.btn, function() X.edRevertSaved() end)
	E.timeLbl = X.mkLabel(bar, "0.00s", 54)
	local pop
	X.mkTool(bar, "More", 56, C.sel, function(b)
		pop.Visible = not pop.Visible
		b.Text = pop.Visible and "Close" or "More"
	end)

	local bar2 = X.mkBar(content, 40, 34)
	E.bar2 = bar2
	X.mkLabel(bar2, "Delete all:", 70)
	for _, d in ipairs({ { "SFX", "sfx" }, { "VFX", "vfx" }, { "OBJ", "obj" }, { "Model", "model" }, { "All FX", "all" } }) do
		X.mkTool(bar2, d[1], 54, C.danger, function() X.edDeleteKind(d[2]) end)
	end
	X.mkTool(bar2, "Reset every anim FX", 130, C.btn, function()
		X.confirm("Reset every anim FX?", "This clears the recorded VFX / SFX / objects and your FX edits of ALL logged animations.", function() X.resetAllFX() end, "Reset all")
	end)
	pop = X.mkPopup(content, 40, 110)
	E.pop = pop
	X.mkPopTool(pop, "3D View", 70, C.sel, function() X.v3Open(id) end)
	X.mkPopTool(pop, "Rename", 66, C.btn, function() X.renameAnim(id) end)
	X.mkPopTool(pop, "Bulk", 50, C.btn, function() X.edBulk() end)
	X.mkPopTool(pop, "Find related", 96, C.green, function(b)
		if b:GetAttribute("busy") then return end
		b:SetAttribute("busy", true)
		local old = b.Text
		b.Text = "Searching..."
		task.spawn(function()
			local ok, list = pcall(X.relatedFX, { id = id, name = K.animName(id), inst = X.animInstOf[id] })
			local added = 0
			if ok and type(list) == "table" and X.ed == E then
				X.edChange(function()
					local have = {}
					for _, e in ipairs(E.events) do have[tostring(e.kind) .. "|" .. tostring(e.class) .. "|" .. tostring(e.name)] = true end
					for _, ev in ipairs(list) do
						local k = tostring(ev.kind) .. "|" .. tostring(ev.class) .. "|" .. tostring(ev.name)
						if not have[k] then
							have[k] = true
							ev.t = 0
							table.insert(E.events, ev)
							added += 1
						end
					end
				end)
			end
			if b.Parent then b.Text = added > 0 and ("Added " .. added) or "None found" end
			task.wait(2.5)
			if b.Parent then
				b.Text = old
				b:SetAttribute("busy", nil)
			end
		end)
	end)
	X.mkPopTool(pop, "+ FX/OBJ", 76, C.green, function() X.edAdd() end)
	X.mkPopTool(pop, "Public SFX", 88, C.green, function(b) X.pubSfx.fixEditor(b) end)
	X.mkPopTool(pop, "Swap SFX", 80, C.btn, function()
		local src, commit = X.pubSfx.editorOps()
		X.pubSfx.openManual(K.animName(id), src, commit)
	end)
	X.mkPopTool(pop, "Anim Editor", 94, C.sel, function() X.aeOpen(id) end)
	X.mkPopTool(pop, "Capture", 70, C.btn, function(b)
		X.capture(id, b, function()
			if X.ed == E and not X.fxEdit[id] then
				E.events = fxWindows.rawFor(id) or {}
				X.edRefresh()
			end
		end)
	end)
	X.mkPopTool(pop, "Library", 66, C.sel, function() X.libOpen() end)
	X.mkPopTool(pop, "All to lib", 76, C.green, function(b)
		local vis = X.edVisible()
		local list = {}
		for _, e in ipairs(vis) do list[#list + 1] = e end
		X.libSave(list, K.animName(id) .. " FX", b)
	end)
	X.mkPopTool(pop, "Zoom -", 60, C.btn, function()
		E.pps = math.max(40, E.pps - 30)
		X.edDraw()
	end)
	X.mkPopTool(pop, "Zoom +", 60, C.btn, function()
		E.pps = math.min(400, E.pps + 30)
		X.edDraw()
	end)
	X.mkPopTool(pop, "Blocked: Hidden", 118, C.btn, function(b)
		E.showBlocked = not E.showBlocked or nil
		b.Text = E.showBlocked and "Blocked: Shown" or "Blocked: Hidden"
		X.edRefresh()
	end)
	X.mkPopTool(pop, "Timeline: Short", 118, C.btn, function(b)
		E.tlH = (E.tlH == 120) and 220 or 120
		b.Text = E.tlH == 120 and "Timeline: Short" or "Timeline: Tall"
		X.edLayout()
	end)

	local tl = Instance.new("ScrollingFrame")
	tl.BackgroundColor3 = C.code
	tl.BorderSizePixel = 0
	tl.ScrollBarThickness = 8
	tl.ScrollingDirection = Enum.ScrollingDirection.XY
		tl.CanvasSize = UDim2.new()
	tl.Parent = content
	E.tl = tl
	tl:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		if E.drawQ or not E.drawX or X.ed ~= E then return end
		if math.abs(tl.CanvasPosition.X - E.drawX) < 300 then return end
		E.drawQ = true
		task.delay(0.12, function()
			E.drawQ = nil
			if X.ed == E and Run.alive then X.edDraw() end
		end)
	end)

	local panel = Instance.new("Frame")
	panel.BackgroundColor3 = C.row2
	panel.BorderSizePixel = 0
	panel.Parent = content
	E.panel = panel

	local info = Instance.new("TextLabel")
	info.BackgroundTransparency = 1
	info.RichText = true
	info.TextColor3 = C.sub
	info.Font = Th.font
	info.TextSize = 14
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextTruncate = Enum.TextTruncate.AtEnd
	info.Text = ""
	info.Parent = content
	E.info = info

	local fbar = Instance.new("Frame")
	fbar.BackgroundTransparency = 1
	fbar.Parent = content
	E.fbar = fbar
	local chips = {}
	local function paintChips()
		for name, b in pairs(chips) do K.paint(b, E.filter == name and C.sel or C.btn) end
	end
	for i, def in ipairs({ { "all", "All" }, { "vfx", "VFX" }, { "sfx", "SFX" }, { "obj", "OBJ" }, { "cam", "CAM" } }) do
		local b = K.newButton(fbar, def[2], C.btn)
		b.Position = UDim2.new(0, (i - 1) * 48, 0, 0)
		b.Size = UDim2.new(0, 44, 0, 28)
		b.TextSize = 14
		chips[def[1]] = b
		b.MouseButton1Click:Connect(function()
			E.filter = def[1]
			paintChips()
			X.edList()
		end)
	end
	paintChips()
	local search = X.mkBox(fbar, 100, "", "Search effects...")
	search.Position = UDim2.new(0, 246, 0, 0)
	search.Size = UDim2.new(1, -246, 0, 28)
		search:GetPropertyChangedSignal("Text"):Connect(function()
		E.query = search.Text
		E.sq = (E.sq or 0) + 1
		local my = E.sq
		task.delay(0.25, function() if E.sq == my and X.ed == E then X.edList() end end)
	end)

	E.list = newList(content, UDim2.new(), UDim2.new())
	X.edLayout()
	X.edRefresh()
end

X.aeData = {}
X.aeFrame = 1 / 30

function K.aeEval(list, t)
	local n = #list
	if n == 0 then return CFrame.new() end
	if t <= list[1][1] then return list[1][2] end
	if t >= list[n][1] then return list[n][2] end
	local lo, hi = 1, n
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if list[mid][1] <= t then lo = mid else hi = mid end
	end
	local a, b = list[lo], list[hi]
	local span = b[1] - a[1]
	if span <= 1e-6 then return b[2] end
	return a[2]:Lerp(b[2], (t - a[1]) / span)
end

function K.aeInsert(list, t)
	local out, done = {}, false
	for _, f in ipairs(list) do
		if not done then
			if math.abs(f[1] - t) <= 1e-4 then
				done = true
			elseif f[1] > t then
				out[#out + 1] = { t, K.aeEval(list, t) }
				done = true
			end
		end
		out[#out + 1] = f
	end
	if not done then out[#out + 1] = { t, K.aeEval(list, t) } end
	return out
end

function K.aeSlice(list, a, b)
	local out = { { 0, K.aeEval(list, a) } }
	for _, f in ipairs(list) do
		if f[1] > a + 1e-4 and f[1] < b - 1e-4 then out[#out + 1] = { f[1] - a, f[2] } end
	end
	out[#out + 1] = { b - a, K.aeEval(list, b) }
	return out
end

function K.aeDelete(list, a, b, len)
	local out = {}
	if a > 1e-4 then
		for _, f in ipairs(K.aeSlice(list, 0, a)) do out[#out + 1] = f end
	end
	if b < len - 1e-4 then
		local off = (a > 1e-4) and (a + X.aeFrame) or 0
		for _, f in ipairs(K.aeSlice(list, b, len)) do out[#out + 1] = { f[1] + off, f[2] } end
	end
	return out
end

function K.aeSpeed(list, a, b, f)
	local l = K.aeInsert(K.aeInsert(list, a), b)
	local d = (b - a) * (1 / f - 1)
	local out = {}
	for _, fr in ipairs(l) do
		local t = fr[1]
		if t > b + 1e-4 then
			t += d
		elseif t > a then
			t = a + (t - a) / f
		end
		out[#out + 1] = { t, fr[2] }
	end
	return out
end

function K.aeReverse(list, a, b)
	local l = K.aeInsert(K.aeInsert(list, a), b)
	local before, mid, after = {}, {}, {}
	for _, fr in ipairs(l) do
		if fr[1] < a - 1e-4 then
			before[#before + 1] = fr
		elseif fr[1] > b + 1e-4 then
			after[#after + 1] = fr
		else
			mid[#mid + 1] = fr
		end
	end
	local out = before
	for i = #mid, 1, -1 do out[#out + 1] = { a + b - mid[i][1], mid[i][2] } end
	for _, fr in ipairs(after) do out[#out + 1] = fr end
	return out
end

function K.aePingPong(list, len)
	local out = {}
	for _, f in ipairs(list) do out[#out + 1] = f end
	for i = #list - 1, 1, -1 do out[#out + 1] = { len + (len - list[i][1]), list[i][2] } end
	return out
end

function K.aeRepeat(list, len, n)
	local out = {}
	for k = 0, n - 1 do
		local off = k * (len + X.aeFrame)
		for _, f in ipairs(list) do out[#out + 1] = { f[1] + off, f[2] } end
	end
	return out
end

function X.aeFxList(A, create)
	local id = A.id
	if X.ed and X.ed.id == id then
		if create then
			X.fxEdit[id] = X.ed.events
			X.ed.dirty = true
		end
		return X.ed.events
	end
	local l = X.fxEdit[id]
	if not l and create then
		l = fxWindows.rawFor(id)
		if l then X.fxEdit[id] = l end
	end
	return l
end

function X.aeSnap(A)
	local s = { tr = A.tr, len = A.len, looped = A.looped, a = A.a, b = A.b, fx = {}, fxHad = X.fxEdit[A.id] ~= nil,
		base = A.base, baseLen = A.baseLen, baseFxMap = A.baseFxMap, selClip = A.selClip, clips = {} }
	for i, c in ipairs(A.clips) do s.clips[i] = table.clone(c) end
	local list = X.aeFxList(A, false)
	if list then
		for i, e in ipairs(list) do s.fx[i] = { e = e, t = e.t, dur = e.dur, off = e.off } end
	end
	return s
end

function X.aeApplyData(A)
	local d = A.d
	for i, j in ipairs(d.joints) do j.frames = A.tr[A.slotJ[i]] end
	for i, m in ipairs(d.allMotors or {}) do m.samples = A.tr[A.slotM[i]] end
	local len = 0
	for _, arr in ipairs(A.tr) do
		local l = arr[#arr] and arr[#arr][1] or 0
		if l > len then len = l end
	end
	A.len = len
	d.length = len
	d.looped = A.looped
	d.cache = {}
	d.rawFrames = #d.joints[1].frames
	X.lens[A.id] = len
	rbxmxCache[A.id] = nil
	A.heldFx = nil
	pcall(X.tpFxClear)
	pcall(refreshExtra, A.id)
end

function X.aeRestore(A, snap)
	A.tr, A.looped = snap.tr, snap.looped
	A.base, A.baseLen, A.baseFxMap, A.selClip = snap.base, snap.baseLen, snap.baseFxMap, snap.selClip
	A.clips = {}
	for i, c in ipairs(snap.clips) do A.clips[i] = table.clone(c) end
	for _, r in ipairs(snap.fx) do r.e.t, r.e.dur, r.e.off = r.t, r.dur, r.off end
	if not snap.fxHad and X.fxEdit[A.id] and not (X.ed and X.ed.id == A.id and #X.ed.undo > 0) then
		X.fxEdit[A.id] = nil
		if X.ed and X.ed.id == A.id then
			X.ed.events = fxWindows.rawFor(A.id) or {}
			X.ed.dirty = false
		end
	end
	X.aeApplyData(A)
	A.a = math.clamp(snap.a, 0, A.len)
	A.b = math.clamp(snap.b, A.a, A.len)
	A.head = math.clamp(A.head, 0, A.len)
	X.edSync(A.id)
end

function X.aeInit(id)
	local A = X.aeData[id]
	if A then return A end
	local d = details[id]
	pcall(X.origRemember, id)
	local tr, idx, slotJ, slotM = {}, {}, {}, {}
	local function reg(arr)
		local i = idx[arr]
		if not i then
			tr[#tr + 1] = arr
			i = #tr
			idx[arr] = i
		end
		return i
	end
	for i, j in ipairs(d.joints) do slotJ[i] = reg(j.frames) end
	for i, m in ipairs(d.allMotors or {}) do slotM[i] = reg(m.samples) end
	A = {
		id = id, d = d, tr = tr, slotJ = slotJ, slotM = slotM, len = d.length, looped = d.looped and true or false,
		undo = {}, redo = {}, a = 0, b = d.length, head = 0, fxOn = true, fxPrev = true, token = 0, status = "",
	}
	X.aeResetClips(A)
	A.orig = X.aeSnap(A)
	X.aeData[id] = A
	return A
end

function X.aeNote(A, text)
	A.status = text
	X.aeRefresh(A)
end

function X.aeDo(A, label, newTr, newLooped, fxFn, newSel)
	X.aeStop(A)
	table.insert(A.undo, X.aeSnap(A))
	if #A.undo > 60 then table.remove(A.undo, 1) end
	A.redo = {}
	A.tr = newTr
	if newLooped ~= nil then A.looped = newLooped end
	if A.fxOn and fxFn then
		local list = X.aeFxList(A, true)
		if list then
			for _, e in ipairs(list) do fxFn(e) end
		end
	end
	X.aeApplyData(A)
	if A._keep then
		A.clips, A.selClip = A._newClips, A._newSel
	else
		X.aeResetClips(A)
	end
	A._keep, A._newClips, A._newSel = nil, nil, nil
	if newSel then
		A.a, A.b = math.clamp(newSel[1], 0, A.len), math.clamp(newSel[2], 0, A.len)
	else
		A.a, A.b = 0, A.len
	end
	A.head = math.clamp(A.head, 0, A.len)
	A.status = label
	X.edSync(A.id)
	X.aeRefresh(A)
end

function X.aeMap(A, fn)
	local nt = {}
	for i, arr in ipairs(A.tr) do nt[i] = fn(arr) end
	return nt
end

function X.aeUndo(A)
	if #A.undo == 0 then return X.aeNote(A, "Nothing to undo") end
	X.aeStop(A)
	table.insert(A.redo, X.aeSnap(A))
	X.aeRestore(A, table.remove(A.undo))
	X.aeNote(A, "Undone")
end

function X.aeRedo(A)
	if #A.redo == 0 then return X.aeNote(A, "Nothing to redo") end
	X.aeStop(A)
	table.insert(A.undo, X.aeSnap(A))
	X.aeRestore(A, table.remove(A.redo))
	X.aeNote(A, "Redone")
end

function X.aeResetFromPack(A, pack)
	local d = A.d
	if not (pack and pack.joints and pack.tr) or #pack.joints ~= #d.joints then return false end
	for i, j in ipairs(pack.joints) do
		if d.joints[i].name ~= j.name then return false end
	end
	local made = {}
	local function arrOf(slot)
		local arr = made[slot]
		if not arr then
			arr = {}
			for k, r in ipairs(pack.tr[slot] or {}) do
				arr[k] = { r[1], CFrame.new(r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10], r[11], r[12], r[13]) }
			end
			made[slot] = arr
		end
		return arr
	end
	local newTr = {}
	for i, j in ipairs(pack.joints) do newTr[A.slotJ[i]] = arrOf(j.slot) end
	for i, m in ipairs(pack.motors or {}) do
		if A.slotM[i] then newTr[A.slotM[i]] = arrOf(m.slot) end
	end
	for i = 1, #A.tr do newTr[i] = newTr[i] or A.tr[i] end
	table.insert(A.undo, X.aeSnap(A))
	if #A.undo > 60 then table.remove(A.undo, 1) end
	A.redo = {}
	A.tr, A.looped = newTr, pack.looped and true or false
	X.aeApplyData(A)
	X.aeResetClips(A)
	local id = A.id
	X.fxEdit[id] = nil
	if not fxWindows.rawFor(id) then
		local it = X.eds.items[id]
		if it and it.fxOrig and #it.fxOrig > 0 then
			local list = {}
			for i, e in ipairs(it.fxOrig) do list[i] = X.dec(e) end
			X.fxEdit[id] = list
		end
	end
	if X.ed and X.ed.id == id then
		X.ed.events = X.fxEdit[id] or fxWindows.rawFor(id) or {}
		X.ed.dirty = false
		X.ed.sel = nil
		X.edRefresh()
	end
	A.a, A.b, A.head = 0, A.len, 0
	A.orig = X.aeSnap(A)
	return true
end

function X.origFetch(id, cb)
	if X.origBusy then return cb(false, "already loading") end
	local token = {}
	X.origBusy = token
	local cur, curLen = details[id], X.lens[id]
	local finished = false
	local function finish(ok, why)
		if finished then return end
		finished = true
		X.skipSaved = nil
		X.origBusy = nil
		local got = details[id]
		if ok and got and not got.fromSaved then pcall(function() X.origPack[id] = X.packAnim(id) end) end
		details[id] = cur
		X.lens[id] = curLen
		rbxmxCache[id] = nil
		cb(ok and X.origPack[id] ~= nil, why)
	end
	details[id] = nil
	X.skipSaved = id
	requestDetail(id, function(ok, res) finish(ok, res) end)
	task.delay(75, function()
		if X.origBusy == token then finish(false, "timed out") end
	end)
end

function X.aeResetAll(A)
	X.aeStop(A)
	local id = A.id
	if X.aeResetFromPack(A, X.origPack[id]) then
		return X.aeNote(A, "Back to the game's original (your saved copy was not touched)")
	end
	X.aeNote(A, "Getting the game's original animation...")
	X.origFetch(id, function(ok, why)
		if X.ae ~= A then return end
		if ok and X.aeResetFromPack(A, X.origPack[id]) then
			return X.aeNote(A, "Back to the game's original (your saved copy was not touched)")
		end
		table.insert(A.undo, X.aeSnap(A))
		A.redo = {}
		X.aeRestore(A, A.orig)
		A.a, A.b, A.head = 0, A.len, 0
		X.aeNote(A, "The game's original cannot be loaded here (" .. tostring(why):sub(1, 50) .. "): went back to how it was when you opened the editor")
	end)
end

function X.aeRevertSaved(A)
	local id = A.id
	local src = X.eds.items[id] or X.kept[id]
	if not src then return X.aeNote(A, "There is no saved copy of this animation yet (press Save)") end
	X.aeStop(A)
	X.edsApply(id, src)
	X.aeOpen(id)
end

function X.aeTrim(A, a, b)
	if b - a < 0.05 then return X.aeNote(A, "Selection is too short") end
	if a <= 1e-4 and b >= A.len - 1e-4 then return X.aeNote(A, "Select a part first - the selection is the whole animation") end
	X.aeDo(A, string.format("Kept %.2fs - %.2fs", a, b), X.aeMap(A, function(l) return K.aeSlice(l, a, b) end), nil, function(e)
		if e.t < a - 1e-4 or e.t > b + 1e-4 then
			e.off = true
		else
			e.t = math.max(e.t - a, 0)
		end
	end)
end

function X.aeCutOut(A, a, b)
	if b - a < 0.02 then return X.aeNote(A, "Selection is too short") end
	if a <= 1e-4 and b >= A.len - 1e-4 then return X.aeNote(A, "Can't delete the whole animation") end
	local len, gap = A.len, X.aeFrame
	local shift = (a > 1e-4) and (b - a - gap) or (b - a)
	X.aeDo(A, string.format("Deleted %.2fs - %.2fs", a, b), X.aeMap(A, function(l) return K.aeDelete(l, a, b, len) end), nil, function(e)
		if e.t >= a - 1e-4 and e.t < b - 1e-4 then
			e.off = true
		elseif e.t >= b - 1e-4 then
			e.t = math.max(e.t - shift, 0)
		end
	end)
end

function X.aeSetSpeed(A, f)
	local a, b = A.a, A.b
	if not f or f < 0.05 or f > 20 then return X.aeNote(A, "Speed must be between 0.05 and 20") end
	if b - a < 0.05 then return X.aeNote(A, "Selection is too short") end
	local d = (b - a) * (1 / f - 1)
	local function M(t)
		if t > b + 1e-4 then return t + d end
		if t > a then return a + (t - a) / f end
		return t
	end
	X.aeDo(A, string.format("Speed x%g on %.2fs - %.2fs", f, a, b), X.aeMap(A, function(l) return K.aeSpeed(l, a, b, f) end), nil, function(e)
		local nt = M(e.t)
		if e.dur then e.dur = math.max(M(e.t + e.dur) - nt, 0.05) end
		e.t = nt
	end, { a, a + (b - a) / f })
end

function X.aeReverse(A, a, b)
	if b - a < 0.05 then return X.aeNote(A, "Selection is too short") end
	X.aeDo(A, string.format("Reversed %.2fs - %.2fs", a, b), X.aeMap(A, function(l) return K.aeReverse(l, a, b) end), nil, function(e)
		if e.t >= a - 1e-4 and e.t <= b + 1e-4 then
			local dur = (e.emit and not e.enabled) and 0 or (e.dur or 0)
			e.t = math.clamp(a + b - (e.t + dur), a, b)
		end
	end, { a, b })
end

function X.aePingPong(A)
	local len = A.len
	X.aeDo(A, "Added a reversed copy (ping-pong)", X.aeMap(A, function(l) return K.aePingPong(l, len) end), nil, nil)
end

function X.aeRepeat(A, n)
	local len = A.len
	X.aeDo(A, string.format("Repeated x%d", n), X.aeMap(A, function(l) return K.aeRepeat(l, len, n) end), nil, nil)
end

function X.aeMotors(A, P)
	if A.mRig ~= P.rig then
		A.mRig, A.motors = P.rig, {}
		for i, j in ipairs(A.d.joints) do
			for _, m in ipairs(P.rig:GetDescendants()) do
				if m:IsA("Motor6D") and m.Name == j.name and m.Part1 and m.Part1.Name == j.part1 then
					A.motors[i] = m
					break
				end
			end
		end
	end
	return A.motors
end

function X.aeTake(A, P)
	if A.took ~= P.rig then
		A.took = P.rig
		P.token += 1
		pcall(function() if P.track then P.track:Stop(0) end end)
	end
	pcall(function()
		for _, t in ipairs(P.animator:GetPlayingAnimationTracks()) do t:Stop(0) end
	end)
end

function X.aePose(A, t, quiet)
	local P = X.pv
	if not (P and P.rig.Parent) and not quiet and not A.pvFail then
		P = X.tpEnsure(A.id)
		if not P then A.pvFail = true end
	end
	if not (P and P.rig.Parent) then return end
	X.aeTake(A, P)
	for i, m in pairs(X.aeMotors(A, P)) do
		m.Transform = K.aeEval(A.tr[A.slotJ[i]], t)
	end
end

function X.aeStop(A)
	A.token += 1
	if A.playing then
		A.playing = false
		A.heldFx = true
		pcall(X.tpBump)
		pcall(X.tpFreeze, true)
		if X.ae == A then X.aeRefresh(A) end
	end
end

function X.aePlay(A, startAt, endAt)
	if A.playing then return X.aeStop(A) end
	local P = X.pv
	if not (P and P.rig.Parent) then
		local ok, err = pcall(X.pvOpen, A.id)
		if not ok then return out("Preview failed: " .. tostring(err)) end
		P = X.pv
	end
	if not P then return end
	X.aeTake(A, P)
	if P.playing or P.paused then X.tpHalt(P) end
	startAt = startAt or A.head
	endAt = endAt or A.len
	if startAt >= endAt - 0.02 then startAt = (endAt == A.len) and 0 or A.a end
	A.token += 1
	local my = A.token
	A.playing = true
	local keepFx = A.heldFx and startAt > 0.01
	A.heldFx = false
	if keepFx then pcall(X.tpFreeze, false) else pcall(X.tpFxClear) end
	X.aeRefresh(A)
	task.spawn(function()
		local function runFx(from, active)
			if not A.fxPrev then return end
			pcall(X.fxFrom, P.rig, A.id, from, 1, active, false)
		end
		runFx(startAt, not keepFx)
		local t0 = os.clock() - startAt
		while my == A.token and P.rig.Parent do
			local t = os.clock() - t0
			if t >= endAt then
				if A.looped then
					t0 = os.clock() - startAt
					t = startAt
					pcall(X.tpFxClear)
					runFx(startAt, true)
				else
					t = endAt
				end
			end
			for i, m in pairs(X.aeMotors(A, P)) do
				m.Transform = K.aeEval(A.tr[A.slotJ[i]], t)
			end
			A.head = t
			X.aeMoveHead(A)
			if t >= endAt and not A.looped then break end
			RunService.RenderStepped:Wait()
		end
		if my == A.token then
			A.playing = false
			if X.ae == A then X.aeRefresh(A) end
		end
	end)
end

function X.aeResetClips(A)
	A.base, A.baseLen, A.baseFxMap = A.tr, A.len, nil
	A.clips = { { a = 0, b = A.len, speed = 1, rev = false } }
	A.selClip = 1
end

function X.aeJoins(p, c)
	return not p.rev and not c.rev and math.abs(p.speed - c.speed) < 1e-6 and math.abs(p.b - c.a) < 1e-4
end

function X.aeLayout(clips)
	local starts, ends, cursor = {}, {}, 0
	for i, c in ipairs(clips) do
		local s = cursor
		if i > 1 and not X.aeJoins(clips[i - 1], c) then s = cursor + X.aeFrame end
		starts[i] = s
		ends[i] = s + (c.b - c.a) / c.speed
		cursor = ends[i]
	end
	return starts, ends, cursor
end

function X.aeBuild(A, clips)
	local starts, ends, total = X.aeLayout(clips)
	local nt = {}
	for ai, l in ipairs(A.base) do
		local out = {}
		for i, c in ipairs(clips) do
			local seg = K.aeSlice(l, c.a, c.b)
			local segLen = c.b - c.a
			local piece = {}
			if c.rev then
				for k = #seg, 1, -1 do piece[#piece + 1] = { (segLen - seg[k][1]) / c.speed, seg[k][2] } end
			else
				for k = 1, #seg do piece[#piece + 1] = { seg[k][1] / c.speed, seg[k][2] } end
			end
			local skip = (i > 1 and X.aeJoins(clips[i - 1], c)) and 1 or 0
			for k = 1 + skip, #piece do out[#out + 1] = { piece[k][1] + starts[i], piece[k][2] } end
		end
		nt[ai] = out
	end
	return nt, starts
end

function X.aeClipOp(A, label, clips, sel)
	if A.fxOn and not A.baseFxMap then
		A.baseFxMap = {}
		local list = X.aeFxList(A, true)
		if list then
			for _, e in ipairs(list) do A.baseFxMap[e] = { t = e.t, dur = e.dur, off = e.off } end
		end
	end
	local newTr, starts = X.aeBuild(A, clips)
	local map = A.baseFxMap
	local fxFn
	if map then
		fxFn = function(e)
			local r = map[e]
			if not r then return end
			local dur0 = (e.emit and not e.enabled) and 0 or (r.dur or 0)
			for i, c in ipairs(clips) do
				if r.t >= c.a - 1e-4 and r.t <= c.b + 1e-4 then
					if c.rev then
						e.t = starts[i] + math.max(c.b - (r.t + dur0), 0) / c.speed
					else
						e.t = starts[i] + (r.t - c.a) / c.speed
					end
					if r.dur then e.dur = math.max(r.dur / c.speed, 0.05) end
					e.off = r.off
					return
				end
			end
			e.off = true
		end
	end
	A._keep, A._newClips, A._newSel = true, clips, math.clamp(sel or A.selClip or 1, 1, #clips)
	X.aeDo(A, label, newTr, nil, fxFn, nil)
end

function X.aeCopyClips(A)
	local nc = {}
	for i, c in ipairs(A.clips) do nc[i] = table.clone(c) end
	return nc
end

function X.aeSplit(A)
	local starts, ends = X.aeLayout(A.clips)
	local h = A.head
	for i, c in ipairs(A.clips) do
		if h > starts[i] + 1e-4 and h < ends[i] - 1e-4 then
			local u = (h - starts[i]) * c.speed
			if u < 0.05 or (c.b - c.a) - u < 0.05 then
				return X.aeNote(A, "Too close to the edge of the clip - move the playhead a bit")
			end
			local first, second = table.clone(c), table.clone(c)
			if c.rev then
				first.a = c.b - u
				second.b = c.b - u
			else
				first.b = c.a + u
				second.a = c.a + u
			end
			local nc = {}
			for k, cc in ipairs(A.clips) do
				if k == i then
					nc[#nc + 1] = first
					nc[#nc + 1] = second
				else
					nc[#nc + 1] = table.clone(cc)
				end
			end
			return X.aeClipOp(A, string.format("Split at %.2fs", h), nc, i + 1)
		end
	end
	X.aeNote(A, "Move the playhead onto a clip first (tap the timeline), then Split")
end

function X.aeDelClip(A)
	local i = A.selClip
	if #A.clips <= 1 then return X.aeNote(A, "That is the only clip - Split first, then delete a piece") end
	local nc = {}
	for k, c in ipairs(A.clips) do
		if k ~= i then nc[#nc + 1] = table.clone(c) end
	end
	X.aeClipOp(A, "Deleted clip " .. i, nc, math.min(i, #nc))
end

function X.aeDupClip(A)
	local nc = X.aeCopyClips(A)
	table.insert(nc, A.selClip + 1, table.clone(A.clips[A.selClip]))
	X.aeClipOp(A, "Duplicated clip " .. A.selClip, nc, A.selClip + 1)
end

function X.aeRevClip(A)
	local nc = X.aeCopyClips(A)
	nc[A.selClip].rev = not nc[A.selClip].rev
	X.aeClipOp(A, "Reversed clip " .. A.selClip, nc, A.selClip)
end

function X.aeClipSpeed(A, v)
	if not v or v < 0.1 or v > 10 then return X.aeNote(A, "Clip speed must be between 0.1 and 10") end
	local nc = X.aeCopyClips(A)
	nc[A.selClip].speed = v
	X.aeClipOp(A, string.format("Clip %d speed x%g", A.selClip, v), nc, A.selClip)
end

function X.aeMoveClip(A, from, to)
	to = math.clamp(to, 1, #A.clips)
	if from == to then return X.aeRefresh(A) end
	local nc = X.aeCopyClips(A)
	local c = table.remove(nc, from)
	table.insert(nc, to, c)
	X.aeClipOp(A, string.format("Moved clip %d to position %d", from, to), nc, to)
end

function X.aeJoinAll(A)
	if #A.clips <= 1 then return X.aeNote(A, "Already one clip") end
	X.aeDo(A, "Joined all clips into one", A.tr, nil, nil, { A.a, A.b })
end

function X.aeClipDrag(A, i, blk, input)
	local bar = A.bar
	local W = math.max(bar.AbsoluteSize.X, 1)
	local len = math.max(A.len, 0.01)
	local starts, ends = X.aeLayout(A.clips)
	local startX, lastX, moved = input.Position.X, input.Position.X, false
	local sc = X.guiScale()
	local baseOffset = (blk.AbsolutePosition.X - bar.AbsolutePosition.X) / sc
	local bw = blk.AbsoluteSize.X / sc
	local conn = UserInputService.InputChanged:Connect(function(i2)
		if not isMove(i2) then return end
		lastX = i2.Position.X
		if math.abs(lastX - startX) > 6 then moved = true end
		if moved then
			blk.ZIndex = 9
			blk.Position = UDim2.new(0, math.clamp(baseOffset + (lastX - startX) / sc, 0, math.max(W / sc - bw, 0)), 0, 62)
		end
	end)
	input.Changed:Connect(function()
		if input.UserInputState ~= Enum.UserInputState.End then return end
		conn:Disconnect()
		if moved then
			local center = (baseOffset + (lastX - startX) / sc + bw / 2) / (W / sc) * len
			local newIdx = 1
			for k = 1, #A.clips do
				if k ~= i and (starts[k] + ends[k]) / 2 < center then newIdx += 1 end
			end
			A.selClip = i
			X.aeMoveClip(A, i, newIdx)
		else
			A.selClip = i
			if A.playing then X.aeStop(A) end
			A.head = math.clamp((startX - bar.AbsolutePosition.X) / W, 0, 1) * len
			X.aePose(A, A.head)
			X.aeRefresh(A)
		end
	end)
end

function X.aeClipTrim(A, i, side, handle, blk, input)
	local bar = A.bar
	local W = math.max(bar.AbsoluteSize.X, 1)
	local len = math.max(A.len, 0.01)
	local c = A.clips[i]
	local startX = input.Position.X
	local sc = X.guiScale()
	local x0 = (blk.AbsolutePosition.X - bar.AbsolutePosition.X) / sc
	local w0 = blk.AbsoluteSize.X / sc
	local na, nb, changed = c.a, c.b, false
	local conn = UserInputService.InputChanged:Connect(function(i2)
		if not isMove(i2) then return end
		local d = (i2.Position.X - startX) / W * len * c.speed
		local a, b = c.a, c.b
		if not c.rev then
			if side == "left" then a = a + d else b = b + d end
		else
			if side == "left" then b = b - d else a = a - d end
		end
		a = math.clamp(a, 0, b - 0.05)
		b = math.clamp(b, a + 0.05, A.baseLen)
		na, nb, changed = a, b, true
		local nw = math.max((b - a) / c.speed / len * (W / sc), 8)
		local nx = (side == "left") and (x0 + w0 - nw) or x0
		blk.Position = UDim2.new(0, nx, 0, 62)
		blk.Size = UDim2.new(0, nw, 0, 36)
		handle.Position = UDim2.new(0, (side == "left") and nx or (nx + nw - 12), 0, 62)
	end)
	input.Changed:Connect(function()
		if input.UserInputState ~= Enum.UserInputState.End then return end
		conn:Disconnect()
		if changed then
			local nc = X.aeCopyClips(A)
			nc[i].a, nc[i].b = na, nb
			X.aeClipOp(A, string.format("Trimmed clip %d", i), nc, i)
		end
	end)
end

function X.aeRun(A)
	if not loadstring then error("loadstring is not available in this executor") end
	local fn, err = loadstring(K.buildAnimCode(A.id, A.fxPrev and "all" or nil))
	if not fn then error(err) end
	task.spawn(fn)
end

function X.aeClose()
	local A = X.ae
	X.ae = nil
	if A then
		pcall(X.aeStop, A)
		pcall(function() A.win.destroy() end)
	end
end

function X.tpMirror(A)
	local P = X.pv
	if not (P and P.rig.Parent and P.id == A.id) then return end
	P.t = A.head
	P.len = X.tpLen(P)
	X.tpHeads(P, "ae")
end

function X.aeHoldFx(A)
	local P = X.pv
	if not (P and P.rig.Parent) or A.playing or not A.fxPrev then return end
	pcall(X.tpFxClear)
	pcall(X.fxFrom, P.rig, A.id, A.head, 1, true, true)
	A.heldFx = true
	local t = A.head
	task.delay(0.4, function()
		if A.heldFx and not A.playing and A.head == t then pcall(X.tpFreeze, true) end
	end)
end

function X.aeMoveHead(A, fromTp)
	if A.headLine and A.headLine.Parent then
		A.headLine.Position = UDim2.new(math.clamp(A.head / math.max(A.len, 0.01), 0, 1), -1, 0, 0)
	end
	if A.headBox and A.headBox.Parent and not A.headBox:IsFocused() then A.headBox.Text = string.format("%.2f", A.head) end
	if not fromTp then pcall(X.tpMirror, A) end
end

function X.aeDrawBar(A)
	local bar = A.bar
	if not bar or not bar.Parent then return end
	for _, c in ipairs(bar:GetChildren()) do c:Destroy() end
	local len = math.max(A.len, 0.01)
	local function frame(px, sx, py, w, h, color, tr, z)
		local f = Instance.new("Frame")
		f.Position = UDim2.new(px, 0, 0, py)
		f.Size = UDim2.new(sx, w, 0, h)
		f.BackgroundColor3 = color
		f.BackgroundTransparency = tr or 0
		f.BorderSizePixel = 0
		f.ZIndex = z or 1
		f:SetAttribute("NoCorner", true)
		f.Parent = bar
		return f
	end
	frame(A.a / len, 0, 0, 1, 56, C.sub, 0.3, 3)
	frame(A.b / len, 0, 0, 1, 56, C.sub, 0.3, 3)
	local first = A.tr[A.slotJ[1] or 1]
	local n = #first
	local stepN = math.max(1, math.floor(n / 300))
	for i = 1, n, stepN do frame(first[i][1] / len, 0, 40, 1, 14, C.anim, 0.4, 1) end
	for k = 0, 4 do
		local tt = len * k / 4
		local l = Instance.new("TextLabel")
		l.Position = UDim2.new(k / 4, k == 4 and -44 or 3, 0, 1)
		l.Size = UDim2.fromOffset(42, 14)
		l.BackgroundTransparency = 1
		l.Text = string.format("%.2fs", tt)
		l.TextColor3 = C.sub
		l.Font = Th.font
		l.TextSize = 11
		l.TextXAlignment = k == 4 and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
		l.ZIndex = 4
		l.Parent = bar
	end
	frame(0, 1, 59, 0, 42, C.row2, 0, 1)
	local starts, ends = X.aeLayout(A.clips)
	for i, c in ipairs(A.clips) do
		local b = Instance.new("TextButton")
		b.AutoButtonColor = false
		b.Position = UDim2.new(starts[i] / len, 1, 0, 62)
		b.Size = UDim2.new((ends[i] - starts[i]) / len, -2, 0, 36)
		b.BackgroundColor3 = (i % 2 == 1) and Color3.fromRGB(62, 110, 180) or Color3.fromRGB(86, 140, 205)
		b.BorderSizePixel = 0
		b.ZIndex = 3
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.Font = Th.font
		b.TextSize = 12
		b.TextWrapped = true
		b.TextTruncate = Enum.TextTruncate.AtEnd
		if #A.clips == 1 then
			b.Text = "Whole animation - move the playhead, then press Split"
		else
			b.Text = string.format("%d  (%.1fs)%s%s", i, ends[i] - starts[i], c.rev and " rev" or "", math.abs(c.speed - 1) > 1e-6 and (" x" .. tostring(c.speed)) or "")
		end
		b:SetAttribute("NoCorner", true)
		if i == A.selClip then b.Text = "> " .. b.Text end
		b.InputBegan:Connect(function(input)
			if K.isPress(input) then X.aeClipDrag(A, i, b, input) end
		end)
		b.Parent = bar
		if i == A.selClip then
			for _, side in ipairs({ "left", "right" }) do
				local h = Instance.new("TextButton")
				h.AutoButtonColor = false
				h.Text = ""
				h.Active = true
				h.BackgroundColor3 = C.sub
				h.BackgroundTransparency = 0.2
				h.BorderSizePixel = 0
				h.ZIndex = 6
				h.Size = UDim2.new(0, 12, 0, 36)
				if side == "left" then
					h.Position = UDim2.new(starts[i] / len, 1, 0, 62)
				else
					h.Position = UDim2.new(ends[i] / len, -13, 0, 62)
				end
				h:SetAttribute("NoCorner", true)
				h.InputBegan:Connect(function(input)
					if K.isPress(input) then X.aeClipTrim(A, i, side, h, b, input) end
				end)
				h.Parent = bar
			end
		end
	end
	A.headLine = frame(0, 0, 0, 2, 102, Color3.fromRGB(255, 90, 90), 0, 7)
	X.aeMoveHead(A)
end

function X.aeRefresh(A)
	if X.ae ~= A or not A.bar or not A.bar.Parent then return end
	X.aeDrawBar(A)
	local frames = #A.tr[A.slotJ[1] or 1]
	A.info.Text = string.format(
		"%.2fs  |  %d frames  |  clip %d of %d  |  loop %s  |  %s",
		A.len, frames, A.selClip, #A.clips, A.looped and "on" or "off", A.status ~= "" and A.status or "tap the timeline to place the playhead, then Split"
	)
	if not A.aBox:IsFocused() then A.aBox.Text = string.format("%.2f", A.a) end
	if not A.bBox:IsFocused() then A.bBox.Text = string.format("%.2f", A.b) end
	local u = A.ui
	u.undo.TextTransparency = #A.undo > 0 and 0 or 0.6
	u.redo.TextTransparency = #A.redo > 0 and 0 or 0.6
	u.play.Text = A.playing and "Pause" or "Play"
	K.paint(u.play, A.playing and C.danger or C.green)
	u.loop.Text = A.looped and "Loop: On" or "Loop: Off"
	K.paint(u.loop, A.looped and C.sel or C.btn)
	u.fx.Text = A.fxOn and "FX follow edits: On" or "FX follow edits: Off"
	K.paint(u.fx, A.fxOn and C.sel or C.btn)
	u.fxp.Text = A.fxPrev and "Preview FX: On" or "Preview FX: Off"
	K.paint(u.fxp, A.fxPrev and C.sel or C.btn)
end

function X.aeOpen(id)
	if not details[id] then
		out("Capturing the frames for the Anim Editor...")
		requestDetail(id, function(ok, res)
			if ok then X.aeOpen(id) else out("Anim Editor: " .. tostring(res)) end
		end)
		return
	end
	local old = X.aeData[id]
	if old and old.d ~= details[id] then X.aeData[id] = nil end
	local A = X.aeInit(id)
	X.aeClose()
	local win = createWindow({
		title = "Anim Editor - " .. K.animName(id),
		size = Vector2.new(440, 410),
		pos = UDim2.new(0.5, -220, 0.5, -205),
		minSize = Vector2.new(300, 260),
		miniText = "AE",
		onClose = function()
			pcall(X.aeStop, A)
			if X.ae == A then X.ae = nil end
		end,
	})
	A.win = win
	A.ui = {}
	X.ae = A
	local content = win.content

	local tb = X.mkBar(content, 6, 34)
	A.ui.undo = X.mkTool(tb, "Undo", 54, C.btn, function() X.aeUndo(A) end)
	A.ui.redo = X.mkTool(tb, "Redo", 54, C.btn, function() X.aeRedo(A) end)
	A.ui.play = X.mkTool(tb, "Play", 60, C.green, function() X.aePlay(A) end)
	X.mkTool(tb, "Split", 56, C.sel, function() X.aeSplit(A) end)
	X.mkTool(tb, "Del clip", 66, C.danger, function() X.aeDelClip(A) end)
	A.ui.loop = X.mkTool(tb, "Loop: Off", 84, C.btn, function()
		X.aeDo(A, A.looped and "Loop turned off" or "Loop turned on", A.tr, not A.looped, nil, { A.a, A.b })
	end)
	X.mkTool(tb, "Reset all", 70, C.btn, function() X.aeResetAll(A) end)
	X.mkTool(tb, "Saved", 56, C.btn, function() X.aeRevertSaved(A) end)
	X.mkTool(tb, "Save", 54, C.green, function(b) X.edsSave(id, b) end)
	local aePop
	X.mkTool(tb, "More", 56, C.sel, function(b)
		aePop.Visible = not aePop.Visible
		b.Text = aePop.Visible and "Close" or "More"
	end)
	aePop = X.mkPopup(content, 40, 76)
	A.pop = aePop
	X.mkPopTool(aePop, "Run on me", 80, C.btn, function(b)
		X.aeRun(A)
		K.flash(b, "Ran!")
	end)
	X.mkPopTool(aePop, "Copy Frames", 88, C.sel, function(b) X.copyAnim(id, false, b, "Copy Frames") end)
	X.mkPopTool(aePop, "Copy Everything", 110, C.sel, function(b) X.copyAnim(id, "all", b, "Copy Everything") end)
	X.mkPopTool(aePop, "FX Editor", 76, C.btn, function() X.edOpen(id) end)
	X.mkPopTool(aePop, "3D View", 70, C.sel, function() X.v3Open(id) end)
	X.mkPopTool(aePop, "Rename", 66, C.btn, function() X.renameAnim(id) end)

	local bar = Instance.new("Frame")
	bar.Position = UDim2.new(0, 6, 0, 46)
	bar.Size = UDim2.new(1, -12, 0, 104)
	bar.BackgroundColor3 = C.code
	bar.BorderSizePixel = 0
	bar.Active = true
	bar.Parent = content
	A.bar = bar
	bar.InputBegan:Connect(function(input)
		if not K.isPress(input) then return end
		local function setFrom(pos)
			local rel = (pos.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1)
			if A.playing then X.aeStop(A) end
			A.head = math.clamp(rel, 0, 1) * A.len
			X.aeMoveHead(A)
			X.aePose(A, A.head)
		end
		setFrom(input.Position)
		local conn = UserInputService.InputChanged:Connect(function(i2)
			if isMove(i2) then setFrom(i2.Position) end
		end)
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				conn:Disconnect()
				X.aeHoldFx(A)
			end
		end)
	end)

	local info = Instance.new("TextLabel")
	info.Position = UDim2.new(0, 8, 0, 152)
	info.Size = UDim2.new(1, -16, 0, 18)
	info.BackgroundTransparency = 1
	info.TextColor3 = C.sub
	info.Font = Th.font
	info.TextSize = 14
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextTruncate = Enum.TextTruncate.AtEnd
	info.Parent = content
	A.info = info

	local rb = X.mkBar(content, 172, 34)
	X.mkLabel(rb, "Start", 36)
	A.aBox = X.mkBox(rb, 58, "0")
	X.mkTool(rb, "Set [", 52, C.btn, function()
		A.a = math.min(A.head, A.b - 0.02)
		X.aeRefresh(A)
	end)
	X.mkLabel(rb, "End", 28)
	A.bBox = X.mkBox(rb, 58, "0")
	X.mkTool(rb, "Set ]", 52, C.btn, function()
		A.b = math.max(A.head, A.a + 0.02)
		X.aeRefresh(A)
	end)
	X.mkTool(rb, "All", 40, C.btn, function()
		A.a, A.b = 0, A.len
		X.aeRefresh(A)
	end)
	X.mkLabel(rb, "Head", 36)
	A.headBox = X.mkBox(rb, 58, "0")
	X.mkTool(rb, "-1f", 40, C.btn, function()
		A.head = math.max(A.head - X.aeFrame, 0)
		X.aeMoveHead(A)
		X.aePose(A, A.head)
	end)
	X.mkTool(rb, "+1f", 40, C.btn, function()
		A.head = math.min(A.head + X.aeFrame, A.len)
		X.aeMoveHead(A)
		X.aePose(A, A.head)
	end)
	A.aBox.FocusLost:Connect(function()
		local v = tonumber(A.aBox.Text)
		if v then A.a = math.clamp(v, 0, A.b - 0.02) end
		X.aeRefresh(A)
	end)
	A.bBox.FocusLost:Connect(function()
		local v = tonumber(A.bBox.Text)
		if v then A.b = math.clamp(v, A.a + 0.02, A.len) end
		X.aeRefresh(A)
	end)
	A.headBox.FocusLost:Connect(function()
		local v = tonumber(A.headBox.Text)
		if v then
			A.head = math.clamp(v, 0, A.len)
			X.aePose(A, A.head)
		end
		X.aeMoveHead(A)
	end)

	A.tabs = {}
	local tabBtns = {}
	local function showTab(name)
		A.tab = name
		for tn, items in pairs(A.tabs) do
			for _, o in ipairs(items) do o.Visible = (tn == name) end
		end
		for tn, b in pairs(tabBtns) do K.paint(b, tn == name and C.sel or C.btn) end
	end
	local tabBar = X.mkBar(content, 210, 34)
	for _, tn in ipairs({ "Clips", "Cut", "Speed", "Direction", "Effects" }) do
		tabBtns[tn] = X.mkTool(tabBar, tn, 76, C.btn, function() showTab(tn) end)
	end

	local tools = Instance.new("ScrollingFrame")
	tools.Position = UDim2.new(0, 6, 0, 248)
	tools.Size = UDim2.new(1, -12, 1, -254)
	tools.BackgroundColor3 = C.code
	tools.BorderSizePixel = 0
	tools.ScrollBarThickness = 8
	tools.CanvasSize = UDim2.new()
	tools.AutomaticCanvasSize = Enum.AutomaticSize.Y
	tools.Parent = content
	local tl = Instance.new("UIListLayout")
	tl.Padding = UDim.new(0, 4)
	tl.SortOrder = Enum.SortOrder.LayoutOrder
	tl.Parent = tools
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 4), UDim.new(0, 6)
	pad.Parent = tools

	local ord = 0
	local function section(tab, title, hint)
		ord += 1
		local h = Instance.new("TextLabel")
		h.Size = UDim2.new(1, 0, 0, hint and 34 or 20)
		h.BackgroundTransparency = 1
		h.RichText = true
		h.Text = string.format("<b>%s</b>%s", title, hint and ('\n<font color="' .. K.hex(C.sub) .. '">' .. hint .. "</font>") or "")
		h.TextColor3 = C.anim
		h.Font = Th.font
		h.TextSize = 15
		h.TextXAlignment = Enum.TextXAlignment.Left
		h.TextWrapped = true
		h.LayoutOrder = ord
		h.Parent = tools
		A.tabs[tab] = A.tabs[tab] or {}
		table.insert(A.tabs[tab], h)
		ord += 1
		local g = Instance.new("Frame")
		g.Size = UDim2.new(1, 0, 0, 0)
		g.AutomaticSize = Enum.AutomaticSize.Y
		g.BackgroundTransparency = 1
		g.LayoutOrder = ord
		g.Parent = tools
		table.insert(A.tabs[tab], g)
		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.new(0.5, -3, 0, 34)
		gl.CellPadding = UDim2.new(0, 6, 0, 6)
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.Parent = g
		return g
	end
	local function tool(g, text, color, fn)
		local b = K.newButton(g, text, color or C.btn)
		b.TextSize = 14
		b.TextWrapped = true
		b.MouseButton1Click:Connect(function()
			local ok, err = pcall(fn, b)
			if not ok then out("Error: " .. tostring(err)) end
		end)
		return b
	end

	local g = section("Clips", "Clips (like CapCut)", "1) Tap the timeline to put the red playhead where you want to cut. 2) Press Split. 3) Tap a clip to select it, drag it to re-order, drag its white edges to trim. Delete / reverse / speed apply to the selected clip.")
	tool(g, "Split at playhead", C.sel, function() X.aeSplit(A) end)
	tool(g, "Delete clip", C.danger, function() X.aeDelClip(A) end)
	tool(g, "Duplicate clip", C.btn, function() X.aeDupClip(A) end)
	tool(g, "Reverse clip", C.btn, function() X.aeRevClip(A) end)
	tool(g, "Move clip left", C.btn, function() X.aeMoveClip(A, A.selClip, A.selClip - 1) end)
	tool(g, "Move clip right", C.btn, function() X.aeMoveClip(A, A.selClip, A.selClip + 1) end)
	tool(g, "Clip speed 0.5x", C.btn, function() X.aeClipSpeed(A, 0.5) end)
	tool(g, "Clip speed 2x", C.btn, function() X.aeClipSpeed(A, 2) end)
	local csBox = X.mkBox(g, 10, "", "clip speed, e.g. 1.5")
	tool(g, "Set clip speed", C.sel, function() X.aeClipSpeed(A, tonumber(csBox.Text)) end)
	tool(g, "Clip speed 1x (normal)", C.btn, function() X.aeClipSpeed(A, 1) end)
	tool(g, "Join all into one clip", C.btn, function() X.aeJoinAll(A) end)

	g = section("Cut", "Quick cut", "Set Start / End with the boxes above (or tap the timeline and press Set [ / Set ]). Thin lines on the timeline mark them.")
	tool(g, "Keep selection only", C.sel, function() X.aeTrim(A, A.a, A.b) end)
	tool(g, "Delete selection", C.danger, function() X.aeCutOut(A, A.a, A.b) end)
	tool(g, "Cut everything before playhead", C.btn, function() X.aeTrim(A, A.head, A.len) end)
	tool(g, "Cut everything after playhead", C.btn, function() X.aeTrim(A, 0, A.head) end)
	tool(g, "Play selection", C.green, function() X.aePlay(A, A.a, A.b) end)
	tool(g, "Select all", C.btn, function()
		A.a, A.b = 0, A.len
		X.aeRefresh(A)
	end)

	g = section("Speed", "Speed", "Applies to the selected part (whole animation when everything is selected).")
	tool(g, "0.5x (slower)", C.btn, function() X.aeSetSpeed(A, 0.5) end)
	tool(g, "2x (faster)", C.btn, function() X.aeSetSpeed(A, 2) end)
	tool(g, "0.25x (much slower)", C.btn, function() X.aeSetSpeed(A, 0.25) end)
	tool(g, "4x (much faster)", C.btn, function() X.aeSetSpeed(A, 4) end)
	local spBox = X.mkBox(g, 10, "", "custom speed, e.g. 1.5")
	local spBtn = tool(g, "Apply speed", C.sel, function() X.aeSetSpeed(A, tonumber(spBox.Text)) end)
	local duBox = X.mkBox(g, 10, "", "new length in seconds")
	tool(g, "Set length", C.sel, function()
		local v = tonumber(duBox.Text)
		if not v or v <= 0.02 then return X.aeNote(A, "Type a length in seconds first") end
		X.aeSetSpeed(A, (A.b - A.a) / v)
	end)

	g = section("Direction", "Direction & repeat")
	tool(g, "Reverse selection", C.sel, function() X.aeReverse(A, A.a, A.b) end)
	tool(g, "Reverse everything", C.btn, function() X.aeReverse(A, 0, A.len) end)
	tool(g, "Ping-pong (forward then back)", C.btn, function() X.aePingPong(A) end)
	tool(g, "Repeat x2", C.btn, function() X.aeRepeat(A, 2) end)
	tool(g, "Repeat x3", C.btn, function() X.aeRepeat(A, 3) end)

	g = section("Effects", "Effects")
	A.ui.fx = tool(g, "FX follow edits: On", C.sel, function()
		A.fxOn = not A.fxOn
		X.aeRefresh(A)
	end)
	A.ui.fxp = tool(g, "Preview FX: On", C.sel, function()
		A.fxPrev = not A.fxPrev
		X.aeRefresh(A)
	end)

	showTab("Clips")
	X.aeRefresh(A)
end

-- ===== v4: file download, saved folders, NPC hit capture =====

function X.saveScriptFile(code, defaultName, btn)
	if not writefile then
		toClip(code, "the script (this executor cannot save files)")
		if btn and btn.Parent then K.flash(btn, "Copied") end
		return
	end
	X.prompt("Name for the file", defaultName or "Script", function(text)
		local nm = tostring(text or ""):gsub("[^%w%-_ %.]", ""):gsub("^%s+", ""):gsub("%s+$", "")
		nm = nm:gsub("%.lua$", ""):gsub("%.txt$", "")
		if nm == "" then nm = defaultName or "Script" end
		local dir = "RecorderPP_Scripts"
		pcall(function()
			if makefolder and not (isfolder and isfolder(dir)) then makefolder(dir) end
		end)
		local path = dir .. "/" .. nm .. ".lua"
		if isfile then
			local n = 1
			while isfile(path) and n < 500 do
				n += 1
				path = dir .. "/" .. nm .. " (" .. n .. ").lua"
			end
		end
		local ok, err = pcall(writefile, path, code)
		out(ok and ("Saved " .. path .. " (in your executor's workspace folder)") or ("Save failed: " .. tostring(err)))
		if btn and btn.Parent then K.flash(btn, ok and "Saved!" or "Fail") end
		if ok then
			pcall(X.confirm, "File saved", "Your executor's workspace folder, inside:\n" .. path .. "\n(Not your phone Downloads. Press Copy script if you can't find it.)", function()
				toClip(code, "the script")
			end, "Copy script")
		end
	end)
end

-- ---------- edit a saved animation in the Anim Editor ----------
function X.svEditAnim(id, btn)
	local src = X.eds.items[id] or X.kept[id]
	if src and src.anim then pcall(X.edsApply, id, src) end
	if btn and btn.Parent then K.flash(btn, "Opening") end
	X.aeOpen(id)
end

-- ---------- saved folders ----------
X.sv.folders = X.sv.folders or {}

function X.svFolderClean(name)
	name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
	return name:sub(1, 24)
end

function X.svFolderExists(name)
	for _, f in ipairs(X.sv.folders) do
		if f == name then return true end
	end
	return false
end

function X.svFolderAdd(name)
	name = X.svFolderClean(name)
	if name == "" then return nil end
	if not X.svFolderExists(name) then table.insert(X.sv.folders, name) end
	X.svAfter()
	return name
end

function X.svFolderOk(r)
	local f = X.svFolder
	if f == nil then return true end
	if f == "" then return r.folder == nil or r.folder == "" end
	return r.folder == f
end

function X.svMove(r, folder)
	if folder == "" then folder = nil end
	r.folder = folder
	X.svAfter()
end

function X.svFolderRename(old, new)
	new = X.svFolderClean(new)
	if new == "" or new == old or X.svFolderExists(new) then return end
	for i, f in ipairs(X.sv.folders) do
		if f == old then X.sv.folders[i] = new end
	end
	for _, r in ipairs(X.sv.list) do
		if r.folder == old then r.folder = new end
	end
	if X.svFolder == old then X.svFolder = new end
	X.svAfter()
end

function X.svFolderDelete(old)
	local i = table.find(X.sv.folders, old)
	if i then table.remove(X.sv.folders, i) end
	for _, r in ipairs(X.sv.list) do
		if r.folder == old then r.folder = nil end
	end
	if X.svFolder == old then X.svFolder = nil end
	X.svAfter()
end

function X.svFolderBarBuild(page)
	if not (X.svFolderBar and X.svFolderBar.Parent) then
		X.svFolderBar = X.mkBar(page, 30, 28)
	end
	local bar = X.svFolderBar
	for _, c in ipairs(bar:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local counts, none = {}, 0
	for _, r in ipairs(X.sv.list) do
		if r.folder and r.folder ~= "" then
			counts[r.folder] = (counts[r.folder] or 0) + 1
		else
			none += 1
		end
	end
	X.mkTool(bar, X.svSelMode and "Select: ON" or "Select: OFF", 100, X.svSelMode and C.sel or C.btn, function()
		X.svSelMode = not X.svSelMode
		X.svRender()
	end)
	if X.svSelMode then
		X.mkTool(bar, "Select all", 92, C.btn, function()
			for _, id in ipairs(X.svVisible) do X.svSel[id] = true end
			X.svRender()
		end)
		X.mkTool(bar, "Clear picks", 96, C.btn, function()
			X.svSel = {}
			X.svRender()
		end)
		X.svDlBtn = X.mkTool(bar, "Download tools (" .. X.svSelCount() .. ")", 160, C.green, function(b) X.svToolPack(b) end)
	end
	local cb = X.combo
	if cb then
		X.mkTool(bar, cb.on and "Auto-combine: ON" or "Auto-combine: OFF", 140, cb.on and C.sel or C.btn, function()
			cb.on = not cb.on
			X.svRender()
		end)
		X.mkTool(bar, "Combine recent", 122, C.green, function(b) cb.manual(b) end)
		X.mkTool(bar, "Gap " .. cb.gap .. "s", 76, C.btn, function()
			local steps = { 0.25, 0.5, 1, 2 }
			local nxt = steps[1]
			for i, v in ipairs(steps) do
				if v == cb.gap then
					nxt = steps[i % #steps + 1]
					break
				end
			end
			cb.gap = nxt
			X.svRender()
		end)
	end
	local function chip(text, key)
		local w = math.max(64, #text * 8 + 18)
		X.mkTool(bar, text, w, (X.svFolder == key) and C.sel or C.btn, function()
			X.svFolder = key
			X.svRender()
		end)
	end
	chip("All folders", nil)
	chip("No folder (" .. none .. ")", "")
	for _, f in ipairs(X.sv.folders) do
		chip(f .. " (" .. (counts[f] or 0) .. ")", f)
	end
	X.mkTool(bar, "+ Folder", 80, C.green, function()
		X.prompt("New folder name", "", function(text)
			local f = X.svFolderAdd(text)
			if f then X.svFolder = f end
			X.svRender()
		end)
	end)
	if X.svFolder and X.svFolder ~= "" and X.svFolderExists(X.svFolder) then
		local cur = X.svFolder
		X.mkTool(bar, "Rename folder", 108, C.btn, function()
			X.prompt("Rename folder", cur, function(text) X.svFolderRename(cur, text) end)
		end)
		X.mkTool(bar, "Delete folder", 104, C.danger, function()
			X.confirm("Delete folder \"" .. cur .. "\"?", "The animations inside are kept, they just go back to No folder.", function()
				X.svFolderDelete(cur)
			end)
		end)
	end
end

function X.svFolderPick(r)
	local page = lists.Saved and lists.Saved.Parent
	if not page then return end
	if X.svPicker and X.svPicker.Parent then X.svPicker:Destroy() end
	local ov = Instance.new("Frame")
	ov.Size = UDim2.new(1, 0, 1, 0)
	ov.BackgroundColor3 = C.win
	ov.BorderSizePixel = 0
	ov.ZIndex = 50
	ov.Parent = page
	X.svPicker = ov
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -90, 0, 30)
	title.Position = UDim2.new(0, 8, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "Move to folder: " .. tostring(r.name):sub(1, 24)
	title.TextColor3 = C.text
	title.Font = Th.bold
	title.TextSize = 16
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.ZIndex = 51
	title.Parent = ov
	local close = K.newButton(ov, "Close", C.danger)
	close.Size = UDim2.new(0, 76, 0, 28)
	close.Position = UDim2.new(1, -82, 0, 1)
	close.ZIndex = 51
	close.MouseButton1Click:Connect(function() ov:Destroy() end)
	local list = newList(ov, UDim2.new(0, 4, 0, 34), UDim2.new(1, -8, 1, -38))
	list.ZIndex = 51
	local n = 0
	local function add(text, color, fn)
		n += 1
		local b = K.newButton(list, text, color)
		b.Size = UDim2.new(1, -6, 0, 34)
		b.LayoutOrder = n
		b.ZIndex = 52
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.MouseButton1Click:Connect(function()
			ov:Destroy()
			fn()
		end)
	end
	add("No folder", C.row1, function() X.svMove(r, nil) end)
	for _, f in ipairs(X.sv.folders) do
		add((r.folder == f and "* " or "") .. f, C.row2, function() X.svMove(r, f) end)
	end
	add("+ New folder...", C.green, function()
		X.prompt("New folder name", "", function(text)
			local f = X.svFolderAdd(text)
			if f then X.svMove(r, f) end
		end)
	end)
end

-- movement (root samples) of a saved animation, kept small so the save file stays light
function X.svRootEnc(id)
	local rr = X.rootRec[X.rootKey(id)]
	if not (rr and rr.samples and #rr.samples >= 3) then return nil end
	local s = rr.samples
	local step = math.max(1, math.ceil(#s / 60))
	local rows = {}
	local function row(smp)
		local c = { smp[2]:GetComponents() }
		local out2 = { math.floor(smp[1] * 1000 + 0.5) / 1000 }
		for i = 1, 12 do out2[i + 1] = math.floor(c[i] * 10000 + 0.5) / 10000 end
		return out2
	end
	for i = 1, #s, step do rows[#rows + 1] = row(s[i]) end
	if (#s - 1) % step ~= 0 then rows[#rows + 1] = row(s[#s]) end
	return rows
end

function X.svRootDec(rt)
	local samples, maxH, maxUp = {}, 0, 0
	for _, row in ipairs(rt) do
		if type(row) == "table" and #row >= 13 then
			local ok, cf = pcall(CFrame.new, table.unpack(row, 2, 13))
			if ok and cf then
				samples[#samples + 1] = { tonumber(row[1]) or 0, cf }
				local p = cf.Position
				maxH = math.max(maxH, Vector3.new(p.X, 0, p.Z).Magnitude)
				maxUp = math.max(maxUp, p.Y)
			end
		end
	end
	if #samples < 3 then return nil end
	return { samples = samples, maxH = maxH, maxHoriz = maxH, maxUp = maxUp }
end

-- ---------- NPC hit capture ----------
do
	local N = {
		on = true, range = 60, needAttack = true, players = true, lastInput = -99, before = 3, after = 1.2, hits = 0,
		caps = {}, order = {}, active = 0, lastAttack = -99,
		recent = setmetatable({}, { __mode = "k" }),
		state = setmetatable({}, { __mode = "k" }),
		seen = setmetatable({}, { __mode = "k" }),
	}
	X.npc = N

	local function swap(s, a, b)
		local i, j = s:find(a, 1, true)
		if not i then return s end
		return s:sub(1, i - 1) .. b .. s:sub(j + 1)
	end

	-- a "target" is anything with a Humanoid that is not me: NPCs and (optionally) other players
	function N.isNpc(model)
		if model == nil or not model:IsA("Model") or model == lp.Character then return false end
		if Players:GetPlayerFromCharacter(model) then return N.players end
		return true
	end

	function N.rootOf(model)
		return model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	end

	function N.dist(model)
		local mine = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
		local r = N.rootOf(model)
		if not (mine and r and r:IsA("BasePart")) then return math.huge end
		return (mine.Position - r.Position).Magnitude
	end

	-- idle / walk loops are not interesting, attacks and hit reactions are
	function N.useful(track)
		local p = track.Priority
		if p == Enum.AnimationPriority.Core then return false end
		if not track.Looped then return true end
		return p ~= Enum.AnimationPriority.Idle and p ~= Enum.AnimationPriority.Movement
	end

	-- how the NPC moved while the animation played (same sampling as the player's movement log)
	function N.recRoot(entry, model, track)
		local root = N.rootOf(model)
		if not (root and root:IsA("BasePart")) or N.active >= 8 or track.Looped then return end
		N.active += 1
		entry.rootBusy = true
		task.spawn(function()
			local origin = root.CFrame
			local t0 = os.clock()
			local samples = { { 0, CFrame.new() } }
			local lastT, stoppedAt = 0, nil
			while Run.alive and root.Parent do
				local now = os.clock() - t0
				if now > 8 then break end
				if not track.IsPlaying then
					stoppedAt = stoppedAt or now
					if now - stoppedAt > 0.6 then break end
				end
				if now - lastT >= 1 / 30 then
					lastT = now
					samples[#samples + 1] = { now, origin:ToObjectSpace(root.CFrame) }
					local n = #samples
					if stoppedAt and n >= 6 then
						local a, b = samples[n - 5][2].Position, samples[n][2].Position
						if (a - b).Magnitude < 0.05 then break end
					end
				end
				RunService.Heartbeat:Wait()
			end
			N.active -= 1
			entry.rootBusy = false
			if #samples < 3 then return end
			local lastP = samples[#samples][2].Position
			local keep = #samples
			while keep > 2 and (samples[keep - 1][2].Position - lastP).Magnitude < 0.03 do keep -= 1 end
			for i = #samples, keep + 1, -1 do samples[i] = nil end
			local maxH, maxUp, maxAbsY, maxRot = 0, 0, 0, 0
			for _, smp in ipairs(samples) do
				local pos = smp[2].Position
				maxH = math.max(maxH, Vector3.new(pos.X, 0, pos.Z).Magnitude)
				maxUp = math.max(maxUp, pos.Y)
				maxAbsY = math.max(maxAbsY, math.abs(pos.Y))
				local _, ang = smp[2]:ToAxisAngle()
				maxRot = math.max(maxRot, math.abs(ang))
			end
			if maxH < 0.75 and maxAbsY < 0.75 and maxRot < 0.5 then return end
			entry.root = { samples = samples, maxH = maxH, maxHoriz = maxH, maxUp = maxUp }
		end)
	end

	function N.track(model, hum)
		if N.seen[hum] then return end
		N.seen[hum] = true
		N.state[hum] = { hp = hum.Health, cool = -99 }
		local list = {}
		N.recent[model] = list
		local seenTracks = setmetatable({}, { __mode = "k" })
		local function onPlayed(track)
			if seenTracks[track] or ownTracks[track] or not Run.alive then return end
			seenTracks[track] = true
			if not N.useful(track) then return end
			local anim = track.Animation
			local id = anim and anim.AnimationId or ""
			if id == "" then return end
			local e = {
				track = track, id = id, name = track.Name, t = os.clock(), length = track.Length,
				priority = track.Priority.Name, looped = track.Looped,
			}
			list[#list + 1] = e
			while #list > 14 do table.remove(list, 1) end
			if not N.caps[id] then
				pcall(openFXWindow, id, hum:FindFirstChildOfClass("Animator") or hum, track)
			end
			N.recRoot(e, model, track)
		end
		pcall(function() hum.AnimationPlayed:Connect(onPlayed) end)
		local function hookAnimator(a)
			if a:IsA("Animator") then
				pcall(function() a.AnimationPlayed:Connect(onPlayed) end)
			end
		end
		for _, c in ipairs(hum:GetChildren()) do hookAnimator(c) end
		hum.ChildAdded:Connect(hookAnimator)
		hum.HealthChanged:Connect(function(h)
			local st = N.state[hum]
			if not st then return end
			local prev = st.hp
			st.hp = h
			if h < prev and N.on then N.onHit(model, hum) end
		end)
	end

	do
		local uis = game:GetService("UserInputService")
		table.insert(Run.conns, uis.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
				or (t == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.W and input.KeyCode ~= Enum.KeyCode.A
					and input.KeyCode ~= Enum.KeyCode.S and input.KeyCode ~= Enum.KeyCode.D and input.KeyCode ~= Enum.KeyCode.Space) then
				N.lastInput = os.clock()
			end
		end))
	end

	function N.hookMe(ch)
		local hum = ch:WaitForChild("Humanoid", 10)
		if not hum then return end
		hum.AnimationPlayed:Connect(function(tr)
			if ownTracks[tr] or tr.Looped or tr.Priority == Enum.AnimationPriority.Core then return end
			N.lastAttack = os.clock()
			local anim = tr.Animation
			if anim and anim.AnimationId ~= "" then N.myAttack = { id = anim.AnimationId, t = os.clock() } end
		end)
	end

	function N.onHit(model, hum)
		local st = N.state[hum]
		if not st then return end
		local now = os.clock()
		if now - st.cool < 1.5 then return end
		if N.dist(model) > N.range then return end
		if N.needAttack and now - N.lastAttack > 2 and now - N.lastInput > 1.5 then return end
		st.cool = now
		N.hits += 1
		local mine = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
		local theirs = N.rootOf(model)
		st.rel = (mine and theirs) and mine.CFrame:ToObjectSpace(theirs.CFrame) or nil
		st.attack = (N.myAttack and now - N.myAttack.t <= 2.5) and N.myAttack or nil
		task.spawn(function()
			task.wait(N.after)
			if Run.alive then pcall(N.collect, model, hum, now, true) end
		end)
	end

	function N.collect(model, hum, hitTime, auto)
		local picked, order = {}, {}
		local function take(e)
			if not picked[e.id] then
				picked[e.id] = e
				order[#order + 1] = e.id
			end
		end
		for _, e in ipairs(N.recent[model] or {}) do
			if e.t >= hitTime - N.before then take(e) end
		end
		local animator = hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
				local anim = tr.Animation
				local id = anim and anim.AnimationId or ""
				if id ~= "" and not picked[id] and N.useful(tr) and not ownTracks[tr] then
					take({
						track = tr, id = id, name = tr.Name, t = os.clock(), length = tr.Length,
						priority = tr.Priority.Name, looped = tr.Looped,
					})
				end
			end
		end
		local n = 0
		for _, id in ipairs(order) do
			if N.capture(id, picked[id], model) then n += 1 end
		end
		-- pair my attack with the first thing the target played after it
		local st = N.state[hum]
		local atk = auto and st and st.attack
		if atk then
			for _, id in ipairs(order) do
				local e = picked[id]
				if id ~= atk.id and e.t >= atk.t then
					X.victimOf = X.victimOf or {}
					X.victimOf[atk.id] = { id = id, delay = e.t - atk.t, rel = st.rel }
					out("Victim animation linked: " .. tostring(e.name) .. ". Copy your attack again to include it.")
					break
				end
			end
		end
		if n == 0 and not auto then
			out("NPC capture: nothing new on " .. model.Name .. " (it has to play an animation first)")
		end
		N.render()
	end

	function N.capture(id, e, model)
		local cap = N.caps[id]
		if cap then
			cap.hits += 1
			cap.t = os.time()
			cap.npc = model.Name
			return false
		end
		local hum = model:FindFirstChildOfClass("Humanoid")
		cap = {
			id = id, name = e.name, npc = model.Name, t = os.time(), hits = 1, length = e.length,
			priority = e.priority, looped = e.looped, state = "capturing",
			rig = hum and hum.RigType.Name or "?",
		}
		N.caps[id] = cap
		table.insert(N.order, 1, id)
		while #N.order > 40 do
			local old = table.remove(N.order)
			N.caps[old] = nil
		end
		X.keepRig(id, model)
		animLabel[id] = e.name .. " / " .. model.Name
		animInfo[id] = animInfo[id] or { priority = e.priority, looped = e.looped, speed = 1 }
		pcall(function() X.animInstOf[id] = e.track.Animation end)
		task.spawn(function()
			local t0 = os.clock()
			while e.rootBusy and os.clock() - t0 < 9 do task.wait(0.1) end
			if e.root then
				X.rootRec[X.rootKey(id)] = e.root
				cap.move = X.rootShort(e.root)
			end
			requestDetail(id, function(ok, res)
				cap.state = ok and "ready" or "failed"
				cap.err = (not ok) and tostring(res) or nil
				N.render()
				if ok then
					out(string.format("NPC hit: got %s from %s. Open the NPC Hit tab for the code.", e.name, model.Name))
				else
					out("NPC capture failed: " .. tostring(res))
				end
			end)
		end)
		return true
	end

	function N.manual()
		local best, bestHum, bd
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("Humanoid") and d.Health > 0 then
				local m = d.Parent
				if N.isNpc(m) and N.rootOf(m) then
					local dist = N.dist(m)
					if dist <= 200 and (not bd or dist < bd) then
						best, bestHum, bd = m, d, dist
					end
				end
			end
		end
		if not best then return out("NPC capture: nobody within 200 studs of you") end
		pcall(N.track, best, bestHum)
		N.collect(best, bestHum, os.clock(), false)
	end

	function N.scan()
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("Humanoid") and N.isNpc(d.Parent) then pcall(N.track, d.Parent, d) end
		end
	end

	-- the script that plays the captured frames on an NPC
	N.PLAY = [==[
if _G.StopNpcAnim then pcall(_G.StopNpcAnim) end

local function notify(text)
	print("[NpcAnim] " .. text)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "NPC anim", Text = text, Duration = 3,
		})
	end)
end

local playing, watched, ctrlConns = {}, {}, {}
local shutdown = false

local function isNpc(m)
	if not (m and m:IsA("Model")) or m == lp.Character then return false end
	if Players:GetPlayerFromCharacter(m) then return TARGET_PLAYERS end
	return true
end

local function rigOk(h)
	return RIG == "Custom" or h.RigType.Name == RIG
end

local function myPos()
	local r = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
	return r and r.Position
end

local function inRange(m)
	local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
	local me = myPos()
	if not (hrp and me) then return false end
	return (hrp.Position - me).Magnitude <= TARGET_RANGE
end

local function nameOk(m)
	return TARGET_NAME == "" or m.Name == TARGET_NAME
end

-- plays the captured frames (and movement) on one NPC
local function playOn(npc)
	if shutdown or playing[npc] then return end
	local hum = npc:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or not rigOk(hum) then return end

	local motors, count = {}, 0
	for _, d in ipairs(npc:GetDescendants()) do
		if d:IsA("Motor6D") and JOINTS[d.Name] and d.Part1 and not motors[d.Name] then
			motors[d.Name] = d
			count += 1
		end
	end
	if count == 0 then return end

	local function apply(pose)
		for name, cf in pairs(pose) do
			local m = motors[name]
			if m then m.Transform = cf end
		end
	end

	local animate = npc:FindFirstChild("Animate")
	local animateWasDisabled = animate and animate.Disabled
	local detached = {}
	local function detachAnimators()
		for _, d in ipairs(hum:GetChildren()) do
			if d:IsA("Animator") then
				detached[#detached + 1] = d
				d.Parent = nil
			end
		end
	end
	if DISABLE_DEFAULT_ANIMATE then
		if animate then pcall(function() animate.Disabled = true end) end
		detachAnimators()
	end

	local accumulated, index, elapsed = 0, 1, 0
	local lastFrame
	local conns = {}
	local stopped = false

	local rootPart = npc:FindFirstChild("HumanoidRootPart") or npc.PrimaryPart
	local rootOrigin = rootPart and rootPart.CFrame
	local rootIdx = 0
	local useRoot = MOVE_ROOT and ROOT ~= nil and rootPart ~= nil

	local function rootOffset(t)
		while ROOT[rootIdx + 1] and ROOT[rootIdx + 1].t <= t do rootIdx += 1 end
		local prev, nxt = ROOT[rootIdx], ROOT[rootIdx + 1]
		local pt, pcf = 0, CFrame.new()
		if prev then pt, pcf = prev.t, prev.cf end
		local o = pcf
		if nxt then o = pcf:Lerp(nxt.cf, math.clamp((t - pt) / math.max(nxt.t - pt, 1e-6), 0, 1)) end
		if MOVE_SCALE ~= 1 then o = CFrame.new(o.Position * MOVE_SCALE) * (o - o.Position) end
		return o
	end

	local function stop()
		if stopped then return end
		stopped = true
		playing[npc] = nil
		for _, c in ipairs(conns) do c:Disconnect() end
		table.clear(conns)
		for _, m in pairs(motors) do m.Transform = CFrame.new() end
		if useRoot and rootPart.Parent then rootPart.AssemblyLinearVelocity = Vector3.zero end
		if #detached > 0 then
			for _, a in ipairs(hum:GetChildren()) do
				if a:IsA("Animator") then a:Destroy() end
			end
			for _, a in ipairs(detached) do a.Parent = hum end
		end
		if animate and DISABLE_DEFAULT_ANIMATE then pcall(function() animate.Disabled = animateWasDisabled end) end
	end
	playing[npc] = stop
	if runFX and rootPart then task.spawn(runFX, npc, rootPart) end

	table.insert(conns, hum.Died:Connect(stop))
	table.insert(conns, npc.AncestryChanged:Connect(function()
		if not npc:IsDescendantOf(game) then stop() end
	end))
	table.insert(conns, RunService.Heartbeat:Connect(function(dt)
		if stopped then return end
		accumulated += dt * SPEED
		elapsed += dt * SPEED
		if DISABLE_DEFAULT_ANIMATE then detachAnimators() end
		if useRoot and rootPart.Parent then
			rootPart.CFrame = rootOrigin * rootOffset(math.min(elapsed, ROOT_END))
			rootPart.AssemblyLinearVelocity = Vector3.zero
			rootPart.AssemblyAngularVelocity = Vector3.zero
		end
		local rootDone = not useRoot or elapsed >= ROOT_END

		while frames[index] and accumulated >= frames[index].dt do
			accumulated -= frames[index].dt
			lastFrame = frames[index]
			index += 1
		end

		local nextFrame = frames[index]
		if not nextFrame then
			if lastFrame then apply(lastFrame.j) end
			if not rootDone then return end
			if LOOP_FOREVER then
				index, accumulated, elapsed, rootIdx = 1, 0, 0, 0
				if useRoot then rootOrigin = rootPart.CFrame end
				if runFX and rootPart then task.spawn(runFX, npc, rootPart) end
			else
				stop()
			end
			return
		end

		if lastFrame and SMOOTH then
			local alpha = math.clamp(accumulated / math.max(nextFrame.dt, 1e-6), 0, 1)
			for name, cf in pairs(nextFrame.j) do
				local m = motors[name]
				local from = lastFrame.j[name]
				if m and from then m.Transform = from:Lerp(cf, alpha) end
			end
		elseif lastFrame then
			apply(lastFrame.j)
		end
	end))
end

local function nearestNpc()
	local best, bestDist
	local me = myPos()
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Humanoid") and d.Health > 0 and isNpc(d.Parent) and rigOk(d) and nameOk(d.Parent) then
			local hrp = d.Parent:FindFirstChild("HumanoidRootPart") or d.Parent.PrimaryPart
			if hrp then
				local dist = me and (hrp.Position - me).Magnitude or 0
				if dist <= TARGET_RANGE and (not bestDist or dist < bestDist) then
					best, bestDist = d.Parent, dist
				end
			end
		end
	end
	return best
end

-- AUTO: every NPC or player you hit (health drops while you are near) plays the animation
local function watch(hum)
	local m = hum.Parent
	if watched[hum] or not isNpc(m) or not nameOk(m) or not rigOk(hum) then return end
	watched[hum] = true
	local last = hum.Health
	table.insert(ctrlConns, hum.HealthChanged:Connect(function(h)
		local dropped = h < last
		last = h
		if dropped and h > 0 and inRange(m) then playOn(m) end
	end))
end

local function stopAll()
	shutdown = true
	for _, c in ipairs(ctrlConns) do c:Disconnect() end
	table.clear(ctrlConns)
	local list = {}
	for _, fn in pairs(playing) do list[#list + 1] = fn end
	for _, fn in ipairs(list) do pcall(fn) end
	_G.StopNpcAnim = nil
end
_G.StopNpcAnim = stopAll

if AUTO then
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Humanoid") then watch(d) end
	end
	table.insert(ctrlConns, workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Humanoid") then
			task.defer(function() if d.Parent then watch(d) end end)
		end
	end))
	notify("Auto mode on: hit an NPC or player and it plays the animation (" .. string.format("%.2fs", LENGTH) .. ")")
end

if PLAY_ON_START or not AUTO then
	local npc = TARGET_MODEL or nearestNpc()
	if npc then
		playOn(npc)
		if not AUTO then notify("Playing on " .. npc.Name) end
	else
		notify("No matching NPC near you (" .. RIG .. "). " .. (AUTO and "Waiting for a hit." or "Stand closer or raise TARGET_RANGE."))
		if not AUTO then shutdown = true end
	end
end
-- call _G.StopNpcAnim() to stop everything (client-side only: only you see it)
]==]

	-- sfx/vfx recorded while the NPC did the animation, replayed on whichever NPC plays it
	function N.fxBlock(id)
		local fx = K.fxFilter(fxWindows.liveFor(id), "fx")
		if not fx or #fx == 0 then return "local runFX = nil -- no sfx/vfx were recorded for this animation\n\n", 0 end
		local L = {}
		L[#L + 1] = "-- SFX / VFX rebuilt from properties (" .. #fx .. " events). Replayed on every NPC the animation plays on."
		L[#L + 1] = "-- Private audio can't load outside its game: it warns once and stays silent unless you map it in SFX_SWAP (see the runtime header)."
		L[#L + 1] = "local function runFX(fxChar, fxRoot)"
		L[#L + 1] = "\tlocal ok, err = pcall(function()"
		L[#L + 1] = "\t\tlocal FX = {"
		for _, ev in ipairs(fx) do
			L[#L + 1] = K.indentLines(K.evStr(ev), "\t\t\t") .. ","
		end
		L[#L + 1] = "\t\t}"
		local rt = swap(FX_RUNTIME, 'local fxChar = lp.Character or lp.CharacterAdded:Wait()\nlocal fxRoot = fxChar:WaitForChild("HumanoidRootPart")\n', "")
		L[#L + 1] = K.indentLines(rt, "\t\t")
		L[#L + 1] = "\tend)"
		L[#L + 1] = '\tif not ok then warn("[FX] failed (animation unaffected):", err) end'
		L[#L + 1] = "end"
		L[#L + 1] = ""
		return table.concat(L, "\n") .. "\n", #fx
	end

	function N.genCode(id)
		local d = details[id]
		if not d then error("the frames are not captured yet") end
		local cap = N.caps[X.rootKey(id)]
		local rec = X.sv.map[X.rootKey(id)]
		local npcName = (cap and cap.npc) or (rec and rec.npc) or ""
		local oldQ = QUALITY
		QUALITY = "Full" -- every captured frame, so it plays like the original
		K.noVictim = true
		local okG, code = pcall(function()
			local c = K.simplified(id)
			local note = string.format("Frames: %d kept of %d sampled (quality: %s)", c.kept, c.total, QUALITY)
			return K.genDetailedCode(id, d.rig, d.length, d.looped, c.joints, nil, note)
		end)
		QUALITY = oldQ
		K.noVictim = false
		if not okG then error(code) end
		local fxText = N.fxBlock(id)
		code = swap(code, PLAYBACK_CODE, fxText .. N.PLAY)
		local cfg = "local AUTO = true -- true: stays active in ANY game and plays on every NPC or player you hit; false: plays once on the nearest NPC\n"
			.. "local TARGET_PLAYERS = true -- also play on other players' characters (client-side, only you see it)\n"
			.. "local PLAY_ON_START = true -- also play once on the nearest NPC the moment you run it\n"
			.. "local TARGET_NAME = \"\" -- \"\" = any NPC, or a name to only affect NPCs with that name"
			.. (npcName ~= "" and (" (captured from \"" .. npcName .. "\")") or "") .. "\n"
			.. "local TARGET_RANGE = 100 -- studs: NPCs farther than this from you are ignored\n"
			.. "local TARGET_MODEL = nil -- or put an NPC model here, e.g. workspace.Bandit\n"
		code = swap(code, "local SPEED = 1\n", "local SPEED = 1\n" .. cfg)
		local L = {}
		L[1] = "-- NPC SCRIPT: plays this animation frame by frame on an NPC"
			.. (npcName ~= "" and (" (captured from " .. npcName .. ")") or "")
		for line in (code .. "\n"):gmatch("([^\n]*)\n") do
			if line:find("^local CANCEL_ON_MOVE") then
				-- not used on NPCs
			elseif line:find("^local DISABLE_DEFAULT_ANIMATE") then
				L[#L + 1] = "local DISABLE_DEFAULT_ANIMATE = true -- stops the NPC's own animations while this plays, restored after"
			elseif line:find("^local MOVE_ROOT = true") then
				L[#L + 1] = "local MOVE_ROOT = true -- also replays how the NPC moved while it did the animation"
			elseif line:find("^%-%- how you moved while the animation played") then
				L[#L + 1] = "-- how the NPC moved while the animation played: t = seconds since it started,"
			elseif line:find("^%-%- cf = where your root went") then
				L[#L + 1] = "-- cf = where the NPC root went relative to where it stood (facing = start)"
			else
				L[#L + 1] = line
			end
		end
		return table.concat(L, "\n")
	end

	function N.withCode(id, btn, fn)
		local orig = btn and btn.Text
		local function reset(t)
			if btn and btn.Parent then
				btn.Text = t or orig
				task.delay(1.2, function() if btn.Parent then btn.Text = orig end end)
			end
		end
		local function go()
			local ok, code = pcall(N.genCode, id)
			if ok then
				fn(code)
				reset("Done")
			else
				out("NPC code failed: " .. tostring(code))
				reset("Fail")
			end
		end
		if details[id] then return go() end
		if btn then btn.Text = "Working..." end
		requestDetail(id, function(ok, res)
			if ok then
				go()
			else
				out("Frame capture failed: " .. tostring(res))
				reset("Fail")
			end
		end, function(t) if btn and btn.Parent then btn.Text = tostring(t):sub(1, 16) end end)
	end

	function X.npcCodeFor(id, btn)
		N.withCode(id, btn, function(code) toClip(code, "the NPC script") end)
	end

	function X.npcFileFor(id, btn)
		N.withCode(id, btn, function(code)
			local nm = "NPC_" .. tostring(K.animName(id)):gsub("[^%w_]", "")
			X.saveScriptFile(code, nm)
		end)
	end

	function X.npcGenAsync(id, cb)
		local function go()
			local ok, code = pcall(N.genCode, id)
			if ok then cb(code) else cb(nil, tostring(code)) end
		end
		if details[id] then return go() end
		requestDetail(id, function(ok, res)
			if ok then go() else cb(nil, tostring(res)) end
		end)
	end

	-- ---------- NPC Hit tab ----------
	local page = newPage("NPC")
	N.bar = X.mkBar(page, 0, 28)
	N.btnAuto = X.mkTool(N.bar, "Auto: ON", 90, C.sel, function()
		N.on = not N.on
		if N.on then task.spawn(function() pcall(N.scan) end) end
		N.render()
	end)
	N.btnRange = X.mkTool(N.bar, "Range: 60", 96, C.btn, function()
		local steps = { 25, 40, 60, 100, 200 }
		local nxt = steps[1]
		for i, v in ipairs(steps) do
			if v == N.range then
				nxt = steps[i % #steps + 1]
				break
			end
		end
		N.range = nxt
		N.render()
	end)
	N.btnPl = X.mkTool(N.bar, "Players: ON", 100, C.sel, function()
		N.players = not N.players
		N.render()
	end)
	N.btnAtk = X.mkTool(N.bar, "Attack-only: ON", 132, C.btn, function()
		N.needAttack = not N.needAttack
		N.render()
	end)
	X.mkTool(N.bar, "Capture nearest", 122, C.green, function() N.manual() end)
	X.mkTool(N.bar, "Clear", 60, C.danger, function()
		N.caps, N.order = {}, {}
		N.render()
	end)
	local info = Instance.new("TextLabel")
	info.Position = UDim2.new(0, 4, 0, 32)
	info.Size = UDim2.new(1, -8, 0, 20)
	info.BackgroundTransparency = 1
	info.TextColor3 = C.sub
	info.Font = Th.font
	info.TextSize = 13
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextTruncate = Enum.TextTruncate.AtEnd
	info.Text = ""
	info.Parent = page
	N.info = info
	lists.NPC = newList(page, UDim2.new(0, 0, 0, 56), UDim2.new(1, 0, 1, -56))
	N.list = lists.NPC

	function N.render()
		local sf = N.list
		if not (sf and sf.Parent) then return end
		for _, c in ipairs(sf:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		N.info.Text = string.format("%s. %d captured, %d hit(s) seen. Hit an NPC or player and its animation lands here.",
			N.on and "Watching" or "Paused", #N.order, N.hits)
		N.btnAuto.Text = N.on and "Auto: ON" or "Auto: OFF"
		K.paint(N.btnAuto, N.on and C.sel or C.btn)
		N.btnAtk.Text = N.needAttack and "Attack-only: ON" or "Attack-only: OFF"
		K.paint(N.btnAtk, N.needAttack and C.sel or C.btn)
		N.btnRange.Text = "Range: " .. N.range
		N.btnPl.Text = N.players and "Players: ON" or "Players: OFF"
		K.paint(N.btnPl, N.players and C.sel or C.btn)
		if #N.order == 0 then
			local l = Instance.new("TextLabel")
			l.Size = UDim2.new(1, -6, 0, 76)
			l.BackgroundTransparency = 1
			l.TextWrapped = true
			l.Text = "Nothing yet. Hit an NPC or player (or press Capture nearest) and its animation, sound and movement are captured here as a script that works on any NPC or player in any game."
			l.TextColor3 = C.sub
			l.Font = Th.font
			l.TextSize = 15
			l.Parent = sf
			return
		end
		for i, id in ipairs(N.order) do
			local cap = N.caps[id]
			if cap then
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -6, 0, 78)
				row.BackgroundColor3 = i % 2 == 1 and C.row1 or C.row2
				row.BorderSizePixel = 0
				row.LayoutOrder = i
				row.Parent = sf
				local lbl = Instance.new("TextLabel")
				lbl.Position = UDim2.new(0, 8, 0, 2)
				lbl.Size = UDim2.new(1, -16, 0, 36)
				lbl.BackgroundTransparency = 1
				lbl.RichText = true
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.Font = Th.font
				lbl.TextSize = 15
				lbl.TextColor3 = C.text
				local stateText = cap.state == "ready" and "frames ready" or (cap.state == "failed" and ("failed: " .. tostring(cap.err):sub(1, 40)) or "capturing...")
				local fxN = 0
				pcall(function()
					local fl = K.fxFilter(fxWindows.liveFor(id), "fx")
					fxN = fl and #fl or 0
				end)
				lbl.Text = string.format('<b>%s</b>  (NPC: %s)\n<font color="%s">%s | %.2fs | hit x%d | sfx/vfx %d%s</font>',
					K.esc(cap.name), K.esc(cap.npc), K.hex(C.sub), stateText, cap.length or 0, cap.hits, fxN,
					cap.move and (" | moved " .. K.esc(cap.move)) or "")
				lbl.Parent = row
				local bar = X.mkBar(row, 40, 34)
				X.mkTool(bar, "Copy NPC code", 112, C.sel, function(b) X.npcCodeFor(id, b) end)
				X.mkTool(bar, "Download", 84, C.green, function(b) X.npcFileFor(id, b) end)
				X.mkTool(bar, "View", 52, C.btn, function(b)
					N.withCode(id, b, function(code)
						openViewer("NPC script - " .. cap.name, { { name = "Script", get = function(cb) cb(code) end } }, 1)
					end)
				end)
				X.mkTool(bar, "Preview", 66, C.green, function() X.pvOpen(id, { id = id, name = cap.name }) end)
				X.mkTool(bar, X.sv.map[id] and "Saved" or "Save", 60, C.btn, function()
					if not X.sv.map[id] then
						X.svToggle(id, cap.name)
						local r = X.sv.map[id]
						if r then
							r.npc = cap.npc
							r.folder = X.svFolderAdd("NPC")
							X.svAfter()
						end
					end
					N.render()
				end)
				X.mkTool(bar, "Remove", 66, C.danger, function()
					N.caps[id] = nil
					local at = table.find(N.order, id)
					if at then table.remove(N.order, at) end
					N.render()
				end)
			end
		end
	end

	do
		local Lg = (getgenv and getgenv() or _G).__RPP_Logger
		if Lg then Lg.openNpc = function() Lg.openTab("NPC") end end
	end

	if lp.Character then task.spawn(N.hookMe, lp.Character) end
	table.insert(Run.conns, lp.CharacterAdded:Connect(function(ch) task.spawn(N.hookMe, ch) end))
	table.insert(Run.conns, workspace.DescendantAdded:Connect(function(d)
		if N.on and d:IsA("Humanoid") then
			task.defer(function()
				local m = d.Parent
				if m and N.isNpc(m) then pcall(N.track, m, d) end
			end)
		end
	end))
	task.spawn(function()
		task.wait(2)
		pcall(N.scan)
		N.render()
	end)
end

-- ---------- auto-combine: animations that are the continuation of another one ----------
do
	local CB = { on = true, gap = 1, chain = nil, made = {}, count = 0, recent = {}, seen = setmetatable({}, { __mode = "k" }) }
	X.combo = CB
	if X.comboLoad then
		if type(X.comboLoad.on) == "boolean" then CB.on = X.comboLoad.on end
		if type(X.comboLoad.gap) == "number" then CB.gap = X.comboLoad.gap end
	end

	local function nm(id) return tostring(K.animName(id)) end

	CB.autoDup = true      -- auto-off the same sfx when it is in more than one part (kept in the longest part)
	CB.fxOverride = {}     -- manual choice per fx: true = forced OFF, false = forced ON, nil = automatic

	function CB.assetOf(e)
		for _, p in ipairs(e.props or {}) do
			if p[1] == "SoundId" or p[1] == "Texture" then
				local v = tostring(p[2])
				return v:match("%d+") or v
			end
		end
		return ""
	end
	function CB.fxKey(e)
		return string.format("%s|%s|%s|%s|%d", tostring(e.kind), tostring(e.class), tostring(e.name), CB.assetOf(e), math.floor((e.t or 0) * 20 + 0.5))
	end
	function CB.fxGroup(e)
		if e.kind == "sfx" then
			local a = CB.assetOf(e)
			return a ~= "" and ("sfx|" .. a) or nil
		elseif e.kind == "vfx" then
			return string.format("vfx|%s|%s|%s", tostring(e.class), tostring(e.name), CB.assetOf(e))
		end
		return nil
	end
	-- parts = { {id=, len=, list={events}, keys={optional}} ... }
	-- returns groups (same sfx/vfx in 2+ parts), autoOff[e] (sfx outside the longest part), groupOf[e]
	function CB.analyze(parts)
		local byGroup, order = {}, {}
		for i, P in ipairs(parts) do
			for j, e in ipairs(P.list) do
				local g = CB.fxGroup(e)
				if g then
					local G = byGroup[g]
					if not G then
						G = { kind = e.kind, name = tostring(e.name), asset = CB.assetOf(e), items = {}, partsSet = {}, nparts = 0 }
						byGroup[g] = G
						order[#order + 1] = g
					end
					G.items[#G.items + 1] = { part = i, e = e, key = P.keys and P.keys[j] or (tostring(P.id) .. "#" .. CB.fxKey(e)) }
					if not G.partsSet[i] then G.partsSet[i] = true G.nparts += 1 end
				end
			end
		end
		local groups, autoOff, groupOf = {}, {}, {}
		for _, g in ipairs(order) do
			local G = byGroup[g]
			if G.nparts >= 2 then
				local best
				for i = 1, #parts do
					if G.partsSet[i] and (not best or (parts[i].len or 0) > (parts[best].len or 0)) then best = i end
				end
				G.best = best
				for _, it in ipairs(G.items) do
					groupOf[it.e] = G
					if it.e.kind == "sfx" and it.part ~= best then autoOff[it.e] = true end
				end
				groups[#groups + 1] = G
			end
		end
		return groups, autoOff, groupOf
	end
	function CB.stateOff(e, key, autoOff)
		local o = CB.fxOverride[key]
		if o ~= nil then return o end
		return CB.autoDup and autoOff[e] == true or false
	end

	-- movement only counts while the animation itself runs: the next part starts when this one's length is over
	local function clampRoot(samples, len)
		local out2 = {}
		for _, s in ipairs(samples) do
			if s[1] <= len then
				out2[#out2 + 1] = s
			else
				local prev = out2[#out2]
				if prev and prev[1] < len then
					local f = (len - prev[1]) / math.max(s[1] - prev[1], 1e-6)
					out2[#out2 + 1] = { len, prev[2]:Lerp(s[2], f) }
				end
				break
			end
		end
		return out2
	end

	function CB.build(ids, cuts)
		local first = details[ids[1]]
		local rig = first.rig
		local order, meta = {}, {}
		for _, id in ipairs(ids) do
			local d = details[id]
			if not (d and d.joints and #d.joints > 0) then error("no frames for " .. nm(id)) end
			if d.rig ~= rig then error("different rig types (" .. tostring(rig) .. " / " .. tostring(d.rig) .. ")") end
			for _, j in ipairs(d.joints) do
				if not meta[j.name] then
					meta[j.name] = j
					order[#order + 1] = j.name
				end
			end
		end
		local merged = {}
		for _, n in ipairs(order) do merged[n] = {} end
		local off, lastT = 0, 0
		local root, cum, anyRoot = {}, CFrame.new(), false
		local fxAll = {}
		local partOf, partLen, keyOf = {}, {}, {}
		local anyCut = false
		for pi, id in ipairs(ids) do
			local d = details[id]
			local times = d.joints[1].frames
			local full = times[#times][1]
			-- a part that the game cut off keeps only what really played (frames, movement, sfx, vfx)
			local cut = cuts and tonumber(cuts[pi]) or nil
			local keep, synth = #times, nil
			if cut and cut > 0.05 and cut < full - 0.03 then
				keep = 0
				for i = 1, #times do
					if times[i][1] <= cut then keep = i else break end
				end
				if keep < 1 then keep = 1 end
				if keep < #times and times[keep][1] < cut - 0.001 then
					synth = { i = keep, f = (cut - times[keep][1]) / math.max(times[keep + 1][1] - times[keep][1], 1e-6) }
				end
				anyCut = true
			else
				cut = nil
			end
			local endLen = cut and (synth and cut or times[keep][1]) or full
			partLen[pi] = endLen
			local byName = {}
			for _, j in ipairs(d.joints) do byName[j.name] = j end
			for _, n in ipairs(order) do
				local j, dst = byName[n], merged[n]
				for i = 1, keep do
					dst[#dst + 1] = { times[i][1] + off, j and j.frames[i] and j.frames[i][2] or CFrame.new() }
				end
				if synth then
					local fa = j and j.frames[synth.i] and j.frames[synth.i][2]
					local fb = j and j.frames[synth.i + 1] and j.frames[synth.i + 1][2]
					dst[#dst + 1] = { endLen + off, (fa and fb) and fa:Lerp(fb, synth.f) or (fa or CFrame.new()) }
				end
			end
			lastT = endLen + off
			local rr = X.rootRec[X.rootKey(id)]
			local rs = rr and rr.samples and clampRoot(rr.samples, endLen) or nil
			if rs and #rs >= 2 then
				anyRoot = true
				for _, s2 in ipairs(rs) do root[#root + 1] = { s2[1] + off, cum * s2[2] } end
				cum = cum * rs[#rs][2]
			else
				root[#root + 1] = { off, cum }
			end
			local fx = fxWindows.liveFor(id)
			if fx then
				for _, e in ipairs(fx) do
					if not cut or (e.t or 0) <= endLen + 0.02 then
						local c = table.clone(e)
						c.t = (e.t or 0) + off
						partOf[c] = pi
						keyOf[c] = tostring(id) .. "#" .. CB.fxKey(e)
						fxAll[#fxAll + 1] = c
					end
				end
			end
			off = lastT + 0.001
		end

		-- duplicated sfx (same sound in 2+ parts): auto-off in the shorter parts if Auto-off is ON.
		-- your manual ON/OFF choices (CB.fxOverride) always win over the automatic one.
		do
			local parts = {}
			for i, id in ipairs(ids) do parts[i] = { id = id, len = partLen[i], list = {}, keys = {} } end
			for _, e in ipairs(fxAll) do
				local P = parts[partOf[e]]
				P.list[#P.list + 1] = e
				P.keys[#P.keys + 1] = keyOf[e]
			end
			local _, autoOff = CB.analyze(parts)
			local removed, manual = 0, 0
			for _, P in ipairs(parts) do
				for j, e in ipairs(P.list) do
					local k = P.keys[j]
					if CB.stateOff(e, k, autoOff) then
						e.off = true
						if CB.fxOverride[k] == nil then removed += 1 else manual += 1 end
					end
				end
			end
			if removed > 0 then
				out(string.format("Combine: auto-off turned off %d duplicated sound(s) in the shorter animation(s) (they show as OFF, you can turn them ON)", removed))
			end
			if manual > 0 then
				out(string.format("Combine: %d fx turned off by you", manual))
			end
		end

		local names = {}
		for _, id in ipairs(ids) do names[#names + 1] = nm(id) end
		local name = table.concat(names, " + "):sub(1, 60)
		local digits = {}
		for _, id in ipairs(ids) do digits[#digits + 1] = tostring(id):match("%d+") or "x" end
		local cid = "combo:" .. table.concat(digits, "+")
		if anyCut then
			local ck = {}
			for i = 1, #ids do ck[i] = cuts and cuts[i] and tostring(math.floor(cuts[i] * 100 + 0.5)) or "f" end
			cid = cid .. ".c" .. table.concat(ck, "_")
			name = (name .. " (cut-off)"):sub(1, 70)
		end

		local joints = {}
		for _, n in ipairs(order) do
			joints[#joints + 1] = { name = n, part0 = meta[n].part0, part1 = meta[n].part1, frames = merged[n] }
		end
		details[cid] = {
			rig = rig, length = lastT, looped = false, joints = joints, allMotors = {},
			priorityValue = first.priorityValue, cache = {}, rawFrames = #joints[1].frames,
			source = "auto-combined", fromSaved = true,
		}
		animLabel[cid] = name
		animInfo[cid] = { priority = "Action", looped = false, speed = 1 }
		X.lens[cid] = lastT
		X.aeData[cid] = nil
		pcall(function() rbxmxCache[cid] = nil end)
		X.fxEdit[cid] = #fxAll > 0 and fxAll or nil
		if anyRoot then
			local maxH, maxUp = 0, 0
			local samples = {}
			for _, s in ipairs(root) do
				samples[#samples + 1] = s
				local p = s[2].Position
				maxH = math.max(maxH, Vector3.new(p.X, 0, p.Z).Magnitude)
				maxUp = math.max(maxUp, p.Y)
			end
			X.rootRec[X.rootKey(cid)] = { samples = samples, maxH = maxH, maxHoriz = maxH, maxUp = maxUp }
		end
		pcall(refreshExtra, cid)
		return cid, name, #ids, lastT
	end

	CB.list, CB.meta = {}, {}
	function CB.register(cid, name, n, len, ids)
		if not CB.meta[cid] then table.insert(CB.list, 1, cid) end
		CB.meta[cid] = { name = name, n = n, len = len, t = os.time(), ids = table.clone(ids) }
		if X.cmbRender then pcall(X.cmbRender) end
	end

	function CB.make(ids, force, onDone, cuts)
		local sig = table.concat(ids, "|")
		if cuts then
			local ck = {}
			for i = 1, #ids do ck[i] = cuts[i] and tostring(math.floor(cuts[i] * 10 + 0.5)) or "f" end
			sig = sig .. "#" .. table.concat(ck, ",")
		end
		if not force and (CB.made[sig] or CB.count >= 200) then return end
		CB.made[sig] = true
		task.spawn(function()
			for _, id in ipairs(ids) do
				if not details[id] then
					local done, good = false, false
					requestDetail(id, function(ok)
						good = ok
						done = true
					end)
					local t0 = os.clock()
					while not done and os.clock() - t0 < 25 do task.wait(0.1) end
					if not good then
						out("Auto-combine: could not capture " .. nm(id) .. ", skipped this chain")
						return
					end
				end
			end
			local ok, cid, name, n, len = pcall(CB.build, ids, cuts)
			if not ok then
				out("Auto-combine failed: " .. tostring(cid))
				return
			end
			CB.count += 1
			CB.srcIds = CB.srcIds or {}
			CB.srcIds[cid] = table.clone(ids)
			CB.register(cid, name, n, len, ids)
			out(string.format("Combined %d animations into \"%s\" (%.2fs). It is in the Combos tab.", n, name, len))
			if onDone then onDone(cid, name) end
		end)
	end

	-- chain finished: keep only the links that were really cut off or really followed one another
	local function finishChain(ch)
		local ids, cuts = {}, {}
		local any = false
		for i, rec in ipairs(ch.recs) do
			local nxt = ch.recs[i + 1]
			ids[#ids + 1] = rec.id
			cuts[#ids] = rec.cut
			if rec.cut then any = true end
			-- the next one started while this one was still running, but this one was NOT cut: it is an overlay, not a combo
			if nxt and nxt.overlapped and not rec.cut and nxt.t - rec.t < (rec.dur or 0) - 0.25 then
				ids[#ids], cuts[#ids] = nil, nil
				if #ids >= 2 then CB.make(ids, false, nil, any and cuts or nil) end
				ids, cuts, any = {}, {}, false
			end
		end
		if #ids >= 2 then CB.make(ids, false, nil, any and cuts or nil) end
	end

	local function onTrack(track)
		if not Run.alive or CB.seen[track] then return end
		CB.seen[track] = true
		if ownTracks[track] or track.Looped or track.Priority == Enum.AnimationPriority.Core then return end
		local anim = track.Animation
		local id = anim and anim.AnimationId or ""
		if id == "" or excluded[id] or blocked[id] then return end
		local now = os.clock()
		local spd = math.max(track.Speed, 0.05)
		local dur = math.max(track.Length, 0.1) / spd
		local rec = { id = id, t = now, endT = now + dur, dur = dur, playing = true }
		CB.recent[#CB.recent + 1] = rec
		while #CB.recent > 12 do table.remove(CB.recent, 1) end
		pcall(function()
			track.Stopped:Connect(function()
				rec.playing = false
				rec.endT = os.clock()
				-- stopped before its own length was over = the game cut it off
				local played = (rec.endT - rec.t) * math.max(track.Speed, 0.05)
				local len = track.Length
				if len > 0 and played < len - 0.08 then rec.cut = math.max(played, 0.05) end
			end)
		end)
		if not CB.on then return end
		local ch = CB.chain
		local last = ch and ch.last
		local d = nil
		if last then d = last.playing and 0 or (now - last.endT) end
		if ch and d <= CB.gap and last.id ~= id and #ch.recs < 12 then
			rec.overlapped = last.playing or nil
			ch.recs[#ch.recs + 1] = rec
			ch.last = rec
			ch.stamp += 1
			if #ch.recs == 2 then out("Auto-combine: chaining " .. nm(ch.recs[1].id) .. " + " .. nm(id) .. " ...") end
		else
			if ch and #ch.recs >= 2 then
				CB.chain = nil
				finishChain(ch)
			end
			ch = { recs = { rec }, last = rec, stamp = 1 }
			CB.chain = ch
		end
		local stamp = ch.stamp
		-- wait until the last animation is over (or was cut) plus the gap, then close the chain
		task.spawn(function()
			while Run.alive and CB.chain == ch and ch.stamp == stamp do
				local l = ch.last
				if not l.playing and os.clock() - l.endT > CB.gap + 0.2 then break end
				if l.playing and os.clock() - l.t > l.dur + CB.gap + 3 then break end
				task.wait(0.1)
			end
			if CB.chain == ch and ch.stamp == stamp then
				CB.chain = nil
				finishChain(ch)
			end
		end)
	end

	function CB.manual(btn)
		local ids, lastId, cuts = {}, nil, {}
		local now = os.clock()
		for _, r in ipairs(CB.recent) do
			if now - r.t <= 15 and r.id ~= lastId and not excluded[r.id] and not blocked[r.id] then
				ids[#ids + 1] = r.id
				cuts[#ids] = r.cut
				lastId = r.id
			end
		end
		while #ids > 6 do table.remove(ids, 1) table.remove(cuts, 1) end
		if #ids < 2 then
			out("Auto-combine: play at least 2 different animations first (it remembers the last 15 seconds, excluded ones are skipped)")
			if btn and btn.Parent then K.flash(btn, "Need 2") end
			return
		end
		CB.make(ids, true, nil, cuts)
		if btn and btn.Parent then K.flash(btn, "Combining") end
	end

	local function hook(ch)
		local hum = ch:WaitForChild("Humanoid", 10)
		if not hum then return end
		pcall(function() hum.AnimationPlayed:Connect(onTrack) end)
		local function hookAnimator(a)
			if a:IsA("Animator") then
				pcall(function() a.AnimationPlayed:Connect(onTrack) end)
			end
		end
		for _, x in ipairs(hum:GetChildren()) do hookAnimator(x) end
		hum.ChildAdded:Connect(hookAnimator)
	end
	if lp.Character then task.spawn(hook, lp.Character) end
	table.insert(Run.conns, lp.CharacterAdded:Connect(function(ch) task.spawn(hook, ch) end))
end

-- ---------- Combos tab: combined animations live here (not in Saved unless you press Save) ----------
do
	local CB = X.combo
	local function nmc(cid) return tostring(K.animName(cid)) end

	function X.cmbRender()
		local sf = lists.Combos
		local page = X.cmbPage
		if not (sf and sf.Parent and page) then return end
		-- toolbar
		if not (X.cmbBar and X.cmbBar.Parent) then X.cmbBar = X.mkBar(page, 2, 30) end
		local bar = X.cmbBar
		for _, c in ipairs(bar:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		X.mkTool(bar, CB.on and "Auto-combine: ON" or "Auto-combine: OFF", 140, CB.on and C.sel or C.btn, function()
			CB.on = not CB.on
			X.cmbRender()
		end)
		X.mkTool(bar, "Combine recent", 122, C.green, function(b) CB.manual(b) end)
		X.mkTool(bar, "Gap " .. CB.gap .. "s", 76, C.btn, function()
			local steps = { 0.25, 0.5, 1, 2 }
			local nxt = steps[1]
			for i, v in ipairs(steps) do
				if v == CB.gap then
					nxt = steps[i % #steps + 1]
					break
				end
			end
			CB.gap = nxt
			X.cmbRender()
		end)
		X.mkTool(bar, "Clear all", 80, C.danger, function()
			CB.list, CB.meta = {}, {}
			X.cmbRender()
		end)
		-- tab title + info
		local tb = tabButtons.Combos
		if tb then tb.Text = #CB.list > 0 and string.format("Combos (%d)", #CB.list) or "Combos" end
		if X.cmbInfo then
			X.cmbInfo.Text = "Combined animations (cut-off parts trimmed, with their SFX / VFX). They are not saved: press Save on one to keep it in the Saved tab."
		end
		-- rows
		for _, c in ipairs(sf:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		if #CB.list == 0 then
			local l = Instance.new("TextLabel")
			l.Size = UDim2.new(1, -6, 0, 60)
			l.BackgroundTransparency = 1
			l.TextWrapped = true
			l.Text = "Nothing yet. Auto-combine joins moves that follow each other or get cut off by the next one. You can also play a few moves and press Combine recent."
			l.TextColor3 = C.sub
			l.Font = Th.font
			l.TextSize = 14
			l.Parent = sf
			return
		end
		for i, cid in ipairs(CB.list) do
			local m = CB.meta[cid]
			if m and details[cid] then
				local v, sn = 0, 0
				for _, e in ipairs(X.fxEdit[cid] or {}) do
					if e.kind == "vfx" then v += 1 elseif e.kind == "sfx" then sn += 1 end
				end
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -6, 0, 78)
				row.BackgroundColor3 = i % 2 == 1 and C.row1 or C.row2
				row.BorderSizePixel = 0
				row.LayoutOrder = i
				row.Parent = sf
				local lbl = Instance.new("TextLabel")
				lbl.Position = UDim2.new(0, 8, 0, 2)
				lbl.Size = UDim2.new(1, -16, 0, 36)
				lbl.BackgroundTransparency = 1
				lbl.RichText = true
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.Font = Th.font
				lbl.TextSize = 15
				lbl.TextColor3 = C.text
				lbl.Text = string.format('<b>%s</b>\n<font color="%s">%d parts | %.2fs | %d vfx, %d sfx events%s</font>',
					K.esc(nmc(cid)), K.hex(C.sub), m.n or 0, m.len or 0, v, sn, X.sv.map[cid] and " | saved" or "")
				lbl.Parent = row
				local tools = X.mkBar(row, 40, 34)
				X.mkTool(tools, "View code", 82, C.sel, function() X.openAnimViewer(cid) end)
				X.mkTool(tools, "Combo tools", 100, C.sel, function() X.cmbResult(cid) end)
				X.mkTool(tools, "Copy", 52, C.sel, function(b)
					local ok, code = pcall(X.cmbCode, cid)
					if ok and code then
						toClip(Clip.stamp(code), "the combined script")
						K.flash(b, "Copied!")
					else
						K.flash(b, "Error")
					end
				end)
				X.mkTool(tools, "Preview", 70, C.green, function() X.pvOpen(cid, { id = cid, name = nmc(cid) }) end)
				X.mkTool(tools, "Play parts", 86, C.green, function()
					if m.ids then CB.playSeq(table.clone(m.ids)) end
				end)
				X.mkTool(tools, "Save", 54, C.btn, function(b)
					X.edsSave(cid, b)
					if X.svReady and X.svRender then pcall(X.svRender) end
					X.cmbRender()
				end)
				X.mkTool(tools, "Remove", 66, C.danger, function()
					local at = table.find(CB.list, cid)
					if at then table.remove(CB.list, at) end
					CB.meta[cid] = nil
					X.cmbRender()
				end)
			end
		end
	end
	pcall(X.cmbRender)
end

-- ---------- Cutscene tab: records the camera RIG, replays it by moving YOUR camera with CFrame ----------
-- Flow: the game takes your camera (or you press Record) -> the recorder finds the rig the camera is attached to
-- (a part that keeps the same offset to the camera) -> every frame it stores camera CFrame + FOV + rig pose ->
-- Play puts your camera on Scriptable and sets camera.CFrame each frame, optionally with a clone of the rig.
;(function()
	local CT = { list = {}, n = 0, opt = {}, BR = "InstanceX_CutRec", BP = "InstanceX_CutPlay" }
	X.cut = CT
	local o = CT.opt
	local L0 = type(X.cutLoad) == "table" and X.cutLoad or {}
	o.auto = L0.auto ~= false
	o.rig = L0.rig ~= false
	o.fps = L0.fps == 30 and 30 or 60
	o.space = L0.space == "me" and "me" or "world"
	o.speed = tonumber(L0.speed) or 1
	o.showRig = L0.showRig ~= false
	o.loop = L0.loop == true
	o.maxLen = 120
	o.zoom = tonumber(L0.zoom) or 1
	CT.SPEEDS = { 0.25, 0.5, 1, 1.5, 2 }
	if not table.find(CT.SPEEDS, o.speed) then o.speed = 1 end
	CT.PAT = { "camera", "cutscene", "cinematic", "camrig", "%f[%a]cam%f[%A]", "%f[%a]cam%d", "dolly", "crane" }

	function CT.saveOpts()
		return { auto = o.auto, rig = o.rig, fps = o.fps, space = o.space, speed = o.speed, showRig = o.showRig, loop = o.loop, zoom = o.zoom }
	end

	-- ===== small helpers =====
	function CT.fmt(t)
		t = math.max(t or 0, 0)
		return string.format("%d:%04.1f", math.floor(t / 60), t % 60)
	end

	function CT.nameHit(s)
		s = tostring(s):lower()
		for _, p in ipairs(CT.PAT) do
			if s:find(p) then return true end
		end
		return false
	end

	function CT.num(v, d)
		local s = string.format("%." .. d .. "f", v)
		if s:find(".", 1, true) then
			s = s:gsub("0+$", ""):gsub("%.$", "")
		end
		if s == "-0" or s == "" then s = "0" end
		return s
	end

	function CT.cfStr(cf)
		local c = { cf:GetComponents() }
		for k = 1, 12 do c[k] = CT.num(c[k], k <= 3 and 3 or 5) end
		return "CFrame.new(" .. table.concat(c, ", ") .. ")"
	end

	function CT.modelOf(p)
		local m = p:FindFirstAncestorOfClass("Model")
		if not m then return nil end
		local ok, n = pcall(function() return #m:GetDescendants() end)
		if ok and n <= 400 then return m end
		return nil
	end

	function CT.idxPath(root, p)
		local t, cur = {}, p
		while cur and cur ~= root do
			local par = cur.Parent
			if not par then return nil end
			local i = table.find(par:GetChildren(), cur)
			if not i then return nil end
			table.insert(t, 1, i)
			cur = par
		end
		return t
	end

	function CT.followPath(root, t)
		local cur = root
		for _, i in ipairs(t) do
			if not cur then return nil end
			cur = cur:GetChildren()[i]
		end
		return cur
	end

	function CT.snapshot(root)
		local n = 0
		pcall(function() n = #root:GetDescendants() end)
		if n > 400 then return nil end
		local arch = root.Archivable
		pcall(function() root.Archivable = true end)
		local ok, c = pcall(function() return root:Clone() end)
		pcall(function() root.Archivable = arch end)
		if not ok or not c then return nil end
		local function fix(d)
			if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Humanoid") then
				pcall(function() d:Destroy() end)
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		for _, d in ipairs(c:GetDescendants()) do pcall(fix, d) end
		pcall(fix, c)
		return c
	end

	-- ===== rig detection =====
	-- candidates: the camera subject, parts next to the camera, parts named like a camera.
	-- the winner is the candidate whose offset to the camera stays the same while it moves = the camera rig.
	function CT.gather(r, cam)
		local seen, n = {}, 0
		local ch = lp.Character
		local function add(p, why)
			if n >= 60 or not p or seen[p] or not p:IsA("BasePart") then return end
			if ch and p:IsDescendantOf(ch) then return end
			if p:IsDescendantOf(cam) or p:GetAttribute("_Replay") or p:GetAttribute("_LoggerClone") then return end
			seen[p] = true
			n += 1
			r.cands[#r.cands + 1] = {
				part = p, why = why, err = 0, moved = 0, p0 = p.Position,
				nm = CT.nameHit(p.Name) or (p.Parent ~= nil and CT.nameHit(p.Parent.Name)),
			}
		end
		local sj = cam.CameraSubject
		if typeof(sj) == "Instance" then
			if sj:IsA("BasePart") then
				add(sj, "subject")
			elseif sj:IsA("Humanoid") and sj.Parent then
				local m = sj.Parent
				add(m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head") or (m:IsA("Model") and m.PrimaryPart), "subject")
			end
		end
		pcall(function()
			for _, p in ipairs(workspace:GetPartBoundsInRadius(cam.CFrame.Position, 10)) do add(p, "near") end
		end)
		local cnt = 0
		for _, d in ipairs(workspace:GetDescendants()) do
			cnt += 1
			if cnt % 4000 == 0 then
				task.wait()
				if CT.rec ~= r or r.rigDone then return end
			end
			if d:IsA("BasePart") then
				if CT.nameHit(d.Name) then add(d, "name") end
			elseif d:IsA("Model") and CT.nameHit(d.Name) then
				add(d.PrimaryPart or d:FindFirstChildWhichIsA("BasePart"), "name")
			end
		end
		r.gathered = true
	end

	function CT.detect(r, cam, now, f)
		r.dframes += 1
		local cf = cam.CFrame
		for _, c in ipairs(r.cands) do
			local p = c.part
			if p.Parent then
				local off = p.CFrame:ToObjectSpace(cf)
				if not c.o0 then c.o0 = off end
				local e = (off.Position - c.o0.Position).Magnitude + (1 - math.clamp(off.LookVector:Dot(c.o0.LookVector), -1, 1)) * 6
				if e > c.err then c.err = e end
				local mv = (p.Position - c.p0).Magnitude
				if mv > c.moved then c.moved = mv end
			else
				c.dead = true
			end
		end
		r.camMoved = math.max(r.camMoved, (cf.Position - r.cam0.Position).Magnitude)
		if not ((r.gathered and r.dframes >= 14) or now - r.t0 > 1.5) then return end
		local best, bs = nil, -1e9
		for _, c in ipairs(r.cands) do
			if not c.dead and c.o0 and c.err < 0.2 and ((r.camMoved > 0.2 and c.moved > 0.2) or c.nm or c.why == "subject") then
				local sc = 0
				if c.moved > 0.2 and r.camMoved > 0.2 then sc += 10 + math.min(c.moved, 30) * 0.2 end
				if c.why == "subject" then sc += 4 end
				if c.nm then sc += 3 end
				sc -= c.err * 5
				if sc > bs then best, bs = c, sc end
			end
		end
		CT.setRig(r, best, f)
		r.cands = nil
	end

	function CT.setRig(r, c, f)
		r.rigDone = true
		if not c then return end
		local p = c.part
		local m = CT.modelOf(p)
		local rg = { part = p, model = m, off = c.o0, why = c.why, anims = {}, name = (m and m ~= p and (m.Name .. "/") or "") .. p.Name }
		pcall(function() rg.path = p:GetFullName() end)
		pcall(function() rg.class = p.ClassName end)
		r.rig = rg
		if o.rig then
			local root, list = p, { p }
			if m then
				list = {}
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") then list[#list + 1] = d end
				end
				if #list > 40 or #list == 0 then list = { p } else root = m end
			end
			rg.parts, rg.rel, rg.paths = list, {}, {}
			local pcf = p.CFrame
			for j, q in ipairs(list) do
				rg.rel[j] = pcf:ToObjectSpace(q.CFrame)
				rg.paths[j] = CT.idxPath(root, q) or false
			end
			rg.tmpl = CT.snapshot(root)
			CT.hookAnims(r)
			-- frames before the rig was found: rebuild the rig pose from the camera and its fixed offset
			local inv = rg.off:Inverse()
			for _, fr in ipairs(r.frames) do
				if fr ~= f then
					fr.rig = fr.cf * inv
					local pose = {}
					for j = 1, #list do pose[j] = fr.rig * rg.rel[j] end
					fr.pose = pose
				end
			end
			CT.pose(r, f)
		end
	end

	function CT.pose(r, f)
		local rg = r.rig
		if not (rg and rg.part) then return end
		local p = rg.part
		if p.Parent then
			f.rig = p.CFrame
		else
			f.rig = rg.lastRig or (f.cf * rg.off:Inverse())
		end
		rg.lastRig = f.rig
		local ps = rg.parts
		if ps then
			local pose = table.create(#ps)
			for j = 1, #ps do
				local q = ps[j]
				pose[j] = q.Parent and q.CFrame or (rg.lastPose and rg.lastPose[j]) or f.rig
			end
			f.pose = pose
			rg.lastPose = pose
		end
	end

	function CT.hookAnims(r)
		local rg = r.rig
		local root = rg.model
		if not root then return end
		rg.conns = {}
		local function logTr(tr, pre)
			if CT.rec ~= r then return end
			local id, tp, sp, lo, len, nm = "", 0, 1, false, 0, ""
			pcall(function()
				id = tr.Animation and tr.Animation.AnimationId or ""
				tp, sp, lo, len, nm = tr.TimePosition, tr.Speed, tr.Looped, tr.Length, tostring(tr.Name)
			end)
			local t = os.clock() - r.t0
			if pre then t = math.max(t - tp / math.max(math.abs(sp), 0.05), 0) end
			rg.anims[#rg.anims + 1] = { t = t, id = id, name = nm, speed = sp, looped = lo, len = len }
		end
		local function hook(a)
			pcall(function()
				for _, tr in ipairs(a:GetPlayingAnimationTracks()) do logTr(tr, true) end
				table.insert(rg.conns, a.AnimationPlayed:Connect(function(tr) logTr(tr, false) end))
			end)
		end
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("Animator") then hook(d) end
		end
	end

	-- ===== recording =====
	function CT.start(auto)
		if CT.rec then return end
		if CT.play then CT.stopPlay() end
		local cam = workspace.CurrentCamera
		if not cam then return end
		local ch = lp.Character
		local root = ch and ch:FindFirstChild("HumanoidRootPart")
		local r = {
			auto = auto, t0 = os.clock(), last = -1, frames = {}, cands = {}, dframes = 0, camMoved = 0,
			cam0 = cam.CFrame, fov0 = cam.FieldOfView, root0 = root and root.CFrame or nil, wall = os.time(),
		}
		CT.rec = r
		if o.rig then
			task.spawn(CT.gather, r, cam)
		else
			r.rigDone, r.gathered = true, true
		end
		CT.render()
	end

	function CT.stop(manual)
		local r = CT.rec
		if not r then return end
		CT.rec = nil
		local rg = r.rig
		if rg and rg.conns then
			for _, c in ipairs(rg.conns) do pcall(function() c:Disconnect() end) end
			rg.conns = nil
		end
		-- auto sessions end when the camera is given back: drop the idle tail
		if r.auto and r.idle then
			local cutT = r.idle - r.t0
			while #r.frames > 2 and r.frames[#r.frames].t > cutT do table.remove(r.frames) end
		end
		local fr = r.frames
		local n = #fr
		local dur = n > 0 and fr[n].t or 0
		local dist = 0
		for i = 2, n do dist += (fr[i].cf.Position - fr[i - 1].cf.Position).Magnitude end
		local fovD = 0
		for i = 1, n do fovD = math.max(fovD, math.abs(fr[i].fov - r.fov0)) end
		local keep = n >= 3 and dur >= 0.25
		if keep and r.auto then keep = dist > 1.5 or fovD > 3 or rg ~= nil end
		if rg then
			rg.part, rg.model, rg.parts, rg.lastPose, rg.lastRig = nil, nil, nil, nil, nil
		end
		if not keep then
			if rg and rg.tmpl then pcall(function() rg.tmpl:Destroy() end) end
			if manual then out("Cutscene: nothing saved (too short or the camera did not move).") end
			return CT.render()
		end
		CT.n += 1
		local s = {
			id = CT.n, name = "Cutscene " .. CT.n, auto = r.auto, frames = fr, dur = dur, dist = dist,
			rig = rg, root0 = r.root0, wall = r.wall, fov0 = r.fov0,
		}
		table.insert(CT.list, 1, s)
		while #CT.list > 30 do CT.drop(CT.list[#CT.list]) end
		out(string.format("Cutscene recorded: %s, %s, %d frames%s", s.name, CT.fmt(dur), n, rg and (", rig " .. rg.name) or ", no rig found"))
		CT.render()
	end

	function CT.drop(s)
		local at = table.find(CT.list, s)
		if at then table.remove(CT.list, at) end
		if s.rig and s.rig.tmpl then pcall(function() s.rig.tmpl:Destroy() end) end
	end

	function CT.step()
		if not Run.alive then return end
		local cam = workspace.CurrentCamera
		if not cam or workspace:GetAttribute("_ReplayCam") then return end
		local now = os.clock()
		local r = CT.rec
		local active = false
		if o.auto or (r and r.auto) then active = X.camActive(cam) end
		if not r then
			if not (o.auto and active) then
				CT.pend, CT.block = nil, false
				return
			end
			if CT.block then return end
			CT.pend = CT.pend or now
			if now - CT.pend < 0.12 then return end
			CT.pend = nil
			CT.start(true)
			r = CT.rec
			if not r then return end
		end
		if r.auto then
			if active then
				r.idle = nil
			else
				r.idle = r.idle or now
				if now - r.idle >= 0.5 then return CT.stop(false) end
			end
		end
		local t = now - r.t0
		if t > o.maxLen then
			if r.auto then CT.block = true end
			return CT.stop(false)
		end
		if t - r.last < 1 / o.fps - 0.003 then return end
		r.last = t
		local f = { t = t, cf = cam.CFrame, fov = cam.FieldOfView }
		r.frames[#r.frames + 1] = f
		if not r.rigDone then
			CT.detect(r, cam, now, f)
		elseif r.rig then
			CT.pose(r, f)
		end
		if now - (CT.uiT or 0) > 0.15 then
			CT.uiT = now
			CT.live()
		end
	end

	-- ===== playback: camera.CFrame is set every frame =====
	function CT.spawnRig(s, base)
		local rg = s.rig
		if not (o.showRig and rg and rg.tmpl and rg.paths) then return nil end
		local ok, c = pcall(function() return rg.tmpl:Clone() end)
		if not ok or not c then return nil end
		local map = {}
		for j, path in ipairs(rg.paths) do
			if type(path) == "table" then
				local p = CT.followPath(c, path)
				if p and p:IsA("BasePart") then map[j] = p end
			end
		end
		c:SetAttribute("_Replay", true)
		c:SetAttribute("_LoggerClone", true)
		for _, d in ipairs(c:GetDescendants()) do
			pcall(function()
				d:SetAttribute("_Replay", true)
				d:SetAttribute("_LoggerClone", true)
			end)
		end
		local f1 = s.frames[1]
		if f1 and f1.pose then
			for j, p in pairs(map) do
				if f1.pose[j] then p.CFrame = base * f1.pose[j] end
			end
		end
		c.Parent = workspace
		return { model = c, map = map }
	end

	function CT.playSession(s)
		if CT.rec then CT.stop(true) end
		CT.stopPlay()
		local cam = workspace.CurrentCamera
		if not cam or #s.frames < 2 then return end
		local base = CFrame.identity
		if (o.space == "me" or s.meCode) and s.root0 then
			local ch = lp.Character
			local root = ch and ch:FindFirstChild("HumanoidRootPart")
			if root then base = root.CFrame * s.root0:Inverse() end
		end
		local P = { s = s, base = base, t0 = os.clock(), i = 1, oldType = cam.CameraType, oldFov = cam.FieldOfView }
		CT.play = P
		pcall(function() workspace:SetAttribute("_ReplayCam", true) end)
		P.rig = CT.spawnRig(s, base)
		pcall(function() RunService:UnbindFromRenderStep(CT.BP) end)
		RunService:BindToRenderStep(CT.BP, Enum.RenderPriority.Last.Value, CT.playStep)
		P.late = RunService.RenderStepped:Connect(function()
			local c = workspace.CurrentCamera
			if c and P.cf then
				c.CFrame = P.cf
				c.FieldOfView = math.clamp(P.fov / o.zoom, 1, 120)
			end
		end)
		P.wheel = game:GetService("UserInputService").InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseWheel then
				o.zoom = math.clamp(o.zoom * (1.12 ^ input.Position.Z), 0.25, 8)
			end
		end)
		if s.meCode and loadstring then
			local fn = loadstring(s.meCode)
			if fn then task.spawn(fn) end
		end
		CT.render()
	end

	function CT.playStep()
		local P = CT.play
		if not P then return end
		local cam = workspace.CurrentCamera
		if not (Run.alive and cam) then return CT.stopPlay() end
		local s, fr = P.s, P.s.frames
		local t = (os.clock() - P.t0) * o.speed
		if t >= s.dur then
			if o.loop then
				P.t0, P.i, t = os.clock(), 1, 0
			else
				return CT.stopPlay()
			end
		end
		local n = #fr
		while P.i < n - 1 and fr[P.i + 1].t <= t do P.i += 1 end
		local a, b = fr[P.i], fr[P.i + 1]
		local k = math.clamp((t - a.t) / math.max(b.t - a.t, 1e-4), 0, 1)
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = P.base * a.cf:Lerp(b.cf, k)
		P.cf, P.fov = cam.CFrame, a.fov + (b.fov - a.fov) * k
		cam.FieldOfView = math.clamp(P.fov / o.zoom, 1, 120)
		local rig = P.rig
		if rig and a.pose then
			for j, part in pairs(rig.map) do
				local pa = a.pose[j]
				if pa then
					local pb = b.pose and b.pose[j]
					part.CFrame = P.base * (pb and pa:Lerp(pb, k) or pa)
				end
			end
		end
		local now = os.clock()
		if now - (CT.uiT or 0) > 0.1 then
			CT.uiT = now
			CT.live()
		end
	end

	function CT.stopPlay()
		local P = CT.play
		if not P then return end
		CT.play = nil
		if P.late then P.late:Disconnect() end
		if P.wheel then P.wheel:Disconnect() end
		if P.s.meCode and _G.StopRecreatedAnim then pcall(_G.StopRecreatedAnim) end
		pcall(function() RunService:UnbindFromRenderStep(CT.BP) end)
		pcall(function() workspace:SetAttribute("_ReplayCam", nil) end)
		local cam = workspace.CurrentCamera
		if cam then
			pcall(function()
				cam.CameraType = P.oldType
				cam.FieldOfView = P.oldFov
			end)
		end
		if P.rig and P.rig.model then pcall(function() P.rig.model:Destroy() end) end
		CT.render()
	end

	-- ===== export =====
	function CT.pick(frames, step)
		if step <= 0 then return frames end
		local out2, last = {}, -1
		for i, f in ipairs(frames) do
			if i == 1 or i == #frames or f.t - last >= step - 0.001 then
				last = f.t
				out2[#out2 + 1] = f
			end
		end
		return out2
	end

	CT.PLAYER = [==[
local BIND = "CutscenePlay"
if getgenv and getgenv().__CutsceneStop then pcall(getgenv().__CutsceneStop) end

local frames = {}
for i, r in ipairs(DATA) do
	frames[i] = { t = r[1], cf = CFrame.new(r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10], r[11], r[12], r[13]), fov = r[14] }
end

local base = CFrame.identity
if SPACE == "me" then
	local ch = Players.LocalPlayer.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if root then base = root.CFrame * ROOT0:Inverse() end
end

local oldType, oldFov = cam.CameraType, cam.FieldOfView
local dur = frames[#frames].t
local t0, i, done = os.clock(), 1, false
local wheel = game:GetService("UserInputService").InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		ZOOM = math.clamp(ZOOM * (1.12 ^ input.Position.Z), 0.25, 8)
	end
end)

local function stop()
	if done then return end
	done = true
	if wheel then wheel:Disconnect() end
	pcall(function() RunService:UnbindFromRenderStep(BIND) end)
	cam.CameraType = oldType
	cam.FieldOfView = oldFov
end
if getgenv then getgenv().__CutsceneStop = stop end

RunService:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value, function()
	local t = (os.clock() - t0) * SPEED
	if t >= dur then return stop() end
	while i < #frames - 1 and frames[i + 1].t <= t do i += 1 end
	local a, b = frames[i], frames[i + 1]
	local k = math.clamp((t - a.t) / math.max(b.t - a.t, 1e-4), 0, 1)
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = base * a.cf:Lerp(b.cf, k)
	cam.FieldOfView = math.clamp((a.fov + (b.fov - a.fov) * k) / ZOOM, 1, 120)
end)
]==]

	function CT.script(s)
		local L = {}
		local function add(x) L[#L + 1] = x end
		local rg = s.rig
		local frames = CT.pick(s.frames, s.dur > 20 and 1 / 30 or 0)
		add("-- Cutscene camera: " .. s.name)
		add(string.format("-- %s, %d frames. The camera is moved with CFrame every frame (Scriptable), then given back.", CT.fmt(s.dur), #frames))
		if rg then
			add("-- Camera rig: " .. tostring(rg.path or rg.name) .. " (" .. tostring(rg.class or "BasePart") .. ")")
			for i, a in ipairs(rg.anims) do
				if i > 12 then
					add(string.format("--   ... %d more rig animations", #rg.anims - 12))
					break
				end
				add(string.format("--   rig animation @%.2fs  %s  %s", a.t, a.id, a.name))
			end
		else
			add("-- Camera rig: none found (camera path only)")
		end
		add("local RunService = game:GetService(\"RunService\")")
		add("local Players = game:GetService(\"Players\")")
		add("local cam = workspace.CurrentCamera")
		add("")
		add(string.format("local SPACE = %q -- \"world\" = exact map position, \"me\" = relative to where you stand when it starts", o.space))
		add("local SPEED = " .. tostring(o.speed))
		add("local ZOOM = " .. CT.num(o.zoom, 3) .. " -- above 1 = zoom in, below 1 = zoom out (mouse wheel works while it plays)")
		add("local ROOT0 = " .. (s.root0 and CT.cfStr(s.root0) or "CFrame.new()"))
		add("-- { time, x, y, z, r00..r22 (CFrame), fov }")
		add("local DATA = {")
		for _, f in ipairs(frames) do
			local c = { f.cf:GetComponents() }
			local row = { CT.num(f.t, 3) }
			for k = 1, 12 do row[#row + 1] = CT.num(c[k], k <= 3 and 3 or 5) end
			row[#row + 1] = CT.num(f.fov, 2)
			add("\t{" .. table.concat(row, ",") .. "},")
		end
		add("}")
		add("")
		add(CT.PLAYER)
		return table.concat(L, "\n")
	end

	-- camera script, plus my character when both were recorded together
	function CT.full(s)
		if not s.meCode then return CT.script(s) end
		local cam = CT.script(s):gsub('local SPACE = "world"', 'local SPACE = "me"', 1)
		return "-- ================= MY CHARACTER =================\ntask.spawn(function()\n" .. s.meCode
			.. "\nend)\n\n-- ================= CAMERA =================\ntask.spawn(function()\n" .. cam .. "\nend)\n"
	end

	function CT.both()
		if not X.pose then return out("Record Both: the pose recorder did not load.") end
		if CT.bothOn then
			CT.bothOn = false
			CT.stop(true)
			CT.waiting = CT.list[1] ~= CT.before and CT.list[1] or nil
			if X.pose.on then X.poseStop() end
		else
			if CT.rec then CT.stop(true) end
			if X.pose.on then X.poseStop() end
			CT.before, CT.waiting = CT.list[1], nil
			X.poseForCut = true
			X.poseStart(lp.Character)
			X.poseForCut = nil
			if not X.pose.on then return end
			X.pose.S.forCut = true
			CT.bothOn = true
			CT.start(false)
		end
		CT.render()
	end

	function CT.info(s)
		local L = {}
		local function add(x) L[#L + 1] = x end
		add("Cutscene: " .. s.name)
		add(string.format("Length %s | %d frames | %s | travel %.0f studs", CT.fmt(s.dur), #s.frames, s.auto and "auto-detected" or "recorded by hand", s.dist or 0))
		local rg = s.rig
		if not rg then
			add("")
			add("No camera rig was found. Only the camera path is stored.")
			return table.concat(L, "\n")
		end
		add("")
		add("CAMERA RIG")
		add("  name:   " .. rg.name)
		add("  path:   " .. tostring(rg.path))
		add("  class:  " .. tostring(rg.class))
		add("  found:  " .. (rg.why == "subject" and "the camera was attached to it (CameraSubject)" or rg.why == "near" and "it sits next to the camera and moves with it" or "its name looks like a camera and it moves with the camera"))
		add("  camera offset from the rig part: " .. CT.cfStr(rg.off))
		add("  parts recorded: " .. tostring(rg.paths and #rg.paths or 0) .. (rg.tmpl and " (clone saved for replay)" or " (no clone saved)"))
		add("")
		add("RIG ANIMATIONS (" .. #rg.anims .. ")")
		if #rg.anims == 0 then add("  none seen on the rig") end
		for _, a in ipairs(rg.anims) do
			add(string.format("  @%.2fs  %s  %s  speed %.2f%s", a.t, a.id, a.name, a.speed, a.looped and "  looped" or ""))
		end
		return table.concat(L, "\n")
	end

	function CT.legacy(s)
		local base = s.root0 or CFrame.new()
		local fr = s.frames
		local step = math.max(math.ceil(#fr / 2600), 1)
		local pts = {}
		for i = 1, #fr, step do
			pts[#pts + 1] = { fr[i].t, base:ToObjectSpace(fr[i].cf), fr[i].fov }
		end
		return { kind = "cam", name = "Cutscene camera", t = 0, props = {}, cam = pts, dur = s.dur, segId = s.id }
	end

	function CT.download(s, btn)
		if not writefile then
			out("This executor cannot write files.")
			return K.flash(btn, "No file")
		end
		pcall(function() if makefolder and isfolder and not isfolder("InstanceX") then makefolder("InstanceX") end end)
		local nm = tostring(s.name):gsub("[^%w%-_]", "_")
		local file = "InstanceX/Cutscene_" .. nm .. "_" .. os.date("%H-%M-%S") .. ".lua"
		local ok, err = pcall(writefile, file, Clip.stamp(CT.full(s)))
		if ok then
			out("Saved the cutscene to workspace/" .. file)
			K.flash(btn, "Saved")
		else
			out("Could not save: " .. tostring(err))
			K.flash(btn, "Fail")
		end
	end

	-- ===== UI =====
	function CT.build()
		local ui = CT.ui
		if ui and ui.status and ui.status.Parent then return true end
		local page, sf = X.cutPage, lists.Cutscene
		if not (page and page.Parent and sf) then return false end
		ui = {}
		ui.bar1 = X.mkBar(page, 2, 30)
		ui.bar2 = X.mkBar(page, 34, 30)
		ui.bar3 = X.mkBar(page, 66, 30)
		local st = Instance.new("TextLabel")
		st.Position = UDim2.new(0, 6, 0, 100)
		st.Size = UDim2.new(1, -12, 0, 18)
		st.BackgroundTransparency = 1
		st.TextColor3 = C.text
		st.Font = Th.font
		st.TextSize = 13
		st.TextXAlignment = Enum.TextXAlignment.Left
		st.TextTruncate = Enum.TextTruncate.AtEnd
		st.Text = ""
		st.Parent = page
		local track = Instance.new("Frame")
		track.Position = UDim2.new(0, 6, 0, 120)
		track.Size = UDim2.new(1, -12, 0, 5)
		track.BackgroundColor3 = C.code
		track.BorderSizePixel = 0
		track:SetAttribute("NoCorner", true)
		track.Parent = page
		local prog = Instance.new("Frame")
		prog.Size = UDim2.new(0, 0, 1, 0)
		prog.BackgroundColor3 = C.green
		prog.BorderSizePixel = 0
		prog:SetAttribute("NoCorner", true)
		prog.Parent = track
		ui.status, ui.prog = st, prog
		CT.ui = ui
		return true
	end

	-- called when a "Record Me" take is saved: build the code, save it to a file, show it
	function X.cutDone(id, name, travel)
		out("Record Me: " .. travel .. ". Building the code...")
		task.delay(1.5, function() -- lets the last sounds / effects finish logging
			local ok, code = pcall(K.buildAnimCode, id, "cut")
			if not ok then return out("Record Me: could not build the code: " .. tostring(code)) end
			code = "-- " .. travel .. "\n" .. code
			local s = CT.waiting
			if s then
				CT.waiting = nil
				s.meCode = code
				code = CT.full(s)
				name = s.name
				CT.render()
			end
			local nm = tostring(name):gsub("[^%w_%-]", "_")
			local file = "InstanceX/Character_" .. nm .. "_" .. os.date("%H-%M-%S") .. ".lua"
			local saved = pcall(function()
				if makefolder and not (isfolder and isfolder("InstanceX")) then makefolder("InstanceX") end
				writefile(file, code)
			end)
			out(saved and ("Saved to workspace/" .. file) or "Could not save a file here; use Copy in the code window.")
			openViewer("My recording - " .. tostring(name), { { name = "Script", get = function(cb) cb(code) end } }, 1)
		end)
	end

	function CT.clearBar(bar)
		for _, c in ipairs(bar:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
	end

	function CT.onoff(v) return v and "ON" or "OFF" end

	function CT.buildBars()
		local ui = CT.ui
		CT.clearBar(ui.bar1)
		CT.clearBar(ui.bar2)
		CT.clearBar(ui.bar3)
		X.mkTool(ui.bar3, CT.bothOn and "Stop both + save" or "Record Both", 130, CT.bothOn and C.danger or C.green, CT.both)
		X.mkTool(ui.bar3, "Zoom out", 76, C.btn, function()
			o.zoom = math.clamp(o.zoom / 1.2, 0.25, 8)
			CT.render()
		end)
		X.mkTool(ui.bar3, "Zoom in", 70, C.btn, function()
			o.zoom = math.clamp(o.zoom * 1.2, 0.25, 8)
			CT.render()
		end)
		X.mkTool(ui.bar3, string.format("Zoom: %.2fx (reset)", o.zoom), 140, C.btn, function()
			o.zoom = 1
			CT.render()
		end)
		-- row 1: recording
		local rec = CT.rec ~= nil
		X.mkTool(ui.bar1, rec and "Stop + save" or "Record", 84, rec and C.danger or C.green, function()
			if CT.rec then CT.stop(true) else CT.start(false) end
			CT.render()
		end)
		local me = X.pose ~= nil and X.pose.on
		X.mkTool(ui.bar1, me and "Stop + code" or "Record Me", 104, me and C.danger or C.green, function()
			if not X.pose then return out("Record Me: the pose recorder did not load.") end
			if CT.bothOn then return CT.both() end
			CT.waiting = nil
			if X.pose.on then
				X.poseStop()
			else
				X.poseForCut = true
				X.poseStart(lp.Character)
				if X.pose.on then X.pose.S.forCut = true end
				X.poseForCut = nil
			end
			CT.render()
		end)
		X.mkTool(ui.bar1, "Auto-detect: " .. CT.onoff(o.auto), 112, o.auto and C.sel or C.btn, function()
			o.auto = not o.auto
			CT.render()
		end)
		X.mkTool(ui.bar1, "Rig capture: " .. CT.onoff(o.rig), 112, o.rig and C.sel or C.btn, function()
			o.rig = not o.rig
			CT.render()
		end)
		X.mkTool(ui.bar1, "Rate: " .. o.fps .. " fps", 72, C.btn, function()
			o.fps = o.fps == 60 and 30 or 60
			CT.render()
		end)
		X.mkTool(ui.bar1, "Clear all", 66, C.danger, function()
			CT.stopPlay()
			for i = #CT.list, 1, -1 do CT.drop(CT.list[i]) end
			CT.render()
		end)
		-- row 2: playback options
		X.mkTool(ui.bar2, "Stop play", 84, CT.play and C.danger or C.btn, function() CT.stopPlay() end)
		X.mkTool(ui.bar2, o.space == "me" and "Space: relative to me" or "Space: world", 152, C.btn, function()
			o.space = o.space == "me" and "world" or "me"
			CT.render()
		end)
		X.mkTool(ui.bar2, "Speed: " .. o.speed .. "x", 92, C.btn, function()
			local at = table.find(CT.SPEEDS, o.speed) or 3
			o.speed = CT.SPEEDS[at % #CT.SPEEDS + 1]
			CT.render()
		end)
		X.mkTool(ui.bar2, "Show rig: " .. CT.onoff(o.showRig), 110, o.showRig and C.sel or C.btn, function()
			o.showRig = not o.showRig
			CT.render()
		end)
		X.mkTool(ui.bar2, "Loop: " .. CT.onoff(o.loop), 84, o.loop and C.sel or C.btn, function()
			o.loop = not o.loop
			CT.render()
		end)
	end

	function CT.meta(s)
		local fr = s.frames
		local l2 = string.format("%s  |  %d frames (%d/s)  |  travel %.0f studs  |  FOV %.0f > %.0f",
			CT.fmt(s.dur), #fr, s.dur > 0 and math.floor(#fr / s.dur + 0.5) or 0, s.dist or 0, fr[1].fov, fr[#fr].fov)
		local rg = s.rig
		local l3
		if rg then
			l3 = string.format("Rig: %s  |  %d part%s%s  |  %d animation%s",
				tostring(rg.path or rg.name), rg.paths and #rg.paths or 1, (rg.paths and #rg.paths or 1) == 1 and "" or "s",
				rg.tmpl and "" or " (no clone)", #rg.anims, #rg.anims == 1 and "" or "s")
		else
			l3 = "Rig: not found (camera path only)"
		end
		return l2, l3
	end

	function CT.buildList()
		local sf = lists.Cutscene
		if not (sf and sf.Parent) then return end
		for _, c in ipairs(sf:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		if #CT.list == 0 then
			local l = Instance.new("TextLabel")
			l.Size = UDim2.new(1, -6, 0, 78)
			l.BackgroundTransparency = 1
			l.TextWrapped = true
			l.Text = "No cutscenes yet. With Auto-detect ON, the recorder starts by itself when the game takes your camera and saves the cutscene when it ends. You can also press Record, do something and press Stop + save."
			l.TextColor3 = C.sub
			l.Font = Th.font
			l.TextSize = 14
			l.Parent = sf
			return
		end
		for i, s in ipairs(CT.list) do
			local playing = CT.play and CT.play.s == s
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -6, 0, 104)
			row.BackgroundColor3 = playing and C.sel or (i % 2 == 1 and C.row1 or C.row2)
			row.BorderSizePixel = 0
			row.LayoutOrder = i
			row.Parent = sf
			local l2, l3 = CT.meta(s)
			local sub = K.hex(C.sub)
			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.new(0, 8, 0, 4)
			lbl.Size = UDim2.new(1, -16, 0, 54)
			lbl.BackgroundTransparency = 1
			lbl.RichText = true
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextYAlignment = Enum.TextYAlignment.Top
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Font = Th.font
			lbl.TextSize = 14
			lbl.TextColor3 = C.text
			lbl.Text = string.format('<b>%s</b>  <font color="%s">%s%s</font>\n<font color="%s">%s</font>\n<font color="%s">%s</font>',
				K.esc(s.name), sub, s.auto and "AUTO" or "MANUAL", playing and "  |  PLAYING" or "", sub, K.esc(l2), sub, K.esc(l3))
			lbl.Parent = row
			local tools = X.mkBar(row, 64, 34)
			X.mkTool(tools, playing and "Stop" or "Play", 60, playing and C.danger or C.green, function()
				if CT.play and CT.play.s == s then CT.stopPlay() else CT.playSession(s) end
			end)
			X.mkTool(tools, "Rename", 70, C.btn, function()
				X.prompt("Rename cutscene", s.name, function(txt)
					txt = tostring(txt or ""):sub(1, 60)
					if txt ~= "" then s.name = txt end
					CT.render()
				end)
			end)
			X.mkTool(tools, "Copy script", 92, C.sel, function(b)
				local ok, code = pcall(CT.full, s)
				if ok then
					toClip(Clip.stamp(code), "the cutscene script")
					K.flash(b, "Copied!")
				else
					out("Cutscene script error: " .. tostring(code))
					K.flash(b, "Error")
				end
			end)
			X.mkTool(tools, "View code", 82, C.sel, function()
				openViewer("Cutscene - " .. s.name, { { name = "Script", get = function(cb) cb(Clip.stamp(CT.full(s))) end } }, 1)
			end)
			X.mkTool(tools, "Info", 54, C.btn, function()
				openViewer("Cutscene info - " .. s.name, { { name = "Info", get = function(cb) cb(CT.info(s)) end } }, 1)
			end)
			X.mkTool(tools, "Download", 84, C.green, function(b) CT.download(s, b) end)
			X.mkTool(tools, "To library", 84, C.btn, function(b) X.libSave({ CT.legacy(s) }, s.name, b) end)
			X.mkTool(tools, "Delete", 66, C.danger, function()
				if CT.play and CT.play.s == s then CT.stopPlay() end
				CT.drop(s)
				CT.render()
			end)
		end
	end

	function CT.live()
		local ui = CT.ui
		if not (ui and ui.status and ui.status.Parent) then return end
		local txt, frac = "", 0
		local r, P = CT.rec, CT.play
		if r then
			local t = os.clock() - r.t0
			local rg = r.rig
			local rt = rg and ("rig: " .. rg.name) or (r.rigDone and "no rig found (camera only)" or (o.rig and "looking for the camera rig..." or "rig capture off"))
			txt = string.format("REC %s  |  %d frames  |  %s  |  %s", CT.fmt(t), #r.frames, rt, r.auto and "auto" or "manual")
			frac = math.clamp(t / o.maxLen, 0, 1)
		elseif P then
			local t = math.min((os.clock() - P.t0) * o.speed, P.s.dur)
			txt = string.format("PLAY %s  |  %s / %s", P.s.name, CT.fmt(t), CT.fmt(P.s.dur))
			frac = P.s.dur > 0 and t / P.s.dur or 0
		else
			txt = o.auto and "Idle. Auto-detect is ON: it records when the game takes your camera." or "Idle. Auto-detect is OFF: press Record to capture the camera by hand."
		end
		ui.status.Text = txt
		ui.prog.Size = UDim2.new(math.clamp(frac, 0, 1), 0, 1, 0)
		ui.prog.BackgroundColor3 = r and C.danger or C.green
	end

	function CT.render()
		if not CT.build() then return end
		CT.buildBars()
		CT.buildList()
		CT.live()
		local tb = tabButtons.Cutscene
		if tb then
			tb.Text = CT.rec and "Cutscene (REC)" or (#CT.list > 0 and string.format("Cutscene (%d)", #CT.list) or "Cutscene")
		end
	end
	X.cutRender = CT.render

	function CT.shutdown()
		CT.stopPlay()
		CT.rec = nil
		if CT.hb then CT.hb:Disconnect() end
		pcall(function() RunService:UnbindFromRenderStep(CT.BP) end)
		pcall(function() workspace:SetAttribute("_ReplayCam", nil) end)
	end

	if getgenv and getgenv().__CutHB then pcall(function() getgenv().__CutHB:Disconnect() end) end
	CT.hb = RunService.Heartbeat:Connect(function()
		local ok, err = pcall(CT.step)
		if not ok and os.clock() - (CT.errT or 0) > 5 then
			CT.errT = os.clock()
			warn("[Cutscene] " .. tostring(err))
		end
	end)
	if getgenv then getgenv().__CutHB = CT.hb end
	table.insert(Run.conns, CT.hb)
	pcall(CT.render)
end)()

-- ---------- manual combine window (opened from the Logged animations tab) ----------
do
	local function nm(id) return tostring(K.animName(id)) end
	local function lenOf(id)
		local l = X.lens[id] or (details[id] and details[id].length)
		return tonumber(l) or 0
	end

	local function loadTrack(id)
		local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
		if not hum then return nil end
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
		if ok and tr then
			ownTracks[tr] = true
			return tr
		end
		return nil
	end

	function X.combo.stopSeq()
		local CB = X.combo
		CB.seqToken = (CB.seqToken or 0) + 1
		if CB.curTrack then
			pcall(function() CB.curTrack:Stop(0.1) end)
			CB.curTrack = nil
		end
	end

	-- plays the animations one after another; the next one starts when the previous one's LENGTH is over
	-- (it does not wait for sfx, vfx or movement)
	function X.combo.playSeq(ids, onStep)
		local CB = X.combo
		CB.stopSeq()
		local my = CB.seqToken
		task.spawn(function()
			for i, id in ipairs(ids) do
				if CB.seqToken ~= my then return end
				local tr = loadTrack(id)
				if not tr then
					out("Combine: could not play " .. nm(id))
					break
				end
				CB.curTrack = tr
				local t0 = os.clock()
				while tr.Length == 0 and os.clock() - t0 < 4 do task.wait() end
				tr:Play()
				if onStep then onStep(i) end
				local dur = math.max(tr.Length, 0.1) / math.max(tr.Speed, 0.05)
				local t1 = os.clock()
				while CB.seqToken == my and os.clock() - t1 < dur do task.wait() end
				if CB.seqToken ~= my then return end
				pcall(function() tr:Stop(0.05) end)
			end
			CB.curTrack = nil
			if onStep then onStep(nil) end
		end)
	end

	-- fx viewer: per animation (sfx / vfx) or all duplicates across the animations of the combo
	function X.combo.fxView(mode, partIdx)
		local CB = X.combo
		CB.sel = CB.sel or {}
		if X.cmbFxWin then pcall(X.cmbFxWin.destroy) end
		local title
		if mode == "dups" then
			title = "Duplicated fx"
		else
			title = string.upper(mode) .. " of " .. (CB.sel[partIdx] and nm(CB.sel[partIdx]) or "?")
		end
		local win = createWindow({
			title = title:sub(1, 40),
			size = Vector2.new(480, 440),
			pos = UDim2.new(0.5, -240, 0.5, -220),
			minSize = Vector2.new(320, 260),
			miniText = "FX",
			onClose = function() X.cmbFxWin = nil end,
		})
		X.cmbFxWin = win
		local content = win.content
		local info = Instance.new("TextLabel")
		info.Position = UDim2.new(0, 6, 0, 2)
		info.Size = UDim2.new(1, -12, 0, 22)
		info.BackgroundTransparency = 1
		info.TextColor3 = C.sub
		info.Font = Th.font
		info.TextSize = 13
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.TextTruncate = Enum.TextTruncate.AtEnd
		info.Text = "ON/OFF here is your choice and beats auto-off. It is used when you press Complete."
		info.Parent = content
		local list = newList(content, UDim2.new(0, 4, 0, 26), UDim2.new(1, -8, 1, -30))

		local render
		render = function()
			for _, c in ipairs(list:GetChildren()) do
				if c:IsA("GuiObject") then c:Destroy() end
			end
			local parts = {}
			for i, id in ipairs(CB.sel) do
				parts[i] = { id = id, len = lenOf(id), list = fxWindows.liveFor(id) or {} }
			end
			local groups, autoOff, groupOf = CB.analyze(parts)
			local n = 0
			local function item(it, text)
				n += 1
				local e, key = it.e, it.key
				local off = CB.stateOff(e, key, autoOff)
				local ov = CB.fxOverride[key]
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -6, 0, 58)
				row.BackgroundColor3 = n % 2 == 1 and C.row1 or C.row2
				row.BorderSizePixel = 0
				row.LayoutOrder = n
				row.Parent = list
				local lbl = Instance.new("TextLabel")
				lbl.Position = UDim2.new(0, 8, 0, 2)
				lbl.Size = UDim2.new(1, -16, 0, 22)
				lbl.BackgroundTransparency = 1
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.Font = Th.font
				lbl.TextSize = 14
				lbl.TextColor3 = off and C.sub or C.text
				lbl.Text = text .. (ov ~= nil and "  (your choice)" or (off and "  (auto off)" or ""))
				lbl.Parent = row
				local bar = X.mkBar(row, 26, 28)
				X.mkTool(bar, off and "OFF" or "ON", 56, off and C.danger or C.green, function()
					CB.fxOverride[key] = not off
					render()
				end)
				if ov ~= nil then
					X.mkTool(bar, "Auto", 56, C.btn, function()
						CB.fxOverride[key] = nil
						render()
					end)
				end
			end

			if mode == "dups" then
				info.Text = string.format("%d duplicated fx. Auto-off keeps sfx in the longest part. ON/OFF = your choice.", #groups)
				for _, G in ipairs(groups) do
					local h = Instance.new("TextLabel")
					h.Size = UDim2.new(1, -6, 0, 24)
					h.BackgroundColor3 = C.title
					h.BorderSizePixel = 0
					h.LayoutOrder = n + 0.5
					h.Font = Th.bold
					h.TextSize = 13
					h.TextColor3 = C.text
					h.TextXAlignment = Enum.TextXAlignment.Left
					h.TextTruncate = Enum.TextTruncate.AtEnd
					h.Text = string.format("  %s  %s  %s  - in %d parts (longest: part %d)", string.upper(G.kind), G.name, G.asset, G.nparts, G.best or 0)
					h.Parent = list
					n += 1
					h.LayoutOrder = n
					for _, it in ipairs(G.items) do
						item(it, string.format("Part %d: %s   t=%.2fs", it.part, nm(parts[it.part].id), it.e.t or 0))
					end
				end
			else
				local P = parts[partIdx]
				if P then
					local cnt = 0
					for j, e in ipairs(P.list) do
						if e.kind == mode then
							cnt += 1
							local G = groupOf[e]
							item({ e = e, key = tostring(P.id) .. "#" .. CB.fxKey(e) }, string.format("%s   t=%.2fs%s", tostring(e.name), e.t or 0, G and ("   DUPLICATED in " .. G.nparts .. " parts") or ""))
						end
					end
					info.Text = string.format("%d %s in this animation", cnt, mode)
				end
			end
			if n == 0 then
				local l = Instance.new("TextLabel")
				l.Size = UDim2.new(1, -6, 0, 40)
				l.BackgroundTransparency = 1
				l.TextWrapped = true
				l.Text = mode == "dups" and "No duplicated fx between these animations." or ("No " .. mode .. " recorded for this animation.")
				l.TextColor3 = C.sub
				l.Font = Th.font
				l.TextSize = 14
				l.Parent = list
			end
		end
		render()
	end

	function X.cmbOpen()
		local CB = X.combo
		CB.sel = CB.sel or {}
		if X.cmbWin then pcall(X.cmbWin.destroy) end
		local win = createWindow({
			title = "Combine animations",
			size = Vector2.new(520, 520),
			pos = UDim2.new(0.5, -260, 0.5, -260),
			minSize = Vector2.new(340, 340),
			miniText = "CMB",
			onClose = function()
				CB.stopSeq()
				X.cmbWin = nil
			end,
		})
		X.cmbWin = win
		local content = win.content

		local info = Instance.new("TextLabel")
		info.Position = UDim2.new(0, 6, 0, 2)
		info.Size = UDim2.new(1, -92, 0, 22)
		info.BackgroundTransparency = 1
		info.Text = "Logged animations: Play to find the part, then + Add in order"
		info.TextColor3 = C.sub
		info.Font = Th.font
		info.TextSize = 13
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.TextTruncate = Enum.TextTruncate.AtEnd
		info.Parent = content

		local box = Instance.new("TextBox")
		box.Position = UDim2.new(0, 4, 0, 26)
		box.Size = UDim2.new(1, -8, 0, 26)
		box.BackgroundColor3 = C.code
		box.BorderSizePixel = 0
		box.PlaceholderText = "Search logged animations..."
		box.PlaceholderColor3 = C.sub
		box.Text = ""
		box.TextColor3 = C.text
		box.ClearTextOnFocus = false
		box.Font = Th.font
		box.TextSize = 14
		box.TextXAlignment = Enum.TextXAlignment.Left
		box.Parent = content
		local bp = Instance.new("UIPadding")
		bp.PaddingLeft = UDim.new(0, 6)
		bp.Parent = box

		local libList = newList(content, UDim2.new(0, 4, 0, 54), UDim2.new(1, -8, 0.38, 0))

		local hdr = Instance.new("TextLabel")
		hdr.Position = UDim2.new(0, 4, 0.38, 58)
		hdr.Size = UDim2.new(1, -8, 0, 22)
		hdr.BackgroundColor3 = C.title
		hdr.BorderSizePixel = 0
		hdr.TextColor3 = C.text
		hdr.Font = Th.bold
		hdr.TextSize = 13
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.TextTruncate = Enum.TextTruncate.AtEnd
		hdr.Text = ""
		hdr.Parent = content

		local selList = newList(content, UDim2.new(0, 4, 0.38, 82), UDim2.new(1, -8, 0.62, -148))

		local function clearList(l)
			for _, c in ipairs(l:GetChildren()) do
				if c:IsA("GuiObject") then c:Destroy() end
			end
		end

		local function mkRow(parent, order, text, tools, hot)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -6, 0, 58)
			row.BackgroundColor3 = hot and C.sel or (order % 2 == 1 and C.row1 or C.row2)
			row.BorderSizePixel = 0
			row.LayoutOrder = order
			row.Parent = parent
			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.new(0, 8, 0, 2)
			lbl.Size = UDim2.new(1, -16, 0, 22)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Font = Th.font
			lbl.TextSize = 14
			lbl.TextColor3 = C.text
			lbl.Text = text
			lbl.Parent = row
			local bar = X.mkBar(row, 26, 28)
			for _, t in ipairs(tools) do X.mkTool(bar, t[1], t[2], t[3], t[4]) end
		end

		local renderSel

		local function renderLib()
			clearList(libList)
			local ids, seen = {}, {}
			for _, r in ipairs(CB.recent) do
				if not seen[r.id] then
					seen[r.id] = true
					ids[#ids + 1] = r.id
				end
			end
			local rest = {}
			for id in pairs(entriesById) do
				if not seen[id] then
					seen[id] = true
					rest[#rest + 1] = id
				end
			end
			table.sort(rest, function(a, b) return nm(a):lower() < nm(b):lower() end)
			for _, id in ipairs(rest) do ids[#ids + 1] = id end
			local q = box.Text:lower()
			local n = 0
			for _, id in ipairs(ids) do
				local label = nm(id)
				if q == "" or (label .. " " .. id):lower():find(q, 1, true) then
					n += 1
					local l = lenOf(id)
					mkRow(libList, n, string.format("%s   %s%s", label, l > 0 and string.format("%.2fs", l) or "", excluded[id] and "  (excluded)" or ""), {
						{ "Play", 56, C.green, function()
							CB.playSeq({ id })
						end },
						{ "Stop", 56, C.danger, function()
							CB.stopSeq()
							stopAnimId(id)
						end },
						{ "+ Add", 66, C.sel, function(b)
							table.insert(CB.sel, id)
							renderSel()
							K.flash(b, "Added")
						end },
					})
				end
			end
			if n == 0 then
				local l = Instance.new("TextLabel")
				l.Size = UDim2.new(1, -6, 0, 40)
				l.BackgroundTransparency = 1
				l.Text = "No logged animations yet. Do a move, then press Refresh."
				l.TextColor3 = C.sub
				l.Font = Th.font
				l.TextSize = 14
				l.Parent = libList
			end
		end

		renderSel = function()
			clearList(selList)
			local total = 0
			if #CB.sel == 0 then
				local l = Instance.new("TextLabel")
				l.Size = UDim2.new(1, -6, 0, 40)
				l.BackgroundTransparency = 1
				l.TextWrapped = true
				l.Text = "Nothing yet. Press + Add on the animations above, in the order they should play."
				l.TextColor3 = C.sub
				l.Font = Th.font
				l.TextSize = 14
				l.Parent = selList
			end
			for i, id in ipairs(CB.sel) do
				total += lenOf(id)
				mkRow(selList, i, string.format("%d. %s   %.2fs", i, nm(id), lenOf(id)), {
					{ "Up", 44, C.btn, function()
						if i > 1 then
							CB.sel[i], CB.sel[i - 1] = CB.sel[i - 1], CB.sel[i]
							renderSel()
						end
					end },
					{ "Down", 54, C.btn, function()
						if i < #CB.sel then
							CB.sel[i], CB.sel[i + 1] = CB.sel[i + 1], CB.sel[i]
							renderSel()
						end
					end },
					{ "Play", 56, C.green, function()
						CB.playSeq({ id })
					end },
					{ "SFX", 50, C.btn, function() CB.fxView("sfx", i) end },
					{ "VFX", 50, C.btn, function() CB.fxView("vfx", i) end },
					{ "Remove", 70, C.danger, function()
						table.remove(CB.sel, i)
						renderSel()
					end },
				}, CB.cur == i)
			end
			hdr.Text = string.format("  Combo order: %d animations, %.2fs. The next one starts when the previous one's length is over", #CB.sel, total)
		end

		local function bottomBtn(i, text, color, fn, row, cols)
			cols, row = cols or 4, row or 1
			local b = K.newButton(content, text, color)
			b.Size = UDim2.new(1 / cols, -6, 0, 28)
			b.Position = UDim2.new((i - 1) / cols, 4, 1, -32 - (row - 1) * 32)
			b.MouseButton1Click:Connect(function() fn(b) end)
			return b
		end
		bottomBtn(1, "Play all", C.green, function()
			if #CB.sel == 0 then return out("Combine: add animations first") end
			CB.playSeq(table.clone(CB.sel), function(i)
				CB.cur = i
				if X.cmbWin then renderSel() end
			end)
		end)
		bottomBtn(2, "Stop", C.danger, function()
			CB.stopSeq()
			CB.cur = nil
			renderSel()
		end)
		bottomBtn(3, "Complete", C.sel, function(b)
			if #CB.sel < 2 then
				out("Combine: add at least 2 animations")
				return K.flash(b, "Need 2")
			end
			CB.make(table.clone(CB.sel), true, function(cid) X.cmbResult(cid) end)
			K.flash(b, "Working")
		end)
		bottomBtn(4, "Clear", C.btn, function()
			CB.sel = {}
			CB.fxOverride = {}
			renderSel()
		end)
		local function autoText() return CB.autoDup and "Auto-off dup sfx: ON" or "Auto-off dup sfx: OFF" end
		bottomBtn(1, autoText(), CB.autoDup and C.green or C.btn, function(b)
			CB.autoDup = not CB.autoDup
			b.Text = autoText()
			K.paint(b, CB.autoDup and C.green or C.btn)
		end, 2, 2)
		bottomBtn(2, "Show duplicates", C.sel, function()
			if #CB.sel < 2 then return out("Combine: add at least 2 animations") end
			CB.fxView("dups")
		end, 2, 2)

		local rf = K.newButton(content, "Refresh", C.btn)
		rf.Size = UDim2.new(0, 80, 0, 22)
		rf.Position = UDim2.new(1, -84, 0, 2)
		rf.TextSize = 13
		rf.MouseButton1Click:Connect(renderLib)
		box:GetPropertyChangedSignal("Text"):Connect(renderLib)

		renderLib()
		renderSel()
	end
end

-- ---------- result window for a combined animation: sfx/vfx on-off, edit, full code ----------
do
	local function counts(cid)
		local v, s = 0, 0
		for _, e in ipairs(X.fxEdit[cid] or {}) do
			if e.kind == "vfx" then v += 1 elseif e.kind == "sfx" then s += 1 end
		end
		return v, s
	end

	local function persist(cid)
		local okP, it = pcall(X.edsPack, cid)
		if not (okP and it) then return end
		it.sig = X.itemSig(it)
		X.eds.items[cid] = it
		if not table.find(X.eds.order, cid) then table.insert(X.eds.order, 1, cid) end
		X.edsWrite()
	end

	function X.cmbCode(cid)
		local it = X.eds.items[cid]
		if it and it.code and it.code ~= "" then return it.code end
		return K.buildAnimCode(cid, "fx")
	end

	function X.cmbResult(cid)
		if not details[cid] then pcall(X.edsApply, cid) end
		if not details[cid] then return out("Combine: this combo has no frames to open") end
		local CB = X.combo
		local name = tostring(K.animName(cid))
		if X.cmbResWin then pcall(X.cmbResWin.destroy) end
		local win = createWindow({
			title = "Combined: " .. name:sub(1, 30),
			size = Vector2.new(480, 440),
			pos = UDim2.new(0.5, -240, 0.5, -220),
			minSize = Vector2.new(320, 300),
			miniText = "CMB",
			onClose = function() X.cmbResWin = nil end,
		})
		X.cmbResWin = win
		local content = win.content

		local info = Instance.new("TextLabel")
		info.Position = UDim2.new(0, 6, 0, 2)
		info.Size = UDim2.new(1, -12, 0, 44)
		info.BackgroundTransparency = 1
		info.TextWrapped = true
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.TextYAlignment = Enum.TextYAlignment.Top
		info.TextColor3 = C.sub
		info.Font = Th.font
		info.TextSize = 13
		info.Parent = content

		local list = newList(content, UDim2.new(0, 4, 0, 50), UDim2.new(1, -8, 1, -54))
		local n = 0
		local function add(text, color, fn)
			n += 1
			local b = K.newButton(list, text, color)
			b.Size = UDim2.new(1, -6, 0, 36)
			b.LayoutOrder = n
			b.TextXAlignment = Enum.TextXAlignment.Left
			b.TextSize = 15
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 10)
			pad.Parent = b
			b.MouseButton1Click:Connect(function() fn(b) end)
			return b
		end
		local function safe(fn)
			local ok, res = pcall(fn)
			if not ok then out("Combine: " .. tostring(res)) end
			return ok, res
		end

		local btnV, btnS
		local function refresh()
			local d = details[cid]
			local v, s = counts(cid)
			local vOn, sOn = false, false
			for _, e in ipairs(X.fxEdit[cid] or {}) do
				if e.kind == "vfx" and not e.off then vOn = true end
				if e.kind == "sfx" and not e.off then sOn = true end
			end
			info.Text = string.format("%s\n%.2fs | %d joints | %d vfx, %d sfx events. Each part switches to the next when its animation length is over.",
				name, d.length or 0, #d.joints, v, s)
			btnV.Text = string.format("VFX: %s  (%d events)", (v == 0) and "none recorded" or (vOn and "ON" or "OFF"), v)
			btnS.Text = string.format("SFX: %s  (%d events)", (s == 0) and "none recorded" or (sOn and "ON" or "OFF"), s)
			K.paint(btnV, vOn and C.sel or C.btn)
			K.paint(btnS, sOn and C.sel or C.btn)
		end
		local function toggle(kind)
			local list2 = X.fxEdit[cid] or {}
			local anyOn = false
			for _, e in ipairs(list2) do
				if e.kind == kind and not e.off then anyOn = true end
			end
			for _, e in ipairs(list2) do
				if e.kind == kind then e.off = anyOn or nil end
			end
			persist(cid)
			refresh()
		end

		btnV = add("VFX", C.btn, function() toggle("vfx") end)
		btnS = add("SFX", C.btn, function() toggle("sfx") end)
		add("View full code", C.sel, function()
			safe(function()
				local code = X.cmbCode(cid)
				openViewer("Combined - " .. name, { { name = "Script", get = function(cb) cb(code) end } }, 1)
			end)
		end)
		add("Copy code", C.sel, function(b)
			local ok, code = safe(function() return X.cmbCode(cid) end)
			if ok then
				toClip(code, "the combined script")
				K.flash(b, "Copied!")
			end
		end)
		add("Download file (name it)", C.green, function(b)
			local ok, code = safe(function() return X.cmbCode(cid) end)
			if ok then X.saveScriptFile(code, "Combo_" .. name:gsub("[^%w]+", "_"):sub(1, 30), b) end
		end)
		add("Edit code", C.btn, function()
			safe(function()
				local it = X.eds.items[cid]
				if not it then
					persist(cid)
					it = X.eds.items[cid]
				end
				X.codeEdit("Edit code - " .. name, X.cmbCode(cid), function(text)
					it.code = text
					X.edsWrite()
				end, function()
					it.code = nil
					X.edsWrite()
					return X.cmbCode(cid)
				end)
			end)
		end)
		add("Edit animation (timeline)", C.btn, function()
			safe(function() X.aeOpen(cid) end)
		end)
		add("Edit effects (FX editor)", C.btn, function()
			safe(function() X.edOpen(cid) end)
		end)
		add("Preview", C.green, function()
			safe(function() X.pvOpen(cid, { id = cid, name = name }) end)
		end)
		add("Play the original parts in order", C.green, function()
			local src = CB.srcIds and CB.srcIds[cid]
			if not src then return out("Combine: the original parts are only remembered until you close the game. Use Preview.") end
			CB.playSeq(table.clone(src))
		end)
		add("Copy NPC / player version", C.btn, function(b) X.npcCodeFor(cid, b) end)
		add("Save changes", C.sel, function(b)
			persist(cid)
			K.flash(b, "Saved!")
			if X.svReady then X.svRender() end
		end)
		refresh()
	end
end
X.SAVED_FILE = "AnimLogger_saved.json"
X.KEY_FILE = "AnimLogger_key.txt"

function X.svLoad()
	if not (isfile and readfile) then return end
	local ok, data = pcall(function()
		if isfile(X.SAVED_FILE) then return HttpService:JSONDecode(readfile(X.SAVED_FILE)) end
	end)
	if not (ok and type(data) == "table") then return end
	for _, e in ipairs(type(data.a) == "table" and data.a or {}) do
		if type(e) == "table" and e.i and #X.sv.list < 500 then
			local id = tostring(e.i)
			if id:match("^%d+$") then id = "rbxassetid://" .. id end
			if not X.sv.map[id] then
				local r = { id = id, name = tostring(e.n or id):sub(1, 60), fav = e.f == 1, t = tonumber(e.t) or 0 }
				if type(e.g) == "string" and e.g ~= "" then
					r.folder = X.svFolderClean(e.g)
					if r.folder == "" then r.folder = nil end
				end
				if type(e.np) == "string" and e.np ~= "" then r.npc = e.np:sub(1, 60) end
				if type(e.rt) == "table" and not X.rootRec[X.rootKey(id)] then
					local okR, rr = pcall(X.svRootDec, e.rt)
					if okR and rr then X.rootRec[X.rootKey(id)] = rr end
				end
				table.insert(X.sv.list, r)
				X.sv.map[id] = r
			end
		end
	end
	if type(data.fo) == "table" then
		for _, f in ipairs(data.fo) do
			local fn = X.svFolderClean(f)
			if fn ~= "" and not X.svFolderExists(fn) then table.insert(X.sv.folders, fn) end
		end
	end
	for _, r in ipairs(X.sv.list) do
		if r.folder and not X.svFolderExists(r.folder) then table.insert(X.sv.folders, r.folder) end
	end
	if type(data.j) == "table" then X.ds.joy = X.joyNew(data.j) end
	if type(data.jp) == "table" then X.ds.jump = X.jumpNew(data.jp) end
	if type(data.d) == "table" then
		for _, b in ipairs(data.d) do
			if type(b) == "table" and #X.ds.buttons < 30 then X.dsNew(b, true) end
		end
	end
end

function X.svWrite()
	if not writefile then return end
	local a = {}
	for i, r in ipairs(X.sv.list) do
		local okRt, rt = pcall(X.svRootEnc, r.id)
		a[i] = { i = r.id:match("^rbxassetid://(%d+)$") or r.id, n = r.name, f = r.fav and 1 or nil, t = r.t,
			g = (r.folder and r.folder ~= "") and r.folder or nil, np = r.npc, rt = okRt and rt or nil }
	end
	local d = {}
	for i, b in ipairs(X.ds.buttons) do d[i] = b end
	local ok, json = pcall(function() return HttpService:JSONEncode({ v = 1, a = a, fo = X.sv.folders, d = d, j = X.ds.joy, jp = X.ds.jump }) end)
	if ok then pcall(writefile, X.SAVED_FILE, json) end
end

function X.svAfter()
	X.svDirty = true
	if X.svReady then X.svRender() end
end

function X.svToggle(id, name)
	local r = X.sv.map[id]
	if r then
		table.remove(X.sv.list, table.find(X.sv.list, r))
		X.sv.map[id] = nil
		if X.kept[id] then
			X.kept[id] = nil
			X.keptDirty = true
		end
	elseif #X.sv.list < 500 then
		r = { id = id, name = tostring(name or id):sub(1, 60), fav = false, t = os.time() }
		table.insert(X.sv.list, r)
		X.sv.map[id] = r
		if X.keepFrames then X.keepFrames(id) end
	end
	X.svAfter()
end

function X.svFav(id, name)
	local r = X.sv.map[id]
	if not r then
		X.svToggle(id, name)
		r = X.sv.map[id]
	end
	if r then r.fav = not r.fav end
	X.svAfter()
end

X.TOOLPACK_RT = [==[
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local lp = Players.LocalPlayer
local mouse = lp:GetMouse()

local SWITCH_KEY = Enum.KeyCode.R -- switch a tool between "Me" and "NPC" (also an on-screen button on phones)
local RANGE = 120 -- studs: NPC mode without clicking an NPC picks the nearest one inside this range

local env = (getgenv and getgenv()) or _G
if env.__ToolPackStop then pcall(env.__ToolPackStop) end

local tools, conns = {}, {}
local compiled = {}

local function notify(text)
	print("[ToolPack] " .. text)
	pcall(function()
		StarterGui:SetCore("SendNotification", { Title = "Tool Pack", Text = text, Duration = 2.5 })
	end)
end

local function getFn(i)
	if compiled[i] then return compiled[i] end
	local f, err = loadstring(PACK[i].code)
	if not f then
		warn("[ToolPack] could not load " .. PACK[i].name .. ": " .. tostring(err))
		notify("Could not load " .. PACK[i].name)
		return nil
	end
	compiled[i] = f
	return f
end

-- network ownership + SimulationRadius trick: keeps the NPC simulated by you so the animation and movement show up
local function keepOwnership(model, seconds)
	local stopAt = os.clock() + seconds + 1.5
	task.spawn(function()
		while os.clock() < stopAt and model.Parent do
			pcall(function() sethiddenproperty(lp, "SimulationRadius", 1e9) end)
			pcall(function() sethiddenproperty(lp, "MaximumSimulationRadius", 1e9) end)
			pcall(function() lp.SimulationRadius = 1e9 end)
			RunService.Heartbeat:Wait()
		end
	end)
end

local function humOf(model)
	return model and model:FindFirstChildOfClass("Humanoid")
end

local function playOn(i, model)
	local e = PACK[i]
	local hum = humOf(model)
	if not hum then return notify("No humanoid to animate") end
	if e.rig ~= "Custom" and hum.RigType.Name ~= e.rig then
		return notify(e.name .. " is made for " .. e.rig .. ", this target is " .. hum.RigType.Name)
	end
	local f = getFn(i)
	if not f then return end
	task.spawn(function()
		if model ~= lp.Character then
			keepOwnership(model, e.len)
			local hrp = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
			local t0 = os.clock()
			if isnetworkowner and hrp then
				while not isnetworkowner(hrp) and os.clock() - t0 < 1.5 do task.wait(0.05) end
			end
		end
		env.__ToolAnimTarget = model
		_G.__ToolAnimTarget = model
		local ok, err = pcall(f)
		env.__ToolAnimTarget = nil
		_G.__ToolAnimTarget = nil
		if not ok then warn("[ToolPack] " .. tostring(err)) end
	end)
end
env.ToolPack = { play = function(name, model)
	for i, e in ipairs(PACK) do
		if e.name == name then return playOn(i, model or lp.Character) end
	end
end }

local function npcModel(m)
	return m and m:IsA("Model") and m ~= lp.Character and humOf(m) and not Players:GetPlayerFromCharacter(m)
end

local function npcUnderMouse()
	local cur = mouse.Target
	while cur and cur ~= workspace do
		if cur:IsA("Model") and humOf(cur) then
			return npcModel(cur) and cur or nil
		end
		cur = cur.Parent
	end
	return nil
end

local function nearestNpc()
	local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local best, bestD
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Humanoid") and d.Health > 0 and npcModel(d.Parent) then
			local hrp = d.Parent:FindFirstChild("HumanoidRootPart") or d.Parent.PrimaryPart
			if hrp then
				local dist = (hrp.Position - root.Position).Magnitude
				if dist <= RANGE and (not bestD or dist < bestD) then best, bestD = d.Parent, dist end
			end
		end
	end
	return best
end

local function makeTool(i)
	local e = PACK[i]
	local tool = Instance.new("Tool")
	tool.Name = e.name:sub(1, 40)
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	local mode = "Me"
	local action = "ToolPackSwitch_" .. i
	local function describe()
		tool.ToolTip = (mode == "Me" and "Click: play on you" or "Click an NPC: play on it") .. " (" .. SWITCH_KEY.Name .. " = switch)"
	end
	describe()

	local function switch(_, state)
		if state ~= Enum.UserInputState.Begin then return end
		mode = (mode == "Me") and "NPC" or "Me"
		describe()
		pcall(function() CAS:SetTitle(action, mode) end)
		notify(e.name .. ": " .. (mode == "Me" and "plays on you" or "plays on the NPC you click"))
	end

	table.insert(conns, tool.Equipped:Connect(function()
		CAS:BindAction(action, switch, true, SWITCH_KEY)
		pcall(function() CAS:SetTitle(action, mode) end)
	end))
	table.insert(conns, tool.Unequipped:Connect(function()
		CAS:UnbindAction(action)
	end))
	table.insert(conns, tool.Destroying:Connect(function()
		CAS:UnbindAction(action)
	end))
	table.insert(conns, tool.Activated:Connect(function()
		if mode == "NPC" then
			local npc = npcUnderMouse() or nearestNpc()
			if npc then playOn(i, npc) else notify("No NPC found (click one or stand closer)") end
		else
			local holder = tool.Parent
			if not (holder and holder:IsA("Model") and humOf(holder)) then holder = lp.Character end
			playOn(i, holder)
		end
	end))
	return tool
end

local function giveAll()
	for _, t in ipairs(tools) do pcall(function() t:Destroy() end) end
	table.clear(tools)
	local bp = lp:FindFirstChildOfClass("Backpack") or lp:WaitForChild("Backpack", 10)
	if not bp then return end
	for i = 1, #PACK do
		local t = makeTool(i)
		t.Parent = bp
		tools[#tools + 1] = t
	end
end

giveAll()
table.insert(conns, lp.CharacterAdded:Connect(function()
	task.wait(1)
	giveAll()
end))

env.__ToolPackStop = function()
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	table.clear(conns)
	for i = 1, #PACK do pcall(function() CAS:UnbindAction("ToolPackSwitch_" .. i) end) end
	for _, t in ipairs(tools) do pcall(function() t:Destroy() end) end
	table.clear(tools)
	if _G.StopNpcAnim then pcall(_G.StopNpcAnim) end
	env.__ToolPackStop = nil
end

notify(#PACK .. " tool(s) added to your Backpack. Click = play on you, " .. SWITCH_KEY.Name .. " = switch to NPC mode.")
]==]

-- ---------- Saved page: pick animations, download a tool pack (player + NPC) ----------
X.svSel = X.svSel or {}
X.svSelMode = X.svSelMode or false
X.svVisible = X.svVisible or {}

function X.svSelCount()
	local n = 0
	for _ in pairs(X.svSel) do n += 1 end
	return n
end

function X.svSelRefresh()
	if X.svDlBtn and X.svDlBtn.Parent and not X.svPacking then
		X.svDlBtn.Text = "Download tools (" .. X.svSelCount() .. ")"
	end
end

function X.svSelTool(bar, id)
	if not X.svSelMode then return end
	local on = X.svSel[id] == true
	X.mkTool(bar, on and "[x] Picked" or "[ ] Pick", 92, on and C.green or C.btn, function(b)
		if X.svSel[id] then X.svSel[id] = nil else X.svSel[id] = true end
		local now = X.svSel[id] == true
		b.Text = now and "[x] Picked" or "[ ] Pick"
		K.paint(b, now and C.green or C.btn)
		X.svSelRefresh()
	end)
end

function X.longStr(code)
	local n = 2
	while code:find("]" .. ("="):rep(n) .. "]", 1, true) do n += 1 end
	local eq = ("="):rep(n)
	return "[" .. eq .. "[\n" .. code .. "\n]" .. eq .. "]"
end

function X.svToolPack(btn)
	if X.svPacking then return out("Tool pack: still building, one moment") end
	local ids, seenR = {}, {}
	local function add(id)
		local rid = X.savedId(id)
		if not seenR[rid] then
			seenR[rid] = true
			ids[#ids + 1] = { id = id, rid = rid }
		end
	end
	for _, r in ipairs(X.sv.list) do
		if X.svSel[r.id] then add(r.id) end
	end
	for _, id in ipairs(X.eds.order) do
		local it = X.eds.items[id]
		if X.svSel[id] and it and it.anim then add(id) end
	end
	if #ids == 0 then
		out("Tool pack: turn Select ON and press Pick on the animations you want first")
		if btn and btn.Parent then K.flash(btn, "Pick some") end
		return
	end
	X.svPacking = true
	task.spawn(function()
		local entries, failed = {}, {}
		for n, e in ipairs(ids) do
			if btn and btn.Parent then btn.Text = string.format("Building %d/%d", n, #ids) end
			local name = (X.eds.items[e.id] and X.eds.items[e.id].name) or animLabel[e.id] or tostring(K.animName(e.id))
			name = tostring(name):sub(1, 40)
			local code, why, done = nil, nil, false
			X.npcGenAsync(e.rid, function(c, err)
				code, why, done = c, err, true
			end)
			local t0 = os.clock()
			while not done and os.clock() - t0 < 120 do task.wait(0.1) end
			if code then
				code = (code:gsub("local AUTO = true", "local AUTO = false", 1))
				code = (code:gsub("local TARGET_MODEL = nil", "local TARGET_MODEL = (getgenv and getgenv().__ToolAnimTarget) or _G.__ToolAnimTarget", 1))
				local d = details[e.rid]
				entries[#entries + 1] = string.format("\t{ name = %q, rig = %q, len = %.2f, code = %s },", name, tostring(d and d.rig or "Custom"), (d and d.length) or 3, X.longStr(code))
			else
				failed[#failed + 1] = name .. " (" .. tostring(why or "timed out"):sub(1, 40) .. ")"
			end
		end
		X.svPacking = false
		if #entries == 0 then
			out("Tool pack: nothing could be built. " .. table.concat(failed, "; "))
			if btn and btn.Parent then K.flash(btn, "Failed") end
			X.svSelRefresh()
			return
		end
		if #failed > 0 then out("Tool pack: skipped " .. table.concat(failed, "; ")) end
		local code = string.format("-- TOOL PACK made by RecorderPP: %d animation tool(s) for your Backpack.\n-- Equip one and click = plays on you. Press R (or the on-screen button) = NPC mode, then click an NPC.\n-- Client-side: only you see it. NPC mode uses the network ownership + SimulationRadius trick.\nlocal PACK = {\n%s\n}\n\n%s", #entries, table.concat(entries, "\n"), X.TOOLPACK_RT)
		X.svSelRefresh()
		X.saveScriptFile(code, "ToolPack", btn)
	end)
end

function X.svRender()
	local sf = lists.Saved
	if not (sf and sf.Parent) then return end
	pcall(X.svFolderBarBuild, sf.Parent)
	for _, c in ipairs(sf:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local items, favs = {}, 0
	for _, r in ipairs(X.sv.list) do
		if r.fav then favs += 1 end
		local q = X.svQuery or ""
		if (X.svFilter == "all" or r.fav) and X.svFolderOk(r) and (q == "" or (r.name .. " " .. r.id .. " " .. (r.folder or "")):lower():find(q, 1, true)) then items[#items + 1] = r end
	end
	table.sort(items, function(a, b)
		if a.fav ~= b.fav then return a.fav end
		return (a.t or 0) > (b.t or 0)
	end)
	X.svVisible = {}
	for _, r in ipairs(items) do X.svVisible[#X.svVisible + 1] = r.id end
	for _, eid in ipairs(X.eds.order) do
		local eit = X.eds.items[eid]
		if eit and eit.anim then X.svVisible[#X.svVisible + 1] = eid end
	end
	X.svInfo.Text = string.format("%d saved, %d favorite%s. Tap Copy to get the code. Tap More for extra tools.", #X.sv.list, favs, favs == 1 and "" or "s")
	for k, b in pairs(X.svChips) do K.paint(b, k == X.svFilter and C.sel or C.btn) end
	if X.svMoreBtn then K.paint(X.svMoreBtn, X.svMore and C.sel or C.btn) end
	pcall(X.edsRows, sf)
	if #items == 0 then
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -6, 0, 60)
		l.BackgroundTransparency = 1
		l.TextWrapped = true
		l.Text = "Nothing here yet. Press Save on any animation (Animations or Search tab), or pick another folder."
		l.TextColor3 = C.sub
		l.Font = Th.font
		l.TextSize = 15
		l.Parent = sf
		return
	end
	for i, r in ipairs(items) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -6, 0, 78)
		row.BackgroundColor3 = i % 2 == 1 and C.row1 or C.row2
		row.BorderSizePixel = 0
		row.LayoutOrder = i
		row.Parent = sf
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.new(0, 8, 0, 2)
		lbl.Size = UDim2.new(1, -16, 0, 36)
		lbl.BackgroundTransparency = 1
		lbl.RichText = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Font = Th.font
		lbl.TextSize = 15
		lbl.TextColor3 = C.text
		lbl.Text = string.format('<b>%s%s</b>\n<font color="%s">%s%s</font>', r.fav and "* " or "", K.esc(r.name), K.hex(C.sub), K.esc(r.id), (X.kept[r.id] and "   [frames kept: works in any game]" or "") .. ((r.folder and r.folder ~= "") and ("   [folder: " .. K.esc(r.folder) .. "]") or ""))
		lbl.Parent = row
		local bar = X.mkBar(row, 40, 34)
		X.svSelTool(bar, r.id)
		X.mkTool(bar, r.fav and "Unfav" or "Fav", 60, C.btn, function() X.svFav(r.id, r.name) end)
		X.mkTool(bar, "Copy", 56, C.sel, function(b) X.copyAnim(X.savedId(r.id), nil, b, "Copy") end)
		X.mkTool(bar, "Copy + FX", 80, C.sel, function(b) X.copyAnim(X.savedId(r.id), "cut", b, "Copy + FX") end)
		X.mkTool(bar, "Public SFX", 88, C.green, function(b) X.pubSfx.fixSaved(r.id, b) end)
		X.mkTool(bar, "Swap SFX", 80, C.btn, function()
			local src, commit = X.pubSfx.savedOps(r.id)
			X.pubSfx.openManual(r.name or r.id, src, commit)
		end)
		X.mkTool(bar, "Edit anim", 80, C.green, function(b) X.svEditAnim(r.id, b) end)
		if X.svMore then X.mkTool(bar, "View", 52, C.sel, function() X.openAnimViewer(X.savedId(r.id)) end) end
		X.mkTool(bar, "Preview", 66, C.green, function() X.pvOpen(r.id, { id = r.id, name = r.name }) end)
		if X.svMore then X.mkTool(bar, X.convLabel(r.id), 66, C.sel, function(b) X.convCopy(X.savedId(r.id), b) end) end
		if X.svMore and not X.kept[r.id] then
			X.mkTool(bar, "Keep", 52, C.btn, function(b)
				X.keepFail[r.id] = nil
				X.keepFrames(r.id, b)
			end)
		end
		if not tostring(r.id):find("#s%d+") then X.mkTool(bar, "Run", 46, C.green, function() K.playAnim(r.id) end) end
		X.mkTool(bar, "Stop", 52, C.danger, function(b)
			local n = stopAnimId(r.id)
			local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
			local animator = hum and hum:FindFirstChildOfClass("Animator")
			if animator then
				for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
					if tr.Animation and tr.Animation.AnimationId == r.id then
						tr:Stop(0)
						n += 1
					end
				end
			end
			K.flash(b, n > 0 and "Stopped" or "None")
		end)
		X.mkTool(bar, "Rename", 70, C.btn, function()
			X.prompt("Rename animation", r.name, function(text)
				local nv = tostring(text):gsub("^%s+", ""):gsub("%s+$", "")
				if nv == "" then return end
				r.name = nv:sub(1, 60)
				animLabel[r.id] = r.name
				X.svAfter()
			end)
		end)
		if X.svMore then X.mkTool(bar, "To Design", 78, C.btn, function(b)
			X.dsNew({ anim = r.id, animName = r.name, label = tostring(r.name):sub(1, 5) })
			X.svDirty = true
			K.flash(b, "Added")
		end) end
		X.mkTool(bar, "Folder", 62, C.btn, function() X.svFolderPick(r) end)
		X.mkTool(bar, "NPC code", 78, C.green, function(b) X.npcCodeFor(X.savedId(r.id), b) end)
		X.mkTool(bar, "NPC file", 70, C.btn, function(b) X.npcFileFor(X.savedId(r.id), b) end)
		X.mkTool(bar, "Remove", 66, C.danger, function() X.svToggle(r.id) end)
	end
end

X.EDITS_FILE = "AnimLogger_edits.json"
X.eds = { items = {}, order = {} }

function X.enc(v)
	local tv = typeof(v)
	if tv == "number" then
		if v ~= v then return { __n = "nan" } end
		if v == math.huge then return { __n = "inf" } end
		if v == -math.huge then return { __n = "-inf" } end
		return math.floor(v * 1e5 + 0.5) / 1e5
	elseif tv == "string" or tv == "boolean" then
		return v
	elseif tv == "CFrame" then
		local c = { v:GetComponents() }
		for i, n in ipairs(c) do c[i] = math.floor(n * 1e6 + 0.5) / 1e6 end
		return { __cf = c }
	elseif tv == "Vector3" then
		return { __v3 = { v.X, v.Y, v.Z } }
	elseif tv == "Color3" then
		return { __c3 = { v.R, v.G, v.B } }
	elseif tv == "table" then
		local n, isArr = #v, true
		for k in pairs(v) do
			if type(k) ~= "number" then
				isArr = false
				break
			end
		end
		local out = {}
		if isArr then
			for i = 1, n do
				local e = X.enc(v[i])
				if e == nil then e = false end
				out[i] = e
			end
		else
			for k, val in pairs(v) do
				if type(k) == "string" and k:sub(1, 1) ~= "_" then
					local e = X.enc(val)
					if e ~= nil then out[k] = e end
				end
			end
		end
		return out
	end
	return nil
end

function X.dec(v)
	if type(v) ~= "table" then return v end
	if v.__cf then return CFrame.new(table.unpack(v.__cf)) end
	if v.__v3 then return Vector3.new(table.unpack(v.__v3)) end
	if v.__c3 then return Color3.new(table.unpack(v.__c3)) end
	if v.__n then return v.__n == "nan" and 0 or (v.__n == "inf" and math.huge or -math.huge) end
	local out = {}
	for k, val in pairs(v) do out[k] = X.dec(val) end
	return out
end

function X.edsLoad()
	if not (isfile and readfile) then return end
	local ok, data = pcall(function()
		if isfile(X.EDITS_FILE) then return HttpService:JSONDecode(readfile(X.EDITS_FILE)) end
	end)
	if not (ok and type(data) == "table" and type(data.items) == "table") then return end
	for id, it in pairs(data.items) do
		if type(it) == "table" then
			X.eds.items[id] = it
			X.eds.order[#X.eds.order + 1] = id
		end
	end
	table.sort(X.eds.order, function(a, b) return (X.eds.items[a].t or 0) > (X.eds.items[b].t or 0) end)
end

function X.edsWrite()
	if not writefile then return false end
	local ok, json = pcall(function() return HttpService:JSONEncode({ v = 1, items = X.eds.items }) end)
	if not ok then return false end
	return (pcall(writefile, X.EDITS_FILE, json))
end

function X.packAnim(id)
	local d = details[id]
	if not (d and d.joints and #d.joints > 0) then return nil end
	local idx, tr = {}, {}
	local function slot(arr)
		local i = idx[arr]
		if not i then
			local rows = {}
			for k, f in ipairs(arr) do
				local c = { f[2]:GetComponents() }
				local row = { math.floor(f[1] * 1e5 + 0.5) / 1e5 }
				for _, n in ipairs(c) do row[#row + 1] = math.floor(n * 1e5 + 0.5) / 1e5 end
				rows[k] = row
			end
			tr[#tr + 1] = rows
			i = #tr
			idx[arr] = i
		end
		return i
	end
	local joints, motors = {}, {}
	for i, j in ipairs(d.joints) do joints[i] = { name = j.name, part0 = j.part0, part1 = j.part1, slot = slot(j.frames) } end
	for i, m in ipairs(d.allMotors or {}) do motors[i] = { name = m.name, parent = m.parent, slot = slot(m.samples) } end
	local info = animInfo[id] or {}
	return {
		rig = d.rig, length = d.length, looped = d.looped and true or false, source = d.source or "saved",
		priorityValue = d.priorityValue, priority = info.priority or "Action", tr = tr, joints = joints, motors = motors,
	}
end

X.origPack = {}
function X.origRemember(id)
	local d = details[id]
	if X.origPack[id] or not d or d.fromSaved then return end
	local ok, pack = pcall(X.packAnim, id)
	if ok and pack then X.origPack[id] = pack end
end

function X.edsPack(id)
	local old = X.eds.items[id]
	local it = { id = id, name = K.animName(id), t = os.time(), code = old and old.code or nil }
	local anim = X.packAnim(id)
	if anim then it.anim = anim end
	local okRt, rtEnc = pcall(X.svRootEnc, id)
	if okRt and rtEnc then it.root = rtEnc end
	local list = X.fxEdit[id] or fxWindows.rawFor(id)
	if list and #list > 0 then
		local fx, nfx = {}, 0
		for _, e in ipairs(list) do
			if e.kind == "cam" or nfx < 300 then
				if e.kind ~= "cam" then nfx += 1 end
				fx[#fx + 1] = X.enc(e)
			end
		end
		it.fx = fx
	end
	it.orig = X.origPack[id] or (old and old.orig) or nil
	local raw = fxWindows.rawFor(id)
	if raw and #raw > 0 then
		local fo, nfo = {}, 0
		for _, e in ipairs(raw) do
			if e.kind == "cam" or nfo < 300 then
				if e.kind ~= "cam" then nfo += 1 end
				fo[#fo + 1] = X.enc(e)
			end
		end
		it.fxOrig = fo
	elseif old and old.fxOrig then
		it.fxOrig = old.fxOrig
	end
	return it
end

function X.renameAnim(id)
	X.prompt("Rename saved script", K.animName(id), function(text)
		local nv = tostring(text):match("^%s*(.-)%s*$")
		if nv == "" then return end
		nv = nv:sub(1, 60)
		animLabel[id] = nv
		local r = X.sv.map[id]
		if r then r.name = nv end
		local it = X.eds.items[id]
		if it then
			it.name = nv
			X.edsWrite()
		end
		out("Renamed to \"" .. nv .. "\".")
		X.svAfter()
	end)
end

function X.hashVal(v, h)
	local M = 2147483629
	local tv = type(v)
	if tv == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return (h * 31 + 11) % M end
		return (h * 31 + (math.floor(v * 1e6 + 0.5) % 1000003) + 7) % M
	elseif tv == "string" then
		h = (h * 31 + #v) % M
		for i = 1, #v, 5 do h = (h * 31 + v:byte(i)) % M end
		return h
	elseif tv == "boolean" then
		return (h * 31 + (v and 3 or 5)) % M
	elseif tv == "table" then
		if #v > 0 then
			for _, x in ipairs(v) do h = X.hashVal(x, (h * 31 + 1) % M) end
		else
			local keys = {}
			for k in pairs(v) do keys[#keys + 1] = tostring(k) end
			table.sort(keys)
			for _, k in ipairs(keys) do
				h = X.hashVal(k, (h * 31 + 2) % M)
				local x = v[k]
				if x == nil then x = v[tonumber(k) or k] end
				h = X.hashVal(x, h)
			end
		end
		return h
	end
	return h
end

function X.itemSig(it)
	local ok, h = pcall(function()
		return X.hashVal(it.fx or false, X.hashVal(it.anim or false, 17))
	end)
	return ok and h or nil
end

function X.edsSave(id, btn)
	local function say(t)
		if btn and btn.Parent then K.flash(btn, t) end
	end
	local okP, it = pcall(X.edsPack, id)
	if not okP then
		out("Save failed: " .. tostring(it))
		return say("Fail")
	end
	if not it.anim and not it.fx then
		out("Nothing to save yet for this animation: capture its frames (Copy / Anim Editor) or its effects first.")
		return say("Nothing")
	end
	local old = X.eds.items[id]
	local archivedAs
	it.sig = X.itemSig(it)
	if old then
		if old.sig == nil then old.sig = X.itemSig(old) end
		if it.sig ~= nil and old.sig == it.sig then
			it.code = old.code
		else
			it.code = nil
			local stamp = tonumber(old.t) or os.time()
			local key = id .. "#s" .. tostring(stamp)
			while X.eds.items[key] do key = key .. "x" end
			old.id = key
			old.name = tostring(old.name or id):sub(1, 40) .. " (older save " .. os.date("%d/%m %H:%M:%S", stamp) .. ")"
			X.eds.items[key] = old
			local pos = table.find(X.eds.order, id)
			if pos then X.eds.order[pos] = key else table.insert(X.eds.order, key) end
			table.insert(X.eds.order, 1, id)
			archivedAs = old.name
			if #X.sv.list < 500 and not X.sv.map[key] then
				local r = { id = key, name = old.name, fav = false, t = stamp }
				table.insert(X.sv.list, r)
				X.sv.map[key] = r
			end
			if old.anim then
				local kit = table.clone(old)
				kit.kept, kit.code, kit.orig, kit.fxOrig = true, nil, nil, nil
				X.kept[key] = kit
				X.keptDirty = true
			end
			X.svDirty = true
		end
	else
		table.insert(X.eds.order, 1, id)
	end
	X.eds.items[id] = it
	if it.anim then
		local kit = table.clone(it)
		kit.kept, kit.code, kit.orig, kit.fxOrig = true, nil, nil, nil
		X.kept[id] = kit
		X.keptDirty = true
	end
	local wrote = X.edsWrite()
	out(string.format("Saved edit \"%s\" (%s%s)%s. It is in the Saved tab > Saved edits.", it.name, it.anim and "animation" or "", (it.anim and it.fx) and " + effects" or (it.fx and "effects" or ""),
		wrote and "" or " - this executor cannot write files, so it only lasts until you close the game"))
	if archivedAs then out("The earlier save was kept too: \"" .. archivedAs .. "\".") end
	say("Saved!")
	if X.svReady then X.svRender() end
end

function X.edsApply(id, src)
	local it = src or X.eds.items[id]
	if not it then return false end
	pcall(X.origRemember, id)
	if it.orig and not X.origPack[id] then X.origPack[id] = it.orig end
	if it.anim then
		local a = it.anim
		local tr = {}
		for i, rows in ipairs(a.tr) do
			local arr = {}
			for k, r in ipairs(rows) do
				arr[k] = { r[1], CFrame.new(r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10], r[11], r[12], r[13]) }
			end
			tr[i] = arr
		end
		local joints, motors = {}, {}
		for i, j in ipairs(a.joints) do joints[i] = { name = j.name, part0 = j.part0, part1 = j.part1, frames = tr[j.slot] } end
		for i, m in ipairs(a.motors or {}) do motors[i] = { name = m.name, parent = m.parent, samples = tr[m.slot] } end
		if #joints > 0 then
			details[id] = {
				rig = a.rig, length = a.length, looped = a.looped, joints = joints, allMotors = motors,
				priorityValue = a.priorityValue, cache = {}, rawFrames = #joints[1].frames, source = "saved edit", fromSaved = true,
			}
			X.aeData[id] = nil
			X.lens[id] = a.length
			rbxmxCache[id] = nil
			animInfo[id] = animInfo[id] or { priority = a.priority or "Action", looped = a.looped, speed = 1 }
		end
	end
	if it.root and not X.rootRec[X.rootKey(id)] then
		local okR, rr = pcall(X.svRootDec, it.root)
		if okR and rr then X.rootRec[X.rootKey(id)] = rr end
	end
	if it.fx then
		local list = {}
		for i, e in ipairs(it.fx) do list[i] = X.dec(e) end
		X.fxEdit[id] = list
		if X.ed and X.ed.id == id then
			X.ed.events = list
			X.ed.dirty = true
			X.edRefresh()
		end
	end
	if not animLabel[id] then animLabel[id] = it.name end
	pcall(refreshExtra, id)
	return true
end

X.shadow = {}
function X.savedId(id)
	if tostring(id):find("#saved$") then return id end
	local src = X.eds.items[id] or X.kept[id]
	if not (src and src.anim) then return id end
	local sid = id .. "#saved"
	if X.shadow[sid] ~= src or not details[sid] then
		X.shadow[sid] = src
		pcall(X.edsApply, sid, src)
		animLabel[sid] = animLabel[id] or src.name
		if X.markers then X.markers[sid] = X.markers[id] end
		if not src.fx then
			local r = fxWindows.rawFor(id)
			X.fxEdit[sid] = r and table.clone(r) or nil
		end
	end
	return details[sid] and sid or id
end

function X.edsCode(id)
	local it = X.eds.items[id]
	if not it then error("not saved") end
	if it.code and it.code ~= "" then return it.code end
	local sid = X.savedId(id)
	if sid ~= id and details[sid] then return K.buildAnimCode(sid, "all") end
	local list = {}
	for _, e in ipairs(it.fx or {}) do
		local c = X.dec(e)
		if not c.off then list[#list + 1] = c end
	end
	if #list > 0 then return K.genStandaloneFX(list, it.name) end
	error("nothing saved to build a script from")
end

function X.codeEdit(title, text, onSave, onRevert)
	if #text > 190000 then
		out("That script is too big to edit in a text box (" .. #text .. " characters). Use Copy / Export instead.")
		return
	end
	local win = createWindow({
		title = title,
		size = Vector2.new(560, 440),
		pos = UDim2.new(0.5, -280, 0.5, -220),
		minSize = Vector2.new(320, 260),
		miniText = "ED",
	})
	local bar = X.mkBar(win.content, 6, 34)
	local box = Instance.new("TextBox")
	box.Position = UDim2.new(0, 6, 0, 46)
	box.Size = UDim2.new(1, -12, 1, -52)
	box.BackgroundColor3 = C.code
	box.BorderSizePixel = 0
	box.ClearTextOnFocus = false
	box.MultiLine = true
	box.TextWrapped = false
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Top
	box.Font = Enum.Font.Code
	box.TextSize = 14
	box.TextColor3 = C.text
	box.Text = text
	box.Parent = win.content
	X.mkTool(bar, "Save", 60, C.green, function(b)
		onSave(box.Text)
		K.flash(b, "Saved!")
	end)
	X.mkTool(bar, "Copy", 60, C.sel, function(b)
		toClip(box.Text, "the script")
		K.flash(b, "Copied!")
	end)
	X.mkTool(bar, "Run", 54, C.green, function(b)
		local loader = loadstring or load
		local fn, err = loader and loader(box.Text)
		if fn then
			task.spawn(fn)
			K.flash(b, "Ran!")
		else
			out("Script error: " .. tostring(err or "no loadstring"))
			K.flash(b, "Error")
		end
	end)
	if onRevert then
		X.mkTool(bar, "Back to generated", 130, C.btn, function()
			local fresh = onRevert()
			if fresh then box.Text = fresh end
		end)
	end
	return win
end

function X.edsRows(sf)
	local base = 10000
	do
		local lb = K.newButton(sf, string.format("FX Library (%d saved effects) - open", #X.fxlib.order), C.sel)
		lb.Size = UDim2.new(1, -6, 0, 32)
		lb.LayoutOrder = base - 1
		lb.MouseButton1Click:Connect(function() X.libOpen() end)
	end
	local h = Instance.new("TextLabel")
	h.Size = UDim2.new(1, -6, 0, 28)
	h.BackgroundColor3 = C.title
	h.BorderSizePixel = 0
	h.LayoutOrder = base
	h.Text = string.format("  Saved edits (%d) - your edited animations and effects", #X.eds.order)
	h.TextColor3 = C.text
	h.Font = Th.bold
	h.TextSize = 15
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.Parent = sf
	if #X.eds.order == 0 then
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -6, 0, 44)
		l.BackgroundTransparency = 1
		l.LayoutOrder = base + 1
		l.TextWrapped = true
		l.Text = "Nothing yet. Edit an animation or its effects, then press Save in the Anim Editor, FX Editor or Preview window."
		l.TextColor3 = C.sub
		l.Font = Th.font
		l.TextSize = 14
		l.Parent = sf
		return
	end
	for i, id in ipairs(X.eds.order) do
		local it = X.eds.items[id]
		if it then
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -6, 0, 78)
			row.BackgroundColor3 = i % 2 == 1 and C.row1 or C.row2
			row.BorderSizePixel = 0
			row.LayoutOrder = base + i
			row.Parent = sf
			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.new(0, 8, 0, 2)
			lbl.Size = UDim2.new(1, -16, 0, 36)
			lbl.BackgroundTransparency = 1
			lbl.RichText = true
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Font = Th.font
			lbl.TextSize = 15
			lbl.TextColor3 = C.text
			lbl.Text = string.format('<b>%s</b>%s\n<font color="%s">%s%s%s</font>', K.esc(it.name or id), it.code and "  (your edited code)" or "", K.hex(C.sub),
				it.anim and string.format("%.2fs animation", it.anim.length or 0) or "", (it.anim and it.fx) and " + " or "", it.fx and (#it.fx .. " effects") or "")
			lbl.Parent = row
			local bar = X.mkBar(row, 40, 34)
			if it.anim then X.svSelTool(bar, id) end
			X.mkTool(bar, "View code", 82, C.sel, function()
				openViewer("Saved - " .. tostring(it.name), { { name = "Script", get = function(cb) cb(X.edsCode(id)) end } }, 1)
			end)
			X.mkTool(bar, "Edit code", 78, C.sel, function()
				X.codeEdit("Edit code - " .. tostring(it.name), X.edsCode(id), function(text)
					it.code = text
					X.edsWrite()
					X.svRender()
				end, function()
					it.code = nil
					X.edsWrite()
					X.svRender()
					return X.edsCode(id)
				end)
			end)
			X.mkTool(bar, "Copy", 52, C.sel, function(b)
				toClip(X.edsCode(id), "the saved script")
				K.flash(b, "Copied!")
			end)
			X.mkTool(bar, "Rename", 66, C.btn, function() X.renameAnim(id) end)
			X.mkTool(bar, "Export", 62, C.btn, function(b)
				if not writefile then return out("This executor cannot write files.") end
				if makefolder and isfolder and not isfolder("AnimLogger_exports") then pcall(makefolder, "AnimLogger_exports") end
				local fname = string.format("AnimLogger_exports/%s_%s.lua", tostring(it.name):gsub("[^%w]", "_"), tostring(id):match("%d+") or "x")
				local ok = pcall(writefile, fname, Clip.stamp(X.edsCode(id)))
				out(ok and ("Exported to " .. fname .. " in your executor's workspace folder.") or "Export failed.")
				K.flash(b, ok and "Done" or "Fail")
			end)
			X.mkTool(bar, "Load", 50, C.green, function(b)
				X.edsApply(id)
				K.flash(b, "Loaded")
			end)
			X.mkTool(bar, "Edit anim", 80, C.green, function()
				if it.anim then
					X.edsApply(id)
					X.aeOpen(id)
				else
					out("This saved item only has effects. Use Preview or the FX editor.")
				end
			end)
			if tostring(id):find("^combo:") then
				X.mkTool(bar, "Combo tools", 96, C.sel, function() X.cmbResult(id) end)
			end
			X.mkTool(bar, "Preview", 66, C.green, function()
				X.edsApply(id)
				X.pvOpen(id, { id = id, name = it.name })
			end)
			X.mkTool(bar, "Anim Edit", 76, C.btn, function()
				X.edsApply(id)
				X.aeOpen(id)
			end)
			X.mkTool(bar, "FX Edit", 66, C.btn, function()
				X.edsApply(id)
				X.edOpen(id)
			end)
			if it.fx and #it.fx > 0 then X.mkTool(bar, "Public SFX", 88, C.green, function(b2) X.pubSfx.fixItem(id, b2) end) end
			if it.fx and #it.fx > 0 then X.mkTool(bar, "Swap SFX", 80, C.btn, function()
				local src, commit = X.pubSfx.itemOps(id)
				X.pubSfx.openManual(it.name or id, src, commit)
			end) end
			X.mkTool(bar, "3D", 40, C.btn, function()
				X.edsApply(id)
				X.v3Open(id)
			end)
			X.mkTool(bar, "Delete", 58, C.danger, function()
				X.eds.items[id] = nil
				table.remove(X.eds.order, table.find(X.eds.order, id))
				X.edsWrite()
				X.svRender()
			end)
		end
	end
end

-- ===== Public SFX finder =====
-- Finds recorded sounds that cannot load here (private / blocked audio) and swaps in public audio
-- that loads for everyone, picked by name and closest length. Works on saved anims and saved edits.
X.pubSfx = { cache = {}, miss = {} }

function X.pubSfx.request(url)
	local rq = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)
	if not rq then return nil, "this executor has no http request" end
	local ok, res = pcall(rq, { Url = url, Method = "GET", Headers = { ["Accept"] = "application/json" } })
	if not ok or type(res) ~= "table" then return nil, "request failed" end
	if not (res.Success or res.StatusCode == 200) then return nil, "http " .. tostring(res.StatusCode) end
	local okJ, data = pcall(function() return game:GetService("HttpService"):JSONDecode(res.Body) end)
	if not okJ then return nil, "bad reply" end
	return data
end

-- true when the sound loads here, plus its length
function X.pubSfx.probe(id, timeout)
	local s = Instance.new("Sound")
	s:SetAttribute("_LoggerClone", true)
	s:SetAttribute("_Replay", true)
	s.Volume = 0
	s.SoundId = id
	s.Parent = game:GetService("SoundService")
	local t0 = os.clock()
	while os.clock() - t0 < (timeout or 3) and not (s.IsLoaded and s.TimeLength > 0) do task.wait(0.1) end
	local ok, len = (s.IsLoaded and s.TimeLength > 0), s.TimeLength
	pcall(function() s:Destroy() end)
	return ok, len
end

function X.pubSfx.soundId(ev)
	if ev.kind ~= "sfx" or type(ev.props) ~= "table" then return nil end
	for _, kv in ipairs(ev.props) do
		if kv[1] == "SoundId" then
			local id = (tostring(kv[2]):gsub('"', ""))
			if id == "" or id:find("^rbxasset://") or id == "rbxassetid://0" then return nil end
			return id
		end
	end
end

function X.pubSfx.speedOf(ev)
	for _, kv in ipairs(ev.props or {}) do
		if kv[1] == "PlaybackSpeed" then return math.max(tonumber(kv[2]) or 1, 0.1) end
	end
	return 1
end

function X.pubSfx.keywords(name)
	local base = tostring(name or "")
	base = base:gsub("(%l)(%u)", "%1 %2")
	base = base:gsub("[_%-%.%d]+", " ")
	base = base:gsub("%s+", " ")
	base = base:match("^%s*(.-)%s*$") or ""
	local kws = {}
	if #base >= 3 and base:lower() ~= "sound" then
		kws[#kws + 1] = base
		kws[#kws + 1] = base .. " sound effect"
	end
	kws[#kws + 1] = "sound effect"
	return kws
end

function X.pubSfx.search(keyword)
	local url = "https://apis.roblox.com/toolbox-service/v1/marketplace/3?keyword="
		.. game:GetService("HttpService"):UrlEncode(keyword) .. "&num=20&pageNumber=0&sortType=Relevance"
	local data, err = X.pubSfx.request(url)
	if not data then return nil, err end
	local ids = {}
	for _, it in ipairs(data.data or {}) do
		if it.id then ids[#ids + 1] = it.id end
	end
	return ids
end

function X.pubSfx.findFor(name, target)
	local lastErr
	for _, kw in ipairs(X.pubSfx.keywords(name)) do
		local ids, err = X.pubSfx.search(kw)
		lastErr = err or lastErr
		if ids and #ids > 0 then
			local n = math.min(#ids, 10)
			local res, pending = {}, n
			for i = 1, n do
				task.spawn(function()
					local ok, len = X.pubSfx.probe("rbxassetid://" .. ids[i], 3)
					res[i] = { id = ids[i], ok = ok, len = len }
					pending -= 1
				end)
			end
			local t0 = os.clock()
			while pending > 0 and os.clock() - t0 < 6 do task.wait(0.1) end
			local best, bestScore
			for i = 1, n do
				local r = res[i]
				if r and r.ok then
					local score = target and math.abs(r.len - target) or i
					if not bestScore or score < bestScore then best, bestScore = r.id, score end
				end
			end
			if best then return "rbxassetid://" .. best end
		end
	end
	return nil, lastErr
end

-- returns { [oldId] = newId } for every recorded sound that cannot play here and has a public match
function X.pubSfx.scan(list, status)
	status = status or function() end
	local groups, order = {}, {}
	for _, ev in ipairs(list or {}) do
		local id = X.pubSfx.soundId(ev)
		if id then
			if not groups[id] then
				groups[id] = { name = ev.name, target = ev.dur and (ev.dur * X.pubSfx.speedOf(ev)) or nil }
				order[#order + 1] = id
			end
		end
	end
	local map, failed, total = {}, {}, #order
	if total == 0 then return map, failed, 0, 0 end
	local blocked, pending, done = {}, total, 0
	status("Checking 0/" .. total)
	for _, id in ipairs(order) do
		if X.pubSfx.cache[id] then
			blocked[id] = true
			pending -= 1
		else
			task.spawn(function()
				local ok = X.pubSfx.probe(id, 3)
				if not ok then blocked[id] = true end
				done += 1
				pending -= 1
				status("Checking " .. done .. "/" .. total)
			end)
		end
	end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < 10 do task.wait(0.1) end
	local nPriv = 0
	for _, id in ipairs(order) do
		if blocked[id] then
			nPriv += 1
			status("Searching " .. nPriv)
			local g = groups[id]
			local new = X.pubSfx.cache[id]
			if not new then
				local err
				new, err = X.pubSfx.findFor(g.name, g.target)
				if new then
					X.pubSfx.cache[id] = new
				else
					failed[#failed + 1] = { id = id, name = g.name, err = err }
				end
			end
			if new then map[id] = new end
		end
	end
	return map, failed, total, nPriv
end

function X.pubSfx.apply(list, map)
	local n = 0
	for _, ev in ipairs(list or {}) do
		local id = X.pubSfx.soundId(ev)
		local new = id and map[id]
		if new then
			for _, kv in ipairs(ev.props) do
				if kv[1] == "SoundId" then
					kv[2] = string.format("%q", new)
					ev.pubFrom = ev.pubFrom or id
					n += 1
				end
			end
		end
	end
	return n
end

function X.pubSfx.cloneList(list)
	local out2 = {}
	for i, e in ipairs(list or {}) do
		local c = table.clone(e)
		if type(e.props) == "table" then
			c.props = {}
			for k, kv in ipairs(e.props) do c.props[k] = table.clone(kv) end
		end
		out2[i] = c
	end
	return out2
end

function X.pubSfx.report(map, failed, total, nPriv, applied)
	if total == 0 then return out("Public SFX: no recorded sounds in this one.") end
	if nPriv == 0 then return out("Public SFX: all " .. total .. " sounds already play here. Nothing to change.") end
	for old, new in pairs(map) do
		out("Public SFX: " .. tostring(old):gsub("rbxassetid://", "") .. " -> " .. tostring(new):gsub("rbxassetid://", ""))
	end
	for _, f in ipairs(failed) do
		out("Public SFX: no public match for \"" .. tostring(f.name) .. "\" (" .. tostring(f.id):gsub("rbxassetid://", "") .. ")" .. (f.err and (" - " .. f.err) or ""))
	end
	out(string.format("Public SFX: %d private, %d replaced (%d events), %d without a match.", nPriv, nPriv - #failed, applied or 0, #failed))
end

-- one button for any place: getList() gives the events, setList(list, map) stores the result
function X.pubSfx.button(btn, getList, commit)
	if btn:GetAttribute("busy") then return end
	btn:SetAttribute("busy", true)
	local old = btn.Text
	task.spawn(function()
		local ok, err = pcall(function()
			local list = getList()
			if not list or #list == 0 then
				btn.Text = "No SFX"
				return
			end
			local map, failed, total, nPriv = X.pubSfx.scan(list, function(t) if btn.Parent then btn.Text = t end end)
			local applied = 0
			if next(map) then applied = commit(map) or 0 end
			X.pubSfx.report(map, failed, total, nPriv, applied)
			btn.Text = (nPriv == 0 and "All public") or (applied > 0 and ("Fixed " .. applied)) or "No match"
		end)
		if not ok then
			out("Public SFX error: " .. tostring(err))
			btn.Text = "Error"
		end
		task.wait(2.5)
		if btn.Parent then
			btn.Text = old
			btn:SetAttribute("busy", nil)
		end
	end)
end

function X.pubSfx.itemOps(id)
	local it = X.eds.items[id]
	local function decoded()
		local list = {}
		for i, e in ipairs((it and it.fx) or {}) do list[i] = X.dec(e) end
		return list
	end
	local function commit(map)
		if not it then return 0 end
		local list = decoded()
		local n = X.pubSfx.apply(list, map)
		local enc = {}
		for i, e in ipairs(list) do enc[i] = X.enc(e) end
		it.fx = enc
		if it.code and it.code ~= "" then
			for old, new in pairs(map) do
				local pat = old:gsub("%p", "%%%0")
				it.code = it.code:gsub(pat, (new:gsub("%%", "%%%%")))
			end
		end
		if X.kept[id] then
			X.kept[id].fx = enc
			X.keptDirty = true
		end
		local sid = id .. "#saved"
		if X.fxEdit[sid] then
			local fresh = {}
			for i, e in ipairs(enc) do fresh[i] = X.dec(e) end
			X.fxEdit[sid] = fresh
		end
		if X.fxEdit[id] then X.pubSfx.apply(X.fxEdit[id], map) end
		X.edsWrite()
		return n
	end
	return decoded, commit
end

function X.pubSfx.savedOps(id)
	local function source()
		local sid = X.savedId(id)
		return X.fxEdit[sid] or X.fxEdit[id] or fxWindows.rawFor(id) or fxWindows.rawFor(sid)
	end
	local function commit(map)
		local sid = X.savedId(id)
		local list = X.pubSfx.cloneList(source())
		local n = X.pubSfx.apply(list, map)
		X.fxEdit[id] = list
		if sid ~= id then X.fxEdit[sid] = list end
		local src = X.kept[id]
		if src and src.fx then
			local enc = {}
			for i, e in ipairs(list) do enc[i] = X.enc(e) end
			src.fx = enc
			X.keptDirty = true
			local it = X.eds.items[id]
			if it then
				it.fx = enc
				X.edsWrite()
			end
		end
		return n
	end
	return source, commit
end

function X.pubSfx.editorOps()
	local E = X.ed
	local function source() return E and E.events or {} end
	local function commit(map)
		local n = 0
		if X.ed ~= E then return 0 end
		X.edChange(function() n = X.pubSfx.apply(E.events, map) end)
		return n
	end
	return source, commit
end

function X.pubSfx.fixItem(id, btn) X.pubSfx.button(btn, X.pubSfx.itemOps(id)) end
function X.pubSfx.fixSaved(id, btn) X.pubSfx.button(btn, X.pubSfx.savedOps(id)) end
function X.pubSfx.fixEditor(btn) X.pubSfx.button(btn, X.pubSfx.editorOps()) end

function X.pubSfx.normId(text)
	local s = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if s:match("^%d+$") then return "rbxassetid://" .. s end
	local n = s:match("^rbxassetid://(%d+)$") or s:match("^https?://.-/asset/%?id=(%d+)") or s:match("[?&]id=(%d+)")
	if n then return "rbxassetid://" .. n end
	return nil
end

-- manual swap window: every recorded sound with a box for the audio id you want instead
function X.pubSfx.openManual(title, getList, commit)
	local list = getList()
	local groups, order = {}, {}
	for _, ev in ipairs(list or {}) do
		local id = X.pubSfx.soundId(ev)
		if id then
			local g = groups[id]
			if not g then
				g = { name = ev.name, n = 0, target = ev.dur and (ev.dur * X.pubSfx.speedOf(ev)) or nil }
				groups[id] = g
				order[#order + 1] = id
			end
			g.n += 1
		end
	end
	if #order == 0 then return out("Swap SFX: no recorded sounds in this one.") end
	local win = createWindow({
		title = "Swap SFX - " .. tostring(title):sub(1, 30),
		size = Vector2.new(470, 400),
		pos = UDim2.new(0.5, -235, 0.5, -200),
		minSize = Vector2.new(330, 240),
		miniText = "SW",
	})
	local info = Instance.new("TextLabel")
	info.Position = UDim2.new(0, 6, 0, 4)
	info.Size = UDim2.new(1, -12, 0, 34)
	info.BackgroundTransparency = 1
	info.TextWrapped = true
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextYAlignment = Enum.TextYAlignment.Top
	info.Font = Th.font
	info.TextSize = 14
	info.TextColor3 = C.sub
	info.Text = "Type the audio id you want for each sound (a number or rbxassetid://). Find = search a public one. Test = hear it. Apply = swap it in."
	info.Parent = win.content
	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.new(0, 4, 0, 42)
	scroll.Size = UDim2.new(1, -8, 1, -46)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.Parent = win.content
	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 4)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = scroll

	for i, oldId in ipairs(order) do
		local g = groups[oldId]
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -6, 0, 74)
		row.BackgroundColor3 = i % 2 == 1 and C.row1 or C.row2
		row.BorderSizePixel = 0
		row.LayoutOrder = i
		row.Parent = scroll
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.new(0, 6, 0, 2)
		lbl.Size = UDim2.new(1, -12, 0, 22)
		lbl.BackgroundTransparency = 1
		lbl.RichText = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Font = Th.font
		lbl.TextSize = 14
		lbl.TextColor3 = C.text
		local shortId = tostring(oldId):gsub("rbxassetid://", "")
		local function setHead(state)
			lbl.Text = string.format("<b>%s</b>  x%d   <font color=\"%s\">%s  %s</font>", K.esc(tostring(g.name)), g.n, K.hex(C.sub), K.esc(shortId), state)
		end
		setHead("checking...")
		lbl.Parent = row
		task.spawn(function()
			local ok = X.pubSfx.probe(oldId, 3)
			if lbl.Parent then setHead(ok and "(plays here)" or "(private / blocked here)") end
		end)
		local box = X.mkBox(row, 150, "", "new audio id")
		box.Position = UDim2.new(0, 6, 0, 28)
		local bar = Instance.new("Frame")
		bar.BackgroundTransparency = 1
		bar.Position = UDim2.new(0, 162, 0, 28)
		bar.Size = UDim2.new(1, -168, 0, 28)
		bar.Parent = row
		local bl = Instance.new("UIListLayout")
		bl.FillDirection = Enum.FillDirection.Horizontal
		bl.Padding = UDim.new(0, 3)
		bl.Parent = bar
		local status = Instance.new("TextLabel")
		status.Position = UDim2.new(0, 6, 0, 58)
		status.Size = UDim2.new(1, -12, 0, 14)
		status.BackgroundTransparency = 1
		status.TextXAlignment = Enum.TextXAlignment.Left
		status.Font = Th.font
		status.TextSize = 12
		status.TextColor3 = C.sub
		status.Text = ""
		status.Parent = row
		local function say(t) if status.Parent then status.Text = t end end
		local function typed()
			local id = X.pubSfx.normId(box.Text)
			if not id then say("Type a number or rbxassetid://number.") end
			return id
		end
		X.mkTool(bar, "Find", 46, C.sel, function(b)
			if b:GetAttribute("busy") then return end
			b:SetAttribute("busy", true)
			say("Searching public audio...")
			task.spawn(function()
				local new, err = X.pubSfx.findFor(g.name, g.target)
				if new then
					box.Text = (new:gsub("rbxassetid://", ""))
					say("Found one. Press Test to hear it, Apply to use it.")
				else
					say("No public match" .. (err and (" (" .. tostring(err) .. ")") or "") .. ".")
				end
				b:SetAttribute("busy", nil)
			end)
		end)
		X.mkTool(bar, "Test", 46, C.btn, function(b)
			local id = typed()
			if not id then return end
			if b:GetAttribute("busy") then return end
			b:SetAttribute("busy", true)
			say("Loading...")
			task.spawn(function()
				local ok, len = X.pubSfx.probe(id, 4)
				if ok then
					local s = Instance.new("Sound")
					s:SetAttribute("_LoggerClone", true)
					s:SetAttribute("_Replay", true)
					s.SoundId = id
					s.Volume = 1
					s.Parent = game:GetService("SoundService")
					s:Play()
					game:GetService("Debris"):AddItem(s, math.min(len + 0.5, 8))
					say(string.format("Plays here (%.2fs)%s.", len, g.target and string.format(", original ~%.2fs", g.target) or ""))
				else
					say("That one does not load here (private or wrong id).")
				end
				b:SetAttribute("busy", nil)
			end)
		end)
		X.mkTool(bar, "Apply", 52, C.green, function(b)
			local id = typed()
			if not id then return end
			if b:GetAttribute("busy") then return end
			b:SetAttribute("busy", true)
			say("Checking...")
			task.spawn(function()
				local ok = X.pubSfx.probe(id, 4)
				if not ok then
					say("Not applied: that audio does not load here.")
				else
					local okC, n = pcall(commit, { [oldId] = id })
					if okC and (n or 0) > 0 then
						X.pubSfx.cache[oldId] = id
						say("Swapped " .. n .. " event" .. (n == 1 and "" or "s") .. " to " .. id:gsub("rbxassetid://", "") .. ".")
						out("Swap SFX: " .. shortId .. " -> " .. tostring(id):gsub("rbxassetid://", ""))
					else
						say(okC and "Nothing changed." or ("Error: " .. tostring(n)))
					end
				end
				b:SetAttribute("busy", nil)
			end)
		end)
	end
	return win
end

X.FXLIB_FILE = "AnimLogger_fxlib.json"
X.fxlib = { items = {}, order = {} }

function X.libLoad()
	if not (isfile and readfile) then return end
	local ok, data = pcall(function()
		if isfile(X.FXLIB_FILE) then return HttpService:JSONDecode(readfile(X.FXLIB_FILE)) end
	end)
	if not (ok and type(data) == "table" and type(data.items) == "table") then return end
	for key, it in pairs(data.items) do
		if type(it) == "table" and type(it.evs) == "table" then
			X.fxlib.items[key] = it
			X.fxlib.order[#X.fxlib.order + 1] = key
		end
	end
	table.sort(X.fxlib.order, function(a, b)
		local ta, tb = X.fxlib.items[a].t or 0, X.fxlib.items[b].t or 0
		if ta ~= tb then return ta > tb end
		return a < b
	end)
end

function X.libWrite()
	if not writefile then return false end
	local ok, json = pcall(function() return HttpService:JSONEncode({ v = 1, items = X.fxlib.items }) end)
	if not ok then return false end
	return (pcall(writefile, X.FXLIB_FILE, json))
end

function X.libSave(evs, name, btn)
	local function say(t)
		if btn and btn.Parent then K.flash(btn, t) end
	end
	local t0 = math.huge
	for _, e in ipairs(evs or {}) do
		if type(e) == "table" and e.kind then t0 = math.min(t0, e.t or 0) end
	end
	local list = {}
	for _, e in ipairs(evs or {}) do
		if type(e) == "table" and e.kind then
			local ok, enc = pcall(X.enc, e)
			if ok and type(enc) == "table" then
				enc.t = math.max((e.t or 0) - t0, 0)
				enc.off = nil
				list[#list + 1] = enc
			end
		end
	end
	if #list == 0 then
		out("Nothing to save to the FX library.")
		return say("Nothing")
	end
	if #X.fxlib.order >= 600 then
		out("The FX library is full (600). Delete some first.")
		return say("Full")
	end
	X.libN = (X.libN or 0) + 1
	local key = string.format("fx%d_%d", os.time(), X.libN)
	while X.fxlib.items[key] do
		X.libN += 1
		key = string.format("fx%d_%d", os.time(), X.libN)
	end
	if not name or name == "" then
		local title = X.evLines(evs[1])
		name = tostring(title)
		if #list > 1 then name = name .. string.format(" (+%d more)", #list - 1) end
	end
	local it = { key = key, name = tostring(name):sub(1, 70), t = os.time(), evs = list }
	X.fxlib.items[key] = it
	table.insert(X.fxlib.order, 1, key)
	local wrote = X.libWrite()
	out(string.format("Saved \"%s\" to the FX library (%d effect%s).%s", it.name, #list, #list == 1 and "" or "s",
		wrote and "" or " This executor cannot write files, so it only lasts until you close the game."))
	say("In library")
	if X.libList and X.libList.Parent then pcall(X.libRender) end
	if X.svReady then pcall(X.svRender) end
end

function X.libEvents(it, T)
	local list = {}
	for _, sv in ipairs(it.evs) do
		local c = X.dec(sv)
		c.t = math.max((T or 0) + (c.t or 0), 0)
		list[#list + 1] = c
	end
	return list
end

function X.libAdd(it, T, btn)
	local E = X.ed
	if not E then
		if btn and btn.Parent then K.flash(btn, "Open FX editor") end
		return out("Open the FX editor of the animation you want first (Animations tab or Saved tab > FX Edit), then press Add.")
	end
	local list = X.libEvents(it, T)
	X.edChange(function()
		for _, c in ipairs(list) do table.insert(E.events, c) end
		E.sel = list[#list]
	end)
	out(string.format("Added \"%s\" to %s at %.2fs.", it.name, K.animName(E.id), tonumber(T) or 0))
	if btn and btn.Parent then K.flash(btn, "Added") end
end

function X.libRender()
	local sf = X.libList
	if not (sf and sf.Parent) then return end
	for _, ch in ipairs(sf:GetChildren()) do
		if ch:IsA("GuiObject") then ch:Destroy() end
	end
	local q = (X.libSearch and X.libSearch.Text or ""):lower()
	local shown = 0
	for _, key in ipairs(X.fxlib.order) do
		local it = X.fxlib.items[key]
		if it then
			local hay = tostring(it.name) .. " "
			local nv, ns, no, nc = 0, 0, 0, 0
			for _, e in ipairs(it.evs) do
				hay = hay .. tostring(e.name) .. " " .. tostring(e.class or "") .. " " .. tostring(e.kind) .. " "
				for _, pr in ipairs(e.props or {}) do hay = hay .. tostring(pr[2]) .. " " end
				if e.kind == "vfx" then nv += 1 elseif e.kind == "sfx" then ns += 1 elseif e.kind == "obj" or e.kind == "gui" then no += 1 else nc += 1 end
			end
			hay = hay:lower()
			local ok = true
			for w in q:gmatch("%S+") do
				if not hay:find(w, 1, true) then
					ok = false
					break
				end
			end
			if ok then
				shown += 1
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -6, 0, 78)
				row.BackgroundColor3 = shown % 2 == 1 and C.row1 or C.row2
				row.BorderSizePixel = 0
				row.LayoutOrder = shown
				row.Parent = sf
				local lbl = Instance.new("TextLabel")
				lbl.Position = UDim2.new(0, 8, 0, 2)
				lbl.Size = UDim2.new(1, -16, 0, 36)
				lbl.BackgroundTransparency = 1
				lbl.RichText = true
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.Font = Th.font
				lbl.TextSize = 15
				lbl.TextColor3 = C.text
				lbl.Text = string.format('<b>%s</b>\n<font color="%s">%d VFX  %d SFX  %d OBJ  %d CAM</font>', K.esc(it.name), K.hex(C.sub), nv, ns, no, nc)
				lbl.Parent = row
				local bar = X.mkBar(row, 40, 34)
				X.mkTool(bar, "Add", 50, C.green, function(b)
					X.libAdd(it, tonumber(X.libStart and X.libStart.Text) or 0, b)
				end)
				X.mkTool(bar, "Run", 46, C.green, function() K.runEvents(X.libEvents(it, 0), it.name) end)
				X.mkTool(bar, "Copy", 52, C.sel, function(b)
					toClip(K.genStandaloneFX(X.libEvents(it, 0), it.name), "the FX script")
					K.flash(b, "Copied!")
				end)
				if nv > 0 then
					X.mkTool(bar, "Edit VFX", 70, C.sel, function()
						local evs = X.libEvents(it, 0)
						X.vfxEd.fromEvents(evs, function()
							local new = {}
							for _, c in ipairs(evs) do new[#new + 1] = X.enc(c) end
							it.evs = new
							X.libWrite()
							X.libRender()
						end)
					end)
				end
				X.mkTool(bar, "Rename", 66, C.btn, function()
					X.prompt("Rename FX", it.name, function(text)
						local nv2 = tostring(text):match("^%s*(.-)%s*$")
						if nv2 == "" then return end
						it.name = nv2:sub(1, 70)
						X.libWrite()
						X.libRender()
					end)
				end)
				X.mkTool(bar, "Delete", 58, C.danger, function()
					X.fxlib.items[key] = nil
					local i = table.find(X.fxlib.order, key)
					if i then table.remove(X.fxlib.order, i) end
					X.libWrite()
					X.libRender()
					if X.svReady then pcall(X.svRender) end
				end)
			end
		end
	end
	if shown == 0 then
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -6, 0, 70)
		l.BackgroundTransparency = 1
		l.TextWrapped = true
		l.Text = #X.fxlib.order == 0 and "The library is empty. Press \"To lib\" on an effect in the FX editor, or \"To library\" on a row in the VFX / SFX / OBJ / Search tabs."
			or "No saved effect matches your search."
		l.TextColor3 = C.sub
		l.Font = Th.font
		l.TextSize = 15
		l.Parent = sf
	end
end

function X.libOpen()
	if X.libWin then pcall(function() X.libWin.destroy() end) end
	local win = createWindow({
		title = "FX Library",
		size = Vector2.new(480, 420),
		pos = UDim2.new(0.5, -240, 0.5, -210),
		minSize = Vector2.new(320, 260),
		miniText = "LIB",
		onClose = function() X.libWin = nil end,
	})
	X.libWin = win
	local c = win.content
	local bar = X.mkBar(c, 6, 34)
	X.mkLabel(bar, "Add at", 46)
	X.libStart = X.mkBox(bar, 60, "0", "sec")
	X.libSearch = X.mkBox(bar, 170, "", "Search library...")
	X.mkTool(bar, "Open FX editor", 110, C.sel, function()
		local P = X.pv
		local id = (X.ed and X.ed.id) or (P and P.id) or (X.lastAnim and X.lastAnim.id)
		if id then X.edOpen(id) else out("Play an animation first, or open an animation's FX editor from the Animations / Saved tab.") end
	end)
	X.libList = newList(c, UDim2.new(0, 6, 0, 46), UDim2.new(1, -12, 1, -52))
	X.libSearch:GetPropertyChangedSignal("Text"):Connect(function() X.libRender() end)
	X.libRender()
end

X.libLoad()

function X.v3Close()
	local V = X.v3
	X.v3 = nil
	if not V then return end
	V.alive = false
	for _, c in ipairs(V.conns) do pcall(function() c:Disconnect() end) end
	pcall(X.v3World, V, false)
	pcall(function() V.win.destroy() end)
end

function X.v3World(V, on)
	local cam = workspace.CurrentCamera
	if on and not V.world and cam then
		V.world = true
		V.old = { cam.CameraType, cam.CameraSubject, cam.FieldOfView }
		cam.CameraType = Enum.CameraType.Scriptable
		V.vp.Visible = false
		local ov = Instance.new("TextButton")
		ov.AutoButtonColor = false
		ov.Text = ""
		ov.BackgroundTransparency = 1
		ov.BorderSizePixel = 0
		ov.Size = UDim2.new(1, 0, 1, 0)
		ov.ZIndex = 0
		ov.Active = true
		ov.Parent = gui
		V.ov = ov
		V.bindDrag(ov)
	elseif not on and V.world then
		V.world = false
		if cam and V.old then
			cam.CameraType = V.old[1]
			if V.old[2] and V.old[2].Parent then cam.CameraSubject = V.old[2] end
			cam.FieldOfView = V.old[3]
		end
		if V.ov then V.ov:Destroy() end
		V.ov = nil
		if V.vp.Parent then V.vp.Visible = true end
	end
end

function X.hostDex3D(title, onClose)
	local R = getgenv().__RPP
	local MV = R and R.ModelViewer
	local w = MV and MV.Window
	if not (w and w.GuiElems and w.GuiElems.Content) then return nil end
	pcall(function() if MV.StopViewModel then MV.StopViewModel() end end)
	pcall(function() w:Show() end)
	pcall(function()
		if w.GuiElems.Main.AbsoluteSize.Y < 340 then w:Resize(400, 440) end
	end)
	local content = w.GuiElems.Content
	local hidden = {}
	for _, c in ipairs(content:GetChildren()) do
		if c:IsA("GuiObject") and c.Visible then
			hidden[#hidden + 1] = c
			c.Visible = false
		end
	end
	local holder = Instance.new("Frame")
	holder.Name = "RecorderHost"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 1, 0)
	holder.Parent = content
	pcall(function() w:SetTitle(title) end)
	local win = { content = holder, frame = w.GuiElems.Main }
	local dead = false
	function win.destroy()
		if dead then return end
		dead = true
		pcall(function() holder:Destroy() end)
		for _, c in ipairs(hidden) do
			if c.Parent then c.Visible = true end
		end
		pcall(function() w:SetTitle("3D Preview") end)
	end
	function win.setMinimized(v)
		if v then pcall(function() w:Hide() end) else pcall(function() w:Show() end) end
	end
	task.spawn(function()
		task.wait(0.5)
		while not dead and Run.alive do
			if w.Closed == true or not holder.Parent then
				pcall(onClose)
				return
			end
			task.wait(0.4)
		end
	end)
	return win
end

function X.v3Open(id)
	local P = X.tpEnsure(id)
	if not P then return end
	X.v3Close()
	local win
	if getgenv and getgenv().__RPP then win = X.hostDex3D("3D Viewer - " .. K.animName(id), function() X.v3Close() end) end
	if not win then
		win = createWindow({
			title = "3D Viewer - " .. K.animName(id),
			size = Vector2.new(400, 440),
			pos = UDim2.new(0.5, -200, 0.5, -220),
			minSize = Vector2.new(300, 330),
			miniText = "3D",
			onClose = function() X.v3Close() end,
		})
	end
	local V = { id = id, win = win, conns = {}, alive = true, yaw = math.pi, pitch = 0.2, ui = {}, spin = false }
	X.v3 = V
	local content = win.content

	local vp = Instance.new("ViewportFrame")
	vp.Position = UDim2.new(0, 6, 0, 6)
	vp.Size = UDim2.new(1, -12, 1, -112)
	vp.BackgroundColor3 = Color3.fromRGB(26, 28, 34)
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(150, 150, 160)
	vp.LightColor = Color3.fromRGB(255, 250, 240)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.6)
	vp.Active = true
	vp.Parent = content
	V.vp = vp
	local wm = Instance.new("WorldModel")
	wm.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 45
	cam.Parent = vp
	vp.CurrentCamera = cam

	local src = P.rig
	local was = src.Archivable
	src.Archivable = true
	local model = src:Clone()
	src.Archivable = was
	if not model then
		X.v3Close()
		return out("3D viewer: could not copy the dummy")
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Animator") or d:IsA("BillboardGui") or VFX_CLASSES[d.ClassName] then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root then
		X.v3Close()
		return out("3D viewer: the dummy has no root part")
	end
	model:PivotTo(CFrame.new(0, 0, 0))
	model.Parent = wm

	local all, offsets, srcMap = {}, {}, {}
	for _, d in ipairs(src:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part1 then srcMap[d.Name .. ">" .. d.Part1.Name] = d end
	end
	for _, d in ipairs(model:GetDescendants()) do
		if (d:IsA("Motor6D") or d:IsA("Weld")) and d.Part0 and d.Part1 then
			all[#all + 1] = d
		elseif d:IsA("WeldConstraint") and d.Part0 and d.Part1 then
			offsets[d] = d.Part0.CFrame:ToObjectSpace(d.Part1.CFrame)
			all[#all + 1] = d
		end
	end
	local done, ordered, pending = { [root] = true }, {}, all
	local progress = true
	while progress and #pending > 0 do
		progress = false
		local rest = {}
		for _, j in ipairs(pending) do
			if done[j.Part0] then
				if not done[j.Part1] then
					ordered[#ordered + 1] = j
					done[j.Part1] = true
				end
				progress = true
			else
				rest[#rest + 1] = j
			end
		end
		pending = rest
	end
	local srcOf = {}
	for _, j in ipairs(ordered) do
		if j:IsA("Motor6D") then srcOf[j] = srcMap[j.Name .. ">" .. j.Part1.Name] end
	end

	local bbCF, bbSize = model:GetBoundingBox()
	V.focus = bbCF.Position
	V.dist = math.max(bbSize.Magnitude * 1.3, 6)
	V.dist0 = V.dist
	local floor = Instance.new("Part")
	floor.Shape = Enum.PartType.Cylinder
	floor.Anchored = true
	floor.CanCollide = false
	floor.Material = Enum.Material.SmoothPlastic
	floor.Color = Color3.fromRGB(52, 56, 68)
	floor.Size = Vector3.new(0.15, bbSize.Magnitude * 1.6, bbSize.Magnitude * 1.6)
	floor.CFrame = CFrame.new(bbCF.Position.X, bbCF.Position.Y - bbSize.Y / 2 - 0.08, bbCF.Position.Z) * CFrame.Angles(0, 0, math.pi / 2)
	floor.Parent = wm

	local clones = {}
	local function mirror(base)
		for real, c in pairs(clones) do
			if not real.Parent then
				c.model:Destroy()
				clones[real] = nil
			end
		end
		for _, o in ipairs(workspace:GetChildren()) do
			if o:IsA("Model") and o:GetAttribute("_Replay") and not clones[o] then
				local okC, cl = pcall(function() return o:Clone() end)
				if okC and cl then
					local pairsList, ra, ca = {}, o:GetDescendants(), cl:GetDescendants()
					for i2, d in ipairs(ra) do
						if d:IsA("BasePart") and ca[i2] and ca[i2]:IsA("BasePart") then
							ca[i2].Anchored = true
							pairsList[#pairsList + 1] = { d, ca[i2] }
						end
					end
					cl.Parent = wm
					clones[o] = { model = cl, parts = pairsList }
				end
			end
		end
		for real, c in pairs(clones) do
			for _, pr in ipairs(c.parts) do
				if pr[1].Parent then pr[2].CFrame = base * pr[1].CFrame end
			end
		end
	end

	local function orbit(rootCF, focusOffset)
		return rootCF * CFrame.new(focusOffset) * CFrame.Angles(0, V.yaw, 0) * CFrame.Angles(-V.pitch, 0, 0) * CFrame.new(0, 0, V.dist)
	end
	table.insert(V.conns, RunService.RenderStepped:Connect(function(dt)
		if not V.alive then return end
		local rig = X.pv and X.pv.rig
		if not (rig and rig.Parent) then return X.v3Close() end
		if V.spin and not V.dragging then V.yaw += dt * 0.8 end
		for _, j in ipairs(ordered) do
			local p0, p1 = j.Part0, j.Part1
			if j:IsA("Motor6D") then
				local sm = srcOf[j]
				local tr = (sm and sm.Parent) and sm.Transform or j.Transform
				j.Transform = tr
				p1.CFrame = p0.CFrame * j.C0 * tr * j.C1:Inverse()
			elseif j:IsA("Weld") then
				p1.CFrame = p0.CFrame * j.C0 * j.C1:Inverse()
			else
				p1.CFrame = p0.CFrame * offsets[j]
			end
		end
		local srcRoot = rig:FindFirstChild("HumanoidRootPart")
		if srcRoot then pcall(mirror, root.CFrame * srcRoot.CFrame:Inverse()) end
		cam.CFrame = orbit(CFrame.new(V.focus), Vector3.zero)
		if V.world and srcRoot then
			local wc = workspace.CurrentCamera
			if wc then
				wc.CameraType = Enum.CameraType.Scriptable
				wc.FieldOfView = 55
				wc.CFrame = orbit(srcRoot.CFrame, Vector3.new(0, 0.5, 0))
			end
		end
	end))

	function V.bindDrag(obj)
		obj.InputBegan:Connect(function(input)
			if not K.isPress(input) then return end
			V.dragging = true
			local last = input.Position
			local conn
			conn = UserInputService.InputChanged:Connect(function(i2)
				if not isMove(i2) or V.pinching then return end
				local d = i2.Position - last
				last = i2.Position
				V.yaw -= d.X * 0.012
				V.pitch = math.clamp(V.pitch + d.Y * 0.012, -1.45, 1.45)
			end)
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					conn:Disconnect()
					V.dragging = false
				end
			end)
		end)
		obj.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseWheel then
				V.dist = math.clamp(V.dist * (1 - input.Position.Z * 0.1), 1.5, 200)
			end
		end)
	end
	V.bindDrag(vp)
	local lastScale = 1
	table.insert(V.conns, UserInputService.TouchPinch:Connect(function(positions, scale, _, state)
		local c = Vector2.zero
		for _, p in ipairs(positions) do c += p end
		if #positions > 0 then c /= #positions end
		local ap, as = vp.AbsolutePosition, vp.AbsoluteSize
		local inside = V.world or (c.X >= ap.X and c.X <= ap.X + as.X and c.Y >= ap.Y and c.Y <= ap.Y + as.Y)
		if not inside then return end
		if state == Enum.UserInputState.Begin then
			V.pinching, lastScale = true, 1
		elseif state == Enum.UserInputState.Change then
			V.dist = math.clamp(V.dist / math.max(scale / lastScale, 0.2), 1.5, 200)
			lastScale = scale
		else
			V.pinching = false
		end
	end))

	V.scrub = X.mkScrub(content, UDim2.new(0, 6, 1, -102), UDim2.new(1, -12, 0, 24))
	local bar = X.mkBar(content, 0, 34)
	bar.Position = UDim2.new(0, 6, 1, -72)
	V.ui.play = X.mkTool(bar, "Play", 66, C.green, function() X.tpToggle(X.pv) end)
	X.mkTool(bar, "Restart", 66, C.btn, function()
		X.tpPlay(X.pv, 0, false)
	end)
	X.mkTool(bar, "Zoom -", 60, C.btn, function() V.dist = math.clamp(V.dist * 1.25, 1.5, 200) end)
	X.mkTool(bar, "Zoom +", 60, C.btn, function() V.dist = math.clamp(V.dist / 1.25, 1.5, 200) end)
	X.mkTool(bar, "Reset view", 80, C.btn, function()
		V.yaw, V.pitch, V.dist = math.pi, 0.2, V.dist0
	end)
	X.mkTool(bar, "Auto spin: Off", 112, C.btn, function(b)
		V.spin = not V.spin
		b.Text = V.spin and "Auto spin: On" or "Auto spin: Off"
		K.paint(b, V.spin and C.sel or C.btn)
	end)
	X.mkTool(bar, "World view: Off", 118, C.btn, function(b)
		X.v3World(V, not V.world)
		b.Text = V.world and "World view: On" or "World view: Off"
		K.paint(b, V.world and C.sel or C.btn)
		V.note.Text = V.world and "World view: the whole screen is the 3D scene. Drag = spin, wheel / pinch = zoom. Every effect (particles, beams, trails) is visible." or "Drag = spin | wheel / pinch / Zoom = zoom | particles, beams and trails cannot draw inside a window: use World view to see them."
	end)
	X.mkTool(bar, "Save", 54, C.green, function(b) X.edsSave(id, b) end)
	local note = Instance.new("TextLabel")
	note.Position = UDim2.new(0, 8, 1, -34)
	note.Size = UDim2.new(1, -16, 0, 32)
	note.BackgroundTransparency = 1
	note.TextWrapped = true
	note.TextColor3 = C.sub
	note.Font = Th.font
	note.TextSize = 12
	note.TextXAlignment = Enum.TextXAlignment.Left
	note.TextYAlignment = Enum.TextYAlignment.Top
	note.Text = "Drag = spin | wheel / pinch / Zoom = zoom | particles, beams and trails cannot draw inside a window: use World view to see them."
	note.Parent = content
	V.note = note
	P.len = X.tpLen(P)
	X.tpHeads(P)
	X.tpUI(P)
end

X.edsLoad()

X.KEPT_FILE = "AnimLogger_frames.json"
X.keepFail = {}

function X.keptLoad()
	if not (isfile and readfile) then return end
	local ok, data = pcall(function()
		if isfile(X.KEPT_FILE) then return HttpService:JSONDecode(readfile(X.KEPT_FILE)) end
	end)
	if ok and type(data) == "table" and type(data.items) == "table" then
		for id, it in pairs(data.items) do
			if type(it) == "table" and type(it.anim) == "table" then X.kept[id] = it end
		end
	end
end

function X.keptWrite()
	if not writefile then return end
	local ok, json = pcall(function() return HttpService:JSONEncode({ v = 1, items = X.kept }) end)
	if ok and #json < 24000000 then pcall(writefile, X.KEPT_FILE, json) end
end

function X.keepFrames(id, btn)
	if X.kept[id] or X.keepBusy then
		if btn and btn.Parent then K.flash(btn, X.kept[id] and "Kept" or "Busy") end
		return
	end
	X.keepBusy = true
	if btn and btn.Parent then btn.Text = "Working..." end
	task.spawn(function()
		local ok, err = pcall(function()
			if not details[id] then
				local finished = false
				requestDetail(id, function() finished = true end)
				local t0 = os.clock()
				while not finished and os.clock() - t0 < 45 do task.wait(0.25) end
			end
			if not details[id] then error("this game cannot load the animation") end
			local it = X.edsPack(id)
			it.kept, it.code, it.orig, it.fxOrig = true, nil, nil, nil
			if not it.anim then error("no frames") end
			X.kept[id] = it
			X.keptDirty = true
		end)
		X.keepBusy = false
		if not ok then
			X.keepFail[id] = true
			out("Could not keep the frames of " .. tostring(animLabel[id] or id) .. ": " .. tostring(err) .. ". Open this saved anim in the game it comes from and press Keep.")
		end
		if X.svReady then X.svRender() end
	end)
end

function X.keepNext()
	for _, r in ipairs(X.sv.list) do
		if not X.kept[r.id] and details[r.id] and not X.keepFail[r.id] then return X.keepFrames(r.id) end
	end
end
X.keptLoad()

X.DS_TYPES = {
	{ key = "id", name = "AnimationId (original)" },
	{ key = "frames", name = "Frames (no original)", mode = false },
	{ key = "vfx", name = "Frames + VFX", mode = "vfx" },
	{ key = "sfx", name = "Frames + SFX", mode = "sfx" },
	{ key = "fx", name = "Full-FX (VFX + SFX)", mode = "fx" },
	{ key = "cut", name = "Full-FX + cutscene", mode = "cut" },
	{ key = "all", name = "Full-FX everything", mode = "all" },
}
X.dsTok = setmetatable({}, { __mode = "k" })

function X.dsTypeIndex(key)
	for i, t in ipairs(X.DS_TYPES) do
		if t.key == key then return i end
	end
	return 1
end

function X.saveAll(id, btn)
	local function say(t)
		if btn and btn.Parent then K.flash(btn, t) end
	end
	if not details[id] then return say("No frames") end
	do
		local okP, it = pcall(X.edsPack, id)
		if okP and it and it.anim then
			it.kept, it.code, it.orig, it.fxOrig = true, nil, nil, nil
			X.kept[id] = it
			X.keptDirty = true
		end
	end
	if not X.sv.map[id] then X.svToggle(id, animLabel[id] or K.animName(id)) end
	X.edsSave(id, btn)
end

function X.saveAllBtn(id, btn)
	if btn and btn.Parent then btn.Text = "Working..." end
	requestDetail(id, function(ok, res)
		if not ok then
			out("Save all failed: " .. tostring(res))
			if btn and btn.Parent then K.flash(btn, "Fail") end
			return
		end
		X.saveAll(id, btn)
	end, function(t)
		if btn and btn.Parent then btn.Text = t:sub(1, 16) end
	end)
end

function X.dsBuildCode(id, t, cb)
	task.spawn(function()
		local ok, res, info = pcall(function()
			local rid = X.savedId(id)
			local done, okD, resD = false, false, nil
			requestDetail(rid, function(o, r)
				done, okD, resD = true, o, r
			end)
			local t0 = os.clock()
			while not done and os.clock() - t0 < 90 do task.wait(0.2) end
			if not done then error("timed out loading the animation") end
			if not okD or not details[rid] then
				error(tostring(resD or "this game cannot load the animation (use a saved anim with kept frames)"))
			end
			local code = K.buildAnimCode(rid, t.mode)
			local fxN = 0
			if t.mode then fxN = #(K.fxFilter(fxWindows.liveFor(rid), t.mode) or {}) end
			if rid == id then pcall(X.saveAll, id) end
			return code, string.format("ready, %d KB%s", math.max(1, math.floor(#code / 1024)), t.mode and string.format(", %d effect(s)", fxN) or "")
		end)
		cb(ok, ok and res or tostring(res), info)
	end)
end

function X.dsRefreshUI()
	pcall(function()
		if X.dsWin then
			X.dsDraw()
			X.dsProps()
		end
	end)
end

function X.dsGenJump(j)
	local t = X.DS_TYPES[X.dsTypeIndex(j.type)]
	j.type = t.key
	X.svDirty = true
	j.code, j.fallCode = "", ""
	local tok = (X.dsTok[j] or 0) + 1
	X.dsTok[j] = tok
	if t.key == "id" then
		j.codeInfo = ""
		return
	end
	if j.anim == "" and j.fall == "" then
		j.codeInfo = "pick an animation first"
		return
	end
	j.codeInfo = "generating..."
	task.spawn(function()
		local made, failed = 0, {}
		for _, slot in ipairs({ { "anim", "code", "jump" }, { "fall", "fallCode", "fall" } }) do
			local id = j[slot[1]]
			if id ~= "" then
				local done = false
				X.dsBuildCode(id, t, function(ok, res)
					if X.dsTok[j] == tok then
						if ok then
							j[slot[2]] = res
							made += 1
						else
							failed[#failed + 1] = slot[3]
						end
					end
					done = true
				end)
				while not done do task.wait(0.1) end
				if X.dsTok[j] ~= tok then return end
			end
		end
		j.codeInfo = string.format("ready, %d anim(s)%s", made, #failed > 0 and (", failed: " .. table.concat(failed, ", ")) or "")
		X.svDirty = true
		X.dsRefreshUI()
	end)
end

X.JOY_KEYS = { "idle", "walk", "run", "sprint", "back", "left", "right" }

function X.dsGenJoy(j)
	local t = X.DS_TYPES[X.dsTypeIndex(j.type)]
	j.type = t.key
	X.svDirty = true
	for _, k in ipairs(X.JOY_KEYS) do j.codes[k] = "" end
	local tok = (X.dsTok[j] or 0) + 1
	X.dsTok[j] = tok
	if t.key == "id" then
		j.codeInfo = ""
		return
	end
	j.codeInfo = "generating..."
	task.spawn(function()
		local made, failed = 0, {}
		for _, key in ipairs(X.JOY_KEYS) do
			local id = j.a[key]
			if id ~= "" then
				local done = false
				X.dsBuildCode(id, t, function(ok, res)
					if X.dsTok[j] == tok then
						if ok then
							j.codes[key] = res
							made += 1
						else
							failed[#failed + 1] = key
						end
					end
					done = true
				end)
				while not done do task.wait(0.1) end
				if X.dsTok[j] ~= tok then return end
			end
		end
		if made == 0 and #failed == 0 then
			j.codeInfo = "pick animations first"
		else
			j.codeInfo = string.format("ready, %d anim(s)%s", made, #failed > 0 and (", failed: " .. table.concat(failed, ", ")) or "")
		end
		X.svDirty = true
		X.dsRefreshUI()
	end)
end

function X.dsGenCode(b)
	local t = X.DS_TYPES[X.dsTypeIndex(b.type)]
	b.type = t.key
	local tok = (X.dsTok[b] or 0) + 1
	X.dsTok[b] = tok
	X.svDirty = true
	if t.key == "id" or b.anim == "" then
		b.code, b.codeFor = "", ""
		b.codeInfo = (t.key ~= "id") and "pick an animation first" or ""
		return
	end
	local id = b.anim
	b.code, b.codeFor, b.codeInfo = "", "", "generating..."
	task.spawn(function()
		local okAll, err = pcall(function()
			local rid = X.savedId(id)
			local done, okD, resD = false, false, nil
			requestDetail(rid, function(ok, res)
				done, okD, resD = true, ok, res
			end)
			local t0 = os.clock()
			while not done and os.clock() - t0 < 90 do task.wait(0.2) end
			if not done then error("timed out loading the animation") end
			if not okD or not details[rid] then
				error(tostring(resD or "this game cannot load the animation (use a saved anim with kept frames)"))
			end
			local code = K.buildAnimCode(rid, t.mode)
			if X.dsTok[b] ~= tok then return end
			local fxN = 0
			if t.mode then fxN = #(K.fxFilter(fxWindows.liveFor(rid), t.mode) or {}) end
			b.code, b.codeFor = code, id .. "|" .. t.key
			b.codeInfo = string.format("ready, %d KB%s", math.max(1, math.floor(#code / 1024)), t.mode and string.format(", %d effect(s)", fxN) or "")
			if rid == id then pcall(X.saveAll, id) end
		end)
		if not okAll and X.dsTok[b] == tok then
			b.code, b.codeInfo = "", "failed: " .. tostring(err):sub(1, 60)
			out("Design Script: could not build the script for " .. tostring(b.label) .. ": " .. tostring(err))
		end
		X.svDirty = true
		pcall(function()
			if X.dsWin then
				X.dsDraw()
				X.dsProps()
			end
		end)
	end)
end

function X.dsNew(over, quiet)
	if #X.ds.buttons >= 30 then return nil end
	local n = #X.ds.buttons + 1
	local b = {
		label = "B" .. n, anim = "", animName = "",
		x = math.max(0.88 - ((n - 1) % 4) * 0.1, 0.08), y = math.max(0.78 - math.floor((n - 1) / 4) * 0.2, 0.1),
		size = 0.075, mode = "once", cd = 0.4, speed = 1, key = "",
		dmg = false, dmgAmt = 15, range = 8, delay = 0.25, npcOnly = true, remote = "",
		type = "id", code = "", codeFor = "", codeInfo = "",
	}
	if over then
		for k, v in pairs(over) do
			if b[k] ~= nil and type(v) == type(b[k]) then b[k] = v end
		end
	end
	if b.codeInfo == "generating..." then b.codeInfo = "" end
	table.insert(X.ds.buttons, b)
	if not quiet then
		X.ds.sel = #X.ds.buttons
		X.dsPanelOpen = false
		if not X.dsWin then
			X.dsOpen()
		elseif X.dsDraw then
			X.dsDraw()
			X.dsProps()
		end
	end
	return b
end

function X.joyNew(over)
	local j = {
		x = 0.14, y = 0.74, size = 0.17, deadzone = 0.12, runAt = 0.5, sprintAt = 0.9,
		walkSpeed = 10, runSpeed = 16, sprintSpeed = 24, animSpeed = 1, strafe = false, hideDefault = true,
		a = { idle = "", walk = "", run = "", sprint = "", back = "", left = "", right = "" },
		an = { idle = "", walk = "", run = "", sprint = "", back = "", left = "", right = "" },
		type = "id", codeInfo = "",
		codes = { idle = "", walk = "", run = "", sprint = "", back = "", left = "", right = "" },
	}
	if type(over) == "table" then
		for k, v in pairs(over) do
			if k == "a" or k == "an" or k == "codes" then
				if type(v) == "table" then
					for kk, vv in pairs(v) do
						if j[k][kk] ~= nil and type(vv) == "string" then j[k][kk] = vv end
					end
				end
			elseif j[k] ~= nil and type(v) == type(j[k]) then
				j[k] = v
			end
		end
	end
	if j.codeInfo == "generating..." then j.codeInfo = "" end
	return j
end

function X.jumpNew(over)
	local j = { x = 0.9, y = 0.55, size = 0.08, label = "Jump", height = 7.2, extra = 0, hideDefault = true, anim = "", animName = "", fall = "", fallName = "", type = "id", code = "", fallCode = "", codeInfo = "" }
	if type(over) == "table" then
		for k, v in pairs(over) do
			if j[k] ~= nil and type(v) == type(j[k]) then j[k] = v end
		end
	end
	if j.codeInfo == "generating..." then j.codeInfo = "" end
	return j
end

function X.httpPost(path, body)
	local req = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)
	if not req then return nil, "this executor has no request()" end
	if X.ACCESS_URL:find("YOUR-WORKER", 1, true) then return nil, "server not set up yet: set X.ACCESS_URL in the script (design-server/README.md)" end
	local ok, res = pcall(req, {
		Url = (X.ACCESS_URL:gsub("/+$", "")) .. path, Method = "POST",
		Headers = { ["Content-Type"] = "application/json" }, Body = HttpService:JSONEncode(body),
	})
	if not ok or type(res) ~= "table" then return nil, "could not reach the server" end
	local okJ, data = pcall(function() return HttpService:JSONDecode(res.Body) end)
	if not okJ or type(data) ~= "table" then return nil, "bad answer from the server" end
	if data.ok ~= true then return nil, tostring(data.error or "denied") end
	return data
end

function X.hwid()
	local ok, v = pcall(function() return game:GetService("RbxAnalyticsService"):GetClientId() end)
	return ok and tostring(v) or ""
end

X.access = { ok = false, key = "", name = "", msg = "" }

function X.accessVerify(key, cb)
	task.spawn(function()
		local data, err = X.httpPost("/verify", { key = key, userId = lp.UserId, hwid = X.hwid() })
		if data then
			X.access.ok, X.access.key, X.access.name, X.access.msg = true, key, tostring(data.name or ""), ""
			if writefile then pcall(writefile, X.KEY_FILE, key) end
		else
			X.access.ok, X.access.msg = false, tostring(err)
		end
		if cb then cb() end
	end)
end

function X.dsPayload()
	local list = {}
	for i, b in ipairs(X.ds.buttons) do
		list[i] = {
			label = b.label, anim = b.anim, x = b.x, y = b.y, size = b.size, mode = b.mode, cd = b.cd, speed = b.speed, key = b.key,
			dmg = b.dmg, dmgAmt = b.dmgAmt, range = b.range, delay = b.delay, npcOnly = b.npcOnly, remote = b.remote,
			type = b.type, code = b.code,
		}
	end
	return list
end

function X.dsGenerate(cb, noWait)
	if #X.ds.buttons == 0 and not X.ds.joy and not X.ds.jump then return X.dsMsg("add a button (+ Button), the joystick (+ Joystick) or the jump button (+ Jump) first") end
	local function busy()
		for _, bb in ipairs(X.ds.buttons) do
			if bb.codeInfo == "generating..." then return true end
		end
		if X.ds.jump and X.ds.jump.codeInfo == "generating..." then return true end
		if X.ds.joy and X.ds.joy.codeInfo == "generating..." then return true end
		return false
	end
	if not noWait and busy() then
		X.dsMsg("still building the button scripts, one moment...")
		task.spawn(function()
			local t0 = os.clock()
			while busy() and os.clock() - t0 < 90 do task.wait(0.3) end
			X.dsGenerate(cb, true)
		end)
		return
	end
	local noAnim = {}
	for _, b in ipairs(X.ds.buttons) do
		if b.anim == "" then noAnim[#noAnim + 1] = b.label end
	end
	if #noAnim > 0 then
		X.dsMsg("no animation yet on: " .. table.concat(noAnim, ", ") .. " (tap the button to pick one)")
	end
	local notReady = {}
	for _, bb in ipairs(X.ds.buttons) do
		if bb.type ~= "id" and bb.anim ~= "" and bb.code == "" then notReady[#notReady + 1] = bb.label end
	end
	if #notReady > 0 then
		X.dsMsg("no script built yet on: " .. table.concat(notReady, ", ") .. " (tap the button > Script to rebuild)")
	end
	if not X.REQUIRE_KEY then
		local okB, code = pcall(X.dsLocal)
		if not okB then return out("Design Script: " .. tostring(code)) end
		return cb(code)
	end
	out("Design Script: asking your server to build the script...")
	task.spawn(function()
		local data, err = X.httpPost("/generate", { key = X.access.key, userId = lp.UserId, hwid = X.hwid(), buttons = X.dsPayload(), joystick = X.ds.joy and { x = X.ds.joy.x, y = X.ds.joy.y, size = X.ds.joy.size, deadzone = X.ds.joy.deadzone, runAt = X.ds.joy.runAt, sprintAt = X.ds.joy.sprintAt, walkSpeed = X.ds.joy.walkSpeed, runSpeed = X.ds.joy.runSpeed, sprintSpeed = X.ds.joy.sprintSpeed, animSpeed = X.ds.joy.animSpeed, strafe = X.ds.joy.strafe, hideDefault = X.ds.joy.hideDefault, a = X.ds.joy.a } or nil, jump = X.ds.jump })
		if not data then
			out("Design Script: " .. tostring(err))
			return
		end
		cb(data.script)
	end)
end

X.REQUIRE_KEY = false

X.DS_RUNTIME = [==[
-- Uses Roblox's OWN controls: the thumbstick, the jump button and ContextActionService touch buttons.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")
local lp = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
if env.__DuaDesignStop then pcall(env.__DuaDesignStop) end

local alive, conns, tracks, casNames = true, {}, {}, {}
local function conn(c)
	conns[#conns + 1] = c
	return c
end

local function getHum()
	local ch = lp.Character
	return ch and ch:FindFirstChildOfClass("Humanoid"), ch
end

local function loadTrack(id, prio)
	local hum = getHum()
	if not hum or id == nil or id == "" then return nil end
	if not id:find("^rbx") and id:match("^%d+$") then id = "rbxassetid://" .. id end
	local key = id .. "|" .. prio.Name
	local c = tracks[key]
	if c and c.hum == hum then return c.track end
	local animator = hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 2)
	if not animator then return nil end
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
	if not ok or not tr then return nil end
	tr.Priority = prio
	tracks[key] = { hum = hum, track = tr }
	return tr
end

local function remoteFor(path)
	if path == nil or path == "" then return nil end
	local cur = game
	for part in path:gmatch("[^%.]+") do
		if part ~= "game" then
			cur = cur and cur:FindFirstChild(part)
		end
	end
	return cur
end

-- ===== stored scripts (Frames / Full-FX anim types) =====
local codeFns = {}
local function codeRun(code, speed, loop) -- runs one stored script (cached), speed / loop patched in
	local per = codeFns[code]
	if not per then
		per = {}
		codeFns[code] = per
	end
	local k = tostring(speed) .. "|" .. tostring(loop)
	local fn = per[k]
	if fn == nil then
		local src = code
		src = src:gsub("local SPEED = [^\n]*", "local SPEED = " .. tostring(speed), 1)
		src = src:gsub("local LOOP_FOREVER = [^\n]*", "local LOOP_FOREVER = " .. tostring(loop), 1)
		src = src:gsub("local CANCEL_ON_MOVE = [^\n]*", "local CANCEL_ON_MOVE = false", 1)
		local loader = loadstring or load
		fn = loader and loader(src) or false
		per[k] = fn
	end
	if fn then task.spawn(fn) end
end
local function codeStop()
	local st = _G.StopRecreatedAnim
	if st then pcall(st) end
end

-- ===== move buttons: ContextActionService (touch button on mobile, key on PC) =====
local function px(cfg)
	local vp = workspace.CurrentCamera.ViewportSize
	return math.max(math.floor(cfg.size * vp.X + 0.5), 24)
end

local casList = {}
local function bindBtn(cfg, name, onBegin, onEnd)
	-- same recipe as the JJS moveset: BindAction with createTouchButton = true and a real input, then SetTitle;
	-- the layout loop below keeps size + position right (CAS re-lays its buttons out by itself)
	local key
	if cfg.key and cfg.key ~= "" then
		local okK, kc = pcall(function() return Enum.KeyCode[cfg.key] end)
		if okK and kc then key = kc end
	end
	local okB = pcall(function()
		CAS:BindAction(name, function(_, state)
			if state == Enum.UserInputState.Begin then
				onBegin()
			elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				onEnd()
			end
			return Enum.ContextActionResult.Pass
		end, true, key or Enum.KeyCode.F13)
	end)
	if not okB then return end
	casNames[#casNames + 1] = name
	casList[#casList + 1] = { name = name, cfg = cfg }
	pcall(function() CAS:SetTitle(name, cfg.label) end)
end

local function layoutCas()
	for _, it in ipairs(casList) do
		local btn = CAS:GetButton(it.name)
		local sg = btn and btn:FindFirstAncestorOfClass("ScreenGui")
		local parent = btn and btn.Parent
		if sg and parent then
			local size = px(it.cfg)
			local pa, sp, ss = parent.AbsolutePosition, sg.AbsolutePosition, sg.AbsoluteSize
			btn.AnchorPoint = Vector2.new(0.5, 0.5)
			btn.Size = UDim2.fromOffset(size, size)
			btn.Position = UDim2.fromOffset(sp.X + it.cfg.x * ss.X - pa.X, sp.Y + it.cfg.y * ss.Y - pa.Y)
		end
	end
end

for i, cfg in ipairs(BUTTONS) do
	local casName = "DuaBtn" .. i
	local cdUntil, active = 0, false
	local function dim(v)
		local b = CAS:GetButton(casName)
		if b then pcall(function() b.ImageTransparency = v end) end
	end
	local function getTr() -- a stored script behaves like a track: Play / Stop
		if cfg.code and cfg.code ~= "" then
			return { Looped = false, Play = function() codeRun(cfg.code, cfg.speed, cfg.mode ~= "once") end, Stop = function() codeStop() end }
		end
		return loadTrack(cfg.anim, Enum.AnimationPriority.Action4)
	end

	local function doDamage()
		if not cfg.dmg then return end
		local hum, ch = getHum()
		local root = ch and ch:FindFirstChild("HumanoidRootPart")
		if not root then return end
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { ch }
		local hit = {}
		for _, p in ipairs(workspace:GetPartBoundsInRadius(root.Position, cfg.range, params)) do
			local m = p:FindFirstAncestorOfClass("Model")
			if m and not hit[m] then
				local h = m:FindFirstChildOfClass("Humanoid")
				if h and h.Health > 0 and not (cfg.npcOnly and Players:GetPlayerFromCharacter(m)) then
					hit[m] = true
					local rem = remoteFor(cfg.remote)
					if rem and rem:IsA("RemoteEvent") then
						pcall(function() rem:FireServer(m, cfg.dmgAmt) end)
					elseif rem and rem:IsA("RemoteFunction") then
						pcall(function() rem:InvokeServer(m, cfg.dmgAmt) end)
					else
						pcall(function() h:TakeDamage(cfg.dmgAmt) end)
					end
				end
			end
		end
	end

	local function start()
		local tr = getTr()
		if not tr then return end
		if cfg.mode == "once" then
			if os.clock() < cdUntil then return end
			cdUntil = os.clock() + cfg.cd
			tr.Looped = false
			tr:Play(0.1, 1, cfg.speed)
			if cfg.dmg then task.delay(cfg.delay, doDamage) end
			if cfg.cd > 0.15 then
				dim(0.6)
				task.delay(cfg.cd, function() dim(0) end)
			end
		elseif cfg.mode == "toggle" and active then
			active = false
			tr:Stop(0.15)
			dim(0)
		elseif not active then
			active = true
			tr.Looped = true
			tr:Play(0.1, 1, cfg.speed)
			dim(0.5)
			if cfg.dmg then
				task.spawn(function()
					while active and alive do
						task.wait(math.max(cfg.delay, 0.3))
						if active then doDamage() end
					end
				end)
			end
		end
	end

	local function release()
		if cfg.mode == "hold" and active then
			active = false
			local tr = getTr()
			if tr then tr:Stop(0.15) end
			dim(0)
		end
	end

	bindBtn(cfg, casName, start, release)
end
task.spawn(function()
	while alive do
		pcall(layoutCas)
		task.wait(0.5)
	end
end)

-- ===== joystick: Roblox's own thumbstick (how far you push it picks idle / walk / run / sprint) =====
local locoTrack, locoState, locoStop = nil, "", nil
if JOY then
	local function setLoco(key)
		if key == locoState then return end
		local code = JOY.codes and JOY.codes[key]
		local hasCode = code ~= nil and code ~= ""
		if hasCode or locoStop then
			-- a button move is playing: leave it alone and try again next frame
			if _G.StopRecreatedAnim ~= nil and _G.StopRecreatedAnim ~= locoStop then return end
		end
		locoState = key
		if locoTrack then
			locoTrack:Stop(0.2)
			locoTrack = nil
		end
		if locoStop and _G.StopRecreatedAnim == locoStop then codeStop() end
		locoStop = nil
		if hasCode then
			codeRun(code, JOY.animSpeed, true)
			locoStop = _G.StopRecreatedAnim
			return
		end
		local id = JOY.a[key]
		if id and id ~= "" then
			local tr = loadTrack(id, Enum.AnimationPriority.Action)
			if tr then
				tr.Looped = true
				tr:Play(0.2, 1, JOY.animSpeed)
				locoTrack = tr
			end
		end
	end

	conn(RunService.RenderStepped:Connect(function()
		local hum, ch = getHum()
		local root = ch and ch:FindFirstChild("HumanoidRootPart")
		if not hum or not root or hum.Health <= 0 then return end
		local moveDir = hum.MoveDirection
		local m = moveDir.Magnitude
		local tier = "idle"
		if m > JOY.deadzone then
			if m < JOY.runAt then tier = "walk" elseif m < JOY.sprintAt then tier = "run" else tier = "sprint" end
		end
		local spd = JOY.walkSpeed
		if tier == "run" then spd = JOY.runSpeed elseif tier == "sprint" then spd = JOY.sprintSpeed end
		hum.WalkSpeed = spd
		local key = tier
		if JOY.strafe then
			hum.AutoRotate = false
			local cf = workspace.CurrentCamera.CFrame
			local fwd = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
			if fwd.Magnitude > 0 then
				fwd = fwd.Unit
				root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, root.Position + fwd), 0.35)
			end
			if tier ~= "idle" and moveDir.Magnitude > 0.1 then
				local rel = root.CFrame:VectorToObjectSpace(moveDir)
				if rel.Z > 0.5 and JOY.a.back ~= "" then
					key = "back"
				elseif rel.X < -0.6 and JOY.a.left ~= "" then
					key = "left"
				elseif rel.X > 0.6 and JOY.a.right ~= "" then
					key = "right"
				end
			end
		else
			hum.AutoRotate = true
		end
		if JOY.a[key] == "" and key ~= "idle" then key = (JOY.a[tier] ~= "") and tier or "walk" end
		if locoStop and _G.StopRecreatedAnim == nil then locoState = "" end -- our script ended (a move finished): start it again
		setLoco(key)
	end))
end

-- ===== jump: Roblox's own jump button / space bar (animation + extra jumps + height + fall animation) =====
local airJumps, lastJump, fallActive, fallStop = 0, 0, false, nil
if JUMP then
	local function jumpTr() -- a stored jump script behaves like a track
		if JUMP.code and JUMP.code ~= "" then
			return { Looped = false, Play = function() codeRun(JUMP.code, 1, false) end, Stop = function() codeStop() end }
		end
		return loadTrack(JUMP.anim, Enum.AnimationPriority.Action2)
	end

	conn(UIS.JumpRequest:Connect(function()
		local hum, ch = getHum()
		local root = ch and ch:FindFirstChild("HumanoidRootPart")
		if not hum or not root or hum.Health <= 0 then return end
		if os.clock() - lastJump < 0.2 then return end
		local grounded = hum.FloorMaterial ~= Enum.Material.Air
		if grounded then
			airJumps = 0 -- Roblox does this jump itself
		elseif airJumps < JUMP.extra then
			airJumps = airJumps + 1
			local power = math.sqrt(2 * workspace.Gravity * JUMP.height)
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X, power, v.Z)
		else
			return
		end
		lastJump = os.clock()
		local tr = jumpTr()
		if tr then
			tr.Looped = false
			tr:Play(0.05, 1, 1)
		end
	end))

	conn(RunService.Heartbeat:Connect(function()
		local hum, ch = getHum()
		local root = ch and ch:FindFirstChild("HumanoidRootPart")
		if not hum or not root then return end
		pcall(function()
			hum.UseJumpPower = false
			hum.JumpHeight = JUMP.height
		end)
		if hum.FloorMaterial ~= Enum.Material.Air then airJumps = 0 end
		local falling = hum:GetState() == Enum.HumanoidStateType.Freefall and root.AssemblyLinearVelocity.Y < -8
		if JUMP.fallCode and JUMP.fallCode ~= "" then
			if falling and not fallActive then
				fallActive = true
				codeRun(JUMP.fallCode, 1, true)
				fallStop = _G.StopRecreatedAnim
			elseif not falling and fallActive then
				fallActive = false
				if fallStop and _G.StopRecreatedAnim == fallStop then codeStop() end
				fallStop = nil
			end
		elseif JUMP.fall ~= "" then
			local ft = loadTrack(JUMP.fall, Enum.AnimationPriority.Action2)
			if ft then
				if falling and not ft.IsPlaying then
					ft.Looped = true
					ft:Play(0.15)
				elseif not falling and ft.IsPlaying then
					ft:Stop(0.1)
				end
			end
		end
	end))
end

conn(lp.CharacterAdded:Connect(function()
	table.clear(tracks)
	locoTrack, locoState, locoStop = nil, "", nil
	fallActive, fallStop = false, nil
end))

env.__DuaDesignStop = function()
	alive = false
	pcall(codeStop)
	for _, n in ipairs(casNames) do pcall(function() CAS:UnbindAction(n) end) end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	for _, c in pairs(tracks) do pcall(function() c.track:Stop(0) end) end
	local hum = getHum()
	if hum then hum.AutoRotate = true end
	env.__DuaDesignStop = nil
end
]==]

function X.dsSer(v)
	local t = type(v)
	if t == "number" then return K.g(v) end
	if t == "boolean" then return tostring(v) end
	if t == "string" then return string.format("%q", v) end
	if t == "table" then
		local parts = {}
		if #v > 0 then
			for i = 1, #v do parts[#parts + 1] = X.dsSer(v[i]) end
		else
			local keys = {}
			for k in pairs(v) do keys[#keys + 1] = k end
			table.sort(keys)
			for _, k in ipairs(keys) do parts[#parts + 1] = k .. " = " .. X.dsSer(v[k]) end
		end
		return "{ " .. table.concat(parts, ", ") .. " }"
	end
	return "nil"
end

function X.dsLocal()
	local L = {
		"-- Design Script: " .. #X.ds.buttons .. " button(s)" .. (X.ds.joy and " + joystick" or "") .. (X.ds.jump and " + jump button" or ""),
		"-- Positions are screen fractions (0-1) with the ScreenGui ignoring the top bar, so each button is exactly where you put it.",
		"local BUTTONS = " .. X.dsSer(X.dsPayload()),
	}
	local jy, jp = X.ds.joy, X.ds.jump
	if jy then
		L[#L + 1] = "local JOY = " .. X.dsSer({
			x = jy.x, y = jy.y, size = jy.size, deadzone = jy.deadzone, runAt = jy.runAt, sprintAt = jy.sprintAt,
			walkSpeed = jy.walkSpeed, runSpeed = jy.runSpeed, sprintSpeed = jy.sprintSpeed, animSpeed = jy.animSpeed,
			strafe = jy.strafe, hideDefault = jy.hideDefault, type = jy.type,
			a = { idle = jy.a.idle, walk = jy.a.walk, run = jy.a.run, sprint = jy.a.sprint, back = jy.a.back, left = jy.a.left, right = jy.a.right },
			codes = { idle = jy.codes.idle, walk = jy.codes.walk, run = jy.codes.run, sprint = jy.codes.sprint, back = jy.codes.back, left = jy.codes.left, right = jy.codes.right },
		})
	else
		L[#L + 1] = "local JOY = nil"
	end
	if jp then
		L[#L + 1] = "local JUMP = " .. X.dsSer({
			x = jp.x, y = jp.y, size = jp.size, label = jp.label, height = jp.height, extra = jp.extra,
			hideDefault = jp.hideDefault, anim = jp.anim, fall = jp.fall, type = jp.type, code = jp.code, fallCode = jp.fallCode,
		})
	else
		L[#L + 1] = "local JUMP = nil"
	end
	L[#L + 1] = X.DS_RUNTIME
	return table.concat(L, "\n")
end

function X.dsOpen()
	if X.dsWin and X.dsWin.frame.Parent then
		X.dsWin.frame.Visible = true
		X.dsWin.mini.Visible = false
		X.dsDraw()
		X.dsProps()
		return
	end
	local win = createWindow({
		title = "Design Screen - drag to place, tap to edit",
		size = Vector2.new(640, 440),
		pos = UDim2.new(0.5, -320, 0.5, -220),
		minSize = Vector2.new(340, 300),
		miniText = "DS",
		onClose = function()
			X.dsWin = nil
			X.dsPv, X.dsList, X.dsPropsFrame = nil, nil, nil
			X.dsEditClose()
			X.dsHint = nil
			X.dsPanelOpen, X.ds.sel = false, nil
			X.dsPage = X.dsTabPage
			X.svDirty = true
			task.defer(X.dsBuild)
		end,
	})
	X.dsWin = win
	X.dsPage = win.content
	X.dsBuild()
end

function X.dsLauncher(page)
	local sf = newList(page, UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0))
	sf:SetAttribute("dsRoot", true)
	local order = 0
	local function line(text, h)
		order += 1
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -6, 0, h)
		l.BackgroundTransparency = 1
		l.TextWrapped = true
		l.Text = text
		l.TextColor3 = C.sub
		l.Font = Th.font
		l.TextSize = 14
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = Enum.TextYAlignment.Top
		l.LayoutOrder = order
		l.Parent = sf
	end
	local function btn(text, color, fn)
		order += 1
		local b = K.newButton(sf, text, color)
		b.Size = UDim2.new(1, -6, 0, 38)
		b.LayoutOrder = order
		b.MouseButton1Click:Connect(function()
			local ok, err = pcall(fn)
			if not ok then out("Design: " .. tostring(err)) end
		end)
	end
	line("Design Script: put buttons, a joystick and a jump button on a screen, then copy the finished script. The screen opens in its own window; in the copied script everything is exactly where you placed it.", 62)
	line(string.format("On the design now: %d button(s)%s%s.", #X.ds.buttons, X.ds.joy and ", joystick" or "", X.ds.jump and ", jump button" or ""), 22)
	btn("Open design screen", C.green, function()
		if not X.dsWin then X.dsPanelOpen, X.ds.sel = false, nil end
		X.dsOpen()
	end)
	btn("Download script (you name the file)", C.sel, function()
		X.dsGenerate(function(code)
			X.saveScriptFile(code, "DesignScript")
		end)
	end)
	btn("+ Button", C.btn, function()
		X.dsNew()
		X.svDirty = true
	end)
	btn("+ Jump button", C.btn, function()
		X.ds.jump = X.ds.jump or X.jumpNew()
		X.ds.sel = "jump"
		X.dsPanelOpen = false
		X.svDirty = true
		X.dsOpen()
	end)
	btn("+ Joystick", C.btn, function()
		X.ds.joy = X.ds.joy or X.joyNew()
		X.ds.sel = "joy"
		X.dsPanelOpen = false
		X.svDirty = true
		X.dsOpen()
	end)
end

function X.dsNeedsFrames(id)
	local it = X.eds.items[id]
	return (it and it.anim ~= nil) or tostring(id):find("^combo:") ~= nil
end

function X.dsPick(cb, allowNone)
	local page = (X.dsEditWin and X.dsEditWin.content) or X.dsPage
	local ov = Instance.new("Frame")
	ov.Size = UDim2.new(1, 0, 1, 0)
	ov.BackgroundColor3 = C.win
	ov.ZIndex = 50
	ov.Parent = page
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -90, 0, 30)
	title.Position = UDim2.new(0, 8, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "Pick an animation"
	title.TextColor3 = C.text
	title.Font = Th.bold
	title.TextSize = 16
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 51
	title.Parent = ov
	local close = K.newButton(ov, "Close", C.danger)
	close.Size = UDim2.new(0, 76, 0, 28)
	close.Position = UDim2.new(1, -82, 0, 1)
	close.ZIndex = 51
	close.MouseButton1Click:Connect(function() ov:Destroy() end)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, -8, 0, 28)
	box.Position = UDim2.new(0, 4, 0, 34)
	box.BackgroundColor3 = C.btn
	box.BorderSizePixel = 0
	box.TextColor3 = C.text
	box.PlaceholderText = "Search by name, id or folder..."
	box.PlaceholderColor3 = C.sub
	box.Text = ""
	box.ClearTextOnFocus = false
	box.Font = Th.font
	box.TextSize = 14
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.ZIndex = 51
	box.Parent = ov
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.Parent = box
	local list = newList(ov, UDim2.new(0, 4, 0, 66), UDim2.new(1, -8, 1, -70))
	list.ZIndex = 51

	local entries, seen = {}, {}
	local function collect(id, name, tag, folder)
		if seen[id] then return end
		seen[id] = true
		entries[#entries + 1] = { id = id, name = name, tag = tag, folder = folder or "" }
	end
	if allowNone then collect("", "(no animation)", "") end
	for _, eid in ipairs(X.eds.order) do
		local eit = X.eds.items[eid]
		if eit and eit.anim then collect(eid, eit.name or eid, "[edit] ") end
	end
	local favs, others = {}, {}
	for _, r in ipairs(X.sv.list) do table.insert(r.fav and favs or others, r) end
	for _, r in ipairs(favs) do collect(r.id, r.name, "* ", r.folder) end
	for _, r in ipairs(others) do collect(r.id, r.name, "", r.folder) end
	for id, name in pairs(animLabel) do collect(id, name, "") end

	local function render()
		for _, c in ipairs(list:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		local q = box.Text:lower():gsub("^%s+", ""):gsub("%s+$", "")
		local n = 0
		for _, e in ipairs(entries) do
			local hay = (tostring(e.name) .. " " .. tostring(e.id) .. " " .. e.folder):lower()
			if q == "" or e.id == "" or hay:find(q, 1, true) then
				n += 1
				local b = K.newButton(list, "", n % 2 == 1 and C.row1 or C.row2)
				b.Size = UDim2.new(1, -6, 0, 36)
				b.LayoutOrder = n
				b.ZIndex = 52
				b.TextXAlignment = Enum.TextXAlignment.Left
				b.TextTruncate = Enum.TextTruncate.AtEnd
				b.TextSize = 14
				b.Text = "  " .. e.tag .. tostring(e.name) .. (e.id ~= "" and ("   (" .. (tostring(e.id):match("%d+") or "?") .. ")") or "")
					.. (e.folder ~= "" and ("   [" .. e.folder .. "]") or "")
				b.MouseButton1Click:Connect(function()
					ov:Destroy()
					cb(e.id, e.name)
				end)
			end
		end
		if n == 0 then
			local l = Instance.new("TextLabel")
			l.Size = UDim2.new(1, -6, 0, 40)
			l.BackgroundTransparency = 1
			l.Text = "Nothing matches that search."
			l.TextColor3 = C.sub
			l.Font = Th.font
			l.TextSize = 14
			l.ZIndex = 52
			l.Parent = list
		end
	end
	box:GetPropertyChangedSignal("Text"):Connect(render)
	render()
end

X.DS_LIM = { joy = { 0.08, 0.92, 0.1, 0.9 }, jump = { 0.04, 0.96, 0.06, 0.94 }, btn = { 0.03, 0.97, 0.05, 0.95 } }

function X.dsItem(sel)
	if sel == "joy" then return X.ds.joy end
	if sel == "jump" then return X.ds.jump end
	if type(sel) == "number" then return X.ds.buttons[sel] end
	return nil
end

function X.dsMark()
	local pv = X.dsPv
	if not (pv and pv.Parent) then return end
	local sel = X.ds.sel ~= nil and tostring(X.ds.sel) or nil
	for _, c in ipairs(pv:GetChildren()) do
		local k = c:GetAttribute("dsKey")
		local st = k and c:FindFirstChild("St")
		if st then
			local on = (k == sel)
			st.Color = on and Color3.fromRGB(255, 214, 64) or Color3.new(1, 1, 1)
			st.Transparency = on and 0 or 0.6
			st.Thickness = on and 3 or 2
		end
	end
end

function X.dsMsg(text)
	out("Design: " .. tostring(text))
	local pv = X.dsPv
	if not (pv and pv.Parent) then return end
	local l = pv:FindFirstChild("Msg")
	if not l then
		l = Instance.new("TextLabel")
		l.Name = "Msg"
		l:SetAttribute("NoCorner", true)
		l.Position = UDim2.new(0, 6, 1, -40)
		l.Size = UDim2.new(1, -12, 0, 34)
		l.BackgroundColor3 = Color3.fromRGB(120, 40, 40)
		l.BorderSizePixel = 0
		l.TextColor3 = Color3.new(1, 1, 1)
		l.Font = Th.font
		l.TextSize = 14
		l.TextWrapped = true
		l.ZIndex = 30
		l.Parent = pv
	end
	l.Text = tostring(text)
	l.Visible = true
	X.dsMsgT = (X.dsMsgT or 0) + 1
	local stamp = X.dsMsgT
	task.delay(6, function()
		if X.dsMsgT == stamp and l.Parent then l.Visible = false end
	end)
end

function X.dsEditClose()
	local w = X.dsEditWin
	X.dsEditWin, X.dsPropsFrame, X.dsPanelTitle, X.dsPanelBody, X.dsPanelLast = nil, nil, nil, nil, nil
	if w then pcall(w.destroy) end
end

function X.dsEditOpen(item)
	local sc = X.guiScale()
	local left = item.x > 0.5
	local win = createWindow({
		title = "Button settings",
		size = Vector2.new(300, 400),
		pos = left and UDim2.fromOffset(8, 40) or UDim2.new(1, -(300 * sc + 8), 0, 40),
		minSize = Vector2.new(240, 220),
		miniText = "SET",
		onClose = function()
			X.dsEditWin, X.dsPropsFrame, X.dsPanelTitle, X.dsPanelBody, X.dsPanelLast = nil, nil, nil, nil, nil
			X.dsPanelOpen, X.ds.sel = false, nil
			X.dsMark()
		end,
	})
	X.dsEditWin = win
	local ptitle = Instance.new("TextLabel")
	ptitle.Position = UDim2.new(0, 8, 0, 0)
	ptitle.Size = UDim2.new(1, -84, 0, 30)
	ptitle.BackgroundTransparency = 1
	ptitle.Text = ""
	ptitle.TextColor3 = C.text
	ptitle.Font = Th.bold
	ptitle.TextSize = 16
	ptitle.TextXAlignment = Enum.TextXAlignment.Left
	ptitle.TextTruncate = Enum.TextTruncate.AtEnd
	ptitle.Parent = win.content
	local done = K.newButton(win.content, "Done", C.green)
	done.Size = UDim2.new(0, 68, 0, 26)
	done.Position = UDim2.new(1, -74, 0, 2)
	done.TextSize = 14
	done.MouseButton1Click:Connect(function() X.dsClose() end)
	local plist = newList(win.content, UDim2.new(0, 0, 0, 32), UDim2.new(1, 0, 1, -32))
	local props = Instance.new("Frame")
	props.Size = UDim2.new(1, -6, 0, 0)
	props.AutomaticSize = Enum.AutomaticSize.Y
	props.BackgroundTransparency = 1
	props.Parent = plist
	local pl = Instance.new("UIListLayout")
	pl.SortOrder = Enum.SortOrder.LayoutOrder
	pl.Padding = UDim.new(0, 2)
	pl.Parent = props
	X.dsPanelTitle, X.dsPanelBody, X.dsPropsFrame = ptitle, plist, props
end

function X.dsPanelShow()
	local sel = X.ds.sel
	local item = sel ~= nil and X.dsItem(sel) or nil
	if not (X.dsPanelOpen and item and X.dsPv and X.dsPv.Parent) then
		X.dsEditClose()
		return false
	end
	if not (X.dsEditWin and X.dsEditWin.frame.Parent) then X.dsEditOpen(item) end
	if X.dsPanelTitle then
		X.dsPanelTitle.Text = (sel == "joy" and "Joystick") or (sel == "jump" and "Jump button") or ("Button: " .. tostring(item.label))
	end
	if X.dsPanelLast ~= sel and X.dsPanelBody then X.dsPanelBody.CanvasPosition = Vector2.zero end
	X.dsPanelLast = sel
	return X.dsPropsFrame ~= nil and X.dsPropsFrame.Parent ~= nil
end

function X.dsClose()
	X.ds.sel = nil
	X.dsPanelOpen = false
	X.dsMark()
	X.dsPanelShow()
end

function X.dsSelect(sel, open)
	X.ds.sel = sel
	X.dsPanelOpen = (open and sel ~= nil) and true or false
	X.svDirty = true
	X.dsDraw()
	X.dsProps()
end

function X.dsDrag(el, item, key)
	local lim = X.DS_LIM[(key == "joy" and "joy") or (key == "jump" and "jump") or "btn"]
	local moved = false
	local function openIt()
		X.ds.sel = key
		X.dsLast = key
		X.dsPanelOpen = true
		X.dsMark()
		local okP, err = pcall(function()
			X.dsPanelShow()
			X.dsProps()
		end)
		if not okP then X.dsMsg("settings window error: " .. tostring(err)) end
	end
	X.dsOpenIt = X.dsOpenIt or {}
	el.InputBegan:Connect(function(input)
		if not K.isPress(input) then return end
		local pv = X.dsPv
		if not (pv and pv.Parent) then return end
		local p0, x0, y0 = input.Position, item.x, item.y
		moved = false
		X.ds.sel = key
		X.dsLast = key
		X.dsMark()
		local conn
		conn = UserInputService.InputChanged:Connect(function(i2)
			if not isMove(i2) then return end
			local d = i2.Position - p0
			if not moved and math.abs(d.X) + math.abs(d.Y) < 22 then return end
			moved = true
			local as = pv.AbsoluteSize
			item.x = math.clamp(x0 + d.X / math.max(as.X, 1), lim[1], lim[2])
			item.y = math.clamp(y0 + d.Y / math.max(as.Y, 1), lim[3], lim[4])
			el.Position = UDim2.new(item.x, 0, item.y, 0)
		end)
		input.Changed:Connect(function()
			if input.UserInputState ~= Enum.UserInputState.End then return end
			conn:Disconnect()
			if moved then
				X.svDirty = true
				if X.dsPanelOpen then openIt() end
			else
				openIt()
			end
		end)
	end)
	el.Activated:Connect(function()
		if not moved then openIt() end
	end)
end

function X.dsDraw()
	local pv = X.dsPv
	if not (pv and pv.Parent) then return end
	for _, c in ipairs(pv:GetChildren()) do
		if c:GetAttribute("dsBtn") then c:Destroy() end
	end
	local function circle(item, key, text, color, transp, z)
		local b = Instance.new("TextButton")
		b:SetAttribute("dsBtn", true)
		b:SetAttribute("dsKey", tostring(key))
		b:SetAttribute("NoCorner", true)
		b.AutoButtonColor = false
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.new(item.x, 0, item.y, 0)
		b.Size = UDim2.new(item.size, 0, 0, 0)
		b.BackgroundColor3 = color
		b.BackgroundTransparency = transp
		b.BorderSizePixel = 0
		b.Text = text
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.SourceSansBold
		b.TextScaled = true
		b.ZIndex = z
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = 1
		ar.Parent = b
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(1, 0)
		cr.Parent = b
		local ts = Instance.new("UITextSizeConstraint")
		ts.MaxTextSize = 16
		ts.Parent = b
		local mn = Instance.new("UISizeConstraint")
		mn.MinSize = Vector2.new(key == "joy" and 54 or 34, key == "joy" and 54 or 34)
		mn.Parent = b
		local st = Instance.new("UIStroke")
		st.Name = "St"
		st.Color = Color3.new(1, 1, 1)
		st.Transparency = 0.6
		st.Thickness = 2
		st.Parent = b
		b.Parent = pv
		X.dsDrag(b, item, key)
		return b
	end
	local function round(o)
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(1, 0)
		cr.Parent = o
	end
	local jy = X.ds.joy
	if jy then
		local base = circle(jy, "joy", "", Color3.fromRGB(44, 50, 66), 0.35, 2)
		local thumb = Instance.new("Frame")
		thumb:SetAttribute("NoCorner", true)
		thumb.AnchorPoint = Vector2.new(0.5, 0.5)
		thumb.Position = UDim2.new(0.5, 0, 0.5, 0)
		thumb.Size = UDim2.new(0.42, 0, 0.42, 0)
		thumb.BackgroundColor3 = Color3.fromRGB(190, 196, 214)
		thumb.BorderSizePixel = 0
		round(thumb)
		thumb.Parent = base
	end
	local jp = X.ds.jump
	if jp then circle(jp, "jump", jp.label, Color3.fromRGB(70, 90, 130), 0.15, 3) end
	for i, b in ipairs(X.ds.buttons) do
		local el = circle(b, i, b.label, Color3.fromRGB(46, 160, 98), 0.15, 4)
		if b.anim == "" then
			local dot = Instance.new("Frame")
			dot.Name = "Badge"
			dot:SetAttribute("NoCorner", true)
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.new(0.85, 0, 0.15, 0)
			dot.Size = UDim2.new(0.24, 0, 0.24, 0)
			dot.BackgroundColor3 = Color3.fromRGB(235, 70, 70)
			dot.BorderSizePixel = 0
			dot.ZIndex = 6
			round(dot)
			dot.Parent = el
		end
	end
	if X.dsHint then X.dsHint.Visible = (#X.ds.buttons == 0 and not X.ds.joy and not X.ds.jump) end
	X.dsMark()
end

function X.dsProps()
	if not X.dsPanelShow() then return end
	local props = X.dsPropsFrame
	if not (props and props.Parent) then return end
	for _, c in ipairs(props:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local b = X.ds.buttons[X.ds.sel or 0]
	local order = 0
	local function row(label)
		order += 1
		local r = Instance.new("Frame")
		r.Size = UDim2.new(1, 0, 0, 34)
		r.BackgroundColor3 = order % 2 == 0 and C.row1 or C.row2
		r.BorderSizePixel = 0
		r.LayoutOrder = order
		r.Parent = props
		local l = Instance.new("TextLabel")
		l.Position = UDim2.new(0, 8, 0, 0)
		l.Size = UDim2.new(0.42, -8, 1, 0)
		l.TextWrapped = true
		l.BackgroundTransparency = 1
		l.Text = label
		l.TextColor3 = C.text
		l.Font = Th.font
		l.TextSize = 13
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Parent = r
		return r
	end
	local function changed()
		X.svDirty = true
		X.dsDraw()
	end
	local function boxRow(label, get, set, numeric, placeholder)
		local r = row(label)
		local tb = X.mkBox(r, 10, tostring(get()), placeholder)
		tb.Position = UDim2.new(0.42, 0, 0.5, -14)
		tb.Size = UDim2.new(0.58, -8, 0, 28)
		tb.FocusLost:Connect(function()
			if numeric then
				local v = tonumber(tb.Text)
				if v then set(v) end
				tb.Text = tostring(get())
			else
				set(tb.Text)
			end
			changed()
		end)
	end
	local function btnRow(label, text, color, fn)
		local r = row(label)
		local bt = K.newButton(r, text, color)
		bt.Position = UDim2.new(0.42, 0, 0.5, -14)
		bt.Size = UDim2.new(0.58, -8, 0, 28)
		bt.TextSize = 13
		bt.TextTruncate = Enum.TextTruncate.AtEnd
		bt.MouseButton1Click:Connect(function()
			fn()
			changed()
			X.dsProps()
		end)
	end
	local function posRows(item, lim)
		boxRow("Left / right (0-1)", function() return math.floor(item.x * 1000 + 0.5) / 1000 end, function(v) item.x = math.clamp(v, lim[1], lim[2]) end, true)
		boxRow("Up / down (0-1)", function() return math.floor(item.y * 1000 + 0.5) / 1000 end, function(v) item.y = math.clamp(v, lim[3], lim[4]) end, true)
	end
	if X.ds.sel == "jump" and X.ds.jump then
		local j = X.ds.jump
		boxRow("Label", function() return j.label end, function(v) j.label = tostring(v):sub(1, 8) end, false)
		posRows(j, X.DS_LIM.jump)
		boxRow("Size (0.03-0.2)", function() return j.size end, function(v) j.size = math.clamp(v, 0.03, 0.2) end, true)
		boxRow("Jump height (studs)", function() return j.height end, function(v) j.height = math.clamp(v, 1, 100) end, true)
		boxRow("Extra jumps in air (0-3)", function() return j.extra end, function(v) j.extra = math.floor(math.clamp(v, 0, 3)) end, true)
		btnRow("Jump animation", j.anim ~= "" and (((j.animName ~= "" and j.animName) or j.anim):sub(1, 22) .. "  (change)") or "Pick animation...", j.anim ~= "" and C.green or C.sel, function()
			X.dsPick(function(id, name)
				j.anim, j.animName = id, tostring(name or "")
				if X.dsNeedsFrames(id) and j.type == "id" then j.type = "frames" end
				X.dsGenJump(j)
				changed()
				X.dsProps()
			end, true)
		end)
		btnRow("Anim type", X.DS_TYPES[X.dsTypeIndex(j.type)].name, j.type ~= "id" and C.sel or C.btn, function()
			j.type = X.DS_TYPES[X.dsTypeIndex(j.type) % #X.DS_TYPES + 1].key
			X.dsGenJump(j)
		end)
		if j.type ~= "id" then
			btnRow("Script (tap = rebuild)", j.codeInfo ~= "" and j.codeInfo or "not generated", j.code ~= "" and C.green or C.btn, function()
				X.dsGenJump(j)
			end)
		end
		btnRow("Fall animation", j.fall ~= "" and (((j.fallName ~= "" and j.fallName) or j.fall):sub(1, 22) .. "  (change)") or "Pick animation...", j.fall ~= "" and C.green or C.sel, function()
			X.dsPick(function(id, name)
				j.fall, j.fallName = id, tostring(name or "")
				if X.dsNeedsFrames(id) and j.type == "id" then j.type = "frames" end
				X.dsGenJump(j)
				changed()
				X.dsProps()
			end, true)
		end)
		btnRow("Jump button", "Remove jump button", C.danger, function()
			X.ds.jump = nil
			X.ds.sel = nil
		end)
		return
	end
	if X.ds.sel == "joy" and X.ds.joy then
		local j = X.ds.joy
		posRows(j, X.DS_LIM.joy)
		boxRow("Size (0.08-0.35)", function() return j.size end, function(v) j.size = math.clamp(v, 0.08, 0.35) end, true)
		boxRow("Dead zone (0-0.5)", function() return j.deadzone end, function(v) j.deadzone = math.clamp(v, 0, 0.5) end, true)
		boxRow("Run starts at (0.1-0.95)", function() return j.runAt end, function(v) j.runAt = math.clamp(v, 0.1, 0.95) end, true)
		boxRow("Sprint starts at (0.2-1)", function() return j.sprintAt end, function(v) j.sprintAt = math.clamp(v, 0.2, 1) end, true)
		boxRow("Walk speed", function() return j.walkSpeed end, function(v) j.walkSpeed = math.clamp(v, 0, 200) end, true)
		boxRow("Run speed", function() return j.runSpeed end, function(v) j.runSpeed = math.clamp(v, 0, 200) end, true)
		boxRow("Sprint speed", function() return j.sprintSpeed end, function(v) j.sprintSpeed = math.clamp(v, 0, 200) end, true)
		boxRow("Animation speed", function() return j.animSpeed end, function(v) j.animSpeed = math.clamp(v, 0.1, 5) end, true)
		btnRow("Strafe mode", j.strafe and "On: face camera, side/back anims" or "Off: turn toward movement", j.strafe and C.sel or C.btn, function() j.strafe = not j.strafe end)
		btnRow("Anim type (all anims)", X.DS_TYPES[X.dsTypeIndex(j.type)].name, j.type ~= "id" and C.sel or C.btn, function()
			j.type = X.DS_TYPES[X.dsTypeIndex(j.type) % #X.DS_TYPES + 1].key
			X.dsGenJoy(j)
		end)
		if j.type ~= "id" then
			btnRow("Scripts (tap = rebuild)", j.codeInfo ~= "" and j.codeInfo or "not generated", (j.codeInfo:sub(1, 5) == "ready") and C.green or C.btn, function()
				X.dsGenJoy(j)
			end)
		end
		for _, slot in ipairs({ { "idle", "Idle" }, { "walk", "Walk" }, { "run", "Run" }, { "sprint", "Sprint" }, { "back", "Backward" }, { "left", "Strafe left" }, { "right", "Strafe right" } }) do
			local key = slot[1]
			local has = j.a[key] ~= ""
			btnRow(slot[2] .. " anim", has and (((j.an[key] ~= "" and j.an[key]) or j.a[key]):sub(1, 22) .. "  (change)") or "Pick animation...", has and C.green or C.sel, function()
				X.dsPick(function(id, name)
					j.a[key], j.an[key] = id, tostring(name or "")
					if X.dsNeedsFrames(id) and j.type == "id" then j.type = "frames" end
					if j.type ~= "id" then X.dsGenJoy(j) end
					changed()
					X.dsProps()
				end, true)
			end)
		end
		btnRow("Joystick", "Remove joystick", C.danger, function()
			X.ds.joy = nil
			X.ds.sel = nil
		end)
		return
	end
	if not b then
		order += 1
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, 0, 0, 40)
		l.BackgroundTransparency = 1
		l.TextWrapped = true
		l.Text = "Tap a button, the joystick or the jump button on the screen above to edit it, or press + Button / + Joystick / + Jump."
		l.TextColor3 = C.sub
		l.Font = Th.font
		l.TextSize = 14
		l.LayoutOrder = order
		l.Parent = props
		return
	end
	boxRow("Label", function() return b.label end, function(v) b.label = tostring(v):sub(1, 12) end, false)
	posRows(b, X.DS_LIM.btn)
	btnRow("Animation", b.anim ~= "" and ((b.animName ~= "" and b.animName or b.anim):sub(1, 24) .. "  (change)") or "Pick animation...", b.anim ~= "" and C.green or C.sel, function()
		X.dsPick(function(id, name)
			b.anim, b.animName = id, tostring(name or "")
			if X.dsNeedsFrames(id) and b.type == "id" then b.type = "frames" end
			if b.label:match("^B%d+$") then b.label = tostring(name or "B"):sub(1, 5) end
			X.dsGenCode(b)
			changed()
			X.dsProps()
		end)
	end)
	boxRow("Or paste AnimationId", function() return "" end, function(v)
		local d = tostring(v):match("(%d%d%d+)")
		if d then
			b.anim, b.animName = "rbxassetid://" .. d, ""
			X.dsGenCode(b)
			X.dsProps()
		end
	end, false, "rbxassetid://...")
	btnRow("Anim type", X.DS_TYPES[X.dsTypeIndex(b.type)].name, b.type ~= "id" and C.sel or C.btn, function()
		b.type = X.DS_TYPES[X.dsTypeIndex(b.type) % #X.DS_TYPES + 1].key
		X.dsGenCode(b)
	end)
	if b.type ~= "id" then
		btnRow("Script (tap = rebuild)", b.codeInfo ~= "" and b.codeInfo or "not generated", b.code ~= "" and C.green or C.btn, function()
			X.dsGenCode(b)
		end)
	end
	local modes = { "once", "toggle", "hold" }
	local modeText = { once = "Play once per tap", toggle = "Tap = loop on / off", hold = "Loops while held" }
	btnRow("Mode", modeText[b.mode] or b.mode, C.btn, function()
		b.mode = modes[(table.find(modes, b.mode) or 0) % 3 + 1]
	end)
	boxRow("Cooldown (s)", function() return b.cd end, function(v) b.cd = math.clamp(v, 0, 60) end, true)
	boxRow("Speed", function() return b.speed end, function(v) b.speed = math.clamp(v, 0.05, 20) end, true)
	boxRow("Size (0.03-0.2)", function() return b.size end, function(v) b.size = math.clamp(v, 0.03, 0.2) end, true)
	boxRow("Key (PC), e.g. F", function() return b.key end, function(v) b.key = tostring(v):gsub("[^%w]", ""):sub(1, 12):upper() end, false)
	btnRow("Damage NPCs", b.dmg and "On" or "Off", b.dmg and C.sel or C.btn, function() b.dmg = not b.dmg end)
	if b.dmg then
		boxRow("Damage", function() return b.dmgAmt end, function(v) b.dmgAmt = math.clamp(v, 0, 100000) end, true)
		boxRow("Hit range (studs)", function() return b.range end, function(v) b.range = math.clamp(v, 1, 60) end, true)
		boxRow("Hit delay (s)", function() return b.delay end, function(v) b.delay = math.clamp(v, 0, 10) end, true)
		btnRow("Only NPCs", b.npcOnly and "On (skip players)" or "Off (players too)", b.npcOnly and C.sel or C.btn, function() b.npcOnly = not b.npcOnly end)
		boxRow("Damage remote (optional)", function() return b.remote end, function(v) b.remote = tostring(v):sub(1, 120) end, false, "ReplicatedStorage.Events.Hit")
	end
	btnRow("This button", "Delete button", C.danger, function()
		table.remove(X.ds.buttons, X.ds.sel)
		X.ds.sel = #X.ds.buttons > 0 and math.min(X.ds.sel, #X.ds.buttons) or nil
	end)
end

function X.dsBuild()
	local page = X.dsPage
	for _, c in ipairs(page:GetChildren()) do
		if c:GetAttribute("dsRoot") then c:Destroy() end
	end
	if page == X.dsTabPage then return X.dsLauncher(page) end
	local function root()
		local sf = newList(page, UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0))
		sf:SetAttribute("dsRoot", true)
		return sf
	end
	local sf = root()
	X.dsList = sf
	local order = 0
	local function text(str, h, color)
		order += 1
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -6, 0, h)
		l.BackgroundTransparency = 1
		l.TextWrapped = true
		l.Text = str
		l.TextColor3 = color or C.sub
		l.Font = Th.font
		l.TextSize = 14
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = Enum.TextYAlignment.Top
		l.LayoutOrder = order
		l.Parent = sf
		return l
	end

	if X.REQUIRE_KEY and not X.access.ok then
		text("Design Script is for approved users only. The finished script is built on the owner's server, so it only works with a valid key.", 56, C.text)
		local status = text(X.access.msg ~= "" and X.access.msg or "Paste your key and press Unlock.", 44, X.access.msg ~= "" and C.danger or C.sub)
		order += 1
		local keyBox = X.mkBox(sf, 10, "", "paste your key here")
		keyBox.Size = UDim2.new(1, -6, 0, 32)
		keyBox.LayoutOrder = order
		order += 1
		local go = K.newButton(sf, "Unlock", C.green)
		go.Size = UDim2.new(1, -6, 0, 34)
		go.LayoutOrder = order
		go.MouseButton1Click:Connect(function()
			local key = keyBox.Text:gsub("%s", "")
			if #key < 20 then
				status.Text = "That does not look like a key."
				return
			end
			status.Text = "Checking..."
			X.accessVerify(key, function()
				X.dsBuild()
			end)
		end)
		return
	end

	sf:Destroy()
	X.dsList = nil
	local function tag(o)
		o:SetAttribute("dsRoot", true)
		return o
	end
	if X.ds.sel ~= nil and not X.dsItem(X.ds.sel) then X.ds.sel = nil end

	local bar = tag(X.mkBar(page, 4, 30))
	X.mkTool(bar, "+ Button", 76, C.green, function() X.dsNew() X.svDirty = true end)
	X.mkTool(bar, "+ Jump", 70, C.green, function()
		X.ds.jump = X.ds.jump or X.jumpNew()
		X.dsSelect("jump")
	end)
	X.mkTool(bar, "+ Joystick", 92, C.green, function()
		X.ds.joy = X.ds.joy or X.joyNew()
		X.dsSelect("joy")
	end)
	X.mkTool(bar, "Edit", 52, C.sel, function()
		local sel = X.ds.sel
		if sel == nil or not X.dsItem(sel) then sel = X.dsLast end
		if sel == nil or not X.dsItem(sel) then
			local only = nil
			if #X.ds.buttons == 1 and not X.ds.joy and not X.ds.jump then only = 1
			elseif #X.ds.buttons == 0 and X.ds.joy and not X.ds.jump then only = "joy"
			elseif #X.ds.buttons == 0 and X.ds.jump and not X.ds.joy then only = "jump" end
			sel = only
		end
		if sel == nil or not X.dsItem(sel) then
			return X.dsMsg("tap a button on the screen first, then press Edit")
		end
		X.ds.sel = sel
		X.dsPanelOpen = true
		X.dsMark()
		local okP, err = pcall(function()
			X.dsPanelShow()
			X.dsProps()
		end)
		if not okP then X.dsMsg("settings window error: " .. tostring(err)) end
	end)
	X.mkTool(bar, "Copy script", 92, C.sel, function(b)
		X.dsGenerate(function(code)
			toClip(code, "the Design Script")
			K.flash(b, "Copied")
		end)
	end)
	X.mkTool(bar, "View code", 84, C.btn, function()
		X.dsGenerate(function(code)
			openViewer("Design Script", { { name = "Script", get = function(cb2) cb2(code) end } }, 1)
		end)
	end)
	X.mkTool(bar, "Download", 84, C.green, function(b)
		X.dsGenerate(function(code)
			X.saveScriptFile(code, "DesignScript", b)
		end)
	end)
	X.mkTool(bar, "Edit code", 80, C.btn, function()
		X.dsGenerate(function(code)
			X.codeEdit("Design Script - edit / run", code, function(text) toClip(text, "your edited Design Script") end)
		end)
	end)
	X.mkTool(bar, "Run now", 74, C.btn, function(b)
		X.dsGenerate(function(code)
			local loader = loadstring or load
			local fn, err = loader and loader(code)
			if fn then
				pcall(fn)
				K.flash(b, "Running")
			else
				out("Design Script: " .. tostring(err or "no loadstring"))
			end
		end)
	end)
	X.mkTool(bar, "Clear all", 76, C.danger, function()
		X.confirm("Clear the design?", "Removes all buttons from the screen.", function()
			X.ds.buttons, X.ds.joy, X.ds.jump = {}, nil, nil
			X.svDirty = true
			X.dsClose()
			X.dsDraw()
		end)
	end)
	if X.REQUIRE_KEY then
		X.mkTool(bar, "Change key", 88, C.btn, function()
			X.access.ok, X.access.key = false, ""
			if writefile then pcall(writefile, X.KEY_FILE, "") end
			X.dsBuild()
		end)
	end

	local stage = tag(Instance.new("Frame"))
	stage.Name = "DesignStage"
	stage:SetAttribute("NoCorner", true)
	stage.Position = UDim2.new(0, 6, 0, 38)
	stage.Size = UDim2.new(1, -12, 1, -44)
	stage.BackgroundColor3 = Color3.fromRGB(8, 10, 14)
	stage.BorderSizePixel = 0
	stage.ClipsDescendants = true
	stage.Parent = page

	local screen = Instance.new("Frame")
	screen.Name = "Screen"
	screen:SetAttribute("NoCorner", true)
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Position = UDim2.new(0.5, 0, 0.5, 0)
	screen.Size = UDim2.new(1, 0, 1, 0)
	screen.BackgroundColor3 = Color3.fromRGB(26, 32, 46)
	screen.BorderSizePixel = 0
	screen.ClipsDescendants = true
	screen.Parent = stage
	local asp = Instance.new("UIAspectRatioConstraint")
	local cam = workspace.CurrentCamera
	local vs = cam and cam.ViewportSize or Vector2.new(16, 9)
	asp.AspectRatio = math.clamp(vs.X / math.max(vs.Y, 1), 1.2, 2.4)
	asp.Parent = screen
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromRGB(34, 44, 66), Color3.fromRGB(14, 18, 26))
	grad.Rotation = 90
	grad.Parent = screen

	local bg = Instance.new("TextButton")
	bg:SetAttribute("NoCorner", true)
	bg.Size = UDim2.new(1, 0, 1, 0)
	bg.BackgroundTransparency = 1
	bg.AutoButtonColor = false
	bg.Text = ""
	bg.ZIndex = 1
	bg.Parent = screen
	bg.MouseButton1Click:Connect(X.dsClose)
	for _, f in ipairs({ 1 / 3, 2 / 3 }) do
		local v = Instance.new("Frame")
		v:SetAttribute("NoCorner", true)
		v.Position = UDim2.new(f, 0, 0, 0)
		v.Size = UDim2.new(0, 1, 1, 0)
		v.BackgroundColor3 = Color3.new(1, 1, 1)
		v.BackgroundTransparency = 0.94
		v.BorderSizePixel = 0
		v.ZIndex = 1
		v.Parent = screen
		local h = Instance.new("Frame")
		h:SetAttribute("NoCorner", true)
		h.Position = UDim2.new(0, 0, f, 0)
		h.Size = UDim2.new(1, 0, 0, 1)
		h.BackgroundColor3 = Color3.new(1, 1, 1)
		h.BackgroundTransparency = 0.94
		h.BorderSizePixel = 0
		h.ZIndex = 1
		h.Parent = screen
	end
	local hint = Instance.new("TextLabel")
	hint:SetAttribute("NoCorner", true)
	hint.Size = UDim2.new(1, 0, 1, 0)
	hint.BackgroundTransparency = 1
	hint.Text = "your screen\nPress + Button, + Jump or + Joystick.\nThe real button shows up here: drag it, tap it to edit it."
	hint.TextColor3 = Color3.fromRGB(96, 108, 132)
	hint.Font = Th.bold
	hint.TextSize = 16
	hint.TextWrapped = true
	hint.ZIndex = 1
	hint.Parent = screen
	X.dsHint = hint
	X.dsPv = screen

	X.dsPanelLast = nil
	X.dsDraw()
	X.dsProps()
end

function X.timed(name, fn, ...)
	if X.off[name] then return end
	local t0 = os.clock()
	local ok, err = pcall(fn, ...)
	local dt = os.clock() - t0
	local c = X.cost[name]
	if not c then
		c = { ms = 0, n = 0, rate = 0, rms = 0, hot = 0 }
		X.cost[name] = c
	end
	if dt < 0.1 then c.ms += dt * 1000 end
	c.n += 1
	if not ok and os.clock() - (X.errT or 0) > 5 then
		X.errT = os.clock()
		warn("[Logger] " .. name .. " error: " .. tostring(err))
	end
end

function X.guardBanner()
	local names = {}
	for _, k in ipairs(X.GUARD_ORDER) do
		if X.off[k] and X.offWhy[k] ~= "turned off by you" then names[#names + 1] = X.GUARD[k] end
	end
	if #names == 0 then
		if X.banner then X.banner.Visible = false end
		return
	end
	if not X.banner then
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(0.5, 0)
		b.Position = UDim2.new(0.5, 0, 0, 52)
		b.Size = UDim2.new(0, 340, 0, 56)
		b.BackgroundColor3 = C.danger
		b.BorderSizePixel = 0
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.Font = Th.font
		b.TextSize = 14
		b.TextWrapped = true
		b.ZIndex = 100
		b.Parent = gui
		local bs = Instance.new("UIScale")
		bs.Name = "AVLScale"
		bs.Scale = X.guiScale()
		bs.Parent = b
		b.MouseButton1Click:Connect(function()
			local keys = {}
			for k in pairs(X.off) do keys[#keys + 1] = k end
			for _, k in ipairs(keys) do X.guardBack(k) end
		end)
		X.banner = b
	end
	X.banner.Visible = true
	X.banner.Text = "Auto-protect turned OFF: " .. table.concat(names, ", ") .. " (it was causing lag). Tap here to turn back on, or Settings > Auto-protect."
end

function X.guardTrip(name, why)
	X.off[name] = true
	X.offWhy[name] = why
	local msg = string.format(
		"Auto-protect: %s turned OFF - %s. To turn it back on: tap the red bar at the top, or Settings > Auto-protect > %s.",
		X.GUARD[name], why, X.GUARD[name]
	)
	out(msg)
	warn("[Logger] " .. msg)
	X.guardBanner()
	K.syncUI()
end

function X.guardBack(name)
	X.off[name] = nil
	X.offWhy[name] = nil
	X.cost[name] = nil
	X.guardBanner()
	K.syncUI()
end

function X.guardStep(dt)
	local g = X.g
	g.frames += 1
	g.time += dt
	g.worst = math.max(g.worst, dt)
	if g.time < 1 then return end
	local fps, avgDt = g.frames / g.time, g.time / g.frames
	local top, topMs = nil, 0
	for name, c in pairs(X.cost) do
		c.rms, c.rate = c.ms / g.time, c.n / g.time
		if c.rms > topMs and not X.off[name] then top, topMs = name, c.rms end
		c.ms, c.n = 0, 0
	end
	local lagging = avgDt > 0.045 or g.worst > 0.3
	g.frames, g.time, g.worst = 0, 0, 0
	if not X.guardOn or os.clock() - X.t0 < 6 then return end
	for name, c in pairs(X.cost) do
		if not X.off[name] and c.rate > 80 then
			c.hot += 1
			if c.hot >= 2 then
				return X.guardTrip(name, string.format("it was handling %d events per second (spam)", c.rate))
			end
		else
			c.hot = 0
		end
	end
	if lagging and top and topMs > 50 then
		X.guardTrip(top, string.format("it used %d ms of every second while the game ran at %d FPS", topMs, fps))
	end
end

X.svLoad()
X.svReady = true
X.svRender()
task.spawn(function()
	while gui.Parent and Run.alive do
		task.wait(1.5)
		if X.svDirty then
			X.svDirty = false
			X.svWrite()
		end
		if X.keptDirty then
			X.keptDirty = false
			pcall(X.keptWrite)
		end
		X.keepTick = (X.keepTick or 0) + 1
		if X.keepTick % 4 == 0 then pcall(X.keepNext) end
	end
end)
X.dsBuild()
task.spawn(function()
	if isfile and readfile and X.KEY_FILE then
		local okF, key = pcall(function() return isfile(X.KEY_FILE) and readfile(X.KEY_FILE) or "" end)
		key = okF and tostring(key):gsub("%s", "") or ""
		if #key >= 20 then X.accessVerify(key, function() X.dsBuild() end) end
	end
end)
table.insert(Run.conns, RunService.Heartbeat:Connect(function(dt)
	if Run.alive then X.guardStep(dt) end
end))

local lastSavedJson
saveSettings = function()
	if not writefile then return end
	local function labelsFor(set, labels)
		local t = {}
		for id in pairs(set) do t[id] = labels[id] or "" end
		return t
	end
	local ok, json = pcall(function()
		return HttpService:JSONEncode({
			version = 3, themeV = 2, theme = Th.cur.name, filter = X.filter, compact = X.compact, deepHook = X.deep,
			thorough = X.thorough, guessFX = X.guess, objOn = X.objOn, gui2d = X.gui2d, guardOn = X.guardOn, fxPre = X.pre,
			quality = QUALITY, ownOnly = ownOnly, uniqueOnly = uniqueOnly, detailedMode = detailedMode,
			tab = lastLogTab,
			excluded = labelsFor(excluded, animLabel),
			blocked = labelsFor(blocked, animLabel),
			logVariants = X.variants, strictFX = X.strict, fxAll = X.fxAll, guiSize = X.guiSize, logCutscenes = X.cutscenes, logMovement = X.logMove, cut = X.cut and X.cut.saveOpts(),
			autoCombineV3 = X.combo and X.combo.on, comboGap = X.combo and X.combo.gap,
			blockedVFX = labelsFor(X.blockV, vfxLabel),
			blockedSFX = labelsFor(X.blockS, sfxLabel),
			excludedVFX = labelsFor(excludedVFX, vfxLabel),
			excludedSFX = labelsFor(excludedSFX, sfxLabel),
			window = mainWin.getState(),
		})
	end)
	if ok and json ~= lastSavedJson then
		if pcall(writefile, SETTINGS_FILE, json) then lastSavedJson = json end
	end
end

task.spawn(function()
	while gui.Parent do
		task.wait(2)
		saveSettings()
	end
end)

Run.cleanup = function()
	Run.alive = false
	pcall(function() if X.cut then X.cut.shutdown() end end)
		pcall(X.pvClose)
	pcall(function() if X.vfxEd and X.vfxEd.stage then X.vfxEd.stage:Destroy() end end)
	pcall(X.edClose)
	pcall(X.aeClose)
	pcall(X.v3Close)
	pcall(function() if X.dsWin then X.dsWin.destroy() end end)
	pcall(X.tpFxClear)
	if X.auto then X.auto.stop = true end
	pcall(function() if X.loadGui then X.loadGui:Destroy() end end)
	pcall(function() if X.dialog then X.dialog:Destroy() end end)
	pcall(saveSettings)
	for _, c in ipairs(Run.conns) do pcall(function() c:Disconnect() end) end
	pcall(function() gui:Destroy() end)
end

local worldList, soundList = workspace:GetDescendants(), SoundService:GetDescendants()

table.insert(Run.conns, workspace.DescendantAdded:Connect(function(d)
	if not Run.alive then return end
	if X.modelOn ~= false and (d:IsA("Model") or d:IsA("Tool") or d:IsA("Accoutrement") or d:IsA("BasePart")) then
		task.defer(X.timed, "model", X.watchModel, d)
	end
	if d:IsA("Animator") then
		if not d:GetAttribute("_LoggerClone") then watchAnimator(d) end
	elseif d:IsA("Sound") then
		X.timed("sfx", hookSound, d, true)
	elseif VFX_CLASSES[d.ClassName] then
		task.defer(X.timed, "vfx", watchVFX, d)
	elseif X.objOn and (d:IsA("Model") or d:IsA("Tool") or d:IsA("Accoutrement") or d:IsA("BasePart")) then
		task.defer(X.timed, "obj", X.watchObj, d)
	elseif X.objOn and X.gui2d ~= false and (d:IsA("BillboardGui") or d:IsA("SurfaceGui")) then
		task.delay(0.25, function()
			if not Run.alive or not d.Parent or d:GetAttribute("_Replay") or d:GetAttribute("_LoggerClone") then return end
			if X.guiCache then X.guiCache[d] = nil end
			pcall(recordFX, "gui", d, nil, os.clock())
		end)
	end
end))
table.insert(Run.conns, RunService.Heartbeat:Connect(function()
	if Run.alive and X.objOn then X.timed("cam", X.camStep) end
end))
table.insert(Run.conns, SoundService.DescendantAdded:Connect(function(d)
	if Run.alive and d:IsA("Sound") then X.timed("sfx", hookSound, d, true) end
end))

-- M1 (basic attack): the action animations that start right after a click, in the order they were used
X.m1 = {}
X.m1Click = 0
do
	local UIS = game:GetService("UserInputService")
	table.insert(Run.conns, UIS.InputBegan:Connect(function(input, gp)
		if gp then return end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			X.m1Click = os.clock()
			X.m1RigVisible = false
			local ch = lp.Character
			if ch then
				for _, c in ipairs(ch:GetChildren()) do
					if c:IsA("Model") then
						local seen = 0
						for _, d in ipairs(c:GetDescendants()) do
							if d:IsA("BasePart") then
								seen += 1
								if d.Transparency < 0.9 then X.m1RigVisible = true break end
								if seen > 150 then break end
							end
						end
					end
					if X.m1RigVisible then break end
				end
			end
		end
	end))
end
function X.m1Add(id)
	for _, v in ipairs(X.m1) do
		if v == id then return end
	end
	if #X.m1 < 12 then X.m1[#X.m1 + 1] = id end
end

-- transformations: when the game swaps my character for a transformation (or welds one on), watch every animator of it,
-- also the ones that sit outside the workspace (nil parent)
do
	local function rescanMine()
		if not Run.alive or X.rigOn == false then return end
		local ch = lp.Character
		if ch then
			for _, d in ipairs(ch:GetDescendants()) do
				if d:IsA("Animator") and not d:GetAttribute("_LoggerClone") then pcall(watchAnimator, d) end
			end
		end
		if getnilinstances then
			local okN, nils = pcall(getnilinstances)
			if okN and type(nils) == "table" then
				for i, d in ipairs(nils) do
					if i > 3000 then break end
					if typeof(d) == "Instance" and d:IsA("Animator") and not d:GetAttribute("_LoggerClone") then pcall(watchAnimator, d) end
				end
			end
		end
	end
	table.insert(Run.conns, lp:GetPropertyChangedSignal("Character"):Connect(function()
		task.delay(0.4, rescanMine)
		task.delay(2, rescanMine)
	end))
	task.spawn(function()
		while Run.alive do
			task.wait(3)
			pcall(rescanMine)
		end
	end)
end

-- the transformation is often parked (hidden) inside the character the whole time, so nothing is ever "added":
-- log it when it becomes visible or one of its animators starts playing
do
	local state, last = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
	local function look(model)
		local playing, shown, seen = false, false, 0
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("Animator") then
				local okT, tracks = pcall(d.GetPlayingAnimationTracks, d)
				if okT and #tracks > 0 then playing = true end
			elseif d:IsA("BasePart") and not shown then
				seen += 1
				if d.Transparency < 0.9 then shown = true end
			end
			if playing and shown then break end
		end
		return shown or playing
	end
	task.spawn(function()
		while Run.alive do
			task.wait(0.25)
			local ch = lp.Character
			if ch and X.rigOn ~= false and X.objOn then
				for _, c in ipairs(ch:GetChildren()) do
					if c:IsA("Model") and X.isRigTop(c) then
						local okL, on = pcall(look, c)
						if okL then
							local was = state[c]
							state[c] = on
							local now = os.clock()
							if on and not was and now - (last[c] or -10) > 1.5 then
								last[c] = now
								pcall(X.watchObj, c)
							end
						end
					end
				end
			end
		end
	end)
end

-- screen effects (bloom, blur, color correction, atmosphere...) live in Lighting, not workspace
do
	local Lt = game:GetService("Lighting")
	table.insert(Run.conns, Lt.DescendantAdded:Connect(function(d)
		if Run.alive and VFX_CLASSES[d.ClassName] then task.defer(X.timed, "vfx", watchVFX, d) end
	end))
	task.spawn(function()
		for _, d in ipairs(Lt:GetDescendants()) do
			if not Run.alive then return end
			if VFX_CLASSES[d.ClassName] then
				pcall(function()
					d:GetPropertyChangedSignal("Enabled"):Connect(function()
						if Run.alive and d.Enabled and not d:GetAttribute("_LoggerClone") and not d:GetAttribute("_Replay") then
							logVFX(d)
						end
					end)
				end)
			end
		end
	end)
end

task.spawn(function()
	local n = 0
	for _, d in ipairs(worldList) do
		if not Run.alive then return end
		n += 1
		if n % 500 == 0 then task.wait() end
		pcall(function()
			if d:IsA("Animator") then
				if not d:GetAttribute("_LoggerClone") then watchAnimator(d) end
			elseif d:IsA("Sound") then
				hookSound(d, false)
			elseif VFX_CLASSES[d.ClassName] then
				local okE = pcall(function() return d.Enabled end)
				if okE then
					d:GetPropertyChangedSignal("Enabled"):Connect(function()
						if Run.alive and d.Enabled and not d:GetAttribute("_LoggerClone") and not d:GetAttribute("_Replay") then
							logVFX(d)
						end
					end)
				end
			end
		end)
	end
	for _, d in ipairs(soundList) do
		if not Run.alive then return end
		if d:IsA("Sound") then pcall(hookSound, d, false) end
	end
	worldList, soundList = nil, nil
end)

do
	local env = (getgenv and getgenv()) or _G
	local H = env.__AVLHook3
	local TERRAIN_FILL = { FillBlock = true, FillBall = true, FillCylinder = true, FillWedge = true, FillCorner = true, FillRegion = true, SetCells = true, SetCell = true }
	if not H and X.deep and hookmetamethod and getnamecallmethod and newcclosure then
		H = {}
		local okH = pcall(function()
			local old
			old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
				local m = getnamecallmethod()
				if TERRAIN_FILL[m] and H.terrain and typeof(self) == "Instance" and self.ClassName == "Terrain" and not (checkcaller and checkcaller()) then
					local args = { ... }
					task.defer(H.terrain, m, os.clock(), args)
				end
				if m == "PlayLocalSound" and H.fn and typeof(self) == "Instance" and not (checkcaller and checkcaller()) then
					local snd = (...)
					if typeof(snd) == "Instance" then task.defer(H.fn, snd, "Play", os.clock()) end
				elseif m == "Destroy" and H.fn and typeof(self) == "Instance" and self.ClassName == "Sound" and self.PlayOnRemove
					and not (checkcaller and checkcaller()) then
					task.defer(H.fn, self, "Play", os.clock())
				end
				if (m == "Emit" or m == "Play") and H.fn and typeof(self) == "Instance"
					and not (checkcaller and checkcaller()) then
					if H.block then
						local okB, blockedCall = pcall(H.block, self, m)
						if okB and blockedCall then return end
					end
					task.defer(H.fn, self, m, os.clock(), (...))
				end
				if setnamecallmethod then setnamecallmethod(m) end
				return old(self, ...)
			end))
		end)
		if okH then env.__AVLHook3 = H else H = nil end
	end
	if H then
		local function luaLit(v, depth)
			depth = depth or 0
			if depth > 2 then return "nil" end
			local ty = typeof(v)
			if ty == "CFrame" then
				local c = { v:GetComponents() }
				return "CFrame.new(" .. table.concat(c, ", ") .. ")"
			elseif ty == "Vector3" then
				return string.format("Vector3.new(%s, %s, %s)", v.X, v.Y, v.Z)
			elseif ty == "Vector3int16" then
				return string.format("Vector3int16.new(%d, %d, %d)", v.X, v.Y, v.Z)
			elseif ty == "number" then
				return tostring(v)
			elseif ty == "boolean" then
				return tostring(v)
			elseif ty == "string" then
				return string.format("%q", v)
			elseif ty == "EnumItem" then
				return tostring(v)
			elseif ty == "Region3" then
				return string.format("Region3.new(%s, %s)", luaLit(v.CFrame.Position - v.Size / 2), luaLit(v.CFrame.Position + v.Size / 2))
			elseif ty == "table" then
				local parts, n = {}, 0
				for k, kv in pairs(v) do
					n += 1
					if n > 40 then
						parts[#parts + 1] = "--[[truncated]]"
						break
					end
					if type(k) == "number" then
						parts[#parts + 1] = luaLit(kv, depth + 1)
					else
						parts[#parts + 1] = string.format("[%q]=%s", tostring(k), luaLit(kv, depth + 1))
					end
				end
				return "{" .. table.concat(parts, ",") .. "}"
			elseif v == nil then
				return "nil"
			end
			return "nil --[[" .. tostring(ty) .. " not supported]]"
		end
		local groundN = 0
		H.terrain = function(m, at, args)
			if not Run.alive or not X.deep or not X.objOn then return end
			groundN += 1
			if groundN > 60 then return end
			pcall(function()
				local lits = {}
				for i, a in ipairs(args) do lits[i] = luaLit(a) end
				local argStr = table.concat(lits, ", ")
				local function replay()
					local t = workspace:FindFirstChildOfClass("Terrain")
					if t then t[m](t, table.unpack(args)) end
				end
				local function script() return string.format("local Terrain = workspace:FindFirstChildOfClass(\"Terrain\")\nif Terrain then\n\tTerrain:%s(%s)\nend\n", m, argStr) end
				local detail = string.format("Terrain:%s(%s)\nA ground deformation (crater, wall, trench...) carved into the terrain.", m, argStr)
				local key = "ground|" .. m .. "|" .. tostring(math.floor(at * 20))
				local actions = {
					act("Copy", function(btn)
						toClip(script(), "the terrain deformation script")
						K.flash(btn, "Copied!")
					end, C.sel, 1, 1),
					runAct(replay, 1, 0.9),
					act("VIEW FULL CODE", function()
						openViewer("Ground - " .. m, { { name = "Script", get = function(cb) cb(script()) end } }, 1)
					end, C.sel, 1, 2.2),
				}
				addEntry("OBJ", key, "Ground: " .. m, detail, m, actions, Color3.fromRGB(130, 170, 90))
			end)
		end
		H.block = function(inst, m)
			if not Run.alive or (next(X.blockV) == nil and next(X.blockS) == nil) then return false end
			if inst:GetAttribute("_Replay") or inst:GetAttribute("_LoggerClone") then return false end
			local cls = inst.ClassName
			if m == "Emit" and cls == "ParticleEmitter" then
				local key = X.vfxBlockKey(inst)
				return key ~= nil and X.blockV[key] == true
			elseif m == "Play" and cls == "Sound" then
				return X.blockS[inst.SoundId] == true
			end
			return false
		end
		H.fn = function(inst, m, at, a1)
			if not Run.alive or not X.deep then return end
			pcall(function()
				if inst:GetAttribute("_Replay") or inst:GetAttribute("_LoggerClone") then return end
				local cls = inst.ClassName
				if m == "Emit" and cls == "ParticleEmitter" then
					logVFX(inst, { emit = math.max(tonumber(a1) or 1, 1), enabled = false }, at)
				elseif m == "Play" and cls == "Sound" then
					logSFX(inst, at)
				end
			end)
		end
	end
end

setTab(currentTab == "Filters" and "Anim" or currentTab)
K.syncUI()
refreshAll()
task.spawn(function() pcall(X.blockApply) end)
if loaded then
	out(string.format(
		"Loaded saved settings: %d excluded, %d blocked.",
		K.countKeys(excluded) + K.countKeys(excludedVFX) + K.countKeys(excludedSFX), K.countKeys(blocked)
	))
end

do
	local EX = {}
	X.ex = EX
	local ROW = 22
	EX.expanded, EX.rows, EX.pool = {}, {}, {}
	EX.cnt = { anim = {}, sfx = {}, vfx = {} }
	EX.all, EX.anims, EX.byId, EX.nilExtra, EX.logNodes = {}, {}, {}, {}, {}
	EX.kind, EX.results, EX.gen, EX.sel = "all", nil, 0, nil
	EX.nilRoot = { name = "Nil Instances", class = "Folder", virt = "nil" }
	EX.logRoot = { name = "Logged animations", class = "Folder", virt = "log" }
	local V = {}

	local KEYWORDS = {}
	for w in ("and break do else elseif end false for function if in local nil not or repeat return then true until while continue"):gmatch("%a+") do KEYWORDS[w] = true end
	local FXK = { ParticleEmitter = true, Beam = true, Trail = true, Fire = true, Smoke = true, Sparkles = true, Explosion = true }
	local ORDER = {}
	for i, n in ipairs({ "Workspace", "Players", "Lighting", "ReplicatedFirst", "ReplicatedStorage", "StarterGui", "StarterPack", "StarterPlayer", "SoundService", "Teams", "Chat", "TextChatService" }) do ORDER[n] = i end
	local KIND_COL = { anim = "#7db9ff", sfx = "#8be08b", vfx = "#ffaa5a" }
	local KIND_NAME = { all = "Show: All", anim = "Show: Anims", sfx = "Show: Sounds", vfx = "Show: VFX" }
	local KIND_NEXT = { all = "anim", anim = "sfx", sfx = "vfx", vfx = "all" }

	local function isInst(n) return typeof(n) == "Instance" end
	local function nName(n) if isInst(n) then return n.Name end return n.name or "?" end
	local function nClass(n) if isInst(n) then return n.ClassName end return n.class or "Folder" end
	local function kindOf(cn)
		if cn == "Animation" then return "anim" end
		if cn == "Sound" then return "sfx" end
		if FXK[cn] then return "vfx" end
		return nil
	end
	local function normId(v)
		if type(v) ~= "string" then v = tostring(v) end
		return v:match("%d+") or v
	end

	local function iconKey(n)
		if not isInst(n) then
			if n.virt == "nil" then return "nil" end
			return "anim"
		end
		local cn = n.ClassName
		if cn == "Animation" or cn == "AnimationController" or cn == "Animator" or cn == "KeyframeSequence" or cn == "AnimationTrack" then return "anim" end
		if cn == "Sound" or cn == "SoundGroup" then return "sound" end
		if FXK[cn] then return "fx" end
		if cn:find("Light") or cn == "Highlight" then return "light" end
		if cn == "Folder" or cn == "Configuration" then return "folder" end
		if cn == "Model" or cn == "Actor" then return "model" end
		if cn == "Tool" or cn == "Accessory" or cn == "Accoutrement" or cn == "Hat" then return "tool" end
		if cn == "ModuleScript" then return "module" end
		if cn:find("Script") then return "script" end
		if cn:find("Remote") or cn:find("Bindable") then return "remote" end
		if cn == "ImageLabel" or cn == "ImageButton" or cn == "Decal" or cn == "Texture" or cn == "SurfaceAppearance" then return "image" end
		if cn == "TextLabel" or cn == "TextButton" or cn == "TextBox" then return "text" end
		if cn:find("Gui") or cn:find("Frame") or cn:find("UI") then return "gui" end
		if cn == "Humanoid" or cn == "Player" or cn == "HumanoidDescription" then return "humanoid" end
		if cn:find("Value") then return "value" end
		if cn == "Motor6D" or cn:find("Weld") or cn == "Attachment" or cn:find("Constraint") then return "joint" end
		if cn == "Camera" then return "camera" end
		if cn:find("Part") or cn:find("Union") or cn:find("Mesh") or cn:find("Seat") or cn:find("Spawn") or cn == "Terrain" then return "part" end
		if n.Parent == game then return "service" end
		return "other:" .. cn:sub(1, 1)
	end

	local function box(parent, x, y, w, h, col, round)
		local f = Instance.new("Frame")
		f:SetAttribute("NoCorner", true)
		f.BorderSizePixel = 0
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(w, h)
		f.BackgroundColor3 = col
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, round)
			c.Parent = f
		end
		f.Parent = parent
		return f
	end
	local function glyph(parent, text, col, size)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromOffset(16, 16)
		t.Font = Enum.Font.SourceSansBold
		t.TextSize = size or 13
		t.TextColor3 = col or Color3.new(1, 1, 1)
		t.Text = text
		t.Parent = parent
	end

	function EX.drawIcon(h, key)
		for _, c in ipairs(h:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		local W = Color3.new(1, 1, 1)
		if key == "folder" then
			box(h, 0, 2, 7, 4, Color3.fromRGB(222, 181, 84), 1)
			box(h, 0, 4, 16, 10, Color3.fromRGB(222, 181, 84), 1)
			box(h, 0, 6, 16, 2, Color3.fromRGB(242, 208, 125))
		elseif key == "model" then
			box(h, 1, 1, 10, 10, Color3.fromRGB(100, 122, 172), 1)
			box(h, 5, 5, 10, 10, Color3.fromRGB(140, 166, 216), 1)
			box(h, 5, 5, 10, 2, Color3.fromRGB(180, 200, 240))
		elseif key == "part" then
			box(h, 1, 3, 14, 10, Color3.fromRGB(150, 150, 156), 1)
			box(h, 1, 3, 14, 3, Color3.fromRGB(205, 205, 212), 1)
		elseif key == "tool" then
			box(h, 7, 2, 3, 13, Color3.fromRGB(150, 100, 60), 1)
			box(h, 3, 1, 11, 5, Color3.fromRGB(200, 200, 208), 1)
		elseif key == "script" or key == "module" then
			local col = key == "script" and Color3.fromRGB(70, 175, 105) or Color3.fromRGB(150, 110, 205)
			box(h, 2, 1, 12, 14, col, 2)
			box(h, 4, 4, 8, 1, W)
			box(h, 4, 7, 8, 1, W)
			box(h, 4, 10, 5, 1, W)
		elseif key == "sound" then
			box(h, 1, 5, 3, 6, Color3.fromRGB(110, 205, 120), 1)
			box(h, 5, 3, 3, 10, Color3.fromRGB(110, 205, 120), 1)
			box(h, 9, 1, 3, 14, Color3.fromRGB(110, 205, 120), 1)
			box(h, 13, 4, 2, 8, Color3.fromRGB(110, 205, 120), 1)
		elseif key == "anim" then
			box(h, 0, 0, 16, 16, Color3.fromRGB(80, 155, 255), 8)
			glyph(h, ">", W, 14)
		elseif key == "fx" then
			box(h, 0, 0, 16, 16, Color3.fromRGB(255, 150, 60), 8)
			box(h, 3, 3, 3, 3, W, 2)
			box(h, 9, 6, 4, 4, W, 2)
			box(h, 5, 10, 2, 2, W, 1)
		elseif key == "light" then
			box(h, 2, 0, 12, 12, Color3.fromRGB(255, 220, 90), 6)
			box(h, 5, 12, 6, 3, Color3.fromRGB(170, 170, 175), 1)
		elseif key == "gui" then
			box(h, 1, 2, 14, 12, Color3.fromRGB(100, 150, 235), 2)
			box(h, 1, 2, 14, 3, Color3.fromRGB(60, 100, 190), 1)
		elseif key == "image" then
			box(h, 1, 2, 14, 12, Color3.fromRGB(232, 232, 232), 2)
			box(h, 3, 4, 10, 8, Color3.fromRGB(110, 170, 230))
			box(h, 3, 9, 10, 3, Color3.fromRGB(90, 170, 100))
		elseif key == "text" then
			box(h, 1, 2, 14, 12, Color3.fromRGB(100, 150, 235), 2)
			glyph(h, "T", W, 12)
		elseif key == "remote" then
			box(h, 0, 0, 16, 16, Color3.fromRGB(235, 195, 80), 3)
			glyph(h, "<>", Color3.fromRGB(60, 45, 10), 12)
		elseif key == "value" then
			box(h, 1, 1, 14, 14, Color3.fromRGB(80, 190, 175), 3)
			glyph(h, "=", W, 14)
		elseif key == "humanoid" then
			box(h, 5, 0, 6, 6, Color3.fromRGB(140, 220, 200), 3)
			box(h, 3, 7, 10, 8, Color3.fromRGB(140, 220, 200), 3)
		elseif key == "joint" then
			box(h, 1, 5, 6, 6, Color3.fromRGB(210, 140, 200), 1)
			box(h, 9, 5, 6, 6, Color3.fromRGB(210, 140, 200), 1)
			box(h, 6, 7, 4, 2, Color3.fromRGB(240, 190, 235))
		elseif key == "camera" then
			box(h, 1, 4, 10, 9, Color3.fromRGB(95, 95, 102), 2)
			box(h, 11, 6, 4, 5, Color3.fromRGB(150, 150, 158), 1)
		elseif key == "service" then
			box(h, 0, 0, 16, 16, Color3.fromRGB(150, 170, 205), 8)
			box(h, 5, 5, 6, 6, Color3.fromRGB(55, 65, 90), 3)
		elseif key == "nil" then
			box(h, 1, 1, 14, 14, Color3.fromRGB(85, 85, 92), 7)
			glyph(h, "?", W, 13)
		else
			box(h, 1, 1, 14, 14, Color3.fromRGB(140, 140, 146), 3)
			glyph(h, (key:match("^other:(.*)$") or "?"):upper(), W, 11)
		end
	end

	function EX.path(inst)
		local chain, p, g = {}, inst, 0
		while p and g < 100 do table.insert(chain, 1, p); p = p.Parent; g += 1 end
		if chain[1] ~= game then
			return string.format(
				"local obj\nfor _, i in ipairs(getnilinstances()) do\n\tif i.Name == %q and i.ClassName == %q then obj = i break end\nend\n-- (this one has no parent in the game)",
				inst.Name, inst.ClassName
			)
		end
		local s = "game"
		for i = 2, #chain do
			local c = chain[i]
			if i == 2 then
				if c == workspace then s = "workspace" else s = string.format("game:GetService(%q)", c.ClassName) end
			elseif c == lp then
				s = s .. ".LocalPlayer"
			elseif c.Name:match("^[%a_][%w_]*$") and not KEYWORDS[c.Name] then
				s = s .. "." .. c.Name
			else
				s = s .. string.format("[%q]", c.Name)
			end
		end
		return s
	end

	function EX.nilList()
		if not EX.nilCache then
			local list = {}
			if getnilinstances then
				local ok, l = pcall(getnilinstances)
				if ok and type(l) == "table" then
					for _, i in ipairs(l) do
						local okP, par = pcall(function() return i.Parent end)
						if okP and par == nil then list[#list + 1] = i end
					end
				end
			end
			EX.nilCache = list
		end
		local res, seen = {}, {}
		for _, i in ipairs(EX.nilCache) do if not seen[i] then seen[i] = true; res[#res + 1] = i end end
		for i in pairs(EX.nilExtra) do if not seen[i] then seen[i] = true; res[#res + 1] = i end end
		return res
	end

	local function sortKids(list)
		if #list > 4000 then return list end
		local keyed = table.create(#list)
		for i, c in ipairs(list) do
			keyed[i] = { isInst(c) and c.Name:lower() or (c.name or ""):lower(), c }
		end
		table.sort(keyed, function(a, b) return a[1] < b[1] end)
		for i, k in ipairs(keyed) do list[i] = k[2] end
		return list
	end

	function EX.kids(n)
		if isInst(n) then
			local ok, list = pcall(n.GetChildren, n)
			if not ok then return {} end
			return sortKids(list)
		elseif n.virt == "nil" then
			return sortKids(EX.nilList())
		elseif n.virt == "log" then
			local list = {}
			for id, label in pairs(animLabel) do
				local nd = EX.logNodes[id]
				if not nd then
					nd = { virt = "anim", id = id, class = "Animation" }
					EX.logNodes[id] = nd
				end
				nd.name = K.animName and K.animName(id) or tostring(id)
				nd.label = label
				nd.inst = X.animInstOf[id]
				list[#list + 1] = nd
			end
			return sortKids(list)
		end
		return {}
	end

	function EX.hasKids(n)
		if isInst(n) then
			local ok, list = pcall(n.GetChildren, n)
			return ok and #list > 0
		elseif n.virt == "nil" then
			return true
		elseif n.virt == "log" then
			return next(animLabel) ~= nil
		end
		return false
	end

	function EX.count(n, kind)
		local t = EX.cnt[kind]
		return t and t[n] or 0
	end

	function EX.show(c)
		if EX.kind == "all" then return true end
		if not isInst(c) then
			if c.virt == "nil" then return EX.count(c, EX.kind) > 0 end
			return EX.kind == "anim"
		end
		return kindOf(c.ClassName) == EX.kind or EX.count(c, EX.kind) > 0
	end

	function EX.roots()
		local list = { EX.logRoot }
		local svcs = {}
		local ok, l = pcall(function() return game:GetChildren() end)
		if ok then for _, c in ipairs(l) do svcs[#svcs + 1] = c end end
		table.sort(svcs, function(a, b)
			local ia, ib = ORDER[a.ClassName] or 99, ORDER[b.ClassName] or 99
			if ia ~= ib then return ia < ib end
			return a.Name < b.Name
		end)
		for _, c in ipairs(svcs) do list[#list + 1] = c end
		list[#list + 1] = EX.nilRoot
		return list
	end

	local function alive() return V.tree ~= nil and V.tree.Parent ~= nil end

	local function countsText(n)
		local parts = {}
		if EX.kind == "all" then
			for _, k in ipairs({ "anim", "sfx", "vfx" }) do
				local c = EX.count(n, k)
				if c > 0 then parts[#parts + 1] = string.format('<font color="%s">%s%d</font>', KIND_COL[k], k == "anim" and "A" or (k == "sfx" and "S" or "V"), c) end
			end
		else
			local c = EX.count(n, EX.kind)
			if c > 0 then parts[#parts + 1] = string.format('<font color="%s">%d</font>', KIND_COL[EX.kind], c) end
		end
		if #parts == 0 then return "" end
		return "  " .. table.concat(parts, " ")
	end

	function EX.render()
		if not alive() then return end
		local tree = V.tree
		local rows = EX.rows
		local H = tree.AbsoluteSize.Y / X.guiScale()
		if H <= 0 then H = 300 end
		local top = math.floor(tree.CanvasPosition.Y / ROW)
		local need = math.ceil(H / ROW) + 2
		local sub = K.hex(C.sub)
		for i = 1, need do
			local r = EX.pool[i] or EX.mkRow(i)
			local idx = top + i
			local rec = rows[idx]
			if rec then
				local n = rec.n
				r.rec = rec
				r.f.Position = UDim2.fromOffset(0, (idx - 1) * ROW)
				r.f.BackgroundColor3 = (EX.sel == n) and C.sel or (idx % 2 == 0 and C.row1 or C.row2)
				local x = rec.d * 16 + 4
				local hk = (not rec.flat) and EX.hasKids(n)
				r.arrow.Visible = hk and true or false
				r.arrow.Position = UDim2.fromOffset(x, 0)
				r.arrow.Rotation = EX.expanded[n] and 90 or 0
				local key = iconKey(n)
				r.icon.Position = UDim2.fromOffset(x + 18, 3)
				if r.iconKey ~= key then
					r.iconKey = key
					EX.drawIcon(r.icon, key)
				end
				r.lbl.Position = UDim2.fromOffset(x + 40, 0)
				r.lbl.Size = UDim2.new(1, -(x + 44), 1, 0)
				local cn = nClass(n)
				local txt = "<b>" .. K.esc(nName(n)) .. "</b>"
				if isInst(n) then
					if n.Parent ~= game and cn ~= "Folder" and cn ~= "Model" then txt ..= string.format(' <font color="%s">%s</font>', sub, K.esc(cn)) end
					if cn == "Animation" then
						local okI, aid = pcall(function() return n.AnimationId end)
						if okI then txt ..= string.format(' <font color="#7db9ff">%s</font>', K.esc((tostring(aid):gsub("rbxassetid://", "")))) end
					elseif cn == "Sound" then
						local okI, sid = pcall(function() return n.SoundId end)
						if okI then txt ..= string.format(' <font color="#8be08b">%s</font>', K.esc((tostring(sid):gsub("rbxassetid://", "")))) end
					end
					if cn ~= "Animation" and cn ~= "Sound" then txt ..= countsText(n) end
					if rec.flat then
						local okP, par = pcall(function() return n.Parent and n.Parent:GetFullName() or "nil" end)
						if okP then txt ..= string.format(' <font color="%s">in %s</font>', sub, K.esc(par)) end
					end
				elseif n.virt == "log" then
					local c = 0
					for _ in pairs(animLabel) do c += 1 end
					txt ..= string.format(' <font color="#7db9ff">%d seen playing</font>', c)
				elseif n.virt == "nil" then
					txt ..= countsText(n)
				elseif n.virt == "anim" then
					txt ..= string.format(' <font color="%s">%s</font>', sub, K.esc(n.label or ""))
					if not n.inst then txt ..= ' <font color="#d49a5a">id only</font>' end
				end
				r.lbl.Text = txt
				r.f.Visible = true
			else
				r.f.Visible = false
				r.rec = nil
			end
		end
		for i = need + 1, #EX.pool do EX.pool[i].f.Visible = false end
	end

	function EX.mkRow(i)
		local f = Instance.new("TextButton")
		f.AutoButtonColor = false
		f.Text = ""
		f.BorderSizePixel = 0
		f.Size = UDim2.new(1, -2, 0, ROW)
		f.Parent = V.tree
		local arrow = Instance.new("TextButton")
		arrow.BackgroundTransparency = 1
		arrow.Size = UDim2.new(0, 16, 0, ROW)
		arrow.Text = ">"
		arrow.Font = Enum.Font.SourceSansBold
		arrow.TextSize = 14
		arrow.TextColor3 = C.sub
		arrow.ZIndex = 2
		arrow.Parent = f
		local icon = Instance.new("Frame")
		icon.BackgroundTransparency = 1
		icon.Size = UDim2.fromOffset(16, 16)
		icon.Parent = f
		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.RichText = true
		lbl.Font = Th.font
		lbl.TextSize = 15
		lbl.TextColor3 = C.text
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Parent = f
		local r = { f = f, arrow = arrow, icon = icon, lbl = lbl }
		f.MouseButton1Click:Connect(function() EX.click(r) end)
		arrow.MouseButton1Click:Connect(function() if r.rec then EX.toggle(r.rec.n) end end)
		EX.pool[i] = r
		return r
	end

	function EX.rebuild()
		if not alive() then return end
		local rows = {}
		if EX.results then
			for _, n in ipairs(EX.results) do rows[#rows + 1] = { n = n, d = 0, flat = true } end
		else
			local function walk(n, depth)
				rows[#rows + 1] = { n = n, d = depth }
				if EX.expanded[n] and #rows < 60000 then
					for _, c in ipairs(EX.kids(n)) do
						if EX.show(c) then walk(c, depth + 1) end
					end
				end
			end
			for _, n in ipairs(EX.roots()) do
				if EX.show(n) then walk(n, 0) end
			end
		end
		EX.rows = rows
		V.tree.CanvasSize = UDim2.fromOffset(0, #rows * ROW + 4)
		EX.render()
	end

	function EX.toggle(n)
		EX.expanded[n] = (not EX.expanded[n]) or nil
		if n == EX.nilRoot and EX.expanded[n] then EX.nilCache = nil end
		EX.rebuild()
	end

	function EX.rowIndex(n)
		for i, rec in ipairs(EX.rows) do if rec.n == n then return i end end
	end

	function EX.reveal(inst)
		if not isInst(inst) or not alive() then return end
		if EX.results then
			EX.results = nil
			EX.gen += 1
			V.box.Text = ""
		end
		local chain, p, g = {}, inst, 0
		while p and g < 100 do chain[#chain + 1] = p; p = p.Parent; g += 1 end
		local top = chain[#chain]
		if top ~= game then
			EX.nilExtra[top] = true
			EX.nilCache = nil
			EX.expanded[EX.nilRoot] = true
		end
		for i = #chain, 2, -1 do EX.expanded[chain[i]] = true end
		if top ~= game then EX.expanded[top] = true end
		if EX.kind ~= "all" and kindOf(inst.ClassName) ~= EX.kind then
			EX.kind = "all"
			V.kindBtn.Text = KIND_NAME.all
		end
		EX.sel = inst
		EX.rebuild()
		local i = EX.rowIndex(inst)
		if i then V.tree.CanvasPosition = Vector2.new(0, math.max(0, (i - 4) * ROW)) end
		EX.render()
		EX.showInfo(inst)
	end

	function EX.click(r)
		local n = r.rec and r.rec.n
		if n == nil then return end
		local now = os.clock()
		EX.select(n)
		if EX.lastN == n and now - (EX.lastT or 0) < 0.35 then
			if r.rec.flat then
				EX.reveal(n)
			elseif not isInst(n) and n.virt == "anim" then
				if n.inst then EX.reveal(n.inst) end
			else
				EX.toggle(n)
			end
		end
		EX.lastN, EX.lastT = n, now
	end

	function EX.select(n)
		EX.sel = n
		EX.render()
		EX.showInfo(n)
	end

	local function addBtn(text, color, fn)
		local b = K.newButton(V.grid, text, color or C.btn)
		b.TextScaled = true
		b.LayoutOrder = #V.grid:GetChildren()
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 15
		limit.MinTextSize = 9
		limit.Parent = b
		b.MouseButton1Click:Connect(function()
			local ok, err = pcall(fn, b)
			if not ok then out("Error: " .. tostring(err)); K.flash(b, "Fail") end
		end)
		return b
	end

	function EX.otherPlaces(aid, skip)
		local list = EX.byId[normId(aid)]
		if not list then return "" end
		local lines = {}
		for _, a in ipairs(list) do
			if a ~= skip then
				local ok, p = pcall(function() return a:GetFullName() end)
				if ok then lines[#lines + 1] = "  " .. p end
				if #lines >= 6 then break end
			end
		end
		if #lines == 0 then return "" end
		return "\n<font color=\"#8fd3ff\">Same id also lives at:</font>\n" .. K.esc(table.concat(lines, "\n"))
	end

	function EX.animActions(aid, name, path, inst)
		local e = { id = aid, name = name, path = path or "?", inst = inst, alt = {} }
		local ok, acts = pcall(X.searchActions, e)
		if not ok or type(acts) ~= "table" then return end
		for _, a in ipairs(acts) do
			local label = a.text
			if not label and a.state then
				local okS, t = pcall(a.state)
				label = okS and t or "Convert"
			end
			addBtn(label or "?", a.color, function(btn) a.fn(btn) end)
		end
	end

	function EX.showInfo(n)
		if not alive() then return end
		for _, c in ipairs(V.grid:GetChildren()) do
			if c:IsA("GuiButton") then c:Destroy() end
		end
		if n == nil then
			V.title.Text = "Nothing picked"
			V.sub.Text = "Pick something in the tree"
			V.info.Text = ""
			EX.drawIcon(V.hicon, "other:?")
			return
		end
		local sub = K.hex(C.sub)
		EX.drawIcon(V.hicon, iconKey(n))
		V.title.Text = nName(n)
		V.sub.Text = nClass(n)
		if isInst(n) then
			local okP, full = pcall(function() return n:GetFullName() end)
			local lines = { string.format("<font color=\"%s\">%s</font>", sub, K.esc(okP and full or "?")) }
			if n.Parent == nil and n ~= game then lines[#lines + 1] = "<font color=\"#d49a5a\">no parent (nil instance)</font>" end
			local parts = {}
			for _, k in ipairs({ "anim", "sfx", "vfx" }) do
				local c = EX.count(n, k)
				if c > 0 and kindOf(n.ClassName) == nil then
					parts[#parts + 1] = string.format("<font color=\"%s\">%d %s</font>", KIND_COL[k], c, k == "anim" and "animations" or (k == "sfx" and "sounds" or "effects"))
				end
			end
			if #parts > 0 then lines[#lines + 1] = "Inside: " .. table.concat(parts, ", ") end
			local aid
			if n.ClassName == "Animation" then
				local okI, v = pcall(function() return n.AnimationId end)
				aid = okI and v or nil
				lines[#lines + 1] = "AnimationId: <font color=\"#7db9ff\">" .. K.esc(tostring(aid)) .. "</font>"
				if animLabel[aid] then lines[#lines + 1] = "Seen playing: " .. K.esc(animLabel[aid]) end
			elseif n.ClassName == "Sound" then
				local okS, v = pcall(function() return n.SoundId end)
				aid = okS and v or nil
				lines[#lines + 1] = "SoundId: <font color=\"#8be08b\">" .. K.esc(tostring(aid)) .. "</font>"
				local okL, len = pcall(function() return n.TimeLength end)
				if okL and len and len > 0 then lines[#lines + 1] = string.format("Length: %.2fs", len) end
			end
			V.info.Text = table.concat(lines, "\n") .. (aid and EX.otherPlaces(aid, n) or "")
			addBtn("Copy path", C.btn, function(b) toClip(EX.path(n), "the path"); K.flash(b, "Copied!") end)
			addBtn("Copy name", C.btn, function(b) toClip(n.Name, "the name"); K.flash(b, "Copied!") end)
			if n.ClassName == "Animation" then
				addBtn("Copy ID", C.btn, function(b) toClip(tostring(aid), "the AnimationId"); K.flash(b, "Copied!") end)
				EX.animActions(aid, n.Name, okP and full or "?", n)
			elseif n.ClassName == "Sound" then
				addBtn("Copy SoundId", C.btn, function(b) toClip(tostring(aid), "the SoundId"); K.flash(b, "Copied!") end)
			end
			if kindOf(n.ClassName) == nil and (EX.count(n, "anim") + EX.count(n, "sfx") + EX.count(n, "vfx")) > 0 then
				addBtn("List inside", C.sel, function() EX.listInside(n) end)
			end
			if EX.results then addBtn("Show in tree", C.sel, function() EX.reveal(n) end) end
		elseif n.virt == "anim" then
			local lines = {
				"Played by: " .. K.esc(n.label or "?"),
				"AnimationId: <font color=\"#7db9ff\">" .. K.esc(tostring(n.id)) .. "</font>",
			}
			local inst = n.inst
			if inst and inst.Parent ~= nil then
				local ok, full = pcall(function() return inst:GetFullName() end)
				lines[#lines + 1] = "Comes from: " .. K.esc(ok and full or "?")
			elseif inst then
				lines[#lines + 1] = "Comes from: an Animation with no parent (nil instance)"
			else
				lines[#lines + 1] = "<font color=\"#d49a5a\">The Animation instance was not seen. It was made by code (Instance.new) or only the id was used.</font>"
			end
			V.info.Text = table.concat(lines, "\n") .. EX.otherPlaces(n.id, inst)
			if inst then
				addBtn("Show in tree", C.sel, function() EX.reveal(inst) end)
				addBtn("Copy path", C.btn, function(b) toClip(EX.path(inst), "the path"); K.flash(b, "Copied!") end)
			end
			addBtn("Copy ID", C.btn, function(b) toClip(tostring(n.id), "the AnimationId"); K.flash(b, "Copied!") end)
			local okF, full = false, nil
			if inst then okF, full = pcall(function() return inst:GetFullName() end) end
			EX.animActions(n.id, n.name, okF and full or "?", inst)
		elseif n.virt == "log" then
			V.info.Text = "Every animation the logger has seen playing. Pick one to see the Animation it came from, then Show in tree to jump to its place in the game."
		elseif n.virt == "nil" then
			V.info.Text = "Things that exist but have no parent. Cutscene rigs and scripts often keep animations here."
		end
	end

	function EX.listInside(n)
		local res = {}
		local want = EX.kind == "all" and nil or EX.kind
		for _, list in ipairs({ EX.anims, EX.sounds or {}, EX.fxs or {} }) do
			for _, a in ipairs(list) do
				if a ~= n and (not want or kindOf(a.ClassName) == want) then
					local ok, inside = pcall(a.IsDescendantOf, a, n)
					if ok and inside then
						res[#res + 1] = a
						if #res >= 800 then break end
					end
				end
			end
		end
		EX.gen += 1
		EX.results = res
		V.status.Text = string.format("%d thing(s) inside %s  (Refresh goes back to the tree)", #res, nName(n))
		EX.rebuild()
		V.tree.CanvasPosition = Vector2.new(0, 0)
	end

	function EX.search(text)
		EX.gen += 1
		local gen = EX.gen
		text = text:lower()
		if text:gsub("%s", "") == "" then
			EX.results = nil
			EX.rebuild()
			EX.setStatus()
			return
		end
		local tokens = {}
		for w in text:gmatch("%S+") do tokens[#tokens + 1] = w end
		task.spawn(function()
			local res = {}
			for id, label in pairs(animLabel) do
				local nd = EX.logNodes[id]
				local hay = ((K.animName and K.animName(id) or "") .. " " .. label .. " " .. tostring(id)):lower()
				local okAll = true
				for _, t in ipairs(tokens) do if not hay:find(t, 1, true) then okAll = false break end end
				if okAll then
					if not nd then
						nd = { virt = "anim", id = id, class = "Animation", name = K.animName and K.animName(id) or tostring(id), label = label, inst = X.animInstOf[id] }
						EX.logNodes[id] = nd
					end
					res[#res + 1] = nd
				end
			end
			local all = EX.all
			for i = 1, #all do
				if gen ~= EX.gen or not Run.alive or not alive() then return end
				if i % 20000 == 0 then task.wait() end
				local inst = all[i]
				local cn = inst.ClassName
				if EX.kind == "all" or kindOf(cn) == EX.kind then
					local hay = inst.Name:lower() .. " " .. cn:lower()
					if cn == "Animation" then hay ..= " " .. tostring(inst.AnimationId):lower()
					elseif cn == "Sound" then hay ..= " " .. tostring(inst.SoundId):lower() end
					local okAll = true
					for _, t in ipairs(tokens) do if not hay:find(t, 1, true) then okAll = false break end end
					if okAll then
						res[#res + 1] = inst
						if #res >= 800 then break end
					end
				end
			end
			if gen ~= EX.gen then return end
			EX.results = res
			if alive() then
				V.status.Text = string.format("%d result(s)%s", #res, #res >= 800 and " (first 800)" or "")
				EX.rebuild()
				V.tree.CanvasPosition = Vector2.new(0, 0)
			end
		end)
	end

	function EX.setStatus()
		if not alive() then return end
		V.status.Text = string.format("%d instances  |  %d animations, %d sounds, %d effects%s", #EX.all, #EX.anims, #(EX.sounds or {}), #(EX.fxs or {}), EX.scanning and "  (scanning...)" or "")
	end

	function EX.scan()
		if EX.scanning then return end
		EX.scanning = true
		local all, anims, sounds, fxs, byId = {}, {}, {}, {}, {}
		local cnt = { anim = {}, sfx = {}, vfx = {} }
		EX.all, EX.anims, EX.sounds, EX.fxs, EX.byId, EX.cnt = all, anims, sounds, fxs, byId, cnt
		local seen, n = {}, 0
		local function add(inst)
			if seen[inst] then return end
			seen[inst] = true
			n += 1
			all[n] = inst
			local cn = inst.ClassName
			local k = kindOf(cn)
			if k then
				if k == "anim" then anims[#anims + 1] = inst elseif k == "sfx" then sounds[#sounds + 1] = inst else fxs[#fxs + 1] = inst end
				if k ~= "vfx" then
					local okI, aid = pcall(function() return k == "anim" and inst.AnimationId or inst.SoundId end)
					if okI then
						local key = normId(aid)
						local l = byId[key]
						if not l then l = {}; byId[key] = l end
						if #l < 40 then l[#l + 1] = inst end
					end
				end
				local ct = cnt[k]
				local p, last, g = inst, inst, 0
				while p and g < 100 do
					ct[p] = (ct[p] or 0) + 1
					last = p
					p = p.Parent
					g += 1
				end
				if last ~= game then ct[EX.nilRoot] = (ct[EX.nilRoot] or 0) + 1 end
			end
		end
		task.spawn(function()
			local lists = {}
			if getinstances then
				local ok, l = pcall(getinstances)
				if ok and type(l) == "table" then lists[#lists + 1] = l end
			end
			if #lists == 0 then
				local ok, l = pcall(function() return game:GetDescendants() end)
				if ok then lists[#lists + 1] = l end
			end
			local nilTop = {}
			if getnilinstances then
				local ok, l = pcall(getnilinstances)
				if ok and type(l) == "table" then nilTop = l end
			end
			local steps = 0
			for _, l in ipairs(lists) do
				for i = 1, #l do
					if not Run.alive then EX.scanning = false return end
					pcall(add, l[i])
					steps += 1
					if steps % 4000 == 0 then
						EX.setStatus()
						task.wait()
					end
				end
			end
			for _, top in ipairs(nilTop) do
				if not Run.alive then EX.scanning = false return end
				pcall(add, top)
				local ok, d = pcall(function() return top:GetDescendants() end)
				if ok then
					for _, c in ipairs(d) do
						pcall(add, c)
						steps += 1
						if steps % 4000 == 0 then EX.setStatus(); task.wait() end
					end
				end
			end
			EX.scanning = false
			EX.scanned = true
			if not EX.results then EX.setStatus() end
			EX.rebuild()
			if EX.sel then EX.showInfo(EX.sel) end
		end)
	end

	function EX.layout()
		if not alive() then return end
		local host = V.host
		local sz = host.AbsoluteSize / X.guiScale()
		local top = 54
		if sz.X >= 560 then
			V.tree.Position = UDim2.new(0, 4, 0, top)
			V.tree.Size = UDim2.new(0.56, -6, 1, -top - 4)
			V.det.Position = UDim2.new(0.56, 2, 0, top)
			V.det.Size = UDim2.new(0.44, -6, 1, -top - 4)
		else
			V.tree.Position = UDim2.new(0, 4, 0, top)
			V.tree.Size = UDim2.new(1, -8, 0.55, -top)
			V.det.Position = UDim2.new(0, 4, 0.55, 4)
			V.det.Size = UDim2.new(1, -8, 0.45, -8)
		end
		EX.render()
	end

	function EX.buildUI(host)
		V = { host = host }
		EX.pool = {}
		local bar = Instance.new("Frame")
		bar.Position = UDim2.new(0, 4, 0, 4)
		bar.Size = UDim2.new(1, -8, 0, 28)
		bar.BackgroundTransparency = 1
		bar.Parent = host

		local box = Instance.new("TextBox")
		box.Size = UDim2.new(1, -184, 1, 0)
		box.BackgroundColor3 = C.code
		box.BorderSizePixel = 0
		box.TextColor3 = C.text
		box.PlaceholderColor3 = C.sub
		box.PlaceholderText = "Search workspace: name, class, id..."
		box.Text = ""
		box.ClearTextOnFocus = false
		box.Font = Th.font
		box.TextSize = 16
		box.TextXAlignment = Enum.TextXAlignment.Left
		local boxPad = Instance.new("UIPadding")
		boxPad.PaddingLeft = UDim.new(0, 8)
		boxPad.Parent = box
		box.Parent = bar
		V.box = box

		local kindBtn = K.newButton(bar, KIND_NAME[EX.kind], C.btn)
		kindBtn.Position = UDim2.new(1, -178, 0, 0)
		kindBtn.Size = UDim2.new(0, 108, 1, 0)
		kindBtn.TextSize = 15
		V.kindBtn = kindBtn
		local refBtn = K.newButton(bar, "Refresh", C.btn)
		refBtn.Position = UDim2.new(1, -66, 0, 0)
		refBtn.Size = UDim2.new(0, 66, 1, 0)
		refBtn.TextSize = 15

		local status = Instance.new("TextLabel")
		status.Position = UDim2.new(0, 8, 0, 34)
		status.Size = UDim2.new(1, -16, 0, 16)
		status.BackgroundTransparency = 1
		status.Font = Th.font
		status.TextSize = 13
		status.TextColor3 = C.sub
		status.TextXAlignment = Enum.TextXAlignment.Left
		status.TextTruncate = Enum.TextTruncate.AtEnd
		status.Text = EX.scanned and "" or "Scanning..."
		status.Parent = host
		V.status = status

		local tree = Instance.new("ScrollingFrame")
		tree.BackgroundColor3 = C.code
		tree.BorderSizePixel = 0
		tree.ScrollBarThickness = 8
		tree.CanvasSize = UDim2.new()
		tree.AutomaticCanvasSize = Enum.AutomaticSize.None
		tree.Parent = host
		V.tree = tree

		local det = Instance.new("Frame")
		det.BackgroundColor3 = C.row2
		det.BorderSizePixel = 0
		det.Parent = host
		V.det = det

		local head = Instance.new("Frame")
		head.Size = UDim2.new(1, 0, 0, 40)
		head.BackgroundColor3 = C.title
		head.BorderSizePixel = 0
		head.Parent = det
		local hbox = Instance.new("Frame")
		hbox.BackgroundTransparency = 1
		hbox.Size = UDim2.fromOffset(16, 16)
		hbox.Position = UDim2.fromOffset(10, 12)
		hbox.Parent = head
		local hs = Instance.new("UIScale")
		hs.Scale = 1.5
		hs.Parent = hbox
		V.hicon = hbox
		local title = Instance.new("TextLabel")
		title.Position = UDim2.new(0, 42, 0, 3)
		title.Size = UDim2.new(1, -48, 0, 20)
		title.BackgroundTransparency = 1
		title.Font = Th.bold
		title.TextSize = 17
		title.TextColor3 = C.text
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextTruncate = Enum.TextTruncate.AtEnd
		title.Parent = head
		V.title = title
		local sub = Instance.new("TextLabel")
		sub.Position = UDim2.new(0, 42, 0, 22)
		sub.Size = UDim2.new(1, -48, 0, 16)
		sub.BackgroundTransparency = 1
		sub.Font = Th.font
		sub.TextSize = 13
		sub.TextColor3 = C.sub
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.TextTruncate = Enum.TextTruncate.AtEnd
		sub.Parent = head
		V.sub = sub

		local infoHost = Instance.new("ScrollingFrame")
		infoHost.Position = UDim2.new(0, 0, 0, 42)
		infoHost.Size = UDim2.new(1, 0, 0.5, -42)
		infoHost.BackgroundColor3 = C.code
		infoHost.BorderSizePixel = 0
		infoHost.ScrollBarThickness = 6
		infoHost.CanvasSize = UDim2.new()
		infoHost.AutomaticCanvasSize = Enum.AutomaticSize.Y
		infoHost.Parent = det
		local info = Instance.new("TextLabel")
		info.Size = UDim2.new(1, -10, 0, 0)
		info.Position = UDim2.new(0, 5, 0, 3)
		info.AutomaticSize = Enum.AutomaticSize.Y
		info.BackgroundTransparency = 1
		info.RichText = true
		info.TextWrapped = true
		info.Font = Th.font
		info.TextSize = 14
		info.TextColor3 = C.text
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.TextYAlignment = Enum.TextYAlignment.Top
		info.Text = ""
		info.Parent = infoHost
		V.info = info

		local grid = Instance.new("ScrollingFrame")
		grid.Position = UDim2.new(0, 0, 0.5, 4)
		grid.Size = UDim2.new(1, 0, 0.5, -4)
		grid.BackgroundTransparency = 1
		grid.BorderSizePixel = 0
		grid.ScrollBarThickness = 6
		grid.CanvasSize = UDim2.new()
		grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
		grid.Parent = det
		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.new(0.5, -4, 0, 28)
		gl.CellPadding = UDim2.new(0, 4, 0, 4)
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.Parent = grid
		V.grid = grid

		table.insert(Run.conns, tree:GetPropertyChangedSignal("CanvasPosition"):Connect(function() EX.render() end))
		table.insert(Run.conns, tree:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() EX.render() end))
		table.insert(Run.conns, host:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() EX.layout() end))

		local tok = 0
		box:GetPropertyChangedSignal("Text"):Connect(function()
			tok += 1
			local my = tok
			task.delay(0.3, function()
				if my == tok and Run.alive and alive() then EX.search(box.Text) end
			end)
		end)
		kindBtn.MouseButton1Click:Connect(function()
			EX.kind = KIND_NEXT[EX.kind]
			kindBtn.Text = KIND_NAME[EX.kind]
			K.paint(kindBtn, EX.kind == "all" and C.btn or C.sel)
			if EX.results and box.Text ~= "" then EX.search(box.Text) else EX.rebuild() end
		end)
		K.paint(kindBtn, EX.kind == "all" and C.btn or C.sel)
		refBtn.MouseButton1Click:Connect(function()
			EX.nilCache = nil
			EX.results = nil
			EX.gen += 1
			if box.Text ~= "" then box.Text = "" end
			EX.scanned = false
			EX.scan()
			EX.rebuild()
		end)
		EX.layout()
		EX.showInfo(EX.sel)
	end

	function EX.openWin()
		if EX.win and EX.win.frame and EX.win.frame.Parent then
			if not EX.win.frame.Visible then EX.win.setMinimized(false) end
			return
		end
		if not EX.opened then
			EX.opened = true
			EX.expanded[EX.logRoot] = true
			for _, c in ipairs(EX.roots()) do
				if isInst(c) and c == workspace then EX.expanded[c] = true end
			end
		end
		local win = createWindow({
			title = "Explorer",
			size = Vector2.new(640, 470),
			pos = UDim2.new(0, 16, 0.5, -235),
			minSize = Vector2.new(360, 340),
			miniText = "EXP",
			onClose = function() EX.win = nil; V = {} end,
		})
		EX.win = win
		EX.buildUI(win.content)
		EX.rebuild()
		if not EX.scanned and not EX.scanning then EX.scan() else EX.setStatus() end
	end

	local page = newPage("Explorer")
	local msg = Instance.new("TextLabel")
	msg.Position = UDim2.new(0, 10, 0, 10)
	msg.Size = UDim2.new(1, -20, 0, 90)
	msg.BackgroundTransparency = 1
	msg.RichText = true
	msg.TextWrapped = true
	msg.Font = Th.font
	msg.TextSize = 16
	msg.TextColor3 = C.text
	msg.TextXAlignment = Enum.TextXAlignment.Left
	msg.TextYAlignment = Enum.TextYAlignment.Top
	msg.Text = "<b>Explorer</b>\nThe full Dex Explorer and Properties open at the right side. The InstanceX button at the top center opens every other Dex app (Notepad, Console, 3D Viewer...). The small explorer below only shows where logged animations come from."
	msg.Parent = page
	local dexBtn = K.newButton(page, "Open Explorer (Dex)", C.sel)
	dexBtn.Position = UDim2.new(0, 10, 0, 112)
	dexBtn.Size = UDim2.new(1, -20, 0, 38)
	dexBtn.TextSize = 17
	dexBtn.MouseButton1Click:Connect(function() X.dexOpen(dexBtn) end)
	if tabButtons.Explorer then
		tabButtons.Explorer.MouseButton1Click:Connect(function() X.dexOpen() end)
	end
end

do
		local ED = { orig = {}, list = {}, sel = nil, temps = {}, srcOf = {}, rows = {} }
	X.vfxEd = ED

	local function mk(class, props, parent)
		local o = Instance.new(class)
		for k, v in pairs(props) do o[k] = v end
		if parent then o.Parent = parent end
		return o
	end
	local function isAlive(o) return o ~= nil and (o.Parent ~= nil or ED.temps[o] ~= nil) end

	local SPEC = {
		ParticleEmitter = { { "Enabled", "b" }, { "Rate", "n" }, { "Lifetime", "nr" }, { "Speed", "nr" }, { "Size", "ns" }, { "Transparency", "ns" },
			{ "Color", "cs" }, { "LightEmission", "n" }, { "Drag", "n" }, { "Rotation", "nr" }, { "RotSpeed", "nr" }, { "SpreadAngle", "v2" },
			{ "Acceleration", "v3" }, { "Squash", "ns" }, { "ZOffset", "n" }, { "TimeScale", "n" }, { "LockedToPart", "b" }, { "Texture", "s" } },
		Beam = { { "Enabled", "b" }, { "Width0", "n" }, { "Width1", "n" }, { "Color", "cs" }, { "Transparency", "ns" }, { "LightEmission", "n" },
			{ "Segments", "n" }, { "CurveSize0", "n" }, { "CurveSize1", "n" }, { "TextureSpeed", "n" }, { "TextureLength", "n" } },
		Trail = { { "Enabled", "b" }, { "Lifetime", "n" }, { "Color", "cs" }, { "Transparency", "ns" }, { "WidthScale", "ns" }, { "LightEmission", "n" }, { "MinLength", "n" } },
		Fire = { { "Enabled", "b" }, { "Size", "n" }, { "Heat", "n" }, { "Color", "c" }, { "SecondaryColor", "c" } },
		Smoke = { { "Enabled", "b" }, { "Size", "n" }, { "Opacity", "n" }, { "RiseVelocity", "n" }, { "Color", "c" } },
		Sparkles = { { "Enabled", "b" }, { "SparkleColor", "c" }, { "TimeScale", "n" } },
		Highlight = { { "Enabled", "b" }, { "FillColor", "c" }, { "FillTransparency", "n" }, { "OutlineColor", "c" }, { "OutlineTransparency", "n" } },
		PointLight = { { "Enabled", "b" }, { "Brightness", "n" }, { "Range", "n" }, { "Color", "c" } },
		SpotLight = { { "Enabled", "b" }, { "Brightness", "n" }, { "Range", "n" }, { "Angle", "n" }, { "Color", "c" } },
		SurfaceLight = { { "Enabled", "b" }, { "Brightness", "n" }, { "Range", "n" }, { "Angle", "n" }, { "Color", "c" } },
	}
	local function num(v) return (string.format("%.4f", v):gsub("0+$", ""):gsub("%.$", "")) end
	local function lit(t, v)
		if t == "n" then return num(v)
		elseif t == "b" then return tostring(v)
		elseif t == "c" then return string.format("Color3.fromRGB(%d, %d, %d)", math.round(v.R * 255), math.round(v.G * 255), math.round(v.B * 255))
		elseif t == "nr" then return string.format("NumberRange.new(%s, %s)", num(v.Min), num(v.Max))
		elseif t == "v3" then return string.format("Vector3.new(%s, %s, %s)", num(v.X), num(v.Y), num(v.Z))
		elseif t == "v2" then return string.format("Vector2.new(%s, %s)", num(v.X), num(v.Y))
		elseif t == "s" then return string.format("%q", v)
		elseif t == "ns" then
			local p = {}
			for _, k in ipairs(v.Keypoints) do p[#p + 1] = string.format("NumberSequenceKeypoint.new(%s, %s, %s)", num(k.Time), num(k.Value), num(k.Envelope)) end
			return "NumberSequence.new({" .. table.concat(p, ", ") .. "})"
		elseif t == "cs" then
			local p = {}
			for _, k in ipairs(v.Keypoints) do p[#p + 1] = string.format("ColorSequenceKeypoint.new(%s, %s)", num(k.Time), lit("c", k.Value)) end
			return "ColorSequence.new({" .. table.concat(p, ", ") .. "})"
		end
		return "nil"
	end
	local function scaleNS(v, k)
		local p = {}
		for _, kp in ipairs(v.Keypoints) do p[#p + 1] = NumberSequenceKeypoint.new(kp.Time, kp.Value * k, kp.Envelope * k) end
		return NumberSequence.new(p)
	end
	local function scaleNR(v, k) return NumberRange.new(v.Min * k, v.Max * k) end

	local function read(inst, prop)
		local ok, v = pcall(function() return inst[prop] end)
		if ok then return v end
	end
	local function write(inst, prop, v) return (pcall(function() inst[prop] = v end)) end

	function ED.snapshot(inst)
		if ED.orig[inst] then return end
		local spec = SPEC[inst.ClassName]
		if not spec then return end
		local o = {}
		for _, s in ipairs(spec) do o[s[1]] = read(inst, s[1]) end
		ED.orig[inst] = o
	end

	local GROUPS = {
		Size = { ParticleEmitter = { { "Size", "ns" } }, Beam = { { "Width0", "n" }, { "Width1", "n" } }, Trail = { { "WidthScale", "ns" } },
			Fire = { { "Size", "n" } }, Smoke = { { "Size", "n" } }, PointLight = { { "Range", "n" } }, SpotLight = { { "Range", "n" } }, SurfaceLight = { { "Range", "n" } } },
		Speed = { ParticleEmitter = { { "Speed", "nr" } }, Smoke = { { "RiseVelocity", "n" } }, Beam = { { "TextureSpeed", "n" } } },
		Life = { ParticleEmitter = { { "Lifetime", "nr" } }, Trail = { { "Lifetime", "n" } } },
		Amount = { ParticleEmitter = { { "Rate", "n" } }, Fire = { { "Heat", "n" } } },
		Glow = { ParticleEmitter = { { "LightEmission", "n" } }, Beam = { { "LightEmission", "n" } }, Trail = { { "LightEmission", "n" } },
			PointLight = { { "Brightness", "n" } }, SpotLight = { { "Brightness", "n" } }, SurfaceLight = { { "Brightness", "n" } } },
	}
	function ED.scaleAll(group, k)
		local n = 0
		for _, inst in ipairs(ED.list) do
			if isAlive(inst) then
				ED.snapshot(inst)
				local g = GROUPS[group][inst.ClassName]
				if g then
					for _, s in ipairs(g) do
						local v = read(inst, s[1])
						if v ~= nil then
							local nv
							if s[2] == "n" then nv = v * k elseif s[2] == "nr" then nv = scaleNR(v, k) elseif s[2] == "ns" then nv = scaleNS(v, k) end
							if nv ~= nil and write(inst, s[1], nv) then n += 1 end
						end
					end
				end
			end
		end
		ED.showProps()
		return n
	end

	function ED.reset()
		for inst, o in pairs(ED.orig) do
			if isAlive(inst) then
				local spec = SPEC[inst.ClassName]
				for _, s in ipairs(spec or {}) do
					if o[s[1]] ~= nil then write(inst, s[1], o[s[1]]) end
				end
			end
		end
		ED.showProps()
	end

	function ED.code()
		local lines = { "-- VFX edits (run again after the effect respawns)" }
		for inst, o in pairs(ED.orig) do
			if isAlive(inst) then
				local spec = SPEC[inst.ClassName] or {}
				local changes = {}
				for _, s in ipairs(spec) do
					local cur = read(inst, s[1])
					if cur ~= nil and o[s[1]] ~= nil and lit(s[2], cur) ~= lit(s[2], o[s[1]]) then
						changes[#changes + 1] = string.format("\tfx.%s = %s", s[1], lit(s[2], cur))
					end
				end
									if #changes > 0 then
						local tgt = ED.srcOf[inst] or inst
						local expr = X.ex and X.ex.path and X.ex.path(tgt) or ("workspace -- " .. tgt:GetFullName())
					lines[#lines + 1] = "do"
					lines[#lines + 1] = "\tlocal ok, fx = pcall(function() return " .. (expr:find("\n") and ("workspace:FindFirstChild(" .. string.format("%q", inst.Name) .. ", true)") or expr) .. " end)"
					lines[#lines + 1] = "\tif ok and fx then"
					for _, c in ipairs(changes) do lines[#lines + 1] = "\t" .. c end
					lines[#lines + 1] = "\tend"
					lines[#lines + 1] = "end"
				end
			end
		end
		if #lines == 1 then lines[#lines + 1] = "-- nothing was changed" end
		return table.concat(lines, "\n")
	end

	function ED.loadTargets(list, temps, onSave)
		if ED.stage then
			pcall(function() ED.stage:Destroy() end)
			ED.stage, ED.preSpawn, ED.paused = nil, nil, false
			if ED.pauseBtn then ED.pauseBtn.Text = "Pause" end
		end
		ED.list = {}
		ED.temps = temps or {}
		ED.onSave = onSave
		for _, v in ipairs(list or {}) do
			if isAlive(v) and SPEC[v.ClassName] then ED.list[#ED.list + 1] = v end
		end
		ED.sel = ED.list[1]
		ED.showList()
		ED.showProps()
	end

	function ED.fromEvents(evs, onSave)
		local list, temps = {}, {}
		for _, ev in ipairs(evs) do
			if type(ev) == "table" and ev.kind == "vfx" and SPEC[ev.class] then
				local okI, inst = pcall(Instance.new, ev.class)
				if okI then
					for _, pr in ipairs(ev.props or {}) do
						local fn = loadstring and loadstring("return " .. tostring(pr[2]))
						if fn then
							local okV, v = pcall(fn)
							if okV and v ~= nil then write(inst, pr[1], v) end
						end
					end
					if ev.enabled ~= nil then write(inst, "Enabled", ev.enabled) end
					inst.Name = tostring(ev.name or ev.class)
					list[#list + 1] = inst
					temps[inst] = ev
				end
			end
		end
		if #list == 0 then error("no editable effect in this one") end
		ED.open(list, temps, onSave)
	end

	function ED.save(b)
		if next(ED.temps) then
			local n = 0
			for inst, ev in pairs(ED.temps) do
				ev.props = K.readProps(inst, VFX_PROPS[ev.class] or {})
				local okE, en = pcall(function() return inst.Enabled end)
				if okE then ev.enabled = en end
				n += 1
			end
			if ED.onSave then pcall(ED.onSave) end
			K.flash(b, n .. " saved")
		else
			local evs = {}
			for _, inst in ipairs(ED.list) do
				if isAlive(inst) then
					local okV, ev = pcall(K.buildVFXEvent, inst, nil, 0)
					if okV and ev then evs[#evs + 1] = ev end
				end
			end
			if #evs == 0 then error("nothing to save") end
			X.libSave(evs, "Edited VFX", b)
		end
	end

	function ED.loadNearby()
		local char = lp.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then error("no character") end
		local out2 = {}
		for _, d in ipairs(workspace:GetDescendants()) do
			if SPEC[d.ClassName] and not d:IsDescendantOf(char) then
				local part = d:FindFirstAncestorWhichIsA("BasePart")
				if not part and d.Parent and d.Parent:IsA("Attachment") then part = d.Parent.Parent end
				if part and part:IsA("BasePart") and (part.Position - hrp.Position).Magnitude <= 90 then
					out2[#out2 + 1] = d
					if #out2 >= 300 then break end
				end
			end
		end
		ED.loadTargets(out2)
		return #out2
	end

	local function colorBox(parent, text, size, pos)
		return mk("TextBox", {
			Size = size, Position = pos, BackgroundColor3 = C.code, BorderSizePixel = 0, TextColor3 = C.text,
			Font = Th.font, TextSize = 14, Text = text, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
		}, parent)
	end

		function ED.paintList()
		for inst, b in pairs(ED.rows) do
			if b.Parent then K.paint(b, inst == ED.sel and C.sel or C.row1) end
		end
	end

	function ED.showList()
		if not ED.listHost then return end
		ED.rowsTok = (ED.rowsTok or 0) + 1
		local tok = ED.rowsTok
		for _, c in ipairs(ED.listHost:GetChildren()) do
			if c:IsA("GuiButton") then c:Destroy() end
		end
		ED.rows = {}
		ED.status.Text = string.format("%d effect(s) loaded%s", #ED.list, ED.stage and "  -  spawned in front of you" .. (ED.paused and " (paused)" or "") or "")
		local host = ED.listHost
		task.spawn(function()
			for i, inst in ipairs(ED.list) do
				if tok ~= ED.rowsTok or ED.listHost ~= host then return end
				local b = K.newButton(host, inst.ClassName .. ": " .. inst.Name, inst == ED.sel and C.sel or C.row1)
				b.Size = UDim2.new(1, -4, 0, 24)
				b.LayoutOrder = i
				b.TextSize = 14
				b.TextXAlignment = Enum.TextXAlignment.Left
				b.TextTruncate = Enum.TextTruncate.AtEnd
				ED.rows[inst] = b
				b.MouseButton1Click:Connect(function()
					ED.sel = inst
					ED.paintList()
					ED.showProps()
				end)
				if i % 30 == 0 then task.wait() end
			end
		end)
	end

	function ED.setPaused(on)
		ED.paused = on and true or false
		for _, inst in ipairs(ED.list) do
			if isAlive(inst) and (inst:IsA("ParticleEmitter") or inst:IsA("Sparkles")) then
				ED.snapshot(inst)
				local base = (ED.orig[inst] and ED.orig[inst].TimeScale) or 1
				write(inst, "TimeScale", on and 0 or (base == 0 and 1 or base))
			end
		end
		if ED.pauseBtn then ED.pauseBtn.Text = ED.paused and "Play" or "Pause" end
		if ED.status then ED.status.Text = string.format("%d effect(s) loaded%s", #ED.list, ED.stage and "  -  spawned in front of you" .. (ED.paused and " (paused)" or "") or "") end
		ED.showProps()
	end

	function ED.clearStage()
		if ED.stage then pcall(function() ED.stage:Destroy() end) end
		ED.stage, ED.paused = nil, false
		if ED.pauseBtn then ED.pauseBtn.Text = "Pause" end
		if ED.preSpawn then
			ED.list, ED.sel = ED.preSpawn.list, ED.preSpawn.sel
			ED.preSpawn = nil
			ED.showList()
			ED.showProps()
		end
	end

	function ED.stageHome()
		local char = lp.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		return hrp and (hrp.CFrame * CFrame.new(0, 1, -10)) or CFrame.new(0, 8, 0)
	end

	function ED.spawnPaused()
		local src = ED.preSpawn and ED.preSpawn.list or ED.list
		local items = {}
		for _, inst in ipairs(src) do
			if isAlive(inst) and SPEC[inst.ClassName] then items[#items + 1] = inst end
		end
		if #items == 0 then error("load an effect first (Nearby, or Edit VFX on the VFX / Search / Library tabs)") end
		local pre = ED.preSpawn or { list = ED.list, sel = ED.sel }
		if ED.stage then pcall(function() ED.stage:Destroy() end) end
		local stage = mk("Part", { Name = "_RPPStage", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
			Transparency = 1, Size = Vector3.new(1, 1, 1), CFrame = ED.stageHome() })
		stage:SetAttribute("_LoggerClone", true)
		stage.Parent = workspace
		local mount = mk("Attachment", { Name = "Mount" }, stage)
		local a0 = mk("Attachment", { Name = "A0", Position = Vector3.new(-3, 0, 0) }, stage)
		local a1 = mk("Attachment", { Name = "A1", Position = Vector3.new(3, 0, 0) }, stage)
		local newList, newSel = {}, nil
		for _, inst in ipairs(items) do
			pcall(function() inst.Archivable = true end)
			local okC, c = pcall(function() return inst:Clone() end)
			if okC and c then
				ED.srcOf[c] = ED.srcOf[inst] or inst
				if ED.temps[inst] then ED.temps[c] = ED.temps[inst] end
				ED.snapshot(c)
				if c:IsA("Beam") or c:IsA("Trail") then
					pcall(function() c.Attachment0, c.Attachment1 = a0, a1 end)
					c.Parent = stage
				elseif c:IsA("Highlight") then
					c.Parent = stage
				else
					c.Parent = mount
				end
				if c:IsA("ParticleEmitter") or c:IsA("Fire") or c:IsA("Smoke") or c:IsA("Sparkles") or c:IsA("Beam") or c:IsA("Trail") then write(c, "Enabled", true) end
				newList[#newList + 1] = c
				if inst == pre.sel then newSel = c end
			end
		end
		if #newList == 0 then stage:Destroy() error("could not copy those effects") end
		ED.stage, ED.preSpawn = stage, pre
		ED.list, ED.sel = newList, newSel or newList[1]
		ED.showList()
		ED.showProps()
		for _, c in ipairs(newList) do
			if c:IsA("ParticleEmitter") then pcall(c.Emit, c, 20) end
		end
		task.delay(0.8, function()
			if ED.stage == stage then ED.setPaused(true) end
		end)
	end

	function ED.replay()
		if not ED.stage then error("press Spawn paused first") end
		ED.setPaused(false)
		local stage = ED.stage
		for _, c in ipairs(ED.list) do
			if c:IsA("ParticleEmitter") then
				pcall(c.Clear, c)
				pcall(c.Emit, c, 25)
			end
		end
		task.delay(1, function()
			if ED.stage == stage then ED.setPaused(true) end
		end)
	end

	function ED.nudge(dx, dy, dz)
		if not (ED.stage and ED.stage.Parent) then error("press Spawn paused first") end
		ED.stage.CFrame = ED.stage.CFrame + Vector3.new(dx, dy, dz)
	end

	function ED.showProps()
		if not ED.propHost then return end
		for _, c in ipairs(ED.propHost:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		local inst = ED.sel
		if not isAlive(inst) then return end
		ED.snapshot(inst)
		local o = ED.orig[inst] or {}
		local y = 0
		local function row(label)
			local r = mk("Frame", { Size = UDim2.new(1, -6, 0, 26), Position = UDim2.fromOffset(0, y), BackgroundTransparency = 1 }, ED.propHost)
			mk("TextLabel", { Size = UDim2.new(0.38, 0, 1, 0), BackgroundTransparency = 1, Font = Th.font, TextSize = 14, TextColor3 = C.sub,
				TextXAlignment = Enum.TextXAlignment.Left, Text = label, TextTruncate = Enum.TextTruncate.AtEnd }, r)
			y += 28
			return r
		end
		for _, s in ipairs(SPEC[inst.ClassName] or {}) do
			local prop, t = s[1], s[2]
			local cur = read(inst, prop)
			if cur ~= nil then
				local r = row(prop)
				local W, P = UDim2.new(0.62, 0, 1, 0), UDim2.new(0.38, 0, 0, 0)
				if t == "b" then
					local b = K.newButton(r, tostring(cur), cur and C.green or C.btn)
					b.Size, b.Position, b.TextSize = W, P, 14
					b.MouseButton1Click:Connect(function()
						local nv = not read(inst, prop)
						write(inst, prop, nv)
						b.Text = tostring(nv)
						K.paint(b, nv and C.green or C.btn)
					end)
				elseif t == "ns" then
					local box = colorBox(r, "x1", W, P)
					box.FocusLost:Connect(function()
						local k = tonumber((box.Text:gsub("[xX]", "")))
						if k and o[prop] then write(inst, prop, scaleNS(o[prop], k)); box.Text = "x" .. num(k) else box.Text = "x1" end
					end)
				elseif t == "cs" then
					local first = cur.Keypoints[1].Value
					local box = colorBox(r, string.format("%d, %d, %d", math.round(first.R * 255), math.round(first.G * 255), math.round(first.B * 255)), W, P)
					box.FocusLost:Connect(function()
						local a, b2, c2 = box.Text:match("(%d+)%D+(%d+)%D+(%d+)")
						if a then write(inst, prop, ColorSequence.new(Color3.fromRGB(math.min(tonumber(a), 255), math.min(tonumber(b2), 255), math.min(tonumber(c2), 255)))) end
					end)
				else
					local txt
					if t == "n" then txt = num(cur)
					elseif t == "c" then txt = string.format("%d, %d, %d", math.round(cur.R * 255), math.round(cur.G * 255), math.round(cur.B * 255))
					elseif t == "nr" then txt = num(cur.Min) .. ", " .. num(cur.Max)
					elseif t == "v3" then txt = num(cur.X) .. ", " .. num(cur.Y) .. ", " .. num(cur.Z)
					elseif t == "v2" then txt = num(cur.X) .. ", " .. num(cur.Y)
					else txt = tostring(cur) end
					local box = colorBox(r, txt, W, P)
					box.FocusLost:Connect(function()
						local nums = {}
						for m in box.Text:gmatch("-?%d+%.?%d*") do nums[#nums + 1] = tonumber(m) end
						local nv
						if t == "n" and nums[1] then nv = nums[1]
						elseif t == "c" and #nums >= 3 then nv = Color3.fromRGB(math.clamp(nums[1], 0, 255), math.clamp(nums[2], 0, 255), math.clamp(nums[3], 0, 255))
						elseif t == "nr" and #nums >= 1 then nv = NumberRange.new(nums[1], nums[2] or nums[1])
						elseif t == "v3" and #nums >= 3 then nv = Vector3.new(nums[1], nums[2], nums[3])
						elseif t == "v2" and #nums >= 2 then nv = Vector2.new(nums[1], nums[2])
						elseif t == "s" then nv = box.Text end
						if nv ~= nil then write(inst, prop, nv) end
					end)
				end
			end
		end
		ED.propHost.CanvasSize = UDim2.fromOffset(0, y + 4)
	end

	X.vfxEditorOpen = function(list) return ED.open(list or ED.list or {}) end
	function ED.open(list, temps, onSave)
		if ED.win and ED.win.frame and ED.win.frame.Parent then
			if not ED.win.frame.Visible then ED.win.setMinimized(false) end
			ED.loadTargets(list or ED.list, temps, onSave)
			return
		end
		local win = createWindow({
			title = "VFX Editor", size = Vector2.new(560, 440), pos = UDim2.new(1, -580, 0.5, -220),
			minSize = Vector2.new(380, 320), miniText = "VFX", onClose = function() pcall(ED.clearStage); ED.win = nil; ED.listHost = nil; ED.propHost = nil end,
		})
		ED.win = win
		local host = win.content
		local function topBtn(text, x, w, color, fn)
			local b = K.newButton(host, text, color or C.btn)
			b.Position, b.Size, b.TextSize = UDim2.new(0, x, 0, 4), UDim2.new(0, w, 0, 26), 14
			b.MouseButton1Click:Connect(function()
				local ok, err = pcall(fn, b)
				if not ok then out("Error: " .. tostring(err)); K.flash(b, "Fail") end
			end)
			return b
		end
		topBtn("Save", 4, 92, C.green, function(b) ED.save(b) end)
		topBtn("Nearby", 100, 70, C.btn, function(b) local n = ED.loadNearby(); K.flash(b, n .. " loaded") end)
		topBtn("Reset", 174, 56, C.btn, function() ED.reset() end)
		topBtn("Copy code", 234, 84, C.sel, function(b) toClip(ED.code(), "the edit code"); K.flash(b, "Copied!") end)
		topBtn("Emit", 322, 50, C.btn, function()
			for _, v in ipairs(ED.list) do if v:IsA("ParticleEmitter") then pcall(v.Emit, v, 15) end end
		end)

		local row2 = mk("Frame", { Position = UDim2.new(0, 4, 0, 34), Size = UDim2.new(1, -8, 0, 26), BackgroundTransparency = 1 }, host)
		mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, row2)
		local factor = mk("TextBox", { Size = UDim2.new(0, 48, 1, 0), BackgroundColor3 = C.code, BorderSizePixel = 0, TextColor3 = C.text, Font = Th.font,
			TextSize = 14, Text = "1.5", ClearTextOnFocus = false, LayoutOrder = 0 }, row2)
		for i, g in ipairs({ "Size", "Speed", "Life", "Amount", "Glow" }) do
			local b = K.newButton(row2, g .. " x", C.btn)
			b.Size, b.TextSize, b.LayoutOrder = UDim2.new(0, 64, 1, 0), 14, i
			b.MouseButton1Click:Connect(function()
				local k = tonumber(factor.Text)
				if not k or k <= 0 then return K.flash(b, "Bad x") end
				K.flash(b, ED.scaleAll(g, k) .. " changed")
			end)
		end
		local div = mk("Frame", { Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = C.outline or C.btn, BorderSizePixel = 0, LayoutOrder = 6 }, row2)
		local inv = K.newButton(row2, "1 / x", C.btn)
		inv.Size, inv.TextSize, inv.LayoutOrder = UDim2.new(0, 40, 1, 0), 14, 7
		inv.MouseButton1Click:Connect(function()
			local k = tonumber(factor.Text)
			if k and k > 0 then factor.Text = num(1 / k) end
		end)

		local row3 = mk("ScrollingFrame", { Position = UDim2.new(0, 4, 0, 64), Size = UDim2.new(1, -8, 0, 28), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollingDirection = Enum.ScrollingDirection.X }, host)
		mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, row3)
		local order = 0
		local function r3(text, w, color, fn)
			order += 1
			local b = K.newButton(row3, text, color or C.btn)
			b.Size, b.TextSize, b.LayoutOrder = UDim2.new(0, w, 0, 26), 14, order
			b.MouseButton1Click:Connect(function()
				local ok, err = pcall(fn, b)
				if not ok then out("Error: " .. tostring(err)); K.flash(b, "Fail") end
			end)
			return b
		end
		r3("Spawn paused", 104, C.green, function(b) ED.spawnPaused() end)
		ED.pauseBtn = r3("Pause", 54, C.btn, function()
			if not ED.stage then error("press Spawn paused first") end
			ED.setPaused(not ED.paused)
		end)
		r3("Replay", 56, C.btn, function() ED.replay() end)
		r3("Clear", 48, C.danger, function() ED.clearStage() end)
		order += 1
		local step = mk("TextBox", { Size = UDim2.new(0, 40, 0, 26), BackgroundColor3 = C.code, BorderSizePixel = 0, TextColor3 = C.text, Font = Th.font,
			TextSize = 14, Text = "1", ClearTextOnFocus = false, LayoutOrder = order }, row3)
		local function mv(label, dx, dy, dz)
			r3(label, 32, C.btn, function()
				local s = tonumber(step.Text) or 1
				ED.nudge(dx * s, dy * s, dz * s)
			end)
		end
		mv("X-", -1, 0, 0) mv("X+", 1, 0, 0) mv("Y-", 0, -1, 0) mv("Y+", 0, 1, 0) mv("Z-", 0, 0, -1) mv("Z+", 0, 0, 1)
		r3("Here", 46, C.btn, function()
			if not (ED.stage and ED.stage.Parent) then error("press Spawn paused first") end
			ED.stage.CFrame = ED.stageHome()
		end)

		ED.status = mk("TextLabel", { Position = UDim2.new(0, 8, 0, 94), Size = UDim2.new(1, -16, 0, 16), BackgroundTransparency = 1, Font = Th.font,
			TextSize = 13, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, Text = "" }, host)
		ED.listHost = mk("ScrollingFrame", { Position = UDim2.new(0, 4, 0, 114), Size = UDim2.new(0.4, -6, 1, -118), BackgroundColor3 = C.code, BorderSizePixel = 0,
			ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, host)
		mk("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, ED.listHost)
		ED.propHost = mk("ScrollingFrame", { Position = UDim2.new(0.4, 2, 0, 114), Size = UDim2.new(0.6, -6, 1, -118), BackgroundColor3 = C.row2, BorderSizePixel = 0,
			ScrollBarThickness = 6, CanvasSize = UDim2.new() }, host)
		ED.loadTargets(list or ED.list, temps, onSave)
	end
end

function X.dexOpen(btn)
	local R = getgenv and getgenv().__RPP
	if not R then
		if btn and btn.Parent then K.flash(btn, "No Dex") end
		return out("The Dex explorer is only there when you run Recorder ++ (the full script).")
	end
	pcall(function() R.Main.SetMainGuiOpen(false) end)
	pcall(function() R.Explorer.Window:Show() end)
	pcall(function() R.Properties.Window:Show() end)
end

if not mainWin.hosted then pcall(function()
	local f = mainWin.frame
	local sz = f.AbsoluteSize
	local pos = f.Position
	local holder = Instance.new("Frame")
	holder.Name = "OpenAnim"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.ClipsDescendants = true
	holder.Position = pos
	holder.Size = UDim2.fromOffset(0, 0)
	holder.Parent = gui
	f.Parent = holder
	f.Position = UDim2.fromOffset(0, 0)
	local tw = TweenService:Create(holder, TweenInfo.new(0.9, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(sz.X, sz.Y) })
	tw:Play()
	tw.Completed:Wait()
	f.Parent = gui
	f.Position = pos
	holder:Destroy()
end) end

end

local function poseRecorder()
local G = (getgenv and getgenv() or _G)
local X = G.__IX_X
if not (X and X.L) then
	warn("[Recorder ++] pose recorder: the recorder is not ready")
	return
end
local L = X.L
local out, toClip, act, runAct, copyAct, addEntry, entriesById = L.out, L.toClip, L.act, L.runAct, L.copyAct, L.addEntry, L.entriesById
local refreshExtra, refreshAll, openAnimViewer, openFXWindow, fxWindows = L.refreshExtra, L.refreshAll, L.openAnimViewer, L.openFXWindow, L.fxWindows
local details, animLabel, requestRbxmx, C, K, lp = L.details, L.animLabel, L.requestRbxmx, L.C, L.K, L.lp
local RunService = game:GetService("RunService")

-- ===== Pose recorder: records ANY movement of a rig =====
-- Animations that are not in the game (private / not loadable ids, scripted or procedural movement, Transform or C0 tweens,
-- a transformation's own joints) never go through an AnimationTrack, so the normal logger can't copy them.
-- This reads the real position of every limb, frame by frame, and turns it into a normal frame-by-frame animation.
X.pose = { on = false, n = 0, max = 120 }

function X.poseNote(text)
	out("Pose recorder: " .. text)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Pose recorder", Text = text, Duration = 4 })
	end)
end

function X.poseStart(model)
	if X.pose.on then return end
	model = model or X.poseTarget or lp.Character
	if not model or not model:FindFirstChildWhichIsA("Motor6D", true) then
		return X.poseNote("no rig with joints found. Spawn your character first.")
	end
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	X.pose.n += 1
	local S = {
		model = model, root = root, origin = root and root.CFrame, motors = {}, times = {}, rootS = {},
		t0 = os.clock(), id = "rec_" .. os.time() .. "_" .. X.pose.n,
	}
	X.pose.S, X.pose.on = S, true
	local I = CFrame.new()

	local function scan()
		for _, m in ipairs(model:GetDescendants()) do
			if m:IsA("Motor6D") and not S.motors[m] and m.Part0 and m.Part1 then
				local d = { name = m.Name, p0 = m.Part0.Name, p1 = m.Part1.Name, c0 = m.C0, c1 = m.C1, samples = {} }
				-- joints that show up mid-recording are held at rest until then
				for i, t in ipairs(S.times) do d.samples[i] = { t, I } end
				S.motors[m] = d
			end
		end
	end
	scan()

	-- effects (VFX / sounds / objects / camera) seen while recording are kept with this animation
	pcall(function()
		local hum = model:FindFirstChildOfClass("Humanoid")
		openFXWindow(S.id, hum or root, { Length = 15, TimePosition = 0, Looped = false })
		local w = fxWindows[#fxWindows]
		if w and w.id == S.id then
			w.finish = math.huge
			S.fxw = w
		end
	end)

	S.conn = RunService.Heartbeat:Connect(function()
		local now = os.clock() - S.t0
		if now > X.pose.max then return X.poseStop() end
		if now - (S.lastScan or -1) > 0.25 then
			S.lastScan = now
			scan()
		end
		local idx = #S.times + 1
		S.times[idx] = now
		for m, d in pairs(S.motors) do
			local p0, p1 = m.Part0, m.Part1
			local cf = d.last or I
			if p0 and p1 and m.Parent then
				-- what the Transform would have to be to put the limb where it really is (works for Transform, C0 and CFrame driven movement)
				cf = d.c0:Inverse() * (p0.CFrame:Inverse() * p1.CFrame) * d.c1
				d.last = cf
			end
			d.samples[idx] = { now, cf }
		end
		if S.root and S.root.Parent and S.origin then
			S.rootS[#S.rootS + 1] = { now, S.origin:ToObjectSpace(S.root.CFrame) }
		end
	end)
	X.poseNote("RECORDING " .. model.Name .. " - do the move, then press Record Pose again to stop (max " .. X.pose.max .. "s).")
end

function X.poseStop()
	local S = X.pose.S
	if not (X.pose.on and S) then return end
	X.pose.on = false
	if S.conn then S.conn:Disconnect() end
	if S.fxw then S.fxw.finish = os.clock() + 0.3 end
	if #S.times < 5 then return X.poseNote("nothing recorded (too short).") end
	X.prompt("Name this animation", "Recorded animation", function(name)
		local ok, err = pcall(X.poseFinish, S, name)
		if not ok then X.poseNote("failed: " .. tostring(err)) end
	end)
end

function X.poseToggle(model)
	if X.pose.on then X.poseStop() else X.poseStart(model) end
end

function X.poseFinish(S, name)
	name = (name and name ~= "") and name or "Recorded animation"
	local t1 = S.times[1]
	local list = {}
	for _, d in pairs(S.motors) do
		for _, smp in ipairs(d.samples) do smp[1] -= t1 end
		list[#list + 1] = { motorName = d.name, part0 = d.p0, part1 = d.p1, samples = d.samples }
	end
	table.sort(list, function(a, b) return a.part1 < b.part1 end)

	local hum = S.model:FindFirstChildOfClass("Humanoid")
	local rig = hum and hum.RigType.Name or "Custom"
	if not hum then
		for _, d in ipairs(S.model:GetDescendants()) do
			if d:IsA("Motor6D") and (d.Name == "Root" or d.Name == "RightShoulder" or d.Name == "Waist") then rig = "R15" break
			elseif d:IsA("Motor6D") and (d.Name == "RootJoint" or d.Name == "Right Shoulder") then rig = "R6" break end
		end
	end

	local id = S.id
	local raw = { motors = list, looped = false, priorityName = "Action", priorityValue = Enum.AnimationPriority.Action.Value }
	local rec = K.buildRecord(id, raw, rig)
	rec.source = "recorded live"
	details[id] = rec
	animLabel[id] = name
	X.lens[id] = rec.length

	-- movement of the body while it played (dash, jump...), same format the movement logger uses
	local rs = S.rootS
	if #rs >= 3 then
		local samples, lastT = {}, -1
		for _, smp in ipairs(rs) do
			local t = smp[1] - t1
			if t - lastT >= 1 / 30 or #samples == 0 then
				samples[#samples + 1] = { math.max(t, 0), smp[2] }
				lastT = t
			end
		end
		local maxH, maxUp, maxAbsY, maxRot = 0, 0, 0, 0
		for _, smp in ipairs(samples) do
			local pos = smp[2].Position
			maxH = math.max(maxH, Vector3.new(pos.X, 0, pos.Z).Magnitude)
			maxUp = math.max(maxUp, pos.Y)
			maxAbsY = math.max(maxAbsY, math.abs(pos.Y))
			local _, ang = smp[2]:ToAxisAngle()
			maxRot = math.max(maxRot, math.abs(ang))
		end
		if #samples >= 3 and not (maxH < 0.75 and maxAbsY < 0.75 and maxRot < 0.5) then
			X.rootRec[X.rootKey(id)] = { samples = samples, maxH = maxH, maxHoriz = maxH, maxUp = maxUp }
		end
	end

	X.poseEntry(id, name, rec, S)
	if S.forCut and X.cutDone then
		local last = S.rootS[#S.rootS]
		local travel = "movement: no character root found"
		if last then
			local v = last[2].Position
			travel = string.format("moved %.1f studs %s, %.1f %s, %.1f %s", math.abs(v.Z), v.Z <= 0 and "forward" or "backward",
				math.abs(v.X), v.X >= 0 and "right" or "left", math.abs(v.Y), v.Y >= 0 and "up" or "down")
		end
		X.cutDone(id, name, travel)
	end
	X.poseNote(string.format("saved \"%s\" - %.2fs, %d joints moved, %d frames. It is in the Animations tab.", name, rec.length, #rec.joints, rec.rawFrames))
end

function X.poseEntry(id, name, rec, S)
	local function codeBtn(text, mode, w)
		return act(text, function(btn)
			local ok, code = pcall(K.buildAnimCode, id, mode)
			if not ok then error(code) end
			toClip(code, "the frame-by-frame script")
			K.flash(btn, "Copied!")
		end, C.sel, 1, w)
	end
	local actions = {
		codeBtn("Copy", nil, 1),
		codeBtn("Full-FX-CUTSCENE", "cut", 2.2),
		runAct(function() K.playAnim(id) end, 1, 0.9),
		act("VIEW FULL CODE", function() openAnimViewer(id) end, C.sel, 1, 2.2),
		copyAct("ID", function() return id end, "the animation id", 2),
		act("Preview", function() X.pvOpen(id, nil) end, C.green, 3),
		act("FX Editor", function() X.edOpen(id) end, C.sel, 3),
		act("Reset FX", function(btn) X.resetFX(id, btn) end, C.btn, 3),
		act("Anim Editor", function() X.aeOpen(id) end, C.sel, 3),
		{ line = 3, color = C.sel, state = function() return X.convLabel(id), false end, fn = function(btn) X.convCopy(id, btn) end },
		{ line = 2, color = C.green, state = function() local r = X.sv.map[id] return r and "Saved (tap to remove)" or "Save", r ~= nil end,
			fn = function(btn)
				if X.sv.map[id] then
					X.svToggle(id)
					refreshAll()
				else
					X.saveAllBtn(id, btn)
					task.delay(1.5, refreshAll)
				end
			end },
		{ line = 2, color = C.btn, state = function() local r = X.sv.map[id] return (r and r.fav) and "Unfav" or "Fav", r ~= nil and r.fav == true end,
			fn = function()
				X.svFav(id, animLabel[id] or name)
				refreshAll()
			end },
	}
	local ownerName = S.model.Name
	local detail = string.format("%s\nRecorded live | Len: %.2fs | Joints moved: %d | Frames: %d\nAnimation that is not in the game (read from the real limb positions)",
		id, rec.length, #rec.joints, rec.rawFrames)
	local meta = { name = name, len = rec.length, who = (S.model == lp.Character) and (ownerName .. " (you)") or ownerName, loc = S.model.Parent and S.model.Parent.Name or "?", rig = rec.rig }
	local ent = addEntry("Anim", id, name, detail, id, actions, C.anim, meta)
	if ent then
		entriesById[id] = entriesById[id] or {}
		table.insert(entriesById[id], ent)
		refreshExtra(id)
	end
	refreshAll()
end

do
	local Lg = (getgenv and getgenv() or _G).__RPP_Logger
	if Lg then
		Lg.recordPose = function() X.poseToggle() end
		Lg.recordPoseOf = function(model) X.poseToggle(model) end
	end
end


-- ---------- download a script in other formats (viewer download button) ----------
function X.pickList(anchor, opts, cb)
	local gui = anchor and anchor:FindFirstAncestorWhichIsA("ScreenGui")
	if not gui then return cb(opts[1][2]) end
	if X.fmtPop then pcall(function() X.fmtPop:Destroy() end) X.fmtPop = nil end
	local W, H = 270, 6 + #opts * 30
	local f = Instance.new("Frame")
	f.Name = "IXFormat"
	f.BackgroundColor3 = Color3.fromRGB(36, 36, 36)
	f.BorderSizePixel = 0
	f.ZIndex = 900
	f.Active = true
	f.Size = UDim2.fromOffset(W, H)
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(80, 80, 80)
	st.Parent = f
	local conn
	local function close()
		if conn then conn:Disconnect() conn = nil end
		pcall(function() f:Destroy() end)
		if X.fmtPop == f then X.fmtPop = nil end
	end
	for i, o in ipairs(opts) do
		local b = K.newButton(f, o[1], i == 1 and C.btn or C.sel)
		b.Position = UDim2.fromOffset(5, 3 + (i - 1) * 30)
		b.Size = UDim2.fromOffset(W - 10, 26)
		b.ZIndex = 901
		b.MouseButton1Click:Connect(function()
			close()
			cb(o[2])
		end)
	end
	local inset = gui.IgnoreGuiInset and Vector2.zero or game:GetService("GuiService"):GetGuiInset()
	local ap, as = anchor.AbsolutePosition - inset, anchor.AbsoluteSize
	local view = gui.AbsoluteSize
	local x = math.clamp(ap.X + as.X - W, 0, math.max(0, view.X - W))
	local y = ap.Y + as.Y + 2
	if y + H > view.Y then y = ap.Y - H - 2 end
	f.Position = UDim2.fromOffset(x, math.clamp(y, 0, math.max(0, view.Y - H)))
	f.Parent = gui
	X.fmtPop = f
	conn = game:GetService("UserInputService").InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			local fp, fs = f.AbsolutePosition, f.AbsoluteSize
			if not (pos.X >= fp.X and pos.X <= fp.X + fs.X and pos.Y >= fp.Y and pos.Y <= fp.Y + fs.Y) then close() end
		end
	end)
end

X.XML_ROOT = '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'

function X.xmlEsc(v)
	return (tostring(v):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"))
end

function X.xmlScriptItem(ref, name, src)
	local safe = src:gsub("%]%]>", "]]]]><![CDATA[>")
	return '<Item class="LocalScript" referent="' .. ref .. '"><Properties><string name="Name">' .. X.xmlEsc(name)
		.. '</string><bool name="Disabled">false</bool><ProtectedString name="Source"><![CDATA[' .. safe
		.. ']]></ProtectedString></Properties></Item>\n'
end

-- the Items inside a saved .rbxmx (without its header), so they can be placed in a bigger file
function X.xmlInner(xml)
	local inner = xml:match("<roblox[^>]*>(.*)</roblox>") or xml
	inner = inner:gsub("<Meta[^>]*/>", ""):gsub("<Meta[^>]*>.-</Meta>", ""):gsub("<External>.-</External>", "")
	return inner
end

function X.xmlPlace(scriptXml, extraXml)
	local parts = {
		X.XML_ROOT,
		'<Item class="StarterPlayer" referent="XIPL"><Properties><string name="Name">StarterPlayer</string></Properties>',
		'<Item class="StarterPlayerScripts" referent="XIPS"><Properties><string name="Name">StarterPlayerScripts</string></Properties>',
		scriptXml,
		'</Item></Item>\n',
	}
	if extraXml and extraXml ~= "" then
		parts[#parts + 1] = '<Item class="ReplicatedStorage" referent="XIRS"><Properties><string name="Name">ReplicatedStorage</string></Properties>'
			.. extraXml .. '</Item>\n'
	end
	parts[#parts + 1] = "</roblox>"
	return table.concat(parts)
end

function X.codeDownload(code, defaultName, btn, animId)
	if not writefile then return X.saveScriptFile(code, defaultName, btn) end
	local isAnim = type(animId) == "string" and (details[animId] ~= nil or animLabel[animId] ~= nil)
	local opts = {
		{ "Script (.lua)", "lua" },
		{ "Text (.txt)", "txt" },
		{ "Studio model with the script (.rbxmx)", "rbxmx" },
		{ "Studio place with the script (.rbxlx)", "rbxlx" },
	}
	if isAnim then
		opts[#opts + 1] = { "Animation only - KeyframeSequence (.rbxmx)", "anim" }
		opts[#opts + 1] = { "Place: animation + script (.rbxlx)", "animplace" }
	end
	X.pickList(btn, opts, function(fmt)
		X.prompt("Name for the file", defaultName or "Script", function(text)
			local nm = tostring(text or ""):gsub("[^%w%-_ %.]", ""):gsub("^%s+", ""):gsub("%s+$", "")
			nm = nm:gsub("%.lua$", ""):gsub("%.txt$", ""):gsub("%.rbxmx?$", ""):gsub("%.rbxlx?$", "")
			if nm == "" then nm = defaultName or "Script" end
			local function put(data, ext, suffix)
				local dir = "RecorderPP_Scripts"
				pcall(function() if makefolder and not (isfolder and isfolder(dir)) then makefolder(dir) end end)
				local path = X.uniquePath(dir .. "/" .. nm .. (suffix or ""), "." .. ext)
				local ok, err = pcall(writefile, path, data)
				out(ok and ("Saved " .. path .. " (in your executor's workspace folder)") or ("Save failed: " .. tostring(err)))
				if btn and btn.Parent then K.flash(btn, ok and "Saved!" or "Fail") end
			end
			if fmt == "lua" then return put(code, "lua") end
			if fmt == "txt" then return put(code, "txt") end
			if fmt == "rbxmx" then
				return put(X.XML_ROOT .. X.xmlScriptItem("XISC", nm, code) .. "</roblox>", "rbxmx")
			end
			if fmt == "rbxlx" then
				return put(X.xmlPlace(X.xmlScriptItem("XISC", nm, code)), "rbxlx")
			end
			if btn and btn.Parent then btn.Text = "Working..." end
			requestRbxmx(animId, function(ok, xml)
				if btn and btn.Parent then task.delay(1, function() if btn.Parent then btn.Text = "" end end) end
				if not ok then
					out("Animation file failed: " .. tostring(xml))
					if btn and btn.Parent then K.flash(btn, "Fail") end
					return
				end
				if fmt == "anim" then return put(xml, "rbxmx", "_animation") end
				put(X.xmlPlace(X.xmlScriptItem("XISC", nm, code), X.xmlInner(xml)), "rbxlx", "_place")
			end)
		end)
	end)
end


end

recorder()
local ok, err = pcall(poseRecorder)
if not ok then warn("[Recorder ++] pose recorder: " .. tostring(err)) end
