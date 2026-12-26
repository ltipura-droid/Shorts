-- Baut die Waffen aus einfachen Teilen. Vorne ist -Z, der Lauf liegt auf Hoehe 0.08.
local GunModel = {}

local BLACK = Color3.fromRGB(28, 29, 31)
local STEEL = Color3.fromRGB(62, 64, 68)
local OLIVE = Color3.fromRGB(78, 82, 58)
local TAN = Color3.fromRGB(138, 118, 86)
local WOOD = Color3.fromRGB(94, 60, 36)

type Spec = { Barrel: number, Thick: number, Fore: number, ForeZ: number, Color: Color3, Stock: number }
local SPECS: { [string]: Spec } = {
	SMG = { Barrel = 0.7, Thick = 0.13, Fore = 0.6, ForeZ = -0.95, Color = BLACK, Stock = 0.6 },
	Rifle = { Barrel = 1.7, Thick = 0.12, Fore = 1.2, ForeZ = -1.3, Color = TAN, Stock = 0.8 },
	Shotgun = { Barrel = 2, Thick = 0.17, Fore = 0.8, ForeZ = -1.55, Color = WOOD, Stock = 0.95 },
	Sniper = { Barrel = 2.7, Thick = 0.14, Fore = 1.1, ForeZ = -1.25, Color = OLIVE, Stock = 1.05 },
}

-- Hoehe der Visierlinie ueber der Waffenmitte. Beim Zielen liegt sie genau in der Bildmitte.
function GunModel.sightHeight(loadout: any): number
	return if loadout.Sight == "Scope" or loadout.Weapon == "Sniper" then 0.5 else 0.4
end

