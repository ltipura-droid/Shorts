-- Die eigene Waffe: schiessen, zielen, nachladen, Leuchtspuren und Handy-Knoepfe.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local State = ReplicatedStorage:WaitForChild("State")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local GunModel = require(Shared:WaitForChild("GunModel"))
local GunRest = require(Shared:WaitForChild("GunRest"))
local Uniform = require(Shared:WaitForChild("Uniform"))
local Texts = require(Shared:WaitForChild("Texts"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local Gun = {
	Ammo = 0,
	Stats = nil :: any,
	Reloading = false,
	MenuOpen = false,
	Hidden = false, -- Kamera steht im Hauptmenue, keine Waffe im Bild
	Weapon = "",
	Aiming = false,
	Scoped = false, -- Zielfernrohr fuellt das Bild
	Bloom = 0, -- 0 bis 1, wie weit das Fadenkreuz gerade aufgeht
}

local HIP_FOV = 75
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local effects = Instance.new("Folder")
effects.Name = "Effects"
effects.Parent = workspace

local viewModel: Model? = nil
local triggerDown = false
local semiFired = false -- halbautomatisch: ein Druck, ein Schuss
local aiming = false
local nextShot = 0
local kick = 0
local recoil = 0 -- Grad, die die Kamera noch steigen muss
local recovery = 0 -- Grad, die sie danach wieder sinkt
local aimBlend = 0 -- 0 Huefte, 1 im Visier
local walkTime = 0
local sprintKey = false
local sprintBlend = 0 -- 1: Waffe quer vor der Brust
local landing = 0 -- Stoss nach einem Sprung
local airborne = false
local sway = Vector2.zero
local lastLook = Vector3.zAxis
local reloadStart = 0
local lastShot = -10
local hip, ads = CFrame.identity, CFrame.identity
local slideTravel = 0 -- so weit faehrt der Verschluss zurueck
local restOffsets: { [BasePart]: CFrame } = {} -- Lage jedes Teils zur Waffe, fuer Nachlade-Bewegung

local function alive(): boolean
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	return humanoid ~= nil and humanoid.Health > 0
end

local function canAct(): boolean
	return Gun.Stats ~= nil and not Gun.MenuOpen and State:GetAttribute("Phase") == "Playing" and alive()
end

local function playSound(id: string, volume: number, parent: Instance, distance: number, pitch: number?)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.PlaybackSpeed = (pitch or 1) * (0.96 + math.random() * 0.08) -- kein Schuss klingt genau gleich
	sound.RollOffMaxDistance = distance
	sound.Parent = parent
	sound:Play()
	Debris:AddItem(sound, 2)
end

local function tracer(from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	if length < 1 then
		return
	end
	local beam = Instance.new("Part")
	beam.Anchored, beam.CanCollide, beam.CanQuery, beam.CanTouch, beam.CastShadow = true, false, false, false, false
	beam.Material = Enum.Material.Neon
	beam.Color = Color3.fromRGB(255, 235, 150)
	beam.Transparency = 0.3
	beam.Size = Vector3.new(0.08, 0.08, length)
	beam.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
	beam.Parent = effects
	Debris:AddItem(beam, 0.06)
end

-- Staub und ein kurzlebiger Einschlag an der getroffenen Stelle
local function impact(point: Vector3, normal: Vector3?)
	local spot = Instance.new("Part")
	spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.CastShadow = true, false, false, false, false
	spot.Size = Vector3.new(0.18, 0.18, 0.02)
	spot.Color = Color3.fromRGB(25, 24, 22)
	spot.Material = Enum.Material.Slate
	spot.Transparency = if normal then 0.1 else 1
	spot.CFrame = if normal then CFrame.lookAt(point, point + normal) else CFrame.new(point)
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(150, 142, 128))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1.3) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(0.3, 0.7)
	dust.Speed = NumberRange.new(1, 4)
	dust.SpreadAngle = Vector2.new(35, 35)
	dust.EmissionDirection = Enum.NormalId.Front
	dust.Enabled = false
	dust.Parent = spot
	spot.Parent = effects
	dust:Emit(5)
	Debris:AddItem(spot, if normal then 8 else 1)
end

-- Muendungsfeuer. Mit Schalldaempfer bleibt es dunkel.
local function flash(muzzle: Instance, volume: number)
	if volume < 0.5 then
		return
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 110)
	light.Brightness = 4
	light.Range = 12
	light.Parent = muzzle
	Debris:AddItem(light, 0.05)
	if muzzle:IsA("BasePart") then
		local fire = Instance.new("Part")
		fire.Anchored, fire.CanCollide, fire.CanQuery, fire.CanTouch, fire.CastShadow = true, false, false, false, false
		fire.Shape = Enum.PartType.Ball
		fire.Material = Enum.Material.Neon
		fire.Color = Color3.fromRGB(255, 205, 120)
		fire.Transparency = 0.25
		local size = 0.22 + math.random() * 0.16
		fire.Size = Vector3.new(size, size, size)
		fire.CFrame = muzzle.CFrame * CFrame.new(0, 0, -0.12)
		fire.Parent = effects
		Debris:AddItem(fire, 0.035)
	end
