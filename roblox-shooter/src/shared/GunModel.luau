-- Baut die Waffen aus einfachen Teilen. Vorne ist -Z.
local GunModel = {}

local BODY = {
	SMG = Color3.fromRGB(255, 170, 60),
	Rifle = Color3.fromRGB(80, 190, 120),
	Shotgun = Color3.fromRGB(215, 85, 85),
	Sniper = Color3.fromRGB(130, 100, 220),
}
local LENGTH = { SMG = 1.4, Rifle = 2.2, Shotgun = 2, Sniper = 3 } -- Laenge des Laufs
local DARK = Color3.fromRGB(45, 45, 55)

function GunModel.build(loadout: any): Model
	local model = Instance.new("Model")
	model.Name = "Gun"

	local function part(name: string, size: Vector3, position: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = CFrame.new(position)
		p.Color = color
		p.Material = if color == DARK then Enum.Material.Metal else Enum.Material.SmoothPlastic
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
		p.CastShadow = false
		p.Parent = model
		return p
	end

	local color = BODY[loadout.Weapon] or BODY.Rifle
	local barrel = (LENGTH[loadout.Weapon] or 2) * (if loadout.Barrel == "LongBarrel" then 1.35 else 1)
	local body = part("Body", Vector3.new(0.35, 0.5, 1.6), Vector3.zero, color)
	model.PrimaryPart = body
	local glow = part("Glow", Vector3.new(0.37, 0.06, 1.2), Vector3.new(0, 0.1, 0), color:Lerp(Color3.new(1, 1, 1), 0.35))
	glow.Material = Enum.Material.Neon
	part("Grip", Vector3.new(0.3, 0.7, 0.35), Vector3.new(0, -0.5, 0.45), DARK)
	part("Stock", Vector3.new(0.3, 0.4, 0.7), Vector3.new(0, -0.08, 1.1), DARK)
	part("Barrel", Vector3.new(0.18, 0.18, barrel), Vector3.new(0, 0.08, -0.8 - barrel / 2), DARK)
	local tip = -0.8 - barrel
	if loadout.Barrel == "Silencer" then
		part("Silencer", Vector3.new(0.3, 0.3, 0.9), Vector3.new(0, 0.08, tip - 0.4), Color3.fromRGB(20, 20, 25))
		tip -= 0.85
	end
	local magLength = if loadout.Magazine == "BigMag" then 1 else 0.6
	local magColor = if loadout.Magazine == "QuickMag" then Color3.fromRGB(255, 225, 80) else DARK
	part("Mag", Vector3.new(0.24, magLength, 0.4), Vector3.new(0, -0.25 - magLength / 2, -0.25), magColor)
	if loadout.Sight == "Scope" or loadout.Weapon == "Sniper" then
		part("Scope", Vector3.new(0.24, 0.26, 0.9), Vector3.new(0, 0.42, 0), DARK)
	else
		part("Sight", Vector3.new(0.06, 0.14, 0.1), Vector3.new(0, 0.32, -0.6), DARK)
	end
	local muzzle = part("Muzzle", Vector3.new(0.1, 0.1, 0.1), Vector3.new(0, 0.08, tip), DARK)
	muzzle.Transparency = 1
	return model
end

return GunModel
