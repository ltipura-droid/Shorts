-- Der Raum hinter dem Hauptmenue: eine Lagerhalle weit weg von der Map, in der der eigene Soldat steht.
-- Die Kamera steht darin, solange das Menue offen ist oder man gerade keine Figur hat.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local State = ReplicatedStorage:WaitForChild("State")
local Weapons = require(Shared:WaitForChild("Weapons"))
local GunModel = require(Shared:WaitForChild("GunModel"))
local GunMesh = require(Shared:WaitForChild("GunMesh"))
local Uniform = require(Shared:WaitForChild("Uniform"))
local Gun = require(script.Parent:WaitForChild("Gun"))
local Soldier = require(script.Parent:WaitForChild("Soldier"))

local Showroom = {
	Open = false, -- setzt das Menue
	Weapon = false, -- true: Waffe statt Soldat zeigen
	Panel = 0, -- so viel Platz braucht die Tafel rechts (Pixel bei 720 Bildhoehe)
	Look = nil :: string?, -- Uniform zum Anprobieren
	Loadout = table.clone(Weapons.Default) :: any,
	Yaw = 0,
	Active = false,
}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local v, rgb = Vector3.new, Color3.fromRGB
local ORIGIN = CFrame.new(0, 300, 6000)
local TABLE = CFrame.new(-16, 3.6, 0) -- hier schwebt die Waffe
local FOV = 38

-- Eine R15-Figur in Ruhe: Mitte ueber dem Boden, Groesse
local LIMBS: { [string]: { Vector3 } } = {
	Head = { v(0, 4.78, 0), v(1.14, 1.14, 1.14) }, UpperTorso = { v(0, 3.36, 0), v(1.4, 1.68, 0.8) }, LowerTorso = { v(0, 2.31, 0), v(1.4, 0.42, 0.8) },
	UpperArm = { v(1.05, 3.57, 0), v(0.7, 1.26, 0.8) }, LowerArm = { v(1.05, 2.78, 0), v(0.7, 1.1, 0.8) }, Hand = { v(1.05, 2.15, 0), v(0.7, 0.31, 0.8) },
	UpperLeg = { v(0.35, 1.68, 0), v(0.7, 1.26, 0.8) }, LowerLeg = { v(0.35, 0.84, 0), v(0.7, 1.26, 0.8) }, Foot = { v(0.35, 0.16, 0), v(0.7, 0.31, 0.8) },
}

type Doll = { Model: Model, Body: any, Rest: { [BasePart]: CFrame }, Key: string }
local stage: Folder? = nil
local doll: Doll? = nil
local display: Doll? = nil
local eye: Vector3?, target: Vector3? = nil, nil