end

local function playerFromPart(part: Instance): Player?
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		local found = Players:GetPlayerFromCharacter(model)
		if found then
			return found
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

local function ejectCasing()
	local port = if viewModel then viewModel:FindFirstChild("Port") else nil
	if not port or not port:IsA("BasePart") then
		return
	end
	local casing = Instance.new("Part")
	casing.CanCollide, casing.CanQuery, casing.CanTouch, casing.CastShadow = false, false, false, false
	casing.Size = Vector3.new(0.05, 0.05, 0.13)
	casing.Color = Color3.fromRGB(190, 150, 70)
	casing.Material = Enum.Material.Metal
	casing.CFrame = port.CFrame
	casing.Parent = effects
	casing.AssemblyLinearVelocity = camera.CFrame.RightVector * (5 + math.random() * 3) + Vector3.new(0, 5, 0)
	casing.AssemblyAngularVelocity = Vector3.new(math.random(-20, 20), math.random(-20, 20), 0)
	Debris:AddItem(casing, 0.8)
end

local function reload()
	if canAct() and not Gun.Reloading and Gun.Ammo < Gun.Stats.MagSize then
		Gun.Reloading = true
		reloadStart = os.clock()
		Remotes.Reload:FireServer()
	end
end

local function shoot()
	local stats = Gun.Stats
	local origin, look = camera.CFrame.Position, camera.CFrame.LookVector
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { effects, camera }
	for _, other in Players:GetPlayers() do
		if other.Team == player.Team and other.Character then
			table.insert(ignore, other.Character)
		end
	end
	params.FilterDescendantsInstances = ignore

	local spread = math.rad(stats.Spread * (if aiming then stats.AimSpread else 1))
	local muzzle = if viewModel then (viewModel :: any).Muzzle.Position else origin
	local ends, hits = {}, {}
	for i = 1, stats.Pellets do
		local direction = (CFrame.lookAlong(origin, look)
			* CFrame.Angles(0, 0, math.random() * math.pi * 2)
			* CFrame.Angles(spread * math.sqrt(math.random()), 0, 0)).LookVector
		local result = workspace:Raycast(origin, direction * stats.Range, params)
		local point = if result then result.Position else origin + direction * stats.Range
		ends[i] = point
		tracer(muzzle, point)
		local victim = if result then playerFromPart(result.Instance) else nil
		if victim then
			table.insert(hits, { victim, point })
		elseif result then
			impact(point, result.Normal)
		end
	end
	if viewModel and not Gun.Scoped then
		flash((viewModel :: any).Muzzle, stats.Volume)
	end
	Gun.Ammo -= 1
	kick = 1
	lastShot = os.clock()
	playSound(Config.Sounds.Shot, 0.5 * stats.Volume, camera, 100, stats.Pitch)
	playSound(Config.Sounds.Shot, 0.35 * stats.Volume, camera, 100, stats.Pitch * 0.45) -- tiefer Druck darunter
	Remotes.Shoot:FireServer(origin, look, ends, hits)
	recoil += stats.Recoil * (if aiming then 0.7 else 1)
	Gun.Bloom = math.min(1, Gun.Bloom + 0.35)
	ejectCasing()
end

local function setTrigger(down: boolean)
	triggerDown = down
	if not down then
		semiFired = false
	end
end

local function buildTouchButtons()
	local gui = Ui.screen("TouchButtons", 5)
	local function button(text: string, position: UDim2, size: number, changed: (boolean) -> ())
		local b = Ui.button({
			Text = text, Position = position, Size = UDim2.fromOffset(size, size),
			AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 0.35, TextSize = 18,
		}, gui)
		b.UICorner.CornerRadius = UDim.new(1, 0)
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				changed(true)
			end
		end)
		b.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				changed(false)
			end
		end)
	end
	-- Zwei Feuer-Knoepfe: links schiessen und gleichzeitig rechts umschauen geht damit auch
	-- Groessen in Pixeln, Ui.screen passt sie an das Geraet an
	button(Texts.Fire, UDim2.new(1, -120, 1, -270), 110, setTrigger)
	button(Texts.Fire, UDim2.new(0, 130, 0.42, 0), 90, setTrigger)
	button(Texts.Aim, UDim2.new(1, -250, 1, -210), 80, function(down)
		if down then
			aiming = not aiming
		end
	end)
	button(Texts.Reload, UDim2.new(1, -250, 1, -110), 80, function(down)
		if down then
			reload()
		end
	end)
	State:GetAttributeChangedSignal("Phase"):Connect(function()
		gui.Enabled = State:GetAttribute("Phase") == "Playing"
	end)
	gui.Enabled = State:GetAttribute("Phase") == "Playing"
