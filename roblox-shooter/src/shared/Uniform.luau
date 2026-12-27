-- Macht aus der Roblox-Figur einen Menschen in Uniform. Die eckigen Koerperteile bleiben unsichtbar als
-- Trefferflaeche erhalten, sichtbar sind runde Formen, die daran haengen.
local Catalog = require(script.Parent.Catalog)

local Uniform = {}

local rgb = Color3.fromRGB
local GEAR, STRAP, DARK = rgb(116, 112, 88), rgb(92, 88, 68), rgb(56, 56, 54)
local GLOVE, BOOT, SOLE = rgb(84, 78, 66), rgb(98, 80, 60), rgb(46, 43, 40)
local SKIN, STUBBLE, LIPS = rgb(222, 176, 142), rgb(204, 162, 132), rgb(172, 112, 96)
local LENS = rgb(52, 58, 62)
local GRIME = rgb(74, 62, 46)
local TEAM = {
	Red = { Cloth = rgb(168, 146, 112), Band = rgb(200, 48, 38) },
	Blue = { Cloth = rgb(136, 150, 160), Band = rgb(40, 108, 196) },
}

function Uniform.colors(team: string, look: any?)
	local own = TEAM[team] or TEAM.Red
	local bought = if type(look) == "string" then Catalog.Looks[look] else nil
	return { Cloth = if bought and bought.Cloth then rgb(table.unpack(bought.Cloth)) else own.Cloth, Band = own.Band }
end

-- Einheitlicher Koerper fuer alle: gleiche Groesse heisst gleiche Trefferflaeche.
function Uniform.description(team: string, look: any?): HumanoidDescription
	local cloth = Uniform.colors(team, look).Cloth
	local d = Instance.new("HumanoidDescription")
	d.HeadColor = SKIN
	d.TorsoColor, d.LeftArmColor, d.RightArmColor = cloth, cloth, cloth
	d.LeftLegColor, d.RightLegColor = cloth, cloth
	-- Schmal und hoch: menschliche Proportionen statt der breiten Klotzfigur
	d.WidthScale, d.DepthScale, d.HeightScale, d.HeadScale = 0.7, 0.8, 1.05, 0.95
	d.BodyTypeScale, d.ProportionScale = 0, 0
	return d
end

local function rand(n: number): number
	local x = math.sin(n * 12.9898) * 43758.5453
	return x - math.floor(x)
end

-- Importiertes Menschenmodell (modelle/SoldatRot.glb, SoldatBlau.glb). Ohne Import: nil.
function Uniform.model(team: string): Instance?
	return game:GetService("ReplicatedStorage"):FindFirstChild(if team == "Blue" then "SoldatBlau" else "SoldatRot", true)
end

-- Zieht einem importierten Teil ein anderes Muster an: die Oberflaeche kommt von einem Wuerfel mit diesem Namen.
-- (Texturen lassen sich im laufenden Spiel nicht austauschen, ganze SurfaceAppearances schon.)
function Uniform.wear(part: BasePart, sample: Instance?)
	if not sample or not sample:IsA("BasePart") then
		return
	end
	for _, surface in sample:GetChildren() do
		if surface:IsA("SurfaceAppearance") then
			local old = part:FindFirstChildOfClass("SurfaceAppearance")
			if old then
				old:Destroy()
			end
			surface:Clone().Parent = part
		end
	end
	if part:IsA("MeshPart") and sample:IsA("MeshPart") and sample.TextureID ~= "" then
		part.TextureID = sample.TextureID
	end
end

-- Muster aus modelle/Uniformen.glb. Ohne Import: nil, dann bleibt die normale Uniform.
function Uniform.sample(name: string): BasePart?
	local source = game:GetService("ReplicatedStorage"):FindFirstChild("Uniformen", true)
	for _, item in if source then source:GetDescendants() else {} do
		if item.Name == name and item:IsA("BasePart") then
			return item
		end
	end
	return nil
end

