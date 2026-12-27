-- Muenzen, Uniformen und Statistik je Spieler, dauerhaft gespeichert. Die Clients lesen alles aus Spieler-Attributen.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage:WaitForChild("Shared").Catalog)
local State = ReplicatedStorage:WaitForChild("State")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Profiles = {}
local AUTOSAVE, BOARD_EVERY = 120, 60

type Session = { Data: Catalog.Profile, Safe: boolean, Dirty: boolean }
local sessions: { [Player]: Session } = {}
local saving = 0
local names: { [number]: string } = {}

-- In Studio gibt es den Speicher nur bei veroeffentlichtem Spiel mit eingeschaltetem API-Zugriff.
local function open<T>(get: () -> T): T?
	local ok, store = pcall(get)
	return if ok then store else nil
end
local store = open(function()
	return DataStoreService:GetDataStore("Profile_v1")
end)
local boards: { [string]: any } = {}
for _, stat in Catalog.Stats do
	boards[stat] = open(function()
		return DataStoreService:GetOrderedDataStore("Board_" .. stat .. "_v1")
	end)
end

local function publish(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	local data = session.Data
	player:SetAttribute("Coins", data.Coins)
	for _, stat in Catalog.Stats do
		player:SetAttribute(stat, (data :: any)[stat])
	end
	player:SetAttribute("Look", data.Look)
	player:SetAttribute("Owned", Catalog.ownedText(data))
	player:SetAttribute("Unsaved", not session.Safe)
end

function Profiles.load(player: Player)
	local raw, safe = nil, false
	if store then
		for try = 1, 3 do
			local ok, result = pcall(function()
				return store:GetAsync("Player_" .. player.UserId)
			end)
			if ok then
				raw, safe = result, true
				break
			end
			task.wait(try)
		end
	end
	if player.Parent ~= Players then
		return
	end
	-- Ohne geladenen Stand wird nie gespeichert, sonst waere der alte Fortschritt ueberschrieben
	sessions[player] = { Data = Catalog.sanitize(raw), Safe = safe, Dirty = false }
	publish(player)
end

local function save(player: Player, session: Session)
	if not store or not session.Safe or not session.Dirty then
		return
	end
	session.Dirty = false
	saving += 1
	local ok, err = pcall(function()
		store:UpdateAsync("Player_" .. player.UserId, function()
			return session.Data
		end)
	end)
	if not ok then
		session.Dirty = true
		warn(`Fortschritt von {player.Name} nicht gespeichert: {err}`)
	end
	for _, stat in Catalog.Stats do
		local board, value = boards[stat], (session.Data :: any)[stat]
		if board and value > 0 and player.UserId > 0 then
			pcall(function()
				board:SetAsync(tostring(player.UserId), value)
			end)
		end
	end
	saving -= 1
end

function Profiles.left(player: Player)
	local session = sessions[player]
	sessions[player] = nil
	if session then
		save(player, session)
	end
end

function Profiles.earn(player: Player, stat: string)
	local session = sessions[player]
	if session then
		Catalog.earn(session.Data, stat)
		session.Dirty = true
		publish(player)
	end
end

local function change(player: Player, action: (Catalog.Profile, any) -> boolean, id: any)
	local session = sessions[player]
	if session and action(session.Data, id) then
		session.Dirty = true
		publish(player)
	end
end

local function nameOf(id: number): string?
	if not names[id] then
		local ok, name = pcall(function()
			return Players:GetNameFromUserIdAsync(id)
		end)
		if not ok then
			return nil
		end
		names[id] = name
	end
	return names[id]
end

local function refreshBoards()
	for _, stat in Catalog.Stats do
		local board = boards[stat]
		local ok, page = pcall(function()
			return board:GetSortedAsync(false, Catalog.BoardSize):GetCurrentPage()
		end)
		if board and ok then
			local entries: { Catalog.Entry } = {}
			for _, row in page do
				local id = tonumber(row.key)
				local name = if id then nameOf(id) else nil
				if id and name then
					table.insert(entries, { Id = id, Name = name, Value = row.value })
				end
			end
			State:SetAttribute("Board_" .. stat, Catalog.encodeBoard(entries))
		end
	end
end

function Profiles.start()
	Remotes.Buy.OnServerEvent:Connect(function(player: Player, id: any)
		change(player, Catalog.buy, id)
	end)
	Remotes.SetLook.OnServerEvent:Connect(function(player: Player, id: any)
		change(player, Catalog.wear, id)
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for player, session in table.clone(sessions) do
				save(player, session)
			end
		end
	end)
	task.spawn(function()
		while true do
			refreshBoards()
			task.wait(BOARD_EVERY)
		end
	end)
	-- Server faehrt herunter: warten, bis alles gespeichert ist
	game:BindToClose(function()
		for player, session in table.clone(sessions) do
			task.spawn(save, player, session)
		end
		while saving > 0 do
			task.wait(0.1)
		end
	end)
end

return Profiles