end

-- Haelt die Waffe vor die Kamera: Laufwackeln, Nachziehen beim Drehen, Zielen, Nachladen
local function poseViewModel(model: Model, dt: number)
	local calm = 1 - aimBlend * 0.88
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local moving = if humanoid then humanoid.MoveDirection.Magnitude else 0
	walkTime += dt * (1.6 + moving * 9)
	local amount = (0.012 + moving * 0.045) * calm
	local bob = CFrame.new(math.cos(walkTime) * amount, -math.abs(math.sin(walkTime)) * amount, 0)

	local turned = camera.CFrame:VectorToObjectSpace(lastLook)
	lastLook = camera.CFrame.LookVector
	local target = Vector2.new(math.clamp(turned.X, -0.12, 0.12), math.clamp(turned.Y, -0.12, 0.12)) * calm
	sway = sway:Lerp(target, math.min(1, dt * 10))

	-- Nachladen: Waffe kippt, Magazin faehrt heraus und wieder hinein
	local progress = if Gun.Reloading then math.clamp((os.clock() - reloadStart) / Gun.Stats.ReloadTime, 0, 1) else 0
	local tilt = math.sin(progress * math.pi)
	local magOut = if progress > 0.15 and progress < 0.75 then math.sin((progress - 0.15) / 0.6 * math.pi) else 0

	-- Verschluss: Repetierwaffen laden zwischen zwei Schuessen von Hand durch, alle anderen von selbst
	local pump = Gun.Weapon == "Shotgun"
	local slideBack = kick
	if pump or Gun.Weapon == "Sniper" then
		local part = math.clamp(((os.clock() - lastShot) / Gun.Stats.Interval - 0.2) / 0.7, 0, 1)
		slideBack = math.sin(part * math.pi)
	end
	slideBack *= slideTravel
	local pose = camera.CFrame
		* hip:Lerp(ads, aimBlend) * bob
		* CFrame.new(-0.12 * sprintBlend, -0.14 * sprintBlend - 0.13 * math.sin(landing * math.pi), 0.15 * sprintBlend)
		* CFrame.Angles(math.rad(-14 * sprintBlend), math.rad(38 * sprintBlend), math.rad(12 * sprintBlend))
		* CFrame.Angles(sway.Y * 0.8, -sway.X * 0.8, -sway.X * 0.6)
		* CFrame.new(0, 0, kick * 0.16)
		* CFrame.Angles(math.rad(kick * 2.5 * calm + tilt * 22), math.rad(tilt * 18), math.rad(tilt * 26))
	-- Alle Teile in einem Rutsch bewegen, das ist viel billiger als einzeln
	local parts, frames = {}, {}
	for part, offset in restOffsets do
		if part.Name == "Mag" then
			offset = CFrame.new(0, -1.1 * magOut, 0) * offset
		elseif part.Name == "LeftHand" then
			offset = CFrame.new(0, -0.9 * magOut, 0.6 * tilt + (if pump then slideBack else 0)) * offset
		elseif part.Name == "Slide" then
			offset = CFrame.new(0, 0, slideBack) * offset
		end
		table.insert(parts, part)
		table.insert(frames, pose * offset)
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Sprinten, langsamer beim Zielen, Stoss beim Landen
local function updateMovement(active: boolean, dt: number)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid then
		sprintBlend = 0
		return
	end
	local direction = humanoid.MoveDirection
	local look = camera.CFrame.LookVector
	-- Nur vorwaerts, und nie beim Schiessen, Zielen oder Nachladen. Auf dem Handy reicht voller Ausschlag.
	local forward = direction.X * look.X + direction.Z * look.Z > 0.35
	local wants = sprintKey or (UserInputService.TouchEnabled and direction.Magnitude > 0.95)
	local sprinting = active and wants and forward and not triggerDown and not aiming and not Gun.Reloading
	humanoid.WalkSpeed = if sprinting then Config.SprintSpeed elseif aiming and active then Config.AimSpeed else Config.WalkSpeed
	sprintBlend += ((if sprinting then 1 else 0) - sprintBlend) * math.min(1, dt * 11)

	local inAir = humanoid.FloorMaterial == Enum.Material.Air
	if airborne and not inAir then
		landing = 1
	end
	airborne = inAir
	landing = math.max(0, landing - dt * 4)