function Uniform.dress(character: Model, team: string, look: any?)
	local torso = character:FindFirstChild("UpperTorso")
	if not torso or not torso:IsA("BasePart") then
		return -- alte R6-Figur: bleibt, wie sie ist
	end
	local colors = Uniform.colors(team, look)
	local cloth = colors.Cloth
	local worn = cloth:Lerp(rgb(196, 190, 174), 0.4)
	local gear = Instance.new("Model")
	gear.Name = "Gear"
	local v = Vector3.new
	local fabric, plastic, skin = Enum.Material.Fabric, Enum.Material.SmoothPlastic, Enum.Material.SmoothPlastic
	local seed = 0

	for _, part in character:GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = 1
			for _, decal in part:GetChildren() do -- aufgemaltes Gesicht
				if decal:IsA("Decal") then
					decal.Transparency = 1
				end
			end
		end
	end

	character:SetAttribute("Look", look)
	character:SetAttribute("Dressed", true)
	if Uniform.model(team) then
		return -- jeder Client zeigt dafuer das Modell (Client/Soldier)
	end

	local limb: BasePart = torso
	local function use(name: string): boolean
		local found = character:FindFirstChild(name)
		if found and found:IsA("BasePart") then
			limb = found
			return true
		end
		return false
	end
	-- Haengt ein Teil an das gewaehlte Koerperteil. Lage in Studs ab dessen Mitte, vorne ist -Z.
	local function add(size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType)
		local part = Instance.new("Part")
		part.Name = "Gear"
		part.Size = size
		part.Color = color
		part.Material = material
		part.Shape = shape
		-- CanQuery aus: Ausruestung vergroessert die Trefferflaeche nicht
		part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
		part.CastShadow = math.min(size.X, size.Y, size.Z) > 0.3
		part.CFrame = limb.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = limb, part
		weld.Parent = part
		part.Parent = gear
	end
	local function ball(at: Vector3, thick: number, color: Color3, material: Enum.Material?)
		add(v(thick, thick, thick), CFrame.new(at), color, material or fabric, Enum.PartType.Ball)
	end
	local function rod(from: Vector3, to: Vector3, thick: number, color: Color3, material: Enum.Material?)
		local frame = CFrame.lookAt(from:Lerp(to, 0.5), to) * CFrame.Angles(0, math.pi / 2, 0)
		add(v((to - from).Magnitude, thick, thick), frame, color, material or fabric, Enum.PartType.Cylinder)
	end
	local function box(size: Vector3, at: Vector3, color: Color3, material: Enum.Material?)
		add(size, CFrame.new(at), color, material or fabric, Enum.PartType.Block)
	end
	-- Stehende Scheibe, fuer Guertel, Binden und Raender
	local function ring(at: Vector3, height: number, thick: number, color: Color3, material: Enum.Material?)
		rod(at - v(0, height / 2, 0.0001), at + v(0, height / 2, 0), thick, color, material)
	end
	-- Stoffbezogenes Glied: leicht gegeneinander verkippte Rohre, nach unten duenner, mit runden Enden.
	-- Die kleinen Absaetze wirken wie Falten.
	local function sleeve(x: number, top: number, bottom: number, d0: number, d1: number, count: number)
		local last = v(x, top, 0)
		ball(last, d0, cloth)
		for i = 1, count do
			seed += 1
			local t = i / count
			local bend = if i == count then 0 else 0.025
			local point = v(x + bend * (rand(seed) - 0.5), top + (bottom - top) * t, 0.0001 + bend * (rand(seed * 5) - 0.5))
			local thick = d0 + (d1 - d0) * (t - 0.5 / count) + 0.012 * (i % 2)
			rod(last, point, thick, cloth:Lerp(if i % 2 == 0 then worn else GRIME, 0.1 + 0.1 * rand(seed * 3)))
			ball(point, d0 + (d1 - d0) * t, cloth)
			last = point
		end
	end
	local function stain(x: number, y: number, radius: number, color: Color3)
		seed += 1
		local angle, size = rand(seed) * 6.28, 0.16 + 0.1 * rand(seed * 3)
		local out = radius - size / 2 + 0.012
		ball(v(x + math.cos(angle) * out, y, math.sin(angle) * out), size, cloth:Lerp(color, 0.55))
	end

	-- Oberkoerper
	for i = -1, 1, 2 do
		ball(v(i * 0.62, 0.52, 0), 0.6, cloth) -- Schultern
		rod(v(i * 0.12, 0.8, 0.03), v(i * 0.62, 0.62, 0), 0.4, cloth)
		ball(v(i * 0.27, -0.62, 0), 0.74, cloth)
	end
	rod(v(0, 0.6, 0.02), v(0, 1.12, -0.01), 0.42, SKIN, skin) -- Hals
	rod(v(0, 0.74, 0.06), v(0, 0.9, 0.01), 0.56, STRAP) -- Halstuch in zwei Lagen
	rod(v(0, 0.86, -0.02), v(0, 0.99, 0.02), 0.5, STRAP:Lerp(worn, 0.35))
	for i = -1, 1 do -- Weste, aus drei Zylindern gerundet
		ring(v(i * 0.27, 0.02, 0), 1.16, 0.88, GEAR)
	end
	box(v(0.78, 0.88, 0.1), v(0, 0.12, -0.45), GEAR)
	box(v(0.66, 0.98, 0.1), v(0, 0.12, -0.45), GEAR)
	for i = 0, 2 do -- Schlaufenbaender
		box(v(0.7, 0.045, 0.02), v(0, 0.44 - i * 0.13, -0.505), STRAP)
	end
	box(v(0.3, 0.12, 0.02), v(0.16, 0.51, -0.51), colors.Band) -- Teamabzeichen
	for i = -1, 1 do -- Magazintaschen
		box(v(0.23, 0.42, 0.18), v(i * 0.26, -0.3, -0.54), STRAP)
		box(v(0.245, 0.13, 0.2), v(i * 0.26, -0.13, -0.545), GEAR)
		box(v(0.05, 0.1, 0.02), v(i * 0.26, -0.18, -0.65), DARK, plastic)
	end
	for _, x in { -0.32, 0.32 } do -- Schultergurte
		rod(v(x, 0.5, -0.42), v(x * 1.05, 0.84, -0.12), 0.17, STRAP)
		rod(v(x * 1.05, 0.84, -0.12), v(x * 1.05, 0.84, 0.16), 0.17, STRAP)
		rod(v(x * 1.05, 0.84, 0.16), v(x, 0.5, 0.46), 0.17, STRAP)
	end
	box(v(0.15, 0.34, 0.13), v(-0.42, 0.3, -0.47), DARK, plastic) -- Funkgeraet
	rod(v(-0.46, 0.45, -0.46), v(-0.5, 1, -0.44), 0.025, DARK, plastic)
	for i = -1, 1 do -- Rucksack
		ring(v(i * 0.18, 0.08, 0.6), 0.92, 0.46, STRAP)
		ball(v(i * 0.18, 0.54, 0.6), 0.46, STRAP)
	end
	box(v(0.44, 0.36, 0.16), v(0, -0.08, 0.86), GEAR)
	rod(v(-0.46, -0.5, 0.62), v(0.46, -0.5, 0.62), 0.32, worn) -- Schlafmatte

	if use("LowerTorso") then
		for i = -1, 1, 2 do
			ball(v(i * 0.26, -0.02, 0), 0.76, cloth)
			ring(v(i * 0.26, 0.12, 0), 0.15, 0.82, DARK)
		end
		box(v(0.52, 0.15, 0.82), v(0, 0.12, 0), DARK)
		box(v(0.16, 0.13, 0.03), v(0, 0.12, -0.42), rgb(150, 146, 134), Enum.Material.Metal)
	end

	-- Kopf: Gesicht frei, Helm darueber
	if use("Head") then
		ball(v(0, 0, 0.02), 0.72, SKIN, skin)
		rod(v(0, -0.02, -0.02), v(0, -0.24, -0.04), 0.56, SKIN, skin) -- Wangen
		ball(v(0, -0.23, -0.06), 0.61, STUBBLE, skin)
		rod(v(-0.08, -0.36, -0.2), v(0.08, -0.36, -0.2), 0.24, STUBBLE, skin) -- Kinn
		ball(v(-0.08, -0.36, -0.2), 0.24, STUBBLE, skin)
		ball(v(0.08, -0.36, -0.2), 0.24, STUBBLE, skin)
		rod(v(0, 0.02, -0.33), v(0, -0.12, -0.39), 0.07, SKIN, skin) -- Nase
		ball(v(0, -0.125, -0.38), 0.095, SKIN, skin)
		rod(v(-0.075, -0.23, -0.354), v(0.075, -0.23, -0.354), 0.034, LIPS, skin)
		-- Schiessbrille, um das Gesicht gebogen
		for i = -1, 1, 2 do
			local lens = CFrame.new(i * 0.135, 0.01, -0.35) * CFrame.Angles(0, -i * 0.38, 0)
			add(v(0.25, 0.125, 0.03), lens, LENS, Enum.Material.Glass, Enum.PartType.Block)
			add(v(0.27, 0.025, 0.04), lens * CFrame.new(0, 0.07, 0), DARK, plastic, Enum.PartType.Block)
			rod(v(i * 0.25, 0.05, -0.3), v(i * 0.37, 0.03, 0), 0.03, DARK, plastic)
			rod(v(i * 0.31, -0.07, 0.06), v(i * 0.42, -0.07, 0.06), 0.27, DARK, plastic) -- Gehoerschutz
			rod(v(i * 0.35, -0.08, -0.03), v(i * 0.15, -0.45, -0.17), 0.035, DARK) -- Kinnriemen
			box(v(0.05, 0.09, 0.36), v(i * 0.435, 0.24, 0.05), DARK, plastic) -- Helmschiene
		end
		rod(v(-0.15, -0.45, -0.17), v(0.15, -0.45, -0.17), 0.04, DARK)
		ball(v(0, 0.27, 0.05), 0.89, GEAR, plastic)
		ring(v(0, 0.17, 0.055), 0.12, 0.895, GEAR, plastic)
		ring(v(0, 0.03, 0.14), 0.3, 0.8, GEAR, plastic)
		rod(v(0, 0.13, 0.03), v(0, 0.16, 0.03), 0.93, STRAP, plastic) -- Helmrand
		box(v(0.17, 0.2, 0.1), v(0, 0.42, -0.35), DARK, plastic) -- Halterung fuer Nachtsicht
		box(v(0.3, 0.13, 0.03), v(0, 0.36, 0.49), colors.Band) -- Teamzeichen hinten
	end

	for _, side in { "Left", "Right" } do
		local s = if side == "Left" then -1 else 1
		local inward = -s * 0.15 -- Arme liegen am Koerper an
		if use(side .. "UpperArm") then
			local y = limb.Size.Y / 2
			sleeve(inward, y * 0.8, -y, 0.52, 0.42, 3)
			ring(v(inward, y * 0.15, 0), 0.22, 0.57, colors.Band)
			stain(inward, -y * 0.5, 0.23, GRIME)
		end
		if use(side .. "LowerArm") then
			local y = limb.Size.Y / 2
			sleeve(inward, y, -y * 0.55, 0.42, 0.34, 3)
			ball(v(inward, y * 0.95, 0.08), 0.42, STRAP) -- Ellbogenschoner
			ring(v(inward, -y * 0.62, 0), 0.08, 0.38, worn)
			ring(v(inward, -y * 0.9, 0), 0.26, 0.29, GLOVE)
			stain(inward, y * 0.2, 0.21, GRIME)
			stain(inward, -y * 0.2, 0.2, worn)
		end
		if use(side .. "Hand") then
			ball(v(inward, 0.02, 0), 0.32, GLOVE)
			for i = 0, 3 do -- gekruemmte Finger
				local z = -0.13 + i * 0.085
				rod(v(inward + s * 0.06, -0.06, z), v(inward + s * 0.03, -0.21, z), 0.095, GLOVE)
				rod(v(inward + s * 0.03, -0.21, z), v(inward - s * 0.1, -0.2, z), 0.09, GLOVE)
			end
			rod(v(inward - s * 0.04, 0, -0.12), v(inward - s * 0.1, -0.13, -0.2), 0.1, GLOVE)
		end
		if use(side .. "UpperLeg") then
			local y = limb.Size.Y / 2
			sleeve(0, y, -y, 0.66, 0.5, 3)
			box(v(0.12, 0.4, 0.36), v(s * 0.27, -0.02, 0), worn) -- Beintasche
			box(v(0.13, 0.1, 0.38), v(s * 0.275, 0.17, 0), cloth)
			stain(0, y * 0.1, 0.29, GRIME)
			stain(0, -y * 0.5, 0.27, worn)
		end
		if use(side .. "LowerLeg") then
			local y = limb.Size.Y / 2
			sleeve(0, y, -y * 0.35, 0.5, 0.44, 3)
			ball(v(0, y * 0.9, -0.12), 0.42, STRAP, plastic) -- Knieschoner
			ring(v(0, y * 0.75, 0), 0.07, 0.52, STRAP)
			rod(v(0, -y * 0.4, 0.0001), v(0, -y, 0), 0.38, BOOT)
			ring(v(0, -y * 0.45, 0), 0.07, 0.41, DARK)
			for i = 0, 2 do -- Schnuerung
				box(v(0.16, 0.025, 0.03), v(0, -y * (0.6 + i * 0.14), -0.19), SOLE)
			end
			stain(0, y * 0.2, 0.24, GRIME)
		end
		if use(side .. "Foot") then
			ball(v(0, 0.02, 0.1), 0.38, BOOT)
			rod(v(0, 0, 0.1), v(0, -0.02, -0.36), 0.33, BOOT)
			ball(v(0, -0.02, -0.36), 0.33, BOOT)
			box(v(0.33, 0.07, 0.72), v(0, -limb.Size.Y / 2 + 0.035, -0.13), SOLE, Enum.Material.Rubber)
		end
	end
	gear.Parent = character
end

-- Beim Tod: Gelenke werden zu Kugelgelenken, die Figur sackt zusammen statt zu zerfallen.
function Uniform.ragdoll(character: Model)
	for _, joint in character:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Part0 and joint.Part1 and joint.Part0.Name ~= "HumanoidRootPart" then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.CFrame, b.CFrame = joint.C0, joint.C1
			a.Parent, b.Parent = joint.Part0, joint.Part1
			local socket = Instance.new("BallSocketConstraint")
			socket.Attachment0, socket.Attachment1 = a, b
			socket.LimitsEnabled = true
			socket.UpperAngle = 45
			socket.TwistLimitsEnabled = true
			socket.TwistLowerAngle, socket.TwistUpperAngle = -30, 30
			socket.Parent = joint.Part0
			joint.Part1.CanCollide = true
			joint.Enabled = false
		elseif joint:IsA("IKControl") then
			joint.Enabled = false
		end
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.CanCollide = false
	end
end

return Uniform