function GunModel.build(loadout: any): Model
	local spec = SPECS[loadout.Weapon] or SPECS.Rifle
	local model = Instance.new("Model")
	model.Name = "Gun"

	local function part(name: string, size: Vector3, position: Vector3, color: Color3, tilt: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = CFrame.new(position) * CFrame.Angles(math.rad(tilt or 0), 0, 0)
		p.Color = color
		p.Material = if color == WOOD then Enum.Material.Wood elseif color == STEEL then Enum.Material.Metal else Enum.Material.SmoothPlastic
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
		p.CastShadow = false
		p.Parent = model
		return p
	end
	-- Rohr entlang der Waffe
	local function tube(name: string, thick: number, length: number, position: Vector3, color: Color3): Part
		local p = part(name, Vector3.new(length, thick, thick), position, color)
		p.Shape = Enum.PartType.Cylinder
		p.CFrame = CFrame.new(position) * CFrame.Angles(0, math.rad(90), 0)
		return p
	end

	-- Gehaeuse
	local body = part("Body", Vector3.new(0.26, 0.32, 1.3), Vector3.zero, STEEL)
	model.PrimaryPart = body
	part("Lower", Vector3.new(0.24, 0.2, 0.9), Vector3.new(0, -0.2, 0.1), BLACK)
	part("Port", Vector3.new(0.02, 0.12, 0.34), Vector3.new(0.135, 0.06, -0.1), BLACK)
	part("Bolt", Vector3.new(0.12, 0.05, 0.08), Vector3.new(0.18, 0.09, 0.2), STEEL)
	part("Grip", Vector3.new(0.2, 0.55, 0.26), Vector3.new(0, -0.5, 0.42), BLACK, 18)
	part("GuardFront", Vector3.new(0.06, 0.2, 0.05), Vector3.new(0, -0.38, 0.02), STEEL)
	part("Guard", Vector3.new(0.06, 0.04, 0.32), Vector3.new(0, -0.47, 0.17), STEEL)

	-- Schaft
	local stock = spec.Stock
	part("StockTube", Vector3.new(0.14, 0.14, stock), Vector3.new(0, 0, 0.65 + stock / 2), STEEL)
	part("Stock", Vector3.new(0.2, 0.34, stock * 0.75), Vector3.new(0, -0.09, 0.65 + stock * 0.65), spec.Color, -5)
	part("Butt", Vector3.new(0.21, 0.46, 0.08), Vector3.new(0, -0.12, 0.65 + stock * 1.05), BLACK)

	-- Vorderschaft und Lauf
	part("Fore", Vector3.new(0.27, 0.28, spec.Fore), Vector3.new(0, 0.04, spec.ForeZ), spec.Color)
	for i = 0, 3 do
		part("Vent", Vector3.new(0.28, 0.05, spec.Fore * 0.13), Vector3.new(0, 0.07, spec.ForeZ + spec.Fore * (i - 1.5) * 0.22), BLACK)
	end
	local barrel = spec.Barrel * (if loadout.Barrel == "LongBarrel" then 1.35 else 1)
	tube("Barrel", spec.Thick, barrel, Vector3.new(0, 0.08, -0.65 - barrel / 2), STEEL)
	local tip = -0.65 - barrel
	if loadout.Weapon == "Shotgun" then
		tube("Tube", 0.15, spec.Barrel * 0.9, Vector3.new(0, -0.1, -0.65 - spec.Barrel * 0.45), STEEL)
	end
	if loadout.Barrel == "Silencer" then
		tube("Silencer", 0.24, 0.9, Vector3.new(0, 0.08, tip - 0.4), BLACK)
		tip -= 0.85
	else
		tube("Brake", spec.Thick + 0.06, 0.2, Vector3.new(0, 0.08, tip - 0.08), BLACK)
		tip -= 0.18
	end

	-- Magazin. "Mag" bewegt sich beim Nachladen.
	local magLength = if loadout.Magazine == "BigMag" then 0.95 else 0.6
	if loadout.Weapon == "Sniper" or loadout.Weapon == "Shotgun" then
		magLength *= 0.65
	end
	part("Mag", Vector3.new(0.17, magLength, 0.36), Vector3.new(0, -0.24 - magLength / 2, -0.28),
		if loadout.Magazine == "QuickMag" then TAN else BLACK, -8)

	-- Schiene und Visier
	part("RailTop", Vector3.new(0.13, 0.05, 1.2), Vector3.new(0, 0.185, 0), BLACK)
	local sight = GunModel.sightHeight(loadout)
	if loadout.Weapon == "Sniper" or loadout.Sight == "Scope" then
		local length = if loadout.Weapon == "Sniper" then 1.1 else 0.5
		part("Mount", Vector3.new(0.12, 0.2, length * 0.5), Vector3.new(0, 0.29, 0), BLACK)
		if loadout.Weapon == "Sniper" then
			tube("Scope", 0.2, length, Vector3.new(0, sight, 0), BLACK)
			tube("ScopeFront", 0.28, 0.3, Vector3.new(0, sight, -length / 2 - 0.1), BLACK)
			tube("ScopeBack", 0.25, 0.22, Vector3.new(0, sight, length / 2 + 0.05), BLACK)
		else -- offener Rahmen, durch den man hindurchsieht
			part("FrameL", Vector3.new(0.03, 0.26, 0.3), Vector3.new(-0.14, sight, 0), BLACK)
			part("FrameR", Vector3.new(0.03, 0.26, 0.3), Vector3.new(0.14, sight, 0), BLACK)
			part("FrameT", Vector3.new(0.31, 0.03, 0.3), Vector3.new(0, sight + 0.14, 0), BLACK)
			local dot = part("Dot", Vector3.new(0.012, 0.012, 0.01), Vector3.new(0, sight, -0.1), Color3.fromRGB(255, 50, 40))
			dot.Material = Enum.Material.Neon
		end
	else -- Kimme und Korn
		part("RearL", Vector3.new(0.025, 0.16, 0.05), Vector3.new(-0.055, 0.3, 0.45), BLACK)
		part("RearR", Vector3.new(0.025, 0.16, 0.05), Vector3.new(0.055, 0.3, 0.45), BLACK)
		part("FrontPost", Vector3.new(0.025, sight - 0.15, 0.05), Vector3.new(0, 0.15 + (sight - 0.15) / 2, spec.ForeZ - spec.Fore / 2 + 0.08), BLACK)
	end

	-- Unsichtbare Punkte: Muendung und Griffstellen der Haende
	for name, position in {
		Muzzle = Vector3.new(0, 0.08, tip),
		HoldRight = Vector3.new(0, -0.5, 0.45),
		HoldLeft = Vector3.new(0, -0.14, spec.ForeZ + 0.1),
	} do
		part(name, Vector3.new(0.1, 0.1, 0.1), position, BLACK).Transparency = 1
	end
	return model
end

-- Unterarme und Handschuhe fuer die eigene Ansicht.
function GunModel.addArms(model: Model, sleeve: Color3)
	local function arm(name: string, hand: Vector3, elbow: Vector3)
		local glove = Instance.new("Part")
		glove.Name = name .. "Glove"
		glove.Size = Vector3.new(0.3, 0.3, 0.42)
		glove.Color = BLACK
		glove.Material = Enum.Material.Fabric
		glove.CFrame = CFrame.lookAt(hand, elbow)
		local fore = Instance.new("Part")
		fore.Name = name .. "Arm"
		fore.Shape = Enum.PartType.Cylinder
		fore.Size = Vector3.new((elbow - hand).Magnitude, 0.38, 0.38)
		fore.Color = sleeve
		fore.Material = Enum.Material.Fabric
		fore.CFrame = CFrame.lookAt(hand:Lerp(elbow, 0.56), elbow) * CFrame.Angles(0, math.rad(90), 0)
		for _, p in { glove, fore } do
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			p.Parent = model
		end
	end
	arm("Right", (model :: any).HoldRight.Position, Vector3.new(0.5, -1.3, 2.1))
	arm("Left", (model :: any).HoldLeft.Position + Vector3.new(-0.05, -0.08, 0), Vector3.new(-1.2, -1.5, 1))
end

return GunModel
