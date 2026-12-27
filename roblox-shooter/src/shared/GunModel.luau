-- Baut die Waffen: aus der importierten Datei (GunMesh) oder ersatzweise aus vielen kleinen Teilen. Vorne ist -Z, der Lauf liegt auf Hoehe 0.08.
local GunMesh = require(script.Parent.GunMesh)
local GunRest = require(script.Parent.GunRest) :: any

local GunModel = {}

local BLACK = Color3.fromRGB(26, 27, 29)
local POLY = Color3.fromRGB(38, 39, 41)
local STEEL = Color3.fromRGB(56, 58, 62)
local BARE = Color3.fromRGB(118, 118, 116) -- blank gescheuerte Kanten
local OLIVE = Color3.fromRGB(74, 77, 54)
local TAN = Color3.fromRGB(128, 108, 78)
local SILVER = Color3.fromRGB(176, 177, 180)
local WOOD = Color3.fromRGB(82, 50, 30)

type Spec = { Barrel: number, Thick: number, Fore: number, Color: Color3, Stock: number }
local SPECS: { [string]: Spec } = {
	M4 = { Barrel = 1.6, Thick = 0.1, Fore = 1.1, Color = POLY, Stock = 0.8 },
	AK = { Barrel = 1.7, Thick = 0.1, Fore = 1, Color = WOOD, Stock = 0.9 },
	Shotgun = { Barrel = 2, Thick = 0.15, Fore = 0.8, Color = POLY, Stock = 0.95 },
	Deagle = { Barrel = 0.12, Thick = 0.14, Fore = 0.1, Color = SILVER, Stock = 0 },
	Sniper = { Barrel = 2.7, Thick = 0.13, Fore = 1.1, Color = OLIVE, Stock = 1.05 },
}

