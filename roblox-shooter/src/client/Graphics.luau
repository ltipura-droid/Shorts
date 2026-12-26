-- Optik, die jeder Client selbst berechnet: Spiegelung, Kontaktschatten, Bodennebel, Lampen, Lichtkanten.
-- Nichts hier beeinflusst Treffer: alle Teile sind durchlaessig und fuer Raycasts unsichtbar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Graphics = {}

local settings = Config.Graphics
local lowEnd = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local scenery: Folder? = nil
local fog: ParticleEmitter? = nil

local FLAT = { Rim = true, Floor = true, Slab = true, Pool = true, Line = true, Barrier = true }
local RIM_DISTANCE = 120

local function ghost(part: BasePart)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
end

-- Planare Spiegelung: Die Map wird an der Wasseroberflaeche gespiegelt.
-- Zu sehen ist die Kopie nur durch die Wasserbecken, ueberall sonst verdeckt sie der Boden.
local function mirror(map: Instance, height: number, parent: Instance)
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") and not FLAT[part.Name] and part.Transparency < 1
			and string.sub(part.Name, 1, 6) ~= "Detail"
		then
			local copy = part:Clone()
			copy:ClearAllChildren()
			ghost(copy)
			local x, y, z, a, b, c, d, e, f, g, h, i = part.CFrame:GetComponents()
			copy.CFrame = CFrame.new(x, 2 * height - y, z, a, -b, c, -d, e, -f, g, -h, i)
			if part:IsA("WedgePart") then -- ein Keil ist oben und unten verschieden
				copy.CFrame *= CFrame.Angles(0, 0, math.pi)
			end
			if part.Material == Enum.Material.Glass then -- Glas hinter Glas wird nicht gezeichnet
				copy.Material = Enum.Material.SmoothPlastic
			end
			copy.Parent = parent
		end
	end
end

-- Ambient Occlusion am Boden: ineinander liegende, fast durchsichtige Flaechen ergeben einen weichen Rand.
local function contactShadow(part: BasePart, parent: Instance)
	-- Stehende Zylinder haben ihre Hoehe auf X, alles andere auf Y
	local size, rotation = part.Size, part.CFrame.Rotation
	if math.abs(part.CFrame.RightVector.Y) > 0.99 then
		size, rotation = Vector3.new(size.Z, size.X, size.Z), CFrame.identity
	end
	local bottom = part.Position.Y - size.Y / 2
	if FLAT[part.Name] or string.sub(part.Name, 1, 6) == "Detail" or part.Transparency >= 1 or size.Y < 2 or bottom < -0.1 or bottom > 1 then
		return
	end
	local spread = math.clamp(size.Y * 0.35, 1.5, 4)
	local plate = Instance.new("Part")
	ghost(plate)
	plate.Name = "ContactShadow"
	plate.Transparency = 1
	plate.Size = Vector3.new(size.X + spread * 2, 0.05, size.Z + spread * 2)
	local ground = if bottom > 0.5 then 0 else bottom
	plate.CFrame = rotation + Vector3.new(part.Position.X, ground + 0.06, part.Position.Z)

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	local ppu = math.min(10, 1000 / math.max(plate.Size.X, plate.Size.Z)) -- lange Waende: groberes Bild reicht
	gui.PixelsPerStud = ppu
	gui.MaxDistance = 140
	local steps = 6
	for i = 0, steps - 1 do
		local inset = spread * i / steps
		local layer = Instance.new("Frame")
		layer.BorderSizePixel = 0
		layer.BackgroundColor3 = Color3.new(0, 0, 0)
		layer.BackgroundTransparency = 0.9
		layer.Position = UDim2.fromOffset(inset * ppu, inset * ppu)
		layer.Size = UDim2.new(1, -inset * 2 * ppu, 1, -inset * 2 * ppu)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, (spread - inset) * ppu)
		corner.Parent = layer
		layer.Parent = gui
	end
	gui.Parent = plate
	plate.Parent = parent
end

local function groundFog(slab: BasePart, parent: Instance)
	local area = Instance.new("Part")
	ghost(area)
	area.Name = "Fog"
	area.Transparency = 1
	area.Size = Vector3.new(slab.Size.X, 3, slab.Size.Z)
	area.Position = Vector3.new(slab.Position.X, 2, slab.Position.Z)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Rate = math.clamp(slab.Size.X * slab.Size.Z / 2500, 4, 30) * (if lowEnd then 0.4 else 1)
	emitter.Lifetime = NumberRange.new(9, 14)
	emitter.Speed = NumberRange.new(0, 0.3)
	emitter.RotSpeed = NumberRange.new(-6, 6)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 14), NumberSequenceKeypoint.new(1, 24) })
	-- Sehr duenn, damit sich niemand darin verstecken kann
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.93), NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(Color3.fromRGB(205, 200, 190))
	emitter.LightInfluence = 1
	emitter.Parent = area
	area.Parent = parent
	fog = emitter
