-- Macht aus der Roblox-Figur einen Soldaten: Helm, Weste, Taschen, Knieschoner, Armbinde in Teamfarbe.
local Uniform = {}

local GEAR = Color3.fromRGB(74, 72, 56)
local DARK = Color3.fromRGB(34, 35, 34)
local STRAP = Color3.fromRGB(58, 55, 42)
local LENS = Color3.fromRGB(18, 20, 22)
local TEAM = {
	Red = { Cloth = Color3.fromRGB(112, 94, 70), Band = Color3.fromRGB(168, 44, 36) },
	Blue = { Cloth = Color3.fromRGB(78, 86, 88), Band = Color3.fromRGB(44, 92, 156) },
}

function Uniform.colors(team: string)
	return TEAM[team] or TEAM.Red
end

-- Einheitlicher Koerper fuer alle: gleiche Groesse heisst gleiche Trefferflaeche.
function Uniform.description(team: string): HumanoidDescription
	local cloth = Uniform.colors(team).Cloth
	local d = Instance.new("HumanoidDescription")
	d.HeadColor = Color3.fromRGB(52, 50, 44) -- Sturmhaube
	d.TorsoColor, d.LeftArmColor, d.RightArmColor = cloth, cloth, cloth
	d.LeftLegColor, d.RightLegColor = cloth:Lerp(DARK, 0.2), cloth:Lerp(DARK, 0.2)
	-- Schlankere, menschlichere Proportionen statt der klassischen Klotzfigur
	d.BodyTypeScale, d.ProportionScale = 1, 0
	d.HeadScale = 0.95
	return d
end

function Uniform.dress(character: Model, team: string)
	local colors = Uniform.colors(team)
	local gear = Instance.new("Model")
	gear.Name = "Gear"

	-- Haengt ein Teil an ein Koerperteil. scale ist relativ zu dessen Groesse, extra kommt in Studs dazu.
	local function add(limb: string, scale: Vector3, extra: Vector3, offset: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?)
		local base = character:FindFirstChild(limb)
		if not base or not base:IsA("BasePart") then
			return
		end
		local s = base.Size
		local part = Instance.new("Part")
		part.Name = "Gear"
		part.Size = Vector3.new(s.X * scale.X + extra.X, s.Y * scale.Y + extra.Y, s.Z * scale.Z + extra.Z)
		part.Color = color
		part.Material = material or Enum.Material.Fabric
		part.Shape = shape or Enum.PartType.Block
		-- CanQuery aus: Ausruestung vergroessert die Trefferflaeche nicht
		part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
		part.CFrame = base.CFrame * CFrame.new(s.X * offset.X, s.Y * offset.Y, s.Z * offset.Z)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = base, part
		weld.Parent = part
		part.Parent = gear
	end
	local v = Vector3.new
	local plastic = Enum.Material.SmoothPlastic

	-- Helm mit Rand, Schiene, Brille und Kinnriemen
	add("Head", v(1.25, 1.25, 1.25), v(0, 0, 0), v(0, 0.24, 0.02), GEAR, plastic, Enum.PartType.Ball)
	add("Head", v(1.183, 0.283, 1.217), v(0, 0, 0), v(0, 0.16, 0.02), GEAR, plastic)
	add("Head", v(1.25, 0.1, 0.417), v(0, 0, 0), v(0, 0.2, 0.05), DARK, plastic)
	add("Head", v(0.283, 0.25, 0.133), v(0, 0, 0), v(0, 0.4, -0.62), DARK, plastic)
	add("Head", v(0.9, 0.267, 0.167), v(0, 0, 0), v(0, 0.06, -0.5), LENS, Enum.Material.Glass)
	add("Head", v(0.967, 0.075, 0.15), v(0, 0, 0), v(0, 0.2, -0.48), DARK, plastic)
	add("Head", v(0.2, 0.417, 0.283), v(0, 0, 0), v(-0.52, -0.02, 0.04), DARK, plastic)
	add("Head", v(0.2, 0.417, 0.283), v(0, 0, 0), v(0.52, -0.02, 0.04), DARK, plastic)

	-- Weste (R15: UpperTorso, R6: Torso)
	local torso = if character:FindFirstChild("UpperTorso") then "UpperTorso" else "Torso"
	add(torso, v(0.86, 0.78, 1), v(0, 0, 0.42), v(0, -0.02, 0), GEAR)
	add(torso, v(0.62, 0.5, 0), v(0, 0, 0.2), v(0, 0.05, -0.72), GEAR)
	for i = -1, 1 do
		add(torso, v(0.21, 0.32, 0), v(0, 0, 0.26), v(i * 0.235, -0.24, -0.82), STRAP)
		add(torso, v(0.21, 0.07, 0), v(0.01, 0, 0.29), v(i * 0.235, -0.1, -0.82), DARK)
	end
	add(torso, v(0.2, 0.95, 1), v(0, 0, 0.3), v(-0.3, 0.05, 0), STRAP)
	add(torso, v(0.2, 0.95, 1), v(0, 0, 0.3), v(0.3, 0.05, 0), STRAP)
	add(torso, v(0.6, 0.62, 0), v(0, 0, 0.55), v(0, 0.02, 0.85), STRAP) -- Rucksack
	add(torso, v(0.14, 0.3, 0), v(0, 0, 0.2), v(-0.32, 0.26, -0.75), DARK, plastic) -- Funkgeraet
	add(torso, v(0.02, 0.6, 0), v(0.03, 0, 0.05), v(-0.36, 0.62, -0.7), DARK, plastic)
	add("LowerTorso", v(1.04, 0, 1.06), v(0, 0.24, 0), v(0, 0.1, 0), DARK)

	for _, side in { "Left", "Right" } do
		add(side .. "UpperArm", v(1.1, 0.2, 1.1), v(0, 0, 0), v(0, 0.12, 0), colors.Band) -- Armbinde
		add(side .. "UpperArm", v(1.08, 0.3, 1.08), v(0, 0, 0), v(0, 0.42, 0), GEAR)
		add(side .. "LowerArm", v(1.12, 0.3, 1.12), v(0, 0, 0), v(0, 0.35, 0), DARK)
		add(side .. "Hand", v(1.12, 1.1, 1.12), v(0, 0, 0), v(0, 0, 0), DARK)
		add(side .. "LowerLeg", v(1.08, 0.3, 0.3), v(0, 0, 0), v(0, 0.36, -0.48), DARK, plastic) -- Knieschoner
		add(side .. "LowerLeg", v(1.1, 0.34, 1.1), v(0, 0, 0), v(0, -0.33, 0), DARK)
		add(side .. "Foot", v(1.12, 1.15, 1.08), v(0, 0, 0), v(0, 0, 0), DARK)
	end
	add("RightUpperLeg", v(0.2, 0.5, 0.55), v(0.1, 0, 0), v(0.6, 0, 0), DARK, plastic) -- Holster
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
