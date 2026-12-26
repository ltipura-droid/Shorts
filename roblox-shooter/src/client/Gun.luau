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
local Texts = require(Shared:WaitForChild("Texts"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local Gun = {
	Ammo = 0,
	Stats = nil :: any,
	Reloading = false,
	MenuOpen = false,
	OnShot = nil :: (() -> ())?,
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

local function alive(): boolean
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	return humanoid ~= nil and humanoid.Health > 0
end

local function canAct(): boolean
	return Gun.Stats ~= nil and not Gun.MenuOpen and State:GetAttribute("Phase") == "Playing" and alive()
end

local function playSound(id: string, volume: number, parent: Instance, distance: number)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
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

local function reload()
	if canAct() and not Gun.Reloading and Gun.Ammo < Gun.Stats.MagSize then
		Gun.Reloading = true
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
		end
	end
	if viewModel then
		flash((viewModel :: any).Muzzle, stats.Volume)
	end
	Gun.Ammo -= 1
	kick = 1
	playSound(Config.Sounds.Shot, 0.5 * stats.Volume, camera, 100)
	Remotes.Shoot:FireServer(origin, look, ends, hits)
	if Gun.OnShot then
		Gun.OnShot()
	end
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

local function update(dt: number)
	local active = canAct()
	if not active then
		setTrigger(false)
		aiming = false
	end
	local now = os.clock()
	if active and triggerDown and not Gun.Reloading and now >= nextShot and (Gun.Stats.Auto or not semiFired) then
		if Gun.Ammo > 0 then
			nextShot = now + Gun.Stats.Interval
			semiFired = true
			shoot()
		else
			reload()
		end
	end

	local zoom = if aiming and active then Gun.Stats.AimFov else HIP_FOV
	camera.FieldOfView += (zoom - camera.FieldOfView) * math.min(1, dt * 14)
	UserInputService.MouseDeltaSensitivity = camera.FieldOfView / HIP_FOV

	kick = math.max(0, kick - dt * 8)
	if viewModel then
		if alive() then
			local offset = if aiming then CFrame.new(0, -0.62, -1.6) else CFrame.new(0.75, -0.75, -1.7)
			local dip = if Gun.Reloading then CFrame.Angles(math.rad(-35), 0, math.rad(20)) else CFrame.identity
			viewModel:PivotTo(camera.CFrame * offset * CFrame.new(0, 0, kick * 0.2) * CFrame.Angles(math.rad(kick * 3), 0, 0) * dip)
			viewModel.Parent = camera
		else
			viewModel.Parent = nil
		end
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
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				part.Anchored = true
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
		elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonX then
			reload()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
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