end

local function chimneySmoke(part: BasePart)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(88, 86, 84))
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 42) })
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(14, 18)
	emitter.Rate = 2
	emitter.Speed = NumberRange.new(6, 8)
	emitter.Acceleration = Vector3.new(1.4, 0, 0.5)
	emitter.RotSpeed = NumberRange.new(-8, 8)
	emitter.Parent = part
end

local function lampLight(lamp: BasePart)
	local light = Instance.new("PointLight")
	light.Color = lamp.Color
	light.Brightness = 1.8
	light.Range = 30
	light.Shadows = not lowEnd
	light.Parent = lamp
end

local function clear()
	if scenery then
		scenery:Destroy()
	end
	scenery, fog = nil, nil
end

local function decorate(map: Instance)
	-- Warten, bis die Map vollstaendig angekommen ist
	local count = -1
	while count ~= #map:GetDescendants() do
		count = #map:GetDescendants()
		task.wait(0.5)
	end
	if map.Parent ~= workspace.Map then
		return
	end
	clear()
	local folder = Instance.new("Folder")
	folder.Name = "Scenery"
	scenery = folder

	if lowEnd then -- Kleinkram auf dem Handy weglassen
		for _, part in map:GetDescendants() do
			if part:IsA("BasePart") and string.sub(part.Name, 1, 6) == "Detail" and math.max(part.Size.X, part.Size.Y, part.Size.Z) < 2.2 then
				part:Destroy()
			end
		end
	end

	local pool: BasePart? = nil
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") then
			if part.Name == "Pool" then
				pool = part
			elseif part.Name == "DetailSmoke" then
				chimneySmoke(part)
			elseif part.Name == "Lamp" then
				lampLight(part)
			elseif part.Name == "Slab" and settings.GroundFog then
				groundFog(part, folder)
			end
			if settings.ContactShadows and not lowEnd then
				contactShadow(part, folder)
			end
		end
	end
	if pool then
		if settings.Reflections and not lowEnd then
			mirror(map, pool.Position.Y + pool.Size.Y / 2, folder)
		else -- ohne gespiegelte Map: glaenzendes, undurchsichtiges Wasser
			for _, part in map:GetDescendants() do
				if part:IsA("BasePart") and part.Name == "Pool" then
					part.Transparency = 0
					part.Reflectance = 0.4
				end
			end
		end
	end
	folder.Parent = workspace
end

-- Fresnel-Ersatz: Ein Licht hinter jedem Spieler, von der Kamera aus gesehen, zeichnet eine Kante in Teamfarbe.
-- Nur bei freier Sicht, damit es niemanden hinter Waenden verraet.
local rims: { [Player]: Attachment } = {}
local rimParams = RaycastParams.new()
rimParams.FilterType = Enum.RaycastFilterType.Include

local function updateRims()
	rimParams.FilterDescendantsInstances = { workspace.Map }
	local eye = camera.CFrame.Position
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if other ~= player and root and root:IsA("BasePart") then
			local rim = rims[other]
			if not rim or rim.Parent ~= root then
				rim = Instance.new("Attachment")
				rim.Name = "Rim"
				local light = Instance.new("PointLight")
				light.Name = "Light"
				light.Brightness = 2
				light.Range = 6
				light.Parent = rim
				rim.Parent = root
				rims[other] = rim
			end
			local offset = root.Position - eye
			local light = rim:FindFirstChildOfClass("PointLight") :: PointLight
			light.Color = other.TeamColor.Color
			local visible = offset.Magnitude > 1 and offset.Magnitude < RIM_DISTANCE
				and workspace:Raycast(eye, offset, rimParams) == nil
			light.Enabled = visible
			if visible then
				rim.WorldPosition = root.Position + offset.Unit * 2.5 + Vector3.new(0, 2, 0)
			end
		end
	end
end

function Graphics.start()
	local folder = workspace:WaitForChild("Map")
	folder.ChildAdded:Connect(decorate)
	folder.ChildRemoved:Connect(clear)
	for _, map in folder:GetChildren() do
		task.spawn(decorate, map)
	end
	Players.PlayerRemoving:Connect(function(other)
		rims[other] = nil
	end)

	local wind = Instance.new("Sound")
	wind.Name = "Wind"
	wind.SoundId = Config.Sounds.Wind
	wind.Volume = 0.05
	wind.PlaybackSpeed = 0.55
	wind.Looped = true
	wind.Parent = game:GetService("SoundService")
	wind:Play()

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.05 then
			return
		end
		elapsed = 0
		if settings.RimLight then
			updateRims()
		end
		if fog then -- Wind aus Perlin-Rauschen
			local t = os.clock() * 0.05
			fog.Acceleration = Vector3.new(math.noise(t, 0, 1), 0, math.noise(0, t, 7)) * 0.8
		end
	end)
end

return Graphics
