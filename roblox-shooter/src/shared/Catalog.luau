-- Uniformen im Shop, Muenzen und die Regeln dazu. Neue Uniform: hier eintragen und in tools/uniformen.py ein Muster anlegen.
local Catalog = {}

export type Profile = {
	Coins: number,
	Flags: number,
	Kills: number,
	Wins: number,
	Look: string,
	Owned: { [string]: boolean },
}

Catalog.Reward = { Kills = 10, Flags = 50, Wins = 50 } -- Muenzen je Abschuss, Flagge und Sieg
Catalog.Stats = { "Flags", "Kills", "Wins" }
Catalog.BoardSize = 10

Catalog.Default = "Standard"
Catalog.Order = { "Standard", "Wald", "Schnee", "Nacht", "Digital", "Tiger" }
-- Farben als Rot, Gruen, Blau. Colors: Farbfelder auf der Karte. Cloth: Stoff der einfachen Figur, solange die Modelle nicht importiert sind.
Catalog.Looks = {
	Standard = { Name = "Einsatz", Price = 0, Colors = { { 178, 157, 124 }, { 120, 112, 80 }, { 134, 142, 140 }, { 84, 92, 84 } } },
	Wald = { Name = "Wald", Price = 150, Cloth = { 104, 112, 78 }, Colors = { { 108, 116, 76 }, { 66, 82, 50 }, { 98, 76, 52 }, { 36, 40, 30 } } },
	Schnee = { Name = "Schnee", Price = 300, Cloth = { 206, 210, 212 }, Colors = { { 226, 230, 232 }, { 190, 198, 204 }, { 150, 160, 168 }, { 98, 106, 112 } } },
	Nacht = { Name = "Nacht", Price = 500, Cloth = { 66, 70, 78 }, Colors = { { 62, 66, 74 }, { 44, 48, 58 }, { 84, 88, 94 }, { 26, 28, 32 } } },
	Digital = { Name = "Digital", Price = 800, Cloth = { 128, 134, 116 }, Colors = { { 146, 150, 128 }, { 104, 112, 92 }, { 172, 172, 154 }, { 56, 62, 52 } } },
	Tiger = { Name = "Tiger", Price = 1200, Cloth = { 142, 120, 78 }, Colors = { { 156, 132, 84 }, { 96, 100, 60 }, { 120, 82, 48 }, { 28, 27, 24 } } },
} :: { [string]: { Name: string, Price: number, Cloth: { number }?, Colors: { { number } } } }

local function whole(value: any): number
	return if type(value) == "number" and value == value and value > 0 and value < 1e12 then math.floor(value) else 0
end

-- Macht aus gespeicherten Daten immer ein gueltiges Profil, auch wenn etwas fehlt oder kaputt ist.
function Catalog.sanitize(raw: any): Profile
	local data = if type(raw) == "table" then raw else {}
	local owned = { [Catalog.Default] = true }
	if type(data.Owned) == "table" then
		for id, has in data.Owned do
			if has == true and Catalog.Looks[id] then
				owned[id] = true
			end
		end
	end
	return {
		Coins = whole(data.Coins),
		Flags = whole(data.Flags),
		Kills = whole(data.Kills),
		Wins = whole(data.Wins),
		Look = if type(data.Look) == "string" and owned[data.Look] then data.Look else Catalog.Default,
		Owned = owned,
	}
end

function Catalog.buy(profile: Profile, id: any): boolean
	local look = if type(id) == "string" then Catalog.Looks[id] else nil
	if not look or profile.Owned[id] or profile.Coins < look.Price then
		return false
	end
	profile.Coins -= look.Price
	profile.Owned[id] = true
	profile.Look = id
	return true
end

function Catalog.wear(profile: Profile, id: any): boolean
	if type(id) ~= "string" or not profile.Owned[id] then
		return false
	end
	profile.Look = id
	return true
end

function Catalog.earn(profile: Profile, stat: string)
	(profile :: any)[stat] += 1
	profile.Coins += (Catalog.Reward :: any)[stat]
end

-- Uebertragung an die Clients als kurzer Text (Attribute koennen keine Tabellen)
function Catalog.ownedText(profile: Profile): string
	local ids = {}
	for _, id in Catalog.Order do
		if profile.Owned[id] then
			table.insert(ids, id)
		end
	end
	return table.concat(ids, ",")
end

function Catalog.owns(text: any, id: string): boolean
	return id == Catalog.Default or (type(text) == "string" and table.find(string.split(text, ","), id) ~= nil)
end

export type Entry = { Id: number, Name: string, Value: number }

function Catalog.encodeBoard(entries: { Entry }): string
	local rows = {}
	for _, e in entries do
		table.insert(rows, `{e.Id}:{e.Value}:{e.Name}`)
	end
	return table.concat(rows, "|")
end

-- Bestenliste aus gespeicherten Werten und den Spielern, die gerade da sind
function Catalog.board(text: any, live: { Entry }): { Entry }
	local best: { [number]: Entry } = {}
	local function put(e: Entry)
		if e.Value > 0 and (not best[e.Id] or best[e.Id].Value < e.Value) then
			best[e.Id] = e
		end
	end
	for _, row in string.split(if type(text) == "string" then text else "", "|") do
		local id, value, name = string.match(row, "^(%-?%d+):(%d+):(.+)$")
		if id and value and name then
			put({ Id = tonumber(id) :: number, Value = tonumber(value) :: number, Name = name })
		end
	end
	for _, e in live do
		put(e)
	end
	local list: { Entry } = {}
	for _, e in best do
		table.insert(list, e)
	end
	table.sort(list, function(a: Entry, b: Entry)
		return if a.Value ~= b.Value then a.Value > b.Value else a.Name < b.Name
	end)
	while #list > Catalog.BoardSize do
		table.remove(list)
	end
	return list
end

return Catalog
