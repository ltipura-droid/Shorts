--!nocheck
-- Minimaler Roblox-Nachbau mit eigener Uhr. Nur so viel, wie der Server braucht.
local SOURCES, now, queue, failures, warnings = {}, 1000, {}, 0, 0
local realType = typeof
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then failures += 1; print("SKRIPTFEHLER", err, debug.traceback(co)) end
end
local function at(t, co, ...) table.insert(queue, { t = t, co = co, args = { ... }, n = #queue }) end
local task = {}
function task.wait(s) at(now + (s or 0.03), coroutine.running()); return coroutine.yield() end
function task.delay(s, f, ...) at(now + s, coroutine.create(f), ...) end
function task.spawn(f, ...) resume(coroutine.create(f), ...) end
local function run(untilTime)
	while true do
		local best
		for i, e in queue do if e.t <= untilTime and (not best or e.t < queue[best].t) then best = i end end
		if not best then break end
		local e = table.remove(queue, best)
		now = math.max(now, e.t)
		resume(e.co, table.unpack(e.args))
	end
	now = untilTime
end
local os = { clock = function() return now end }

local V = {}
V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end return rawget(V, k) end
local function vec(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end
V.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function V.Lerp(a, b, t) return vec(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t) end
local Vector3 = { new = vec, zero = vec() }
local C = {}
C.__index = C
C.__mul = function(a, b) return setmetatable({ Position = a.Position + b.Position }, C) end
local CFrame = { new = function(x, y, z) return setmetatable({ Position = if type(x) == "table" then x else vec(x, y, z) }, C) end }
CFrame.Angles = function() return CFrame.new(0, 0, 0) end
CFrame.lookAt = function(from) return CFrame.new(from) end
CFrame.identity = CFrame.new(0, 0, 0)
local anyval = setmetatable({}, { __index = function() return function(...) return { Lerp = function(c) return c end } end end })
local Enum = setmetatable({}, { __index = function(_, a) return setmetatable({}, { __index = function(_, b) return a .. "." .. b end }) end })

local function signal()
	local s = { list = {} }
	function s:Connect(f) table.insert(s.list, f) end
	s.Once = s.Connect
	function s:Fire(...) for _, f in s.list do task.spawn(f, ...) end end
	return s
end

local PARTS = { Part = true, SpawnLocation = true }
local methods, I = {}, {}
I.__index = function(self, k)
	local raw = rawget(self, "p")
	if k == "Position" and raw.CFrame then return raw.CFrame.Position end
	if raw[k] ~= nil then return raw[k] end
	if methods[k] then return methods[k] end
	for _, c in raw.kids do if c.Name == k then return c end end
	return nil
end
I.__newindex = function(self, k, v)
	local raw = rawget(self, "p")
	if raw.dead then error("Zugriff auf zerstoertes " .. raw.Name) end
	if k == "Parent" then
		if raw.Parent then local ks = raw.Parent.p.kids; table.remove(ks, table.find(ks, self)) end
		if v then table.insert(v.p.kids, self) end
	elseif k == "Health" and raw.Health and raw.Health > 0 and v <= 0 then
		raw.Health = 0
		task.delay(0, function() raw.Died:Fire() end)
		return
	end
	raw[k] = v
end
local function new(class, name, parent)
	local o = setmetatable({ p = { ClassName = class, Name = name or class, kids = {}, attr = {} } }, I)
	if PARTS[class] then o.p.CFrame = CFrame.new(0, 0, 0); o.p.Size = vec(1, 1, 1) end
	if class == "IntValue" then o.p.Value = 0 end
	if parent then o.Parent = parent end
	return o
end
local Instance = { new = function(c, parent) return new(c, nil, parent) end }
function methods:IsA(c) return self.ClassName == c or (c == "BasePart" and PARTS[self.ClassName] == true) end
function methods:GetChildren() return table.clone(self.p.kids) end
function methods:GetDescendants() local r = {}; local function go(o) for _, c in o.p.kids do table.insert(r, c); go(c) end end; go(self); return r end
function methods:FindFirstChild(n) for _, c in self.p.kids do if c.Name == n then return c end end return nil end
function methods:WaitForChild(n) return assert(self:FindFirstChild(n), "fehlt: " .. n) end
function methods:FindFirstChildOfClass(n) for _, c in self.p.kids do if c.ClassName == n then return c end end return nil end
function methods:Destroy() for _, c in self:GetChildren() do c:Destroy() end; if not self.p.dead then self.Parent = nil; self.p.dead = true end end
function methods:ClearAllChildren() for _, c in self:GetChildren() do c:Destroy() end end
function methods:Clone()
	local o = new(self.ClassName, self.Name)
	for k, v in self.p do if k ~= "kids" and k ~= "Parent" and k ~= "attr" then o.p[k] = v end end
	for _, c in self.p.kids do c:Clone().Parent = o end
	return o
end
function methods:SetAttribute(k, v) assert(string.match(k, "^[%w_]+$"), "ungueltiger Attributname " .. k); self.p.attr[k] = v end
function methods:GetAttribute(k) return self.p.attr[k] end
function methods:PivotTo(cf) if self.PrimaryPart then self.PrimaryPart.CFrame = cf end end
function methods:ScaleTo(k) assert(self.ClassName == "Model" and k > 0); self.p.scaled = k end
function methods:TakeDamage(n)
	if not self.Parent:FindFirstChildOfClass("ForceField") then self.Health = self.Health - n end
end

local services = {}
for _, n in { "Players", "ReplicatedStorage", "ServerStorage", "Teams", "Workspace", "RunService", "DataStoreService" } do services[n] = new("Service", n) end
local closers, studio, broken, disk = {}, false, false, {}
local game = { GetService = function(_, n) return services[n] end, BindToClose = function(_, f) table.insert(closers, f) end }
services.RunService.p.IsStudio = function() return studio end
local function copy(v) if realType(v) ~= "table" then return v end; local r = {}; for k, x in v do r[k] = copy(x) end return r end
local function openStore(_, name)
	disk[name] = disk[name] or {}; local data = disk[name]
	local function io() task.wait(0.1); if broken then error("Speicher nicht erreichbar") end end
	return {
		GetAsync = function(_, k) io(); return copy(data[k]) end, SetAsync = function(_, k, v) io(); assert(v % 1 == 0); data[k] = v end,
		UpdateAsync = function(_, k, f) io(); data[k] = copy(f(copy(data[k]))) end,
		GetSortedAsync = function(_, up, n) io(); assert(up == false and n <= 100); return { GetCurrentPage = function()
			local r = {}; for k, v in data do table.insert(r, { key = k, value = v }) end; table.sort(r, function(a, b) return a.value > b.value end); return r
		end } end,
	}
end
services.DataStoreService.p.GetDataStore, services.DataStoreService.p.GetOrderedDataStore = openStore, openStore
local workspace, Players = services.Workspace, services.Players
new("Folder", "Map", workspace); new("Folder", "Flags", workspace); new("Folder", "Maps", services.ServerStorage)
local wall = false
function methods:GetServerTimeNow() return now end
function methods:Raycast(from, offset)
	if offset.Y < -100 then -- Boden bei 0, ausserhalb der Map nichts
		return if math.abs(from.X) < 200 then { Position = vec(from.X, 0, from.Z) } else nil
	end
	return if wall then { Position = from } else nil
end
new("Configuration", "State", services.ReplicatedStorage)
local shared = new("Folder", "Shared", services.ReplicatedStorage)
local remotes, sent = new("Folder", "Remotes", services.ReplicatedStorage), {}
for _, n in { "Play", "Buy", "SetLook", "Shoot", "Reload", "SetLoadout", "Vote", "Hurt", "Equip", "AmmoSync", "ShotFx", "HitMarker", "Feed" } do
	new("RemoteEvent", n, remotes).p.OnServerEvent = signal()
end
function methods:FireClient(who, ...) table.insert(sent, { self.Name, who, ... }) end
function methods:FireAllClients(...) table.insert(sent, { self.Name, "alle", ... }) end
for i, n in { "Red", "Blue" } do
	local t = new("Team", n, services.Teams)
	t.p.TeamColor = { Color = n }
	t.p.GetPlayers = function() local r = {}; for _, p in Players:GetPlayers() do if p.Team == t then table.insert(r, p) end end return r end
end
Players.p.GetPlayers = function() local r = {}; for _, c in Players.p.kids do table.insert(r, c) end return r end
Players.p.GetPlayerFromCharacter = function(_, m) for _, p in Players:GetPlayers() do if p.Character == m then return p end end return nil end
Players.p.PlayerAdded, Players.p.PlayerRemoving = signal(), signal()

local loads, ids = {}, {}
Players.p.GetNameFromUserIdAsync = function(_, id) for n, i in ids do if i == id then return n end end error("unbekannt") end
local function join(name, menu)
	local p = new("Player", name, Players)
	p.p.DisplayName, p.p.CharacterRemoving, p.p.TeamColor = name, signal(), { Color = name }
	if not ids[name] then local n = 1; for _ in ids do n += 1 end; ids[name] = n end
	p.p.UserId = ids[name]
	loads[p] = 0
	function p.p.LoadCharacterWithHumanoidDescriptionAsync(_, d)
		assert(d.ClassName == "HumanoidDescription")
		task.wait(0.2)
		if p.Parent ~= Players then error("weg") end
		if p.Character then p.p.CharacterRemoving:Fire(p.Character); p.Character:Destroy() end
		loads[p] += 1
		local c = new("Model", name, workspace)
		for _, n in { "HumanoidRootPart", "UpperTorso", "Head", "LowerTorso" } do new("Part", n, c) end
		for _, side in { "Left", "Right" } do
			for _, n in { "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" } do new("Part", side .. n, c) end
		end
		local z = if p.Team.Name == "Red" then -500 else 500
		for _, part in c:GetChildren() do part.CFrame = CFrame.new(0, 3, z) end
		local h = new("Humanoid", "Humanoid", c); h.p.Health = 100; h.p.Died = signal()
		p.p.Character = c
	end
	Players.p.PlayerAdded:Fire(p)
	if not menu then remotes.Play.OnServerEvent:Fire(p) end
	return p
end
local function leave(p)
	Players.p.PlayerRemoving:Fire(p)
	if p.Character then p.p.CharacterRemoving:Fire(p.Character); p.Character:Destroy() end
	p.Parent = nil
end
local function addMap(name, pads)
	local m = new("Model", name, services.ServerStorage.Maps)
	for _, d in pads do local p = new("Part", d[1], m); p.p.CFrame = CFrame.new(d[2], d[3], d[4]); p.p.Size = vec(d[5], d[6], d[7]) end
end
local RaycastParams = { new = function() return {} end }
local function typeofSim(v)
	local m = getmetatable(v)
	return if m == V then "Vector3" elseif m == I then "Instance" else realType(v)
end
--@MODULES
local server, cache = new("Folder", "Server"), {}
for name in SOURCES do new("ModuleScript", name, if name == "Combat" or name == "Flags" or name == "Profiles" or name == "Main" then server else shared) end
local function load(inst)
	local name = inst.Name
	if cache[name] == nil then
		cache[name] = SOURCES[name](inst, game, workspace, Instance, Vector3, CFrame, anyval, Enum, anyval, RaycastParams, task, os, typeofSim, load,
			function(...) warnings += 1; print("WARNUNG", ...) end) or true
	end
	return cache[name]
end

local State = services.ReplicatedStorage.State
local function eq(what, a, b) if a ~= b then failures += 1; print(`FEHLER {what}: erwartet {b}, bekam {a}`) end end
local function put(p, x, y, z) for _, n in { "HumanoidRootPart", "UpperTorso", "Head" } do p.Character[n].CFrame = CFrame.new(x, y, z) end end
local function hpOf(p) return p.Character.Humanoid.Health end
local function wait(s) run(now + s) end
local function phase() return State:GetAttribute("Phase") end
local function shoot(a, b, point)
	local o = a.Character.Head.Position
	local d = b.Character.Head.Position - o
	local l = d.Magnitude
	local pt = point or b.Character.Head.Position
	remotes.Shoot.OnServerEvent:Fire(a, o, vec(d.X / l, d.Y / l, d.Z / l), { pt }, { { b, pt }, { b, pt } })
end

services.ServerStorage.Maps.Stadt:Clone().Parent = services.ServerStorage.Maps
services.ServerStorage.Maps:GetChildren()[4].Name = "Öde Wüste"
new("Model", "SoldatRot", workspace)
task.spawn(load, server.Main)
eq("Import eingesammelt", services.ReplicatedStorage:FindFirstChild("SoldatRot") ~= nil and workspace:FindFirstChild("SoldatRot") == nil, true)
local imported = services.ReplicatedStorage.SoldatRot; imported.Parent = nil -- zuerst ohne Modell spielen
eq("ohne Spieler", phase(), "Waiting")
local idle = join("Ina", true); wait(3); eq("im Menue: keine Runde", phase(), "Waiting"); eq("im Menue: kein Team", idle.Team, nil); eq("Startwerte", idle:GetAttribute("Coins"), 0)
local a, b, c, d = join("Ana"), join("Ben"), join("Cem"), join("Dea")
wait(1.1)
eq("Abstimmung", phase(), "Voting")
remotes.Vote.OnServerEvent:Fire(a, "Stadt"); remotes.Vote.OnServerEvent:Fire(b, "Quatsch"); remotes.Vote.OnServerEvent:Fire(c, 7)
eq("Stimmen", State:GetAttribute("Votes_3"), 1)
wait(16)
eq("Runde", phase(), "Playing"); eq("Map", workspace.Map:GetChildren()[1].Name, "Stadt")
eq("Teams", a.Team ~= b.Team, true); eq("Waffe da", a.Character:FindFirstChild("Gun") ~= nil, true)
eq("im Menue: kein Einstieg", loads[idle], 0); leave(idle)
eq("Uniform an", a.Character:FindFirstChild("Gear") ~= nil, true)
put(a, 0, 3, 0); put(b, 0, 3, -50)
table.clear(sent); shoot(a, b); eq("Schutz haelt", hpOf(b), 100)
for _, m in sent do if m[1] == "HitMarker" then eq("kein Trefferzeichen bei Schutz", 1, 0) end end
wait(4)
shoot(a, b); eq("Sturmgewehr 20", hpOf(b), 80)
local hurt = 0; for _, m in sent do if m[1] == "Hurt" then hurt += 1; eq("Richtung geht an den Getroffenen", m[2], b) end end; eq("Trefferrichtung", hurt, 1)
shoot(a, b); eq("zu schnell", hpOf(b), 80)
wait(1); wall = true; shoot(a, b); wall = false; eq("Wand", hpOf(b), 80)
wait(1); shoot(a, c); eq("eigenes Team", hpOf(c), 100)
wait(1); shoot(a, b, vec(0 / 0, 0, 0)); eq("NaN", hpOf(b), 80)
remotes.Shoot.OnServerEvent:Fire(a, 1, nil, "x"); remotes.Shoot.OnServerEvent:Fire(a)
for i = 1, 4 do wait(1); shoot(a, b) end
eq("ausgeschaltet", hpOf(b), 0); eq("Statistik", a.leaderstats["Abschüsse"].Value, 1); eq("Muenzen", a:GetAttribute("Coins"), 10); eq("Abschuesse gesamt", a:GetAttribute("Kills"), 1)
eq("keine Punkte fuer Abschuesse", State:GetAttribute("ScoreRed"), 0)
local before = loads[b]
wait(4.5); eq("noch draussen", loads[b], before)
wait(1); eq("nach 5 s zurueck", loads[b], before + 1); eq("volle HP", hpOf(b), 100)
-- Schrotflinte: zwei Kugeln im selben Gegner zaehlen einmal
remotes.SetLoadout.OnServerEvent:Fire(b, { Weapon = "Shotgun", Magazine = "BigMag" })
put(a, 0, 3, 0); put(b, 0, 3, -30); wait(1); shoot(b, a); eq("Schrotflinte 20", hpOf(a), 80)
for i = 1, 14 do wait(1); a.Character.Humanoid.Health = 100; shoot(b, a) end
wait(1); shoot(b, a); eq("Magazin leer", hpOf(a), 80)
remotes.Reload.OnServerEvent:Fire(b); wait(1); shoot(b, a); eq("laedt noch", hpOf(a), 80)
wait(3); shoot(b, a); eq("nachgeladen", hpOf(a), 60)
-- Flaggen (Stadt: Rot bei z=-146, Blau bei z=146)
put(b, 60, 3, 60); put(a, 0, 3, 146); wait(0.3)
eq("genommen", State:GetAttribute("FlagBlue"), "Carried")
a.Character.Humanoid.Health = 0; wait(0.3); eq("Traeger raus", State:GetAttribute("FlagBlue"), "Dropped")
wait(21); eq("nach 20 s heim", State:GetAttribute("FlagBlue"), "Home")
put(a, 0, 3, 146); wait(0.3); put(a, 0, -80, 60); wait(0.4)
eq("Absturz loest Wiedereinstieg aus", hpOf(a), 0); wait(6)
put(a, 0, 3, 146); wait(0.3); put(a, 900, 3, 900); wait(0.2); a.Character.Humanoid.Health = 0; wait(0.3)
eq("ueber dem Abgrund: direkt heim", State:GetAttribute("FlagBlue"), "Home"); wait(6)
put(d, 0, 3, -146); wait(0.3); eq("Rot genommen", State:GetAttribute("FlagRed"), "Carried")
put(d, 0, 3, 20); wait(0.3); leave(d); wait(0.3); eq("Traeger verlaesst Spiel", State:GetAttribute("FlagRed"), "Dropped")
put(c, 0, 3, 20); wait(0.3); eq("Zurueckgeholt", State:GetAttribute("FlagRed"), "Home")
b.Character.Humanoid.Health = 0; wait(0.3)
local loadsB = loads[b]
for i = 1, 3 do
	put(a, 0, 3, 146); wait(0.3); put(a, 0, 3, -146); wait(0.3)
	eq("Punkt " .. i, State:GetAttribute("ScoreRed"), i)
end
eq("Muenzen fuer Flaggen und Sieg", a:GetAttribute("Coins"), 10 + 150 + 50); eq("Verlierer ohne Sieg", b:GetAttribute("Wins"), 0)
remotes.Buy.OnServerEvent:Fire(a, "Tiger"); eq("zu teuer", a:GetAttribute("Look"), "Standard")
remotes.SetLook.OnServerEvent:Fire(a, "Wald"); eq("gehoert nicht", a:GetAttribute("Look"), "Standard"); remotes.Buy.OnServerEvent:Fire(a, nil); remotes.Buy.OnServerEvent:Fire(a, { 1 })
remotes.Buy.OnServerEvent:Fire(a, "Wald"); eq("gekauft", a:GetAttribute("Look"), "Wald"); eq("bezahlt", a:GetAttribute("Coins"), 60); eq("Besitz", a:GetAttribute("Owned"), "Standard,Wald")
eq("Ergebnis", phase(), "Result"); eq("Sieger", State:GetAttribute("Winner"), "Red")
wait(7); eq("kein Einstieg nach Rundenende", loads[b], loadsB)
wait(2); eq("naechste Abstimmung", phase(), "Voting"); eq("Map weg", #workspace.Map:GetChildren(), 0); eq("Flaggen weg", #workspace.Flags:GetChildren(), 0)
wait(16); eq("zweite Runde", phase(), "Playing"); eq("Punkte zurueck", State:GetAttribute("ScoreRed"), 0); eq("neue Uniform getragen", a.Character:GetAttribute("Look"), "Wald")
imported.Parent = services.ReplicatedStorage; local late = join("Eli"); wait(1); eq("Nachzuegler spielt mit", loads[late], 1)
if late.Team.Name ~= "Red" then imported.Parent = nil; new("Model", "SoldatBlau", services.ReplicatedStorage); remotes.SetLoadout.OnServerEvent:Fire(late, "AK|None|None|None") end
eq("kleinere Waffe am Modell", late.Team.Name == "Blue" or late.Character.Gun.p.scaled == 0.8, true)
eq("mit Modell keine Einzelteile", late.Team.Name == "Blue" or late.Character:FindFirstChild("Gear") == nil, true)
wait(480); eq("Zeit um", phase(), "Result"); eq("Unentschieden", State:GetAttribute("Winner"), "Draw")
for _, p in Players:GetPlayers() do leave(p) end
wait(60); eq("leer", phase(), "Waiting")
-- Fortschritt bleibt nach dem Verlassen erhalten, auch in der Rangliste
eq("Rangliste", string.find(State:GetAttribute("Board_Flags"), "1:3:Ana") ~= nil or string.find(State:GetAttribute("Board_Flags"), "%d+:3:Ana") ~= nil, true)
a = join("Ana", true); wait(1); eq("Muenzen gespeichert", a:GetAttribute("Coins"), 60); eq("Uniform gespeichert", a:GetAttribute("Look"), "Wald"); eq("gesichert", a:GetAttribute("Unsaved"), false)
-- Allein gibt es keine Muenzen, ausser in Studio
remotes.Play.OnServerEvent:Fire(a); wait(1.1); remotes.Vote.OnServerEvent:Fire(a, "Stadt"); wait(17); eq("allein in der Runde", phase(), "Playing")
local home, goal = if a.Team.Name == "Red" then -146 else 146, if a.Team.Name == "Red" then 146 else -146
local function score() put(a, 0, 3, goal); wait(0.3); put(a, 0, 3, home); wait(0.3) end
score(); eq("allein keine Muenzen", a:GetAttribute("Coins"), 60); studio = true; score(); eq("in Studio schon", a:GetAttribute("Coins"), 110)
-- Server faehrt herunter
local coins = a:GetAttribute("Coins"); for _, f in closers do task.spawn(f) end; wait(1); eq("beim Beenden gespeichert", disk.Profile_v1["Player_" .. a.UserId].Coins, coins); leave(a); wait(30)
-- Speicher faellt aus: spielbar, aber nichts wird ueberschrieben
broken = true; a = join("Ana", true); wait(10); eq("Ausfall gemeldet", a:GetAttribute("Unsaved"), true); eq("Ausfall: leer", a:GetAttribute("Coins"), 0)
broken = false; remotes.SetLook.OnServerEvent:Fire(a, "Standard"); leave(a); wait(2); eq("alter Stand bleibt", disk.Profile_v1["Player_" .. ids.Ana].Coins, coins)
print(if failures == 0 and warnings == 0 then "Simulation ok" else `{failures} Fehler, {warnings} Warnungen`)
if failures > 0 then error("Simulation fehlgeschlagen") end
