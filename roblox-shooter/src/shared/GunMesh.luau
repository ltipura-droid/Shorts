-- Setzt die Waffen aus der importierten Datei modelle/Waffen.glb zusammen.
-- Fehlt sie, liefert kit() nil und GunModel baut die einfache Waffe aus Einzelteilen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rest = require(script.Parent.GunRest) :: any

local GunMesh = {}
local v = Vector3.new
local UNIT = 3.5 -- Studs pro Meter in der Ich-Ansicht, wie in tools/build_waffen.py
local ROW = 0.6 -- Meter zwischen zwei Waffen in der Datei
local EXTRA_ROW = 5

type Kit = { Source: Instance, Parts: { [string]: BasePart }, Frame: CFrame, Factor: number }
local cached: Kit? = nil

-- Drei Messwuerfel verraten, wie gross und wie herum die Datei importiert wurde.
function GunMesh.kit(): Kit?
	local source = ReplicatedStorage:FindFirstChild("Waffen", true)
	if not source then
		cached = nil
		return nil
	end
	if cached and cached.Source == source then
		return cached
	end
	local parts = {}
	for _, item in source:GetDescendants() do
		if item:IsA("BasePart") then
			parts[item.Name] = item
		end
	end
	local zero, right, up = parts.Mass_Null, parts.Mass_Rechts, parts.Mass_Hoch
	local missing = if zero and right and up then nil else "Mass_Null"
	for name in Rest do
		for _, piece in { "Body", "Mag", "Slide", "LeftHand", "RightHand" } do
			if not parts[name .. "_" .. piece] then
				missing = name .. "_" .. piece
			end
		end
	end
	if missing then
		warn(`Waffenmodell unvollstaendig ({missing} fehlt), bitte Waffen.glb neu importieren`)
		return nil
	end
	local x, y = right.Position - zero.Position, up.Position - zero.Position
	local origin = CFrame.fromMatrix(zero.Position, x.Unit, y.Unit, x.Unit:Cross(y.Unit))
	local kit = { Source = source, Parts = parts, Frame = origin, Factor = UNIT / x.Magnitude }
	cached = kit
	return kit
end

-- Kopie eines Teils, Lage relativ zum Ursprung seiner Waffe
local function take(kit: Kit, model: Model, source: string, row: number, name: string, at: Vector3?): BasePart?
	local original = kit.Parts[source]
	if not original then
		return nil
	end
	local part = original:Clone()
	part.Name = name
	part.Size = original.Size * kit.Factor
	local frame = kit.Frame:ToObjectSpace(original.CFrame)
	-- Die Messwuerfel liegen eine Reihe vor der ersten Waffe
	local position = frame.Position * kit.Factor - v(0, 0, (row + 1) * ROW * UNIT)
	part.CFrame = CFrame.new(position + (at or Vector3.zero)) * frame.Rotation
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, false, true
	part.CastShadow = false
	part.Parent = model
	return part
end

local function point(model: Model, name: string, position: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = v(0.05, 0.05, 0.05)
	part.CFrame = CFrame.new(position)
	part.Transparency = 1
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	part.CastShadow = false
	part.Parent = model
	return part
end

function GunMesh.sightHeight(loadout: any): number
	local rest = Rest[loadout.Weapon]
	return if loadout.Sight == "Scope" and loadout.Weapon ~= "Sniper" then rest.Rail.Y + 0.119 else rest.Sight.Y
end

function GunMesh.build(kit: Kit, loadout: any): Model
	local weapon = loadout.Weapon
	local rest = Rest[weapon]
	local model = Instance.new("Model")
	model.Name = "Gun"
	model.PrimaryPart = point(model, "Body", Vector3.zero)
	local function piece(source: string, name: string): BasePart?
		return take(kit, model, weapon .. "_" .. source, rest.Row, name)
	end
	local function extra(source: string, name: string, at: Vector3)
		take(kit, model, "Extra_" .. source, EXTRA_ROW, name, at)
	end

	piece("Body", "Shell")
	piece("Slide", "Slide") -- faehrt beim Schuss zurueck
	local onSlide = if weapon == "Deagle" then "Slide" else "Sight"
	local reflex = loadout.Sight == "Scope" and weapon ~= "Sniper"
	if reflex then
		extra("Reflex", onSlide, rest.Rail)
		local dot = point(model, "Dot", v(0, GunMesh.sightHeight(loadout), rest.Rail.Z - 0.05))
		dot.Size = v(0.012, 0.012, 0.004)
		dot.Color = Color3.fromRGB(255, 50, 40)
		dot.Material = Enum.Material.Neon
		dot.Transparency = 0
	else
		piece("Irons", onSlide)
		point(model, "FrontPost", rest.Sight).Size = v(0.01, 0.01, 0.01)
	end

	local mag = piece("Mag", "Mag") :: BasePart
	if weapon == "Shotgun" then
		if loadout.Magazine ~= "None" then
			extra("Shells", "Shells", v(-0.062, 0, rest.Port.Z))
		end
	elseif loadout.Magazine == "BigMag" then
		local height = mag.Size.Y
		mag.Size = v(mag.Size.X, height * 1.35, mag.Size.Z)
		mag.CFrame *= CFrame.new(0, -height * 0.175, 0)
	elseif loadout.Magazine == "QuickMag" then
		extra("Pull", "Mag", rest.MagazineEnd)
	end

	local tip = rest.Muzzle
	if loadout.Barrel == "Silencer" then
		extra("Silencer", "Silencer", tip)
		tip += v(0, 0, -0.176 * UNIT)
	elseif loadout.Barrel == "LongBarrel" then
		extra("LongBarrel", "LongBarrel", tip)
		tip += v(0, 0, -0.13 * UNIT)
	end
	point(model, "Muzzle", tip)
	point(model, "Port", rest.Port)
	point(model, "HoldRight", rest.Grip)
	point(model, "HoldLeft", rest.Fore)
	-- Fuer die Figur: weiter vorn reicht der linke Arm nicht hin
	local reach = rest.Fore - rest.Grip
	local near = rest.Grip + reach * math.min(1, 1.15 / math.max(reach.Magnitude, 0.01))
	point(model, "HoldNear", if weapon == "Deagle" then rest.MagazineEnd else near - v(0, 0.1, 0))
	return model
end

-- Arme der eigenen Ansicht. Sie sind schon passend um jede Waffe gelegt.
function GunMesh.addArms(kit: Kit, model: Model, weapon: string, team: string)
	local cloth = kit.Parts.Stoff_Blau
	for _, side in { "RightHand", "LeftHand" } do
		local arm = take(kit, model, weapon .. "_" .. side, Rest[weapon].Row, side)
		if arm and team == "Blue" and cloth then
			for _, look in cloth:GetChildren() do
				if look:IsA("SurfaceAppearance") then
					local old = arm:FindFirstChildOfClass("SurfaceAppearance")
					if old then
						old:Destroy()
					end
					look:Clone().Parent = arm
				end
			end
			if arm:IsA("MeshPart") and cloth:IsA("MeshPart") and cloth.TextureID ~= "" then
				arm.TextureID = cloth.TextureID
			end
		end
	end
end

return GunMesh