local function buildStage(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Showroom"
	local function block(name: string, size: Vector3, at: Vector3, color: Color3, material: Enum.Material, turn: CFrame?): Part
		local part = Instance.new("Part")
		part.Name, part.Size, part.Color, part.Material = name, size, color, material
		part.CFrame = ORIGIN * CFrame.new(at) * (turn or CFrame.identity)
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Parent = folder
		return part
	end
	local M = Enum.Material
	local wall, dark, steel = rgb(92, 97, 96), rgb(52, 56, 57), rgb(74, 78, 78)
	block("Floor", v(70, 1, 44), v(-6, -0.5, 4), rgb(112, 112, 108), M.Concrete)
	block("Back", v(70, 16, 1), v(-6, 8, 13), wall, M.CorrodedMetal)
	block("Side", v(1, 16, 44), v(20, 8, 4), wall, M.CorrodedMetal)
	block("Side", v(1, 16, 44), v(-36, 8, 4), wall, M.CorrodedMetal)
	block("Roof", v(70, 1, 44), v(-6, 16, 4), dark, M.Metal)
	for x = -34, 18, 6.5 do -- Traeger an der Wand
		block("Rib", v(0.6, 16, 0.8), v(x, 8, 12.2), dark, M.Metal)
	end
	block("Rail", v(70, 0.5, 0.6), v(-6, 5.2, 12.1), dark, M.Metal)
	block("Stripe", v(9, 0.02, 0.3), v(0, 0.01, -2.6), rgb(190, 150, 52), M.Concrete)
	block("Stripe", v(9, 0.02, 0.3), v(0, 0.01, 3.4), rgb(190, 150, 52), M.Concrete)
	-- Container, Kisten und Faesser im Hintergrund
	block("Container", v(9, 7, 5), v(-8, 3.5, 9), rgb(72, 84, 66), M.CorrodedMetal)
	for x = -12, -4, 0.8 do
		block("ContainerRib", v(0.3, 6.4, 0.2), v(x, 3.5, 6.45), rgb(62, 73, 57), M.CorrodedMetal)
	end
	for _, c in { { 6.2, 1.2, 8, 2.4, 8 }, { 8.9, 1.2, 8.6, 2.4, -6 }, { 7.3, 3.4, 8.3, 2, 14 }, { 11.8, 1.5, 9.4, 3, 3 } } do
		local s, turn = c[4], CFrame.Angles(0, math.rad(c[5]), 0)
		block("Crate", v(s, s, s), v(c[1], c[2], c[3]), rgb(112, 94, 66), M.WoodPlanks, turn)
		for _, y in { -s / 2 + 0.15, s / 2 - 0.15 } do
			block("CrateBand", v(s + 0.08, 0.28, s + 0.08), v(c[1], c[2] + y, c[3]), rgb(74, 62, 44), M.Wood, turn)
		end
	end
	for _, b in { { 3.4, 9.4 }, { 1.7, 10.2 } } do
		local barrel = block("Barrel", v(2.6, 1.7, 1.7), v(b[1], 1.3, b[2]), rgb(96, 62, 48), M.CorrodedMetal, CFrame.Angles(0, 0, math.pi / 2))
		barrel.Shape = Enum.PartType.Cylinder
	end
	-- Wand hinter der Waffe, damit sie sich gut abhebt
	block("Rack", v(17, 8, 0.4), v(-19, 4, 6), steel, M.DiamondPlate)
	block("RackEdge", v(17, 0.2, 0.6), v(-19, 8, 5.9), dark, M.Metal)

	local function lamp(at: Vector3, length: number)
		local tube = block("Lamp", v(length, 0.18, 0.4), at, rgb(255, 238, 208), M.Neon)
		tube.CastShadow = false
		local glow = Instance.new("PointLight") -- hellt die Halle dahinter auf
		glow.Color, glow.Brightness, glow.Range = rgb(255, 230, 196), 2.2, 26
		glow.Parent = tube
	end
	lamp(v(0, 11, 5.5), 7)
	lamp(v(-18, 11, 2), 7)
	local function spot(at: Vector3, to: Vector3, color: Color3, brightness: number, angle: number, shadows: boolean)
		local holder = block("Light", v(0.2, 0.2, 0.2), v(0, 0, 0), dark, M.Metal)
		holder.CFrame = ORIGIN * CFrame.lookAt(at, to)
		holder.Transparency = 1
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Color, light.Brightness, light.Range, light.Angle, light.Shadows = color, brightness, 34, angle, shadows
		light.Parent = holder
	end
	spot(v(5, 9, -9), v(0, 3, 0), rgb(255, 236, 210), 3.2, 50, true) -- Hauptlicht
	spot(v(-7, 5, -9), v(0, 3, 0), rgb(176, 200, 226), 1.6, 60, false) -- weiches Gegenlicht
	spot(v(-3, 9, 7), v(0, 4, 0), rgb(200, 220, 255), 5, 55, false) -- Lichtkante von hinten
	spot(v(-11, 9, -8), v(-16, 3.6, 0), rgb(255, 238, 214), 4, 50, true)
	spot(v(-22, 7, -6), v(-16, 3.6, 0), rgb(176, 200, 226), 2, 60, false)
	folder.Parent = workspace
	return folder
end

local function teamName(): string
	return if player.Team then player.Team.Name else "Red"
end

local function gunOf(loadout: any, parent: Instance): (Model, { [BasePart]: CFrame })
	local gun, rest = GunModel.build(loadout), {}
	gun.Parent = parent
	for _, part in gun:GetChildren() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CastShadow = true
		end
	end
	return gun, rest
end

local function remember(gun: Model, rest: { [BasePart]: CFrame }, base: CFrame)
	local origin = (gun.PrimaryPart :: BasePart).CFrame
	for _, part in gun:GetChildren() do
		if part:IsA("BasePart") then
			rest[part] = base * origin:ToObjectSpace(part.CFrame)
		end
	end
end

local function buildDoll(look: string, key: string): Doll
	local team, meshed = teamName(), Uniform.model(teamName()) ~= nil
	local model = Instance.new("Model")
	model.Name = "Doll"
	local rest: { [BasePart]: CFrame } = {}
	local parts: { [string]: Part } = {}
	local function limb(name: string, shape: { Vector3 }, side: number)
		local part = Instance.new("Part")
		part.Name, part.Size = name, shape[2]
		part.CFrame = CFrame.new(shape[1].X * side, shape[1].Y, shape[1].Z)
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Parent = model
		parts[name] = part
	end
	for name, shape in LIMBS do
		if shape[1].X == 0 then
			limb(name, shape, 1)
		else
			limb("Left" .. name, shape, -1)
			limb("Right" .. name, shape, 1)
		end
	end
	local carry = parts.UpperTorso.CFrame * GunModel.carry(Showroom.Loadout, meshed)
	local gun = gunOf(Showroom.Loadout, model)
	if meshed then
		gun:ScaleTo(GunModel.CloseScale)
	end
	remember(gun, rest, carry)
	if not meshed then -- einfache Figur: Arme zur Waffe beugen
		for side, x in { Left = -1.05, Right = 1.05 } do
			local shoulder = parts.UpperTorso.Position + v(x, 0.5, 0)
			local hold = gun:FindFirstChild(if side == "Left" then "HoldNear" else "HoldRight") :: BasePart
			local hand = rest[hold].Position
			local elbow = shoulder:Lerp(hand, 0.5) + v(x * 0.3, -0.6, 0.15)
			for part, ends in { UpperArm = { shoulder, elbow }, LowerArm = { elbow, hand } } do
				local arm = parts[side .. part]
				arm.Size = v(0.7, (ends[1] - ends[2]).Magnitude, 0.8)
				arm.CFrame = CFrame.lookAt(ends[1]:Lerp(ends[2], 0.5), ends[1]) * CFrame.Angles(-math.pi / 2, 0, 0)
			end
			parts[side .. "Hand"].CFrame = CFrame.new(hand)
		end
	end
	for _, part in parts do
		rest[part] = part.CFrame
	end
	Uniform.dress(model, team, look)
	local gear = model:FindFirstChild("Gear")
	for _, part in if gear then gear:GetChildren() else {} do
		if part:IsA("BasePart") then
			part.Anchored = true
			rest[part] = part.CFrame
		end
	end
	model.Parent = stage
	return { Model = model, Body = Soldier.build(model, team), Rest = rest, Key = key }
end

local function buildDisplay(key: string): Doll
	local gun, rest = gunOf(Showroom.Loadout, stage :: Folder)
	local middle = gun:GetBoundingBox()
	remember(gun, rest, middle:Inverse() * (gun.PrimaryPart :: BasePart).CFrame)
	return { Model = gun, Body = nil, Rest = rest, Key = key }
end

local function place(item: Doll, at: CFrame)
	for part, offset in item.Rest do
		part.CFrame = at * offset
	end
	if item.Body then
		Soldier.update(item.Body)
	end
end

local function leave()
	Showroom.Active, Gun.Hidden = false, false
	camera.CameraType = Enum.CameraType.Custom
	if stage then
		stage:Destroy()
	end
	stage, doll, display, eye, target = nil, nil, nil, nil, nil
end

local function update(dt: number)
	local character = player.Character
	local wanted = Showroom.Open or (State:GetAttribute("Phase") ~= "Playing" and not (character and character.Parent))
	if not wanted then
		if Showroom.Active then
			leave()
		end
		return
	end
	Showroom.Active, Gun.Hidden = true, true
	stage = stage or buildStage()

	local imported = `{GunMesh.kit() ~= nil}{Uniform.model(teamName()) ~= nil}{ReplicatedStorage:FindFirstChild("Uniformen") ~= nil}`
	local worn = player:GetAttribute("Look")
	local look = Showroom.Look or (if type(worn) == "string" then worn else "Standard")
	local gunKey = Weapons.encode(Showroom.Loadout) .. imported
	local dollKey = gunKey .. teamName() .. look
	if not doll or doll.Key ~= dollKey then
		if doll then
			doll.Model:Destroy()
		end
		doll = buildDoll(look, dollKey)
	end
	if not display or display.Key ~= gunKey then
		if display then
			display.Model:Destroy()
		end
		display = buildDisplay(gunKey)
	end
	local sway = math.sin(os.clock() * 0.5)
	place(doll :: Doll, ORIGIN * CFrame.Angles(0, Showroom.Yaw - 0.3 + sway * 0.04, 0))
	place(display :: Doll, ORIGIN * TABLE * CFrame.Angles(0, Showroom.Yaw - math.pi / 2 + 0.25 + sway * 0.2, 0))

	-- Kamera so weit weg, dass Soldat oder Waffe neben die Tafel passt, egal wie breit der Bildschirm ist
	local view = camera.ViewportSize
	local aspect = view.X / math.max(view.Y, 1)
	local covered = math.clamp(Showroom.Panel / (720 * aspect), 0, 0.7)
	local tall = 2 * math.tan(math.rad(FOV / 2))
	local size = if Showroom.Weapon then v(5.2, 2.4, 0) else v(3.4, 6.6, 0)
	local distance = math.max(size.Y / tall, size.X / (tall * aspect * (1 - covered)))
	local shift = -covered / 2 * distance * tall * aspect -- Kamerarechts ist hier -X
	local focus = if Showroom.Weapon then TABLE.Position else v(0, 2.75, 0)
	local wantTarget = focus + v(shift, 0, 0)
	local wantEye = wantTarget + v(0, if Showroom.Weapon then 0.3 else 0.5, -distance)
	local blend = 1 - math.exp(-dt * 7)
	eye = if eye then eye:Lerp(wantEye, blend) else wantEye
	target = if target then target:Lerp(wantTarget, blend) else wantTarget
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV
	camera.CFrame = ORIGIN * CFrame.lookAt(eye :: Vector3, target :: Vector3)
end

function Showroom.start()
	-- Nach der Waffe (Kamera + 1), damit das Menue das letzte Wort hat
	RunService:BindToRenderStep("Showroom", Enum.RenderPriority.Camera.Value + 2, update)
end

return Showroom