end

local function update(dt: number)
	local active = canAct()
	if not active then
		setTrigger(false)
		aiming = false
	end
	local now = os.clock()
	updateMovement(active, dt)
	if active and triggerDown and sprintBlend < 0.35 and not Gun.Reloading and now >= nextShot and (Gun.Stats.Auto or not semiFired) then
		if Gun.Ammo > 0 then
			nextShot = now + Gun.Stats.Interval
			semiFired = true
			shoot()
		else
			reload()
		end
	end

	aimBlend += ((if aiming and active and not Gun.Reloading then 1 else 0) - aimBlend) * math.min(1, dt * 14)
	Gun.Aiming = aimBlend > 0.5
	Gun.Scoped = Gun.Weapon == "Sniper" and aimBlend > 0.9
	Gun.Bloom = math.max(0, Gun.Bloom - dt * 3)
	local aimFov = if Gun.Stats then Gun.Stats.AimFov else HIP_FOV
	camera.FieldOfView = HIP_FOV + (aimFov - HIP_FOV) * aimBlend + sprintBlend * 6
	UserInputService.MouseDeltaSensitivity = math.min(1, camera.FieldOfView / HIP_FOV)

	-- Rueckstoss: Kamera steigt schnell und sinkt langsam etwas zurueck
	if active then
		local up = recoil * math.min(1, dt * 25)
		recoil -= up
		recovery = math.min(recovery + up * 0.6, 6)
		local down = recovery * math.min(1, dt * 5)
		recovery -= down
		camera.CFrame *= CFrame.Angles(math.rad(up - down), math.rad(up * (math.random() - 0.5) * 0.7), 0)
	else
		recoil, recovery = 0, 0
	end

	kick = math.max(0, kick - dt * 8)
	if viewModel then
		local living = alive()
		if living then
			poseViewModel(viewModel, dt)
		end
		viewModel.Parent = if living and not Gun.Scoped and not Gun.Hidden then camera else nil
	end
end

function Gun.start()
	Remotes.Equip.OnClientEvent:Connect(function(text: string, ammo: number)
		local loadout = Weapons.decode(text)
		Gun.Stats = Weapons.resolve(loadout)
		Gun.Ammo = ammo
		Gun.Reloading = false
		aiming = false
		if viewModel then
			viewModel:Destroy()
		end
		local model = GunModel.build(loadout)
		local red = player.Team ~= nil and player.Team.Name == "Red"
		local team = if red then "Red" else "Blue"
		local look = if player.Character then player.Character:GetAttribute("Look") else nil
		GunModel.addArms(model, Uniform.colors(team, look).Cloth, loadout.Weapon, team, look)
		hip, ads = GunModel.view(loadout)
		slideTravel = (GunRest :: any)[loadout.Weapon].Slide
		lastShot = -10
		Gun.Weapon = loadout.Weapon
		table.clear(restOffsets)
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				part.Anchored = true
				restOffsets[part] = (model.PrimaryPart :: BasePart).CFrame:ToObjectSpace(part.CFrame)
			end
		end
		viewModel = model
	end)
	Remotes.AmmoSync.OnClientEvent:Connect(function(ammo: number)
		Gun.Ammo = ammo
		Gun.Reloading = false
	end)
	Remotes.ShotFx.OnClientEvent:Connect(function(shooter: Player, points: { Vector3 }, volume: number)
		local character = shooter.Character
		local gun = if character then character:FindFirstChild("Gun") else nil
		local muzzle = if gun then gun:FindFirstChild("Muzzle") else nil
		if muzzle and muzzle:IsA("BasePart") then
			for _, point in points do
				tracer(muzzle.Position, point)
				impact(point, nil)
			end
			flash(muzzle, volume)
			-- Mit Schalldaempfer ist der Schuss leiser und nur aus der Naehe zu hoeren
			playSound(Config.Sounds.Shot, 0.7 * volume, muzzle, 300 * volume)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			setTrigger(true)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
			aiming = true
		elseif input.KeyCode == Enum.KeyCode.LeftShift then
			sprintKey = true
		elseif input.KeyCode == Enum.KeyCode.ButtonL3 then
			sprintKey = not sprintKey
		elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonX then
			reload()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.LeftShift then
			sprintKey = false
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			setTrigger(false)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
			aiming = false
		end
	end)
	if UserInputService.TouchEnabled then
		buildTouchButtons()
	end
	RunService:BindToRenderStep("Gun", Enum.RenderPriority.Camera.Value + 1, update)
end

return Gun