local v = Vector3.new
local function rad(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

GunModel.CloseScale = 0.8 -- Groesse der Waffe am Menschenmodell

-- Lage der Waffe vor der Brust, von aussen gesehen. close: am Menschenmodell, mit Schaft an der Schulter
function GunModel.carry(loadout: any, close: boolean): CFrame
	local frame = if close then CFrame.new(0.3, 0.42, -0.95) * rad(2, 4, 0) else CFrame.new(0.25, 0.15, -1.3) * rad(0, 5, 0)
	if loadout.Weapon == "Deagle" then -- Pistole mit gestreckten Armen vor dem Gesicht
		frame = CFrame.new(-0.2, 0.42, -0.75) * frame
	end
	if GunMesh.kit() then -- der Griff bleibt, wo ihn die Hand erwartet
		local shift = v(0, -0.45, 0.45) - GunRest[loadout.Weapon].Grip
		frame *= CFrame.new(shift * (if close then GunModel.CloseScale else 1))
	end
	return frame
end

-- Lage der Waffe vor der Kamera: aus der Huefte und beim Zielen
function GunModel.view(loadout: any): (CFrame, CFrame)
	local height = GunModel.sightHeight(loadout)
	local pistol = loadout.Weapon == "Deagle"
	if GunMesh.kit() then
		return if pistol then CFrame.new(0.38, -0.42, -1.75) * rad(0, 3, 0) else CFrame.new(0.5, -0.5, -1.35) * rad(0, 2.5, 0),
			CFrame.new(0, -height, if pistol then -1.55 elseif loadout.Weapon == "Sniper" then -1.3 else -0.95) -- Schaft neben dem Auge
	end
	return CFrame.new(0.6, -0.72, -1.6) * rad(0, 2.5, 0), CFrame.new(0, -height, -1.3)
end

-- Hoehe der Visierlinie ueber der Waffenmitte. Beim Zielen liegt sie genau in der Bildmitte.
function GunModel.sightHeight(loadout: any): number
	if GunMesh.kit() then
		return GunMesh.sightHeight(loadout)
	end
	return if loadout.Weapon == "Sniper" then 0.47 elseif loadout.Sight == "Scope" then 0.54 else 0.46
end

local function make(model: Model, name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = frame
	p.Color = color
	p.Shape = shape or Enum.PartType.Block
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.CastShadow = false
	p.Parent = model
	return p
end

function GunModel.build(loadout: any): Model
	local kit = GunMesh.kit()
	if kit then
		return GunMesh.build(kit, loadout)
	end
	local weapon = loadout.Weapon
	local spec = SPECS[weapon] or SPECS.AK
	local pistol = weapon == "Deagle"
	local metal = Enum.Material.Metal
	local skin = if spec.Color == WOOD then Enum.Material.Wood else Enum.Material.SmoothPlastic
	local model = Instance.new("Model")
	model.Name = "Gun"

	local function part(name: string, size: Vector3, position: Vector3, color: Color3, material: Enum.Material?, turn: CFrame?): Part
		return make(model, name, size, CFrame.new(position) * (turn or CFrame.identity), color, material)
	end
	local function tube(name: string, thick: number, length: number, position: Vector3, color: Color3, material: Enum.Material?): Part
		return make(model, name, v(length, thick, thick), CFrame.new(position) * rad(0, 90, 0), color, material, Enum.PartType.Cylinder)
	end
	-- Kasten mit gebrochenen Kanten: zwei Kaesten, einer schmaler, einer flacher
	local function beveled(name: string, w: number, h: number, length: number, position: Vector3, color: Color3, material: Enum.Material?)
		local c = 0.035
		part(name, v(w, h - c * 2, length), position, color, material)
		part(name .. "Edge", v(w - c * 2, h, length - 0.01), position, color, material)
		part(name .. "Edge", v(w - c * 0.9, h - c * 0.9, length - 0.005), position, color, material)
	end

	-- Gehaeuse
	local body = part("Body", v(0.05, 0.05, 1), v(0, 0, 0), BLACK)
	model.PrimaryPart = body
	beveled("Upper", 0.25, 0.25, 1.3, v(0, 0.05, 0), if pistol then SILVER else STEEL, metal)
	beveled("Lower", 0.21, 0.22, 0.85, v(0, -0.16, 0.12), if pistol then SILVER else BLACK)
	part("Seam", v(0.255, 0.012, 1.25), v(0, -0.065, 0), BLACK)
	part("Port", v(0.012, 0.1, 0.3), v(0.127, 0.06, -0.12), BLACK)
	part("PortBolt", v(0.014, 0.075, 0.2), v(0.128, 0.06, -0.08), BARE, metal)
	part("Deflector", v(0.05, 0.08, 0.06), v(0.14, 0.05, 0.08), STEEL, metal, rad(0, 35, 0))
	part("ChargeHandle", v(0.22, 0.035, 0.06), v(0, 0.13, 0.67), BLACK)
	for _, side in { -1, 1 } do
		for _, z in { -0.18, 0.2, 0.46 } do -- Bolzen
			make(model, "Pin", v(0.235, 0.045, 0.045), CFrame.new(0, -0.15, z), BARE, metal, Enum.PartType.Cylinder)
		end
		part("Selector", v(0.02, 0.03, 0.1), v(side * 0.115, -0.13, 0.38), BARE, metal, rad(25, 0, 0))
		part("ReceiverRib", v(0.012, 0.03, 0.7), v(side * 0.125, 0, 0.2), BLACK)
		part("Wear", v(0.008, 0.012, 0.5), v(side * 0.108, 0.168, -0.25), BARE, metal)
	end
	-- Griff mit Rillen, Abzug, Buegel
	part("Grip", v(0.17, 0.52, 0.23), v(0, -0.47, 0.45), BLACK, nil, rad(20, 0, 0))
	for i = 0, 4 do
		part("GripRib", v(0.178, 0.022, 0.215), v(0, -0.32 - i * 0.075, 0.395 + i * 0.027), POLY, nil, rad(20, 0, 0))
	end
	part("Trigger", v(0.03, 0.14, 0.035), v(0, -0.33, 0.22), BARE, metal, rad(-15, 0, 0))
	part("GuardBottom", v(0.05, 0.025, 0.3), v(0, -0.42, 0.18), BLACK)
	part("GuardFront", v(0.05, 0.16, 0.025), v(0, -0.345, 0.03), BLACK, nil, rad(-12, 0, 0))

	-- Schaft
	local stock = spec.Stock
	if pistol then
		stock = 0
	elseif weapon == "Shotgun" then
		part("Stock", v(0.19, 0.26, stock), v(0, -0.12, 0.62 + stock / 2), POLY, skin, rad(8, 0, 0))
		part("StockTop", v(0.13, 0.31, stock * 0.98), v(0, -0.12, 0.62 + stock / 2), POLY, skin, rad(8, 0, 0))
	else
		tube("StockTube", 0.13, stock, v(0, 0.02, 0.65 + stock / 2), BLACK, metal)
		part("StockTop", v(0.17, 0.15, stock * 0.62), v(0, 0.04, 0.65 + stock * 0.68), spec.Color)
		part("StockLow", v(0.11, 0.09, stock * 0.6), v(0, -0.24, 0.65 + stock * 0.72), spec.Color, nil, rad(18, 0, 0))
		part("StockEnd", v(0.14, 0.42, 0.12), v(0, -0.12, 0.6 + stock), spec.Color)
		if weapon == "Sniper" then
			part("Cheek", v(0.16, 0.1, 0.5), v(0, 0.16, 0.65 + stock * 0.6), OLIVE)
		end
	end
	if not pistol then
		part("Butt", v(0.15, 0.46, 0.06), v(0, if weapon == "Shotgun" then -0.2 else -0.12, 0.69 + stock), BLACK, Enum.Material.Rubber)
	end

	-- Vorderschaft
	local foreZ = -0.65 - spec.Fore / 2
	if weapon == "Shotgun" then
		tube("Tube", 0.13, spec.Barrel * 0.88, v(0, -0.08, -0.65 - spec.Barrel * 0.44), STEEL, metal)
		foreZ -= 0.5
		tube("Fore", 0.27, spec.Fore, v(0, -0.06, foreZ), POLY, skin)
		for i = 0, 7 do
			tube("ForeRing", 0.28, 0.02, v(0, -0.06, foreZ - spec.Fore * 0.42 + i * spec.Fore * 0.12), BLACK)
		end
		for i = 0, 3 do -- Ersatzpatronen an der Seite
			make(model, "Shell", v(0.26, 0.09, 0.09), CFrame.new(-0.17, 0.02, -0.25 + i * 0.13) * rad(0, 0, 90), Color3.fromRGB(130, 32, 26), nil, Enum.PartType.Cylinder)
			make(model, "ShellCap", v(0.05, 0.094, 0.094), CFrame.new(-0.17, -0.11, -0.25 + i * 0.13) * rad(0, 0, 90), Color3.fromRGB(170, 135, 65), metal, Enum.PartType.Cylinder)
		end
	else
		beveled("Fore", 0.23, 0.25, spec.Fore, v(0, 0.05, foreZ), spec.Color)
		local slots = math.floor(spec.Fore / 0.2)
		for i = 0, slots - 1 do
			local z = foreZ + (i - (slots - 1) / 2) * 0.19
			part("Slot", v(0.236, 0.05, 0.12), v(0, 0.06, z), BLACK)
			part("SlotLow", v(0.05, 0.256, 0.12), v(0, 0.05, z), BLACK)
		end
	end
	if weapon == "M4" then -- Griff und Lampe am Vorderschaft
		part("LightMount", v(0.06, 0.06, 0.1), v(0.15, 0.06, foreZ - 0.42), BLACK)
		tube("Light", 0.1, 0.34, v(0.2, 0.06, foreZ - 0.45), BLACK, metal)
		tube("LightLens", 0.085, 0.02, v(0.2, 0.06, foreZ - 0.625), Color3.fromRGB(150, 155, 150), Enum.Material.Glass)
	elseif weapon == "Sniper" then -- angeklapptes Zweibein
		for _, side in { -1, 1 } do
			make(model, "Bipod", v(0.8, 0.05, 0.05), CFrame.new(side * 0.08, -0.13, foreZ - 0.25) * rad(0, 90, 0), BLACK, metal, Enum.PartType.Cylinder)
		end
		tube("BoltArm", 0.05, 0.01, v(0.14, 0.05, 0.3), BARE, metal)
		make(model, "BoltArm", v(0.22, 0.045, 0.045), CFrame.new(0.22, 0.02, 0.32) * rad(0, 0, -25), BARE, metal, Enum.PartType.Cylinder)
		make(model, "BoltKnob", v(0.1, 0.1, 0.1), CFrame.new(0.33, -0.03, 0.32), BLACK, nil, Enum.PartType.Ball)
	end

	-- Lauf mit Gasblock und Mundstueck
	local barrel = spec.Barrel * (if loadout.Barrel == "LongBarrel" then 1.35 else 1)
	tube("Barrel", spec.Thick, barrel, v(0, 0.08, -0.65 - barrel / 2), STEEL, metal)
	local tip = -0.65 - barrel
	if weapon ~= "Shotgun" then
		tube("GasBlock", spec.Thick + 0.05, 0.12, v(0, 0.09, foreZ - spec.Fore / 2 - 0.1), BLACK, metal)
	end
	if loadout.Barrel == "Silencer" then
		tube("Silencer", 0.21, 0.95, v(0, 0.08, tip - 0.4), BLACK, metal)
		for i = 0, 3 do
			tube("SilencerRing", 0.217, 0.02, v(0, 0.08, tip - 0.06 - i * 0.06), STEEL, metal)
		end
		tip -= 0.88
	else
		tube("Brake", spec.Thick + 0.05, 0.22, v(0, 0.08, tip - 0.08), BLACK, metal)
		for i = 0, 2 do
			part("BrakeSlot", v(spec.Thick + 0.056, 0.03, 0.028), v(0, 0.09, tip - 0.03 - i * 0.055), BARE, metal)
		end
		tip -= 0.19
	end

	-- Gebogenes Magazin aus Segmenten. Alles namens "Mag" bewegt sich beim Nachladen.
	if weapon ~= "Shotgun" then
		local segments = if weapon == "Sniper" then 2 else 4
		if loadout.Magazine == "BigMag" then
			segments += 2
		end
		local color = if loadout.Magazine == "QuickMag" then TAN else POLY
		local frame = CFrame.new(0, -0.26, -0.2)
		for i = 1, segments do
			frame *= rad(if weapon == "AK" then 6 else 1.5, 0, 0) * CFrame.new(0, -0.075, 0)
			make(model, "Mag", v(0.13, 0.17, 0.31), frame, color)
			make(model, "Mag", v(0.142, 0.025, 0.29), frame, BLACK)
			frame *= CFrame.new(0, -0.075, 0)
		end
		make(model, "Mag", v(0.155, 0.05, 0.34), frame * CFrame.new(0, -0.02, 0), BLACK)
	else
		part("Mag", v(0.1, 0.03, 0.3), v(0, -0.28, -0.2), BLACK) -- Ladeklappe
	end

	-- Schiene mit Zaehnen
	part("Rail", v(0.09, 0.03, 1.25), v(0, 0.187, 0), BLACK)
	for i = 0, 12 do
		part("RailTooth", v(0.125, 0.026, 0.05), v(0, 0.205, -0.58 + i * 0.097), BLACK)
	end
	local sight = GunModel.sightHeight(loadout)
	if weapon == "Sniper" then
		for _, z in { -0.25, 0.25 } do
			part("Ring", v(0.12, 0.16, 0.09), v(0, 0.29, z), BLACK, metal)
			tube("Ring", 0.24, 0.09, v(0, sight, z), BLACK, metal)
		end
		tube("Scope", 0.17, 1.1, v(0, sight, 0), BLACK, metal)
		tube("ScopeFront", 0.27, 0.36, v(0, sight, -0.65), BLACK, metal)
		tube("ScopeGlass", 0.23, 0.02, v(0, sight, -0.835), Color3.fromRGB(40, 48, 66), Enum.Material.Glass)
		tube("ScopeBack", 0.23, 0.26, v(0, sight, 0.62), BLACK, metal)
		tube("ScopeGlass", 0.19, 0.02, v(0, sight, 0.755), Color3.fromRGB(22, 26, 34), Enum.Material.Glass)
		make(model, "Turret", v(0.12, 0.11, 0.11), CFrame.new(0, sight + 0.12, 0) * rad(0, 0, 90), BLACK, metal, Enum.PartType.Cylinder)
		make(model, "Turret", v(0.12, 0.11, 0.11), CFrame.new(0.12, sight, 0), BLACK, metal, Enum.PartType.Cylinder)
	elseif loadout.Sight == "Scope" then -- offenes Reflexvisier
		part("Mount", v(0.12, 0.05, 0.3), v(0, 0.23, 0.05), BLACK, metal)
		part("Mount", v(0.026, 0.16, 0.12), v(0, 0.32, 0.02), BLACK, metal)
		part("Mount", v(0.17, 0.03, 0.14), v(0, sight - 0.125, -0.02), BLACK, metal)
		for _, side in { -1, 1 } do
			part("Frame", v(0.011, 0.22, 0.05), v(side * 0.105, sight - 0.01, -0.02), BLACK, metal)
			part("Frame", v(0.011, 0.045, 0.05), v(side * 0.092, sight + 0.108, -0.02), BLACK, metal, rad(0, 0, side * 45))
		end
		part("Frame", v(0.165, 0.011, 0.05), v(0, sight + 0.12, -0.02), BLACK, metal)
		part("Dot", v(0.01, 0.01, 0.005), v(0, sight, -0.08), Color3.fromRGB(255, 50, 40), Enum.Material.Neon)
	else -- Kimme und Korn
		for _, side in { -1, 1 } do
			part("Rear", v(0.009, 0.07, 0.03), v(side * 0.042, sight - 0.035, 0.45), BLACK, metal)
			part("FrontWing", v(0.01, sight - 0.17, 0.03), v(side * 0.05, 0.175 + (sight - 0.17) / 2, foreZ - spec.Fore / 2 + 0.08), BLACK, metal)
		end
		part("RearBase", v(0.095, 0.02, 0.05), v(0, sight - 0.075, 0.45), BLACK, metal)
		part("RearBase", v(0.02, sight - 0.28, 0.05), v(0, 0.2 + (sight - 0.28) / 2, 0.45), BLACK, metal)
		part("FrontPost", v(0.014, sight - 0.17, 0.02), v(0, 0.17 + (sight - 0.17) / 2, foreZ - spec.Fore / 2 + 0.08), BLACK, metal)
	end

	-- Unsichtbare Punkte: Muendung und Griffstellen der Haende
	for name, position in {
		Muzzle = v(0, 0.08, tip),
		HoldRight = v(0, -0.45, 0.45),
		HoldLeft = if pistol then v(0, -0.2, -0.1) else v(0, -0.16, foreZ),
		HoldNear = if pistol then v(0, -0.7, 0.45) else v(0, -0.16, -0.7), -- fuer die Figur: weiter vorn reicht der Arm nicht hin
	} :: { [string]: Vector3 } do
		part(name, v(0.1, 0.1, 0.1), position, BLACK).Transparency = 1
	end
	return model
end

-- Fester Zufall: jeder Aermel sieht gebraucht aus, aber bei jedem Aufruf gleich.
local function rand(n: number): number
	local x = math.sin(n * 12.9898) * 43758.5453
	return x - math.floor(x)
end

-- Haende und Arme fuer die eigene Ansicht. Alles namens "LeftHand" bewegt sich beim Nachladen.
function GunModel.addArms(model: Model, cloth: Color3, weapon: string, team: string, look: any?)
	local kit = GunMesh.kit()
	if kit then
		GunMesh.addArms(kit, model, weapon, team, look)
		return
	end
	local fabric = Enum.Material.Fabric
	local glove, worn, pad = Color3.fromRGB(50, 48, 43), Color3.fromRGB(74, 69, 59), Color3.fromRGB(33, 32, 30)
	local sleeve = cloth:Lerp(Color3.fromRGB(100, 101, 94), 0.6) -- ausgeblichen
	local faded = sleeve:Lerp(Color3.fromRGB(172, 168, 154), 0.45)
	local grime = sleeve:Lerp(Color3.fromRGB(34, 28, 21), 0.62)

	local function rod(name: string, from: Vector3, to: Vector3, thick: number, color: Color3)
		local frame = CFrame.lookAt(from:Lerp(to, 0.5), to) * rad(0, 90, 0)
		make(model, name, v((to - from).Magnitude, thick, thick), frame, color, fabric, Enum.PartType.Cylinder)
	end
	local function ball(name: string, at: Vector3, thick: number, color: Color3)
		make(model, name, v(thick, thick, thick), CFrame.new(at), color, fabric, Enum.PartType.Ball)
	end
	-- Finger: Glieder mit runden Gelenken, zur Spitze hin duenner
	local function finger(name: string, points: { Vector3 }, thick: number)
		for i = 1, #points - 1 do
			local d = thick * (1 - 0.09 * (i - 1))
			rod(name, points[i], points[i + 1], d, glove)
			ball(name, points[i + 1], d, glove)
		end
		ball(name, points[1], thick * 1.07, worn) -- abgewetzter Knoechel
	end

	-- Aermel aus dicht sitzenden Kugeln: wird zum Ellbogen dicker und ist nie ganz glatt.
	local function arm(name: string, wrist: Vector3, elbow: Vector3, shoulder: Vector3, seed: number)
		local axis = CFrame.lookAt(wrist, elbow)
		local length = (elbow - wrist).Magnitude
		local function at(along: number, angle: number, out: number): Vector3
			return axis * v(math.cos(angle) * out, math.sin(angle) * out, -along)
		end
		local function thickness(along: number): number
			return 0.37 + 0.17 * math.sin(math.clamp((along - 0.1) / (length - 0.1), 0, 1) * 1.9)
		end

		-- Handschuh-Bund mit Klettriemen
		rod(name, at(-0.02, 0, 0), at(0.2, 0, 0), 0.31, glove)
		rod(name, at(0.05, 0, 0), at(0.12, 0, 0), 0.325, pad)
		-- Ausgefranster Saum
		rod(name, at(0.16, 0, 0), at(0.2, 0, 0), 0.355, grime)
		rod(name, at(0.18, 0, 0), at(0.25, 0, 0), 0.375, faded)
		for i = 1, 5 do
			local angle = rand(seed + i) * 6.28
			rod(name, at(0.17, angle, 0.18), at(0.1 + 0.04 * rand(seed + i * 3), angle + 0.15, 0.17), 0.008, faded)
		end

		local count = math.ceil((length - 0.24) / 0.085)
		for i = 0, count do
			local along = 0.24 + i / count * (length - 0.24)
			local shade = sleeve:Lerp(if rand(seed + i * 5) > 0.5 then faded else grime, 0.22 * rand(seed + i * 7))
			ball(name, at(along, rand(seed + i) * 6.28, 0.012), thickness(along) + 0.022 * (rand(seed + i * 2) - 0.5), shade)
		end
		for i = 1, 4 do
			ball(name, elbow:Lerp(shoulder, i * 0.25), 0.55, sleeve)
		end

		-- Falten: schraege, weiche Wuelste, die nur wenig herausstehen
		for i = 0, 7 do
			local along, start = 0.32 + i * 0.1, rand(seed + i * 11) * 6.28
			local last = nil
			for k = 0, 3 do
				local a = along + k * 0.03 * (if i % 2 == 0 then 1 else -1)
				local point = at(a, start + k * 0.42, thickness(a) / 2 - 0.02)
				if last then
					rod(name, last, point, 0.05, if k == 2 then faded else sleeve)
				end
				last = point
			end
		end
		-- Flecken: Kugeln, die knapp durch den Stoff schauen, ergeben unregelmaessige Raender
		for i = 1, 14 do
			local along = 0.3 + 0.75 * rand(seed + i * 13)
			local size = 0.16 + 0.12 * rand(seed + i * 17)
			ball(name, at(along, rand(seed + i * 19) * 6.28, thickness(along) / 2 - size / 2 + 0.012), size, if i % 3 == 0 then faded else grime)
		end
		-- Aufgenaehter Flicken mit groben Stichen, oben am Unterarm
		local up = axis:VectorToObjectSpace(v(0, 1, 0))
		local top = math.atan2(up.Y, up.X)
		for i = -1, 1 do
			local angle = top + 0.5 + i * 0.245
			local out = thickness(0.62) / 2 + 0.008
			local middle = at(0.62, angle, out)
			local face = CFrame.lookAt(middle, at(0.8, angle, out), middle - at(0.62, 0, 0))
			make(model, name, v(0.074, 0.014, 0.21), face, cloth:Lerp(grime, 0.45), fabric)
			for _, side in { -1, 1 } do
				make(model, name, v(0.01, 0.01, 0.035), face * CFrame.new(0.015, 0.006, side * 0.1), faded, fabric)
			end
		end
	end

	-- Links: Handflaeche unter dem Vorderschaft, Daumen links, Finger greifen rechts herum
	local hold = (model :: any).HoldLeft.Position
	local round = model:FindFirstChild("ForeRing") ~= nil -- Pumpgriff der Schrotflinte
	local low = if round then -0.195 else -0.075
	local wide = if round then 0.03 else 0
	local wrist = v(-0.17, low - 0.2, hold.Z + 0.24)
	for i = 0, 3 do
		local z = hold.Z - 0.17 + i * 0.1
		local knuckle = v(0.1 + wide, low - 0.075, z)
		rod("LeftHand", wrist:Lerp(knuckle, 0.05) + v(0, 0, (i - 1.5) * 0.045), knuckle, 0.155, glove)
		finger("LeftHand", {
			knuckle, v(0.175 + wide, low + 0.035, z - 0.01), v(0.165 + wide, low + 0.13, z - 0.02), v(0.13 + wide, low + 0.185, z - 0.025),
		}, if i == 3 then 0.098 else 0.112)
	end
	ball("LeftHand", wrist, 0.3, glove)
	rod("LeftHand", wrist, v(-0.14 - wide, low - 0.05, hold.Z + 0.06), 0.2, glove) -- Daumenballen
	finger("LeftHand", { v(-0.14 - wide, low - 0.05, hold.Z + 0.06), v(-0.17 - wide, low + 0.06, hold.Z - 0.06), v(-0.165 - wide, low + 0.1, hold.Z - 0.18) }, 0.13)
	local elbow = wrist + v(-0.42, -0.72, 0.8).Unit * 1.35
	arm("LeftHand", wrist, elbow, elbow + v(-0.35, 0.1, 1), 3)

	-- Rechts: Hand um den Griff, Zeigefinger am Abzug
	wrist = v(0.11, -0.47, 0.82)
	for i = 0, 3 do
		local y, back = -0.27 - i * 0.095, i * 0.034
		local knuckle = v(0.155, y, 0.42 + back)
		rod("RightHand", wrist + v(0, (1.5 - i) * 0.045, -0.03), knuckle, 0.15, glove)
		if i == 0 then
			finger("RightHand", { knuckle, v(0.15, -0.28, 0.28), v(0.06, -0.31, 0.19) }, 0.105)
		else
			finger("RightHand", { knuckle, v(0.11, y, 0.28 + back), v(-0.05, y, 0.27 + back), v(-0.115, y, 0.36 + back) }, 0.108)
		end
	end
	ball("RightHand", wrist, 0.3, glove)
	rod("RightHand", wrist, v(0, -0.28, 0.64), 0.17, glove)
	finger("RightHand", { v(0, -0.28, 0.64), v(-0.125, -0.25, 0.52), v(-0.135, -0.27, 0.38) }, 0.125)
	elbow = wrist + v(0.3, -0.55, 0.85).Unit * 1.35
	arm("RightHand", wrist, elbow, elbow + v(0.1, 0.2, 1), 40)
end

return GunModel
