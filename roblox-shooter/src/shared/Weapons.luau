-- Waffen und Aufsaetze. Neue Waffe: Eintrag in List und Order ergaenzen, Aussehen in GunModel.
-- Spread ist in Grad, AimSpread der Faktor darauf beim Zielen, Pitch ist die Tonhoehe des Schusses, Recoil hebt die Kamera pro Schuss um so viele Grad, Range ist in Studs, FireRate ist Schuss pro Sekunde.
export type Loadout = { Weapon: string, Barrel: string, Magazine: string, Sight: string }

local Weapons = {}

Weapons.Default = { Weapon = "AK", Barrel = "None", Magazine = "None", Sight = "None" } :: Loadout
Weapons.Order = { "M4", "AK", "Sniper", "Shotgun", "Deagle" }
Weapons.Slots = { "Barrel", "Magazine", "Sight" }

Weapons.List = {
	M4 = { Pitch = 1.1, Recoil = 0.45, AimSpread = 0.25, Name = "M4", Damage = 15, FireRate = 9, MagSize = 30, ReloadTime = 1.9, Range = 180, Spread = 1.8, AimFov = 52, Pellets = 1, Auto = true },
	AK = { Pitch = 0.85, Recoil = 0.85, AimSpread = 0.2, Name = "AK-47", Damage = 20, FireRate = 6, MagSize = 24, ReloadTime = 2.2, Range = 250, Spread = 1.4, AimFov = 50, Pellets = 1, Auto = true },
	Deagle = { Pitch = 0.7, Recoil = 2.2, AimSpread = 0.25, Name = "Desert Eagle", Damage = 30, FireRate = 2.5, MagSize = 7, ReloadTime = 1.6, Range = 120, Spread = 2, AimFov = 58, Pellets = 1, Auto = false },
	-- 20 Schaden pro Schuss und Gegner, egal wie viele Kugeln treffen
	Shotgun = { Pitch = 0.6, Recoil = 2, AimSpread = 0.7, Name = "Pumpgun", Damage = 20, FireRate = 3, MagSize = 10, ReloadTime = 2.5, Range = 60, Spread = 6, AimFov = 60, Pellets = 8, Auto = true },
	Sniper = { Pitch = 0.5, Recoil = 3, AimSpread = 0, Name = "AWM", Damage = 30, FireRate = 1.6, MagSize = 6, ReloadTime = 2.8, Range = 700, Spread = 2, AimFov = 25, Pellets = 1, Auto = false },
}

-- Werte sind Faktoren auf die Waffe. Schaden ist absichtlich nicht dabei.
Weapons.Attachments = {
	Barrel = {
		None = { Name = "Standard" },
		Silencer = { Name = "Schalldämpfer", Volume = 0.2, Range = 0.85 },
		LongBarrel = { Name = "Langer Lauf", Range = 1.3 },
	},
	Magazine = {
		None = { Name = "Standard" },
		BigMag = { Name = "Großes Magazin", MagSize = 1.5, ReloadTime = 1.25 },
		QuickMag = { Name = "Schnellmagazin", ReloadTime = 0.65 },
	},
	Sight = {
		None = { Name = "Standard" },
		Scope = { Name = "Visier", AimFov = 0.6 },
	},
} :: { [string]: { [string]: { [string]: any } } }

Weapons.AttachmentOrder = {
	Barrel = { "None", "Silencer", "LongBarrel" },
	Magazine = { "None", "BigMag", "QuickMag" },
	Sight = { "None", "Scope" },
} :: { [string]: { string } }

-- Macht aus beliebigen Daten vom Client eine gueltige Auswahl.
function Weapons.sanitize(raw: any): Loadout
	local out: any = table.clone(Weapons.Default)
	if type(raw) ~= "table" then
		return out
	end
	if type(raw.Weapon) == "string" and (Weapons.List :: any)[raw.Weapon] then
		out.Weapon = raw.Weapon
	end
	for _, slot in Weapons.Slots do
		local id = raw[slot]
		if type(id) == "string" and Weapons.Attachments[slot][id] then
			out[slot] = id
		end
	end
	return out
end

-- Rechnet Waffe plus Aufsaetze zu fertigen Werten zusammen.
function Weapons.resolve(loadout: Loadout)
	local stats: any = table.clone((Weapons.List :: any)[loadout.Weapon])
	stats.Volume = 1
	for _, slot in Weapons.Slots do
		for key, value in Weapons.Attachments[slot][(loadout :: any)[slot]] do
			if key ~= "Name" then
				stats[key] *= value
			end
		end
	end
	stats.MagSize = math.floor(stats.MagSize)
	stats.Interval = 1 / stats.FireRate
	return stats
end

function Weapons.encode(l: Loadout): string
	return table.concat({ l.Weapon, l.Barrel, l.Magazine, l.Sight }, "|")
end

function Weapons.decode(text: string): Loadout
	local p = string.split(text, "|")
	return Weapons.sanitize({ Weapon = p[1], Barrel = p[2], Magazine = p[3], Sight = p[4] })
end

return Weapons
