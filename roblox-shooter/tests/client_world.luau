local MODE = ...
local TOUCH = MODE == "handy"
local MESHES = {}
local SOURCES, MAPS, now, queue, failures = {}, {}, 1000, {}, 0
local realType = typeof
local function fail(...) failures += 1; print("FEHLER", ...) end
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then fail(err, "\n" .. debug.traceback(co)) end
end
local task = {}
function task.wait(s) table.insert(queue, { now + (s or 0.03), coroutine.running() }); return coroutine.yield() end
function task.delay(s, f, ...) assert(type(f) == "function"); table.insert(queue, { now + s, coroutine.create(f), ... }) end
function task.spawn(f, ...) resume(coroutine.create(f), ...) end
local os = { clock = function() return now end }

-- Rechentypen ---------------------------------------------------------------
local types = {}
local function class(name) local m = {}; types[m] = name; return m end
local V3, V2, CF = class("Vector3"), class("Vector2"), class("CFrame")
local function num(...) for _, v in { ... } do assert(type(v) == "number" and v == v, "Zahl erwartet, bekam " .. tostring(v)) end end
local function v3(x, y, z) x, y, z = x or 0, y or 0, z or 0; num(x, y, z); return setmetatable({ X = x, Y = y, Z = z }, V3) end
local function dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
local function cross(a, b) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
V3.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(dot(v, v)) elseif k == "Unit" then return v / v.Magnitude
	elseif k == "Cross" then return cross elseif k == "Dot" then return dot
	elseif k == "Lerp" then return function(a, b, t) return a + (b - a) * t end end
	error("Vector3 hat kein " .. tostring(k))
end
V3.__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V3.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return v3(a.X * b, a.Y * b, a.Z * b) end
V3.__div = function(a, b) return v3(a.X / b, a.Y / b, a.Z / b) end
local Vector3 = { new = v3, zero = v3(), zAxis = v3(0, 0, 1) }
local function v2(x, y) num(x, y); return setmetatable({ X = x, Y = y }, V2) end
V2.__index = { Lerp = function(a, b, t) return v2(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t) end }
V2.__mul = function(a, b) return v2(a.X * b, a.Y * b) end
local Vector2 = { new = v2, zero = v2(0, 0) }

local function cf(p, r) return setmetatable({ p = p, r = r }, CF) end -- r: 9 Zahlen zeilenweise
local ID = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function rot(r, v) return v3(r[1] * v.X + r[2] * v.Y + r[3] * v.Z, r[4] * v.X + r[5] * v.Y + r[6] * v.Z, r[7] * v.X + r[8] * v.Y + r[9] * v.Z) end
local function mul(a, b)
	local o = {}
	for i = 0, 2 do for j = 1, 3 do o[i * 3 + j] = a[i * 3 + 1] * b[j] + a[i * 3 + 2] * b[3 + j] + a[i * 3 + 3] * b[6 + j] end end
	return o
end
local function transpose(r) return { r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] } end
local cfm = {}
function cfm.GetComponents(c) return c.p.X, c.p.Y, c.p.Z, table.unpack(c.r) end
function cfm.ToObjectSpace(a, b) local t = transpose(a.r); return cf(rot(t, b.p - a.p), mul(t, b.r)) end
function cfm.Inverse(a) local t = transpose(a.r); return cf(rot(t, -a.p), t) end
function cfm.PointToObjectSpace(a, v) return rot(transpose(a.r), v - a.p) end
function cfm.VectorToObjectSpace(a, v) return rot(transpose(a.r), v) end
function cfm.Lerp(a, b, t) return cf(a.p:Lerp(b.p, t), if t < 0.5 then a.r else b.r) end
CF.__index = function(c, k)
	if cfm[k] then return cfm[k] end
	local r = c.r
	if k == "Position" then return c.p elseif k == "Rotation" then return cf(v3(), r)
	elseif k == "RightVector" then return v3(r[1], r[4], r[7]) elseif k == "UpVector" then return v3(r[2], r[5], r[8])
	elseif k == "LookVector" then return v3(-r[3], -r[6], -r[9]) end
	error("CFrame hat kein " .. tostring(k))
end
CF.__mul = function(a, b) if getmetatable(b) == V3 then return a.p + rot(a.r, b) end return cf(a.p + rot(a.r, b.p), mul(a.r, b.r)) end
CF.__add = function(a, v) return cf(a.p + v, a.r) end
local function lookAlong(p, d)
	local back = -(d.Unit)
	local right = cross(v3(0, 1, 0), back)
	right = if right.Magnitude < 1e-4 then v3(1, 0, 0) else right.Unit
	local up = cross(back, right)
	return cf(p, { right.X, up.X, back.X, right.Y, up.Y, back.Y, right.Z, up.Z, back.Z })
end
local CFrame = {
	identity = cf(v3(), ID),
	new = function(x, y, z, ...) if getmetatable(x) == V3 then return cf(x, ID) end return cf(v3(x, y, z), if ... then { ... } else ID) end,
	Angles = function(x, y, z)
		num(x, y, z)
		local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
		return cf(v3(), mul(mul({ 1, 0, 0, 0, cx, -sx, 0, sx, cx }, { cy, 0, sy, 0, 1, 0, -sy, 0, cy }), { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }))
	end,
	lookAt = function(a, b) return lookAlong(a, b - a) end,
	lookAlong = lookAlong,
	fromMatrix = function(p, x, y, z)
		for _, d in { x, y, z } do assert(math.abs(d.Magnitude - 1) < 1e-3, "Achse nicht normiert") end
		assert(cross(x, y).X * z.X + cross(x, y).Y * z.Y + cross(x, y).Z * z.Z > 0.99, "Achsen gespiegelt oder schief")
		return cf(p, { x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z })
	end,
	fromAxisAngle = function(a, w)
		num(w); assert(math.abs(a.Magnitude - 1) < 1e-3)
		local c, s, k = math.cos(w), math.sin(w), 1 - math.cos(w)
		return cf(v3(), { c + a.X * a.X * k, a.X * a.Y * k - a.Z * s, a.X * a.Z * k + a.Y * s, a.Y * a.X * k + a.Z * s, c + a.Y * a.Y * k, a.Y * a.Z * k - a.X * s, a.Z * a.X * k - a.Y * s, a.Z * a.Y * k + a.X * s, c + a.Z * a.Z * k })
	end,
}
local function simple(name, ...)
	local m, names = class(name), { ... }
	m.__index = function(_, k) error(name .. " hat kein " .. tostring(k)) end
	return function(...)
		local o = {}
		for i, n in names do o[n] = select(i, ...); if o[n] == nil then error(name .. ": Wert fehlt") end end
		return setmetatable(o, m)
	end, m
end
local c3 = simple("Color3", "R", "G", "B")
local colorMeta = getmetatable(c3(0, 0, 0))
colorMeta.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
colorMeta.__index = { Lerp = function(a, b, t) return c3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end }
local Color3 = { new = function(r, g, b) return c3(r or 0, g or 0, b or 0) end, fromRGB = function(r, g, b) return c3(r / 255, g / 255, b / 255) end }
local udim, ud2 = simple("UDim", "Scale", "Offset"), simple("UDim2", "X", "Y")
local UDim = { new = udim }
local UDim2 = {
	new = function(a, b, c, d) num(a, b, c, d); return ud2(udim(a, b), udim(c, d)) end,
	fromScale = function(a, b) num(a, b); return ud2(udim(a, 0), udim(b, 0)) end,
	fromOffset = function(a, b) num(a, b); return ud2(udim(0, a), udim(0, b)) end,
}
local NumberSequenceKeypoint = { new = simple("NumberSequenceKeypoint", "Time", "Value") }
local ns, cs, nr = simple("NumberSequence", "K"), simple("ColorSequence", "K"), simple("NumberRange", "Min", "Max")
local NumberSequence = { new = function(k) assert(type(k) == "table" and k[1].Time == 0 and k[#k].Time == 1, "Folge muss von 0 bis 1 gehen"); return ns(k) end }
local ColorSequence = { new = cs }
local NumberRange = { new = function(a, b) assert(a <= (b or a)); return nr(a, b or a) end }
local enumMeta = class("EnumItem")
local Enum = setmetatable({}, { __index = function(_, e)
	local items = API.enums[e] or error("Enum fehlt: " .. e)
	return setmetatable({}, { __index = function(_, i)
		if not items[i] then error(`Enum.{e}.{i} gibt es nicht`) end
		return setmetatable({ Name = i, Enum = e, Value = 200 }, enumMeta)
	end })
end })
enumMeta.__eq = function(a, b) return a.Name == b.Name and a.Enum == b.Enum end

-- Objekte ---------------------------------------------------------------------
local function signal()
	local s = { list = {} }
	function s:Connect(f) assert(type(f) == "function"); table.insert(s.list, f) end
	function s:Fire(...) for _, f in s.list do task.spawn(f, ...) end end
	return s
end
local function lookup(className, kind, key)
	while className do
		local c = API.classes[className] or error("Klasse fehlt: " .. className)
		if c[kind][key] then return c[kind][key] end
		className = c.parent
	end
	return nil
end
local INST, methods = class("Instance"), {}
local function isA(name, want) while name do if name == want then return true end; name = API.classes[name].parent end return false end
local DEFAULT = { number = 0, boolean = false, string = "", ContentId = "" }
INST.__index = function(o, k)
	local p = rawget(o, "p")
	if k == "Position" and isA(p.ClassName, "BasePart") then return o.CFrame.Position end
	if p.ClassName == "Bone" and (k == "WorldCFrame" or k == "WorldPosition") then
		local up = p.Parent
		local at = (if up.ClassName == "Bone" then up.WorldCFrame else up.CFrame) * o.CFrame
		return if k == "WorldPosition" then at.Position else at
	end
	if p.values[k] ~= nil then return p.values[k] end
	if k == "ClassName" then return p.ClassName elseif k == "Parent" then return p.Parent end
	if methods[k] and lookup(p.ClassName, "funcs", k) then return methods[k] end
	for _, c in p.kids do if c.Name == k then return c end end
	local t = lookup(p.ClassName, "props", k)
	if not t then error(`{p.ClassName} "{p.values.Name}" hat kein {tostring(k)}`, 2) end
	if string.find(t, "Signal") or string.find(t, "Event") or string.find(t, "Connection") then p.values[k] = signal(); return p.values[k] end
	if t == "CFrame" then return CFrame.identity elseif t == "Vector3" then return v3() end
	return DEFAULT[t]
end
local MATCH = { number = "number", boolean = "boolean", string = "string", ContentId = "string" }
INST.__newindex = function(o, k, v)
	local p = rawget(o, "p")
	if p.dead and k ~= "Parent" then error(`{p.values.Name} ist schon zerstoert ({k})`, 2) end
	if k == "Parent" then
		if p.dead and v then error("Parent eines zerstoerten Objekts", 2) end
		if p.Parent then local ks = p.Parent.p.kids; table.remove(ks, table.find(ks, o)) end
		p.Parent = v
		if v then table.insert(v.p.kids, o) end
		return
	end
	local t = lookup(p.ClassName, "props", k) or error(`{p.ClassName} hat keine Eigenschaft {k}`, 2)
	local got = types[getmetatable(v)] or type(v)
	if v ~= nil then
		local want = MATCH[t] or t
		if got == "EnumItem" then got = "Enum" .. v.Enum end
		if got ~= "Instance" and got ~= want then error(`{p.ClassName}.{k}: {want} erwartet, bekam {got}`, 2) end
		if got == "number" and v ~= v then error(k .. " ist NaN", 2) end
	end
	if k == "Position" and isA(p.ClassName, "BasePart") then p.values.CFrame = cf(v, o.CFrame.r) else p.values[k] = v end
end
local function new(className, name, parent)
	assert(API.classes[className], "Klasse fehlt: " .. tostring(className))
	local o = setmetatable({ p = { ClassName = className, kids = {}, attr = {}, values = { Name = name or className } } }, INST)
	if parent then o.Parent = parent end
	return o
end
local Instance = { new = function(c) return new(c) end }
function methods:IsA(c) return isA(self.ClassName, c) end
function methods:GetChildren() return table.clone(self.p.kids) end
function methods:GetDescendants() local r = {}; local function go(o) for _, c in o.p.kids do table.insert(r, c); go(c) end end; go(self); return r end
function methods:FindFirstChild(n) for _, c in self.p.kids do if c.Name == n then return c end end return nil end
function methods:WaitForChild(n) return assert(self:FindFirstChild(n), "WaitForChild haengt: " .. n) end
function methods:FindFirstChildOfClass(n) for _, c in self.p.kids do if c.ClassName == n then return c end end return nil end
function methods:FindFirstAncestorOfClass(n) local o = self.Parent; while o do if o.ClassName == n then return o end; o = o.Parent end return nil end
function methods:Destroy() for _, c in self:GetChildren() do c:Destroy() end; self.Parent = nil; self.p.dead = true end
function methods:ClearAllChildren() for _, c in self:GetChildren() do c:Destroy() end end
function methods:Clone()
	local o = new(self.ClassName); o.p.values = table.clone(self.p.values)
	for _, c in self.p.kids do c:Clone().Parent = o end
	return o
end
function methods:SetAttribute(k, v) self.p.attr[k] = v; if self.p["on" .. k] then self.p["on" .. k]:Fire() end end
function methods:GetAttribute(k) return self.p.attr[k] end
function methods:GetAttributeChangedSignal(k) self.p["on" .. k] = self.p["on" .. k] or signal(); return self.p["on" .. k] end
function methods:GetPropertyChangedSignal() return signal() end
function methods:GetServerTimeNow() return now end
function methods:GetScale() return self.p.scale or 1 end
function methods:ScaleTo(k)
	num(k); local f = k / self:GetScale(); self.p.scale = k
	for _, o in self:GetDescendants() do
		if o:IsA("BasePart") then o.Size = o.Size * f; o.CFrame = cf(o.CFrame.p * f, o.CFrame.r) elseif o:IsA("Bone") then o.CFrame = cf(o.CFrame.p * f, o.CFrame.r) end
	end
end
function methods:PivotTo(at)
	local first = nil
	for _, o in self:GetDescendants() do if o:IsA("BasePart") then first = first or o.CFrame:Inverse(); o.CFrame = at * (first * o.CFrame) end end
end
function methods:GetBoundingBox()
	local at, low, high = self.PrimaryPart.CFrame, v3(1e9, 1e9, 1e9), v3(-1e9, -1e9, -1e9)
	for _, o in self:GetDescendants() do if o:IsA("BasePart") then
		local p, s = at:PointToObjectSpace(o.Position), o.Size / 2
		low = v3(math.min(low.X, p.X - s.X), math.min(low.Y, p.Y - s.Y), math.min(low.Z, p.Z - s.Z)); high = v3(math.max(high.X, p.X + s.X), math.max(high.Y, p.Y + s.Y), math.max(high.Z, p.Z + s.Z))
	end end
	return at * CFrame.new((low + high) / 2), high - low
end
function methods:Play() end
function methods:Emit(n) num(n) end
function methods:SetCoreGuiEnabled() end
local sent = {}
function methods:FireServer(...) table.insert(sent, { self.Name, ... }) end

local services = {}
local game = { GetService = function(_, n) if not services[n] then services[n] = new(n, n) end return services[n] end }
local workspace, Players, RS = game:GetService("Workspace"), game:GetService("Players"), game:GetService("ReplicatedStorage")
local Run, Input = game:GetService("RunService"), game:GetService("UserInputService")
new("Folder", "Map", workspace); new("Folder", "Flags", workspace)
local camera = new("Camera", "Camera", workspace)
camera.p.values.ViewportSize = v2(1280, 720); camera.p.values.FieldOfView = 70
workspace.p.values.CurrentCamera = camera
Input.p.values.TouchEnabled = TOUCH; Input.p.values.KeyboardEnabled = not TOUCH
local bound = {}
function methods:BindToRenderStep(_, priority, f) num(priority); table.insert(bound, f) end
local State, Shared, Remotes = new("Configuration", "State", RS), new("Folder", "Shared", RS), new("Folder", "Remotes", RS)
for _, n in { "Play", "Buy", "SetLook", "Shoot", "Reload", "SetLoadout", "Vote", "Hurt", "Equip", "AmmoSync", "ShotFx", "HitMarker", "Feed" } do new("RemoteEvent", n, Remotes) end
function methods:GetPlayers() return self:GetChildren() end
function methods:GetPlayerFromCharacter(m) for _, p in Players:GetChildren() do if p.Character == m then return p end end return nil end
function methods:AddItem(o, s) num(s); task.delay(s, function() if not o.p.dead then o:Destroy() end end) end
local rayHit = nil
function methods:BulkMoveTo(parts, frames, mode)
	assert(self.ClassName == "Workspace" and #parts == #frames and mode)
	for i, p in parts do p.CFrame = frames[i] end
end
function methods:Raycast(from, offset, params)
	assert(getmetatable(from) == V3 and getmetatable(offset) == V3 and params)
	return rayHit
end
local function makePlayer(name, team, color)
	local p = new("Player", name, Players)
	p.Team = team; p.p.values.DisplayName = name
	p.p.values.TeamColor = { Color = color }; p.p.values.UserId = #Players:GetPlayers()
	return p
end
-- Masse einer R15-Figur: x, y, z der Mitte (y ab Huefte), Breite, Hoehe, Tiefe
local BODY = {
	HumanoidRootPart = { 0, 0, 0, 2, 2, 1 }, Head = { 0, 1.55, 0, 1.2, 1.2, 1.2 }, UpperTorso = { 0, 0.2, 0, 2, 1.6, 1 }, LowerTorso = { 0, -0.8, 0, 2, 0.4, 1 },
	LeftUpperArm = { -1.5, 0.4, 0, 1, 1.2, 1 }, RightUpperArm = { 1.5, 0.4, 0, 1, 1.2, 1 }, LeftLowerArm = { -1.5, -0.35, 0, 1, 1.05, 1 }, RightLowerArm = { 1.5, -0.35, 0, 1, 1.05, 1 },
	LeftHand = { -1.5, -0.95, 0, 1, 0.3, 1 }, RightHand = { 1.5, -0.95, 0, 1, 0.3, 1 }, LeftUpperLeg = { -0.5, -1.4, 0, 1, 1.2, 1 }, RightUpperLeg = { 0.5, -1.4, 0, 1, 1.2, 1 },
	LeftLowerLeg = { -0.5, -2.2, 0, 1, 1.2, 1 }, RightLowerLeg = { 0.5, -2.2, 0, 1, 1.2, 1 }, LeftFoot = { -0.5, -2.85, 0, 1, 0.3, 1 }, RightFoot = { 0.5, -2.85, 0, 1, 0.3, 1 },
}
local function spawnCharacter(p, at)
	local m = new("Model", p.Name, workspace)
	for n, d in BODY do
		local part = new("Part", n, m); part.Size = if n == "Head" then v3(1.14, 1.14, 1.14) else v3(d[4] * 0.7, d[5] * 1.05, d[6] * 0.8)
		part.CFrame = CFrame.new(at + v3(d[1] * 0.7, d[2] * 1.05 - 1.5, d[3])) -- Massstab aus Uniform.description
	end
	for _, j in { { "UpperTorso", "Head" }, { "LowerTorso", "UpperTorso" }, { "HumanoidRootPart", "LowerTorso" } } do
		local motor = new("Motor6D", j[2], m[j[2]]); motor.Part0 = m[j[1]]; motor.Part1 = m[j[2]]
	end
	new("Humanoid", "Humanoid", m).Health = 100
	new("Highlight", "TeamOutline", m)
	p.Character = m
	return m
end
local red, blue = new("Team", "Red"), new("Team", "Blue")
local me, foe = makePlayer("Ich", red, Color3.new(1, 0, 0)), makePlayer("Gegner", blue, Color3.new(0, 0, 1))
new("PlayerGui", "PlayerGui", me)
Players.p.values.LocalPlayer = me
local RaycastParams = { new = function() return new("RaycastParams") end }
API.classes.RaycastParams = { parent = nil, props = { FilterType = "EnumRaycastFilterType", FilterDescendantsInstances = "table", Name = "string" }, funcs = {} }
local function typeofSim(v) return types[getmetatable(v)] or realType(v) end
--@SKRIPTE
local Client, cache = new("Folder", "Client"), {}
for name, s in SOURCES do new("ModuleScript", name, if s[1] == "client" then Client else Shared) end
local function load(inst)
	if cache[inst.Name] == nil then
		cache[inst.Name] = SOURCES[inst.Name][2](inst, game, workspace, Instance, Enum, task, os, typeofSim, load, print,
			Vector3, Vector2, CFrame, Color3, UDim, UDim2, NumberSequence, NumberSequenceKeypoint, NumberRange, ColorSequence, RaycastParams) or true
	end
	return cache[inst.Name]
end
local function eq(what, a, b) if a ~= b then fail(`{what}: erwartet {b}, bekam {a}`) end end
local function near(what, a, b) if math.abs(a - b) > 0.02 then fail(`{what}: erwartet {b}, bekam {a}`) end end
local function frames(seconds, dt)
	dt = dt or 1 / 60
	for _ = 1, math.ceil(seconds / dt) do
		now += dt
		for i = #queue, 1, -1 do
			local e = queue[i]
			if e[1] <= now then table.remove(queue, i); resume(e[2], table.unpack(e, 3)) end
		end
		for _, f in bound do task.spawn(f, dt) end
		Run.PreRender:Fire(dt); Run.RenderStepped:Fire(dt); Run.Heartbeat:Fire(dt)
	end
end
local function phase(name, seconds) State:SetAttribute("EndsAt", now + seconds); State:SetAttribute("Phase", name) end
local function fire(remote, ...) Remotes[remote].OnClientEvent:Fire(...) end
local function press(kind, key, down)
	local input = { UserInputType = Enum.UserInputType[kind], KeyCode = Enum.KeyCode[key or "Z"] }
	Input[if down then "InputBegan" else "InputEnded"]:Fire(input, false)
end
local function count(remote) local n = 0; for _, m in sent do if m[1] == remote then n += 1 end end return n end
local function gui(name) return me.PlayerGui:FindFirstChild(name) end
local function find(root, text) for _, o in root:GetDescendants() do if (o:IsA("TextLabel") or o:IsA("TextButton")) and o.Text == text then return o end end return nil end

task.spawn(load, Client.Main)
local Gun, Weapons, ShotRules, GunModel = load(Client.Gun), load(Shared.Weapons), load(Shared.ShotRules), load(Shared.GunModel)
frames(0.2)
-- So koennte Studio das Modell importieren: gedreht, anders skaliert, Knochen mit eigener Ausrichtung und einem Huellknochen
local TWIST = CFrame.Angles(0.4, 1.1, -0.7)
local PARENT = { UpperTorso = "LowerTorso", Head = "UpperTorso" }
for _, s in { "Left", "Right" } do
	PARENT[s .. "UpperArm"], PARENT[s .. "LowerArm"], PARENT[s .. "Hand"] = "UpperTorso", s .. "UpperArm", s .. "LowerArm"
	PARENT[s .. "UpperLeg"], PARENT[s .. "LowerLeg"], PARENT[s .. "Foot"] = "LowerTorso", s .. "UpperLeg", s .. "LowerLeg"
end
local Rest = load(Shared.SoldierRest)
local function importModel(name)
	local model = new("Model", name); local mesh = new("MeshPart", name, model); mesh.CFrame = CFrame.new(7, 2, -3)
	local shell = new("Bone", "Armature", mesh); shell.CFrame = CFrame.Angles(0, 1.57, 0)
	local at = CFrame.new(3, 1, 9) * CFrame.Angles(0.2, 2.2, 0.1)
	local made = {}
	local function make(n)
		if made[n] then return made[n] end
		local up = if PARENT[n] then make(PARENT[n]) else shell
		local b = new("Bone", "Soldat_" .. n, up); made[n] = b
		b.CFrame = up.WorldCFrame:ToObjectSpace(at * CFrame.new(Rest.Joints[n] * 3.57) * TWIST)
		return b
	end
	for n in Rest.Joints do make(n) end
	model.Parent = RS
	return model
end
-- Waffen.glb mit verdrehter Lage und anderer Groesse, wie nach einem beliebigen Import
local function importGuns()
	local model = new("Model", "Waffen"); local at = CFrame.new(12, 3, -8) * CFrame.Angles(0.3, 1.9, -0.2)
	for name, m in MESHES do
		local p = new("MeshPart", name, model); p.MeshId = name; p.Size = v3(m[4], m[5], m[6]) * 2.3; p.CFrame = at * CFrame.new(v3(m[1], m[2], m[3]) * 2.3)
		new("SurfaceAppearance", name, p)
	end
	model.Parent = RS
end
local function dump(id, o)
	print(table.concat({ "TEIL", id, if o.ClassName == "MeshPart" then "Mesh:" .. o.MeshId elseif o.Shape == nil then "Block" else o.Shape.Name, if o.Material then o.Material.Name else "Plastic", (o.Color or Color3.new(1, 1, 1)).R, (o.Color or Color3.new(1, 1, 1)).G, (o.Color or Color3.new(1, 1, 1)).B,
		o.Size.X, o.Size.Y, o.Size.Z, o.CFrame:GetComponents() }, " "))
end
if MODE == "menue" then -- gibt jede Menueseite aus (Oberflaeche und Raum dahinter), fuer tools/vorschau/menue.js
	importGuns(); importModel("SoldatRot"); phase("Playing", 201)
	for k, n in { Coins = 640, Flags = 23, Kills = 187, Wins = 12, Owned = "Standard,Wald,Nacht", Look = "Wald" } do me:SetAttribute(k, n) end; me.DisplayName = "Dein Name"; me.Name = "Dein Name"; me.UserId = 1; foe.Name = "Gast"
	State:SetAttribute("Board_Flags", "11:64:Spieler_A|12:51:Spieler_B|13:47:Spieler_C|14:31:Spieler_D|15:19:Spieler_E|16:14:Spieler_F|17:8:Spieler_G|18:3:Spieler_H")
	local function button(name) for _, o in gui("Menu"):GetDescendants() do if o.ClassName == "TextButton" and (o.Text == name or (o.Text == "" and find(o, name))) then local p = o; while p.ClassName ~= "ScreenGui" and p.p.values.Visible ~= false do p = p.Parent end; if p.ClassName == "ScreenGui" then return o end end end end
	local room = workspace.Showroom; local back = CFrame.new(0, 300, 6000):Inverse()
	local function shape(id, o) print(table.concat({ "TEIL", id, if o.ClassName == "MeshPart" then "Mesh:" .. o.MeshId else if o.Shape then o.Shape.Name else "Block", if o.Material then o.Material.Name else "Plastic", (o.Color or Color3.new(1, 1, 1)).R, (o.Color or Color3.new(1, 1, 1)).G, (o.Color or Color3.new(1, 1, 1)).B, o.Size.X, o.Size.Y, o.Size.Z, (back * o.CFrame):GetComponents() }, " ")) end
	local W, H = 1280, 720; camera.p.values.ViewportSize = v2(W, H)
	for _, view in { { "Start" }, { "Waffen" }, { "Aussehen" }, { "Shop", "Tiger" }, { "Rangliste" } } do
		local id = view[1]; button(id).Activated:Fire(); if view[2] then button(view[2]).Activated:Fire() end; frames(3)
		print(table.concat({ "KAMERA", id, camera.FieldOfView, (back * camera.CFrame):GetComponents() }, " ")); print("MUSTER\t" .. id .. "\t" .. room.Doll:GetAttribute("Look"))
		for _, o in room:GetDescendants() do if o:IsA("BasePart") and o.ClassName ~= "Bone" and (o.Transparency or 0) < 1 and o.Parent.Name ~= "Soldier" then shape(id, o) end end
		for _, b in room.Doll.Soldier:GetDescendants() do if b:IsA("Bone") and b.Name ~= "Armature" then print(table.concat({ "KNOCHEN", id, b.Name, (back * b.WorldCFrame * TWIST:Inverse()):GetComponents() }, " ")) end end
		for _, l in room:GetDescendants() do if l.ClassName == "SpotLight" or l.ClassName == "PointLight" then local c = back * l.Parent.CFrame; local p, d = c.Position, c.LookVector; print(table.concat({ "LICHT", id, p.X, p.Y, p.Z, d.X, d.Y, d.Z, l.Color.R, l.Color.G, l.Color.B, l.Brightness, l.p.values.Angle or 0 }, " ")) end end
		local function walk(o, x, y, w, h)
			for _, c in o:GetChildren() do if c:IsA("GuiObject") and c.p.values.Visible ~= false then
				local q = c.p.values; local s, p, a = c.Size, c.Position, c.AnchorPoint; local cw, ch = s.X.Scale * w + s.X.Offset, s.Y.Scale * h + s.Y.Offset
				local cx = x + (if p then p.X.Scale * w + p.X.Offset else 0) - (if a then a.X else 0) * cw; local cy = y + (if p then p.Y.Scale * h + p.Y.Offset else 0) - (if a then a.Y else 0) * ch
				local bg, fg, corner, fade = c.BackgroundColor3, q.TextColor3, c:FindFirstChildOfClass("UICorner"), c:FindFirstChildOfClass("UIGradient")
				print(table.concat({ "GUI", id, cx, cy, cw, ch, if bg then `{bg.R},{bg.G},{bg.B}` else "-", c.p.values.BackgroundTransparency or 0, if fg then `{fg.R},{fg.G},{fg.B}` else "-", q.TextSize or 0, if q.TextXAlignment then q.TextXAlignment.Name else "Center", if corner then corner.CornerRadius.Offset else 0, if fade then 1 else 0, if q.TextWrapped then 1 else 0, q.Text or "" }, "\t"))
				walk(c, cx, cy, cw, ch)
			end end
		end
		walk(gui("Menu"), 0, 0, W, H)
	end
	return
end
if MODE == "waffen" then -- gibt die Waffen im Kameraraum aus, fuer tools/vorschau
	spawnCharacter(me, v3(0, 5, 0)); camera.CFrame = CFrame.identity; phase("Playing", 9); importGuns()
	for _, text in { "M4|None|None|None", "M4|Silencer|BigMag|Scope", "AK|None|None|None", "Shotgun|None|None|None", "Sniper|None|None|None", "Deagle|None|None|None", "Deagle|Silencer|BigMag|Scope" } do
		fire("Equip", text, 9); frames(1)
		for _, o in camera.Gun:GetChildren() do
			if o.Transparency < 1 then
				dump(text, o)
			end
		end
		press("MouseButton2", nil, true); frames(1) -- dieselbe Waffe beim Zielen
		if camera:FindFirstChild("Gun") then
			for _, o in camera.Gun:GetChildren() do
				if o.Transparency < 1 then dump("ZIEL-" .. text, o) end
			end
		end
		press("MouseButton2", nil, false); frames(0.6)
	end
	local function soldier(p, team, id)
		local c = spawnCharacter(p, v3(0, 4.65, 0))
		local gun = GunModel.build(Weapons.Default)
		local carry = c.UpperTorso.CFrame * GunModel.carry(Weapons.Default, false)
		for _, o in gun:GetChildren() do o.CFrame = carry * o.CFrame end
		-- Naeherung an das, was IKControl in Roblox macht: Arme beugen sich zur Waffe
		for side, x in { Left = -1.05, Right = 1.05 } do
			local shoulder = c.UpperTorso.CFrame * v3(x, 0.5, 0)
			local hand = gun[if side == "Left" then "HoldNear" else "HoldRight"].Position
			local elbow = shoulder:Lerp(hand, 0.5) + v3(x * 0.3, -0.6, 0.15)
			for part, ends in { UpperArm = { shoulder, elbow }, LowerArm = { elbow, hand } } do
				c[side .. part].CFrame = CFrame.lookAt(ends[1]:Lerp(ends[2], 0.5), ends[1]) * CFrame.Angles(-math.pi / 2, 0, 0)
				c[side .. part].Size = v3(0.7, (ends[1] - ends[2]).Magnitude, 0.8)
			end
			c[side .. "Hand"].CFrame = CFrame.new(hand)
		end
		load(Shared.Uniform).dress(c, team)
		gun.Parent = c
		for _, o in c:GetDescendants() do
			if o:IsA("BasePart") and o.Name ~= "HumanoidRootPart" and o.Transparency < 1 then
				if o.Material == nil then o.Material = Enum.Material.Fabric end
				dump(id, o)
			end
		end
	end
	soldier(me, "Red", "SoldatRot"); soldier(foe, "Blue", "SoldatBlau")
	for name, team in { SoldatRot = "Red", SoldatBlau = "Blue" } do -- dasselbe mit dem importierten Modell, Lage vom echten Client
		importModel(name)
		foe.Team = if team == "Red" then red else blue
		local c = spawnCharacter(foe, v3(0, 3.15, 0))
		load(Shared.Uniform).dress(c, team)
		for _, id in Weapons.Order do
			local l = Weapons.sanitize({ Weapon = id }); local gun = GunModel.build(l); gun:ScaleTo(GunModel.CloseScale)
			local carry = c.UpperTorso.CFrame * GunModel.carry(l, true); local tag = name .. "-" .. id
			for _, o in gun:GetChildren() do o.CFrame = carry * o.CFrame; if o.Transparency < 1 then dump("Mensch" .. tag, o) end end
			gun.Parent = c; frames(0.1)
			for _, b in c.Soldier:GetDescendants() do
				if b:IsA("Bone") and b.Name ~= "Armature" then print(table.concat({ "KNOCHEN", tag, b.Name, (b.WorldCFrame * TWIST:Inverse()):GetComponents() }, " ")) end
			end
			gun:Destroy()
		end
	end
	return
end
-- Hauptmenue beim Betreten
local function tap(name) for _, o in gui("Menu"):GetDescendants() do if o.ClassName == "TextButton" and o.Text == name then local p, shown = o, true; while p.ClassName ~= "ScreenGui" do shown = shown and p.p.values.Visible ~= false; p = p.Parent end; if shown then o.Activated:Fire(); return end end end fail("Knopf fehlt oder unsichtbar: " .. name) end
local function sees(text) for _, o in gui("Menu"):GetDescendants() do if (o.ClassName == "TextLabel" or o.ClassName == "TextButton") and o.Text == text then local p, shown = o, true; while p.ClassName ~= "ScreenGui" do shown = shown and p.p.values.Visible ~= false; p = p.Parent end; if shown then return true end end end return false end
local function card(name) for _, o in gui("Menu"):GetDescendants() do if o.ClassName == "TextLabel" and o.Text == name and o.Parent.ClassName == "TextButton" and o.Parent.Parent.Parent.p.values.Visible ~= false then return o.Parent end end error("Karte fehlt: " .. name) end
do
	local Showroom = load(Client.Showroom); local room = workspace:FindFirstChild("Showroom")
	eq("Menue beim Start offen", Gun.MenuOpen, true); assert(room and room:FindFirstChild("Doll"), "eigener Soldat fehlt"); eq("Soldat ohne Import", room.Doll:FindFirstChild("Gear") ~= nil, true)
	eq("Kamera im Raum", camera.CameraType.Name, "Scriptable"); eq("HUD aus", gui("Hud").Enabled, false)
	me:SetAttribute("Coins", 320); me:SetAttribute("Flags", 7); me:SetAttribute("Kills", 41); me:SetAttribute("Wins", 3); me:SetAttribute("Owned", "Standard"); me:SetAttribute("Look", "Standard")
	eq("Muenzen im Menue", sees("320 Münzen"), true); eq("Statistik im Menue", sees("41"), true)
	-- Soldat oder Waffe muss links neben der Tafel ins Bild passen, auf jedem Bildschirm
	for _, size in { v2(1280, 720), v2(1920, 1080), v2(844, 390), v2(1024, 768), v2(2560, 1080) } do
		camera.p.values.ViewportSize = size
		for _, name in { "Start", "Waffen", "Shop" } do
			tap(name); frames(2)
			local aspect, tall = size.X / size.Y, math.tan(math.rad(camera.FieldOfView / 2))
			local free = 1 - 2 * (if name == "Start" then 0 else 600 / (720 * aspect)) -- rechte Kante des freien Bereichs, -1 bis 1
			for _, o in (if name == "Waffen" then room.Gun else room.Doll):GetChildren() do
				if o:IsA("BasePart") then
					local p = camera.CFrame:PointToObjectSpace(o.Position); local x, y = p.X / -p.Z / tall / aspect, p.Y / -p.Z / tall
					if p.Z > 0 or x < -1 or x > free or math.abs(y) > 0.95 then fail(`{name} {size.X}x{size.Y}: {o.Name} nicht im Bild ({x}, {y}, frei bis {free})`) end
				end
			end
		end
	end
	camera.p.values.ViewportSize = v2(1280, 720)
	tap("Waffen"); tap("AWM"); frames(0.1); eq("Waffe gewaehlt", sent[#sent][2].Weapon, "Sniper"); tap("AK-47")
	-- Shop: anprobieren, zu teuer, kaufen
	tap("Shop"); eq("nichts gewaehlt", sees("Tippe eine Uniform an"), true)
	card("Tiger").Activated:Fire(); frames(0.1); eq("anprobiert", room.Doll:GetAttribute("Look"), "Tiger"); eq("zu teuer", sees("Dir fehlen noch 880 Münzen"), true)
	local n = #sent; tap("Dir fehlen noch 880 Münzen"); eq("kein Kauf ohne Geld", #sent, n)
	card("Wald").Activated:Fire(); tap("Kaufen für 150 Münzen"); eq("Kauf", sent[#sent][1] .. sent[#sent][2], "BuyWald")
	me:SetAttribute("Coins", 170); me:SetAttribute("Owned", "Standard,Wald"); me:SetAttribute("Look", "Wald"); eq("gekauft", sees("Angezogen"), true)
	tap("Aussehen"); card("Einsatz").Activated:Fire(); eq("anziehen", sent[#sent][1] .. sent[#sent][2], "SetLookStandard")
	card("Nacht").Activated:Fire(); frames(0.1); eq("nur anprobiert", sent[#sent][1], "SetLook"); eq("Anprobe", room.Doll:GetAttribute("Look"), "Nacht")
	-- Rangliste
	State:SetAttribute("Board_Flags", "77:12:Profi_1|78:5:Zweiter"); tap("Rangliste"); eq("Rangliste", sees("Profi_1") and sees("Ich") and sees("Du: 7 Flaggen"), true); tap("Siege"); eq("Siege", sees("Du: 3 Siege"), true)
	-- Drehen
	tap("Start"); local t = { UserInputType = Enum.UserInputType.Touch, Position = v3(100, 0, 0), KeyCode = Enum.KeyCode.Z }
	for _, o in gui("Menu"):GetChildren() do if o.ClassName == "Frame" then o.InputBegan:Fire(t) end end
	t.Position = v3(200, 0, 0); Input.InputChanged:Fire(t); near("gedreht", Showroom.Yaw, 1); Input.InputEnded:Fire(t); t.Position = v3(300, 0, 0); Input.InputChanged:Fire(t); near("losgelassen", Showroom.Yaw, 1)
	-- Mit importierten Modellen: durchgehender Soldat mit gekauftem Muster
	local soldier = importModel("SoldatRot"); new("SurfaceAppearance", "alt", soldier.SoldatRot)
	local kit = new("Model", "Uniformen", RS); for _, id in { "Soldat_Wald_Rot", "Soldat_Wald_Blau", "Aermel_Wald" } do new("SurfaceAppearance", id, new("MeshPart", id, kit)) end
	frames(0.1); local body = room.Doll:FindFirstChild("Soldier"); assert(body, "Soldatenmodell fehlt im Menue"); eq("Muster", body.SoldatRot:FindFirstChildOfClass("SurfaceAppearance").Name, "Soldat_Wald_Rot"); eq("keine Einzelteile", room.Doll:FindFirstChild("Gear"), nil)
	soldier:Destroy(); kit:Destroy()
	State:SetAttribute("Options", "Arena,Depot,Stadt"); for i = 1, 3 do State:SetAttribute("Votes_" .. i, i) end
	phase("Voting", 12); frames(0.4); eq("Abstimmung verdeckt", gui("Vote").Enabled, false); eq("Status", sees("Map-Abstimmung, noch 12 s"), true)
	press("Keyboard", "M", true); eq("vor dem Spielen bleibt das Menue", Gun.MenuOpen, true)
	tap("Spielen"); frames(0.1); eq("Einstieg gemeldet", count("Play"), 1); eq("Menue zu", Gun.MenuOpen, false); eq("Abstimmung sichtbar", gui("Vote").Enabled, true); eq("Raum als Hintergrund", camera.CameraType.Name, "Scriptable")
end

-- Abstimmung
State:SetAttribute("Options", "Arena,Depot,Stadt"); for i = 1, 3 do State:SetAttribute("Votes_" .. i, i) end
phase("Voting", 15); frames(0.1)
local button = find(gui("Vote"), "Depot\n2 Stimmen")
if button then button.Activated:Fire() else fail("Abstimmungsknopf fehlt") end
eq("Stimme gesendet", sent[#sent][2], "Depot")

-- Jede Map einmal aufbauen
for mapName, rows in MAPS do
	local map = new("Model", mapName)
	for _, r in rows do
		local p = new(r[2], r[1], map)
		p.Material = Enum.Material[r[3]]; p.Transparency = r[4]
		p.CFrame = CFrame.new(table.unpack(r, 5, 16)); p.Size = v3(r[17], r[18], r[19]); p.Color = Color3.new(1, 1, 1)
	end
	map.Parent = workspace.Map
	workspace.Map.ChildAdded:Fire(map); frames(2, 0.1)
	local scenery = workspace:FindFirstChild("Scenery")
	if not scenery then fail("keine Kulisse in " .. mapName); continue end
	local mirrored, shadows, fog = 0, 0, 0
	for _, o in scenery:GetChildren() do
		if o.Name == "ContactShadow" then
			shadows += 1
			near("Schatten liegt flach", math.abs(o.CFrame.UpVector.Y), 1)
		elseif o.Name == "Fog" then fog += 1
		else
			mirrored += 1
			if o.Position.Y > 1 then fail("Spiegelbild ueber dem Boden: " .. o.Name) end
			if o.CanCollide or o.CanQuery then fail("Spiegelbild ist fest") end
		end
	end
	print(`  {mapName}: {mirrored} gespiegelt, {shadows} Kontaktschatten`)
	eq("Nebel", fog, 1)
	if TOUCH then eq("Handy spart", mirrored + shadows, 0) else assert(mirrored > 20 and shadows > 10) end
	workspace.Map.ChildRemoved:Fire(map); map:Destroy()
	eq("Kulisse weg", workspace:FindFirstChild("Scenery"), nil)
end

-- Runde
State:SetAttribute("FlagRed", "Home"); State:SetAttribute("FlagBlue", "Carried")
local myChar, foeChar = spawnCharacter(me, v3(0, 5, 0)), spawnCharacter(foe, v3(0, 5, -40))
camera.CFrame = CFrame.new(0, 5, 0)
phase("Playing", 480); frames(0.2)
eq("Raum weg", workspace:FindFirstChild("Showroom"), nil); eq("Kamera zurueck", camera.CameraType.Name, "Custom")
eq("Flaggentext", find(gui("Hud"), "gestohlen!") ~= nil, true)
eq("ohne Waffe kein Schuss", count("Shoot"), 0)
local target = { Position = v3(0, 5, -40), Normal = v3(0, 0, 1), Instance = foeChar.Head }
for _, real in { false, true } do if real then importGuns() end
for _, id in Weapons.Order do
	for _, b in Weapons.AttachmentOrder.Barrel do for _, m in Weapons.AttachmentOrder.Magazine do for _, s in Weapons.AttachmentOrder.Sight do
		local l = { Weapon = id, Barrel = b, Magazine = m, Sight = s }
		local stats = Weapons.resolve(l)
		fire("Equip", Weapons.encode(l), stats.MagSize); frames(0.05)
		local model = camera:FindFirstChild("Gun")
		if not model then fail("Waffe nicht sichtbar: " .. id); continue end
		-- Aus der Huefte schiessen
		camera.CFrame = CFrame.new(0, 5, 0); rayHit = target
		local before = count("Shoot")
		press("MouseButton1", nil, true); frames(1); press("MouseButton1", nil, false)
		local shots = count("Shoot") - before
		eq(id .. " Munition", Gun.Ammo, stats.MagSize - shots)
		local expected = if stats.Auto then math.min(stats.MagSize, stats.FireRate) else 1
		if math.abs(shots - expected) > 1 then fail(`{id}: {shots} Schuesse statt {expected}`) end
		local msg = sent[#sent]
		if msg[1] ~= "Shoot" then msg = sent[#sent - 1] end
		eq("Kugeln", #msg[4], stats.Pellets); eq("Treffer", msg[5][1][1], foe)
		eq("Blickrichtung", ShotRules.isUnit(msg[3]), true)
		-- Nachladen
		press("Keyboard", "R", true); frames(stats.ReloadTime * 0.5)
		eq("laedt", Gun.Reloading, true)
		fire("AmmoSync", stats.MagSize); frames(0.1); eq("geladen", Gun.Reloading, false)
		-- Zielen: Visier muss genau in der Bildmitte sein
		press("MouseButton2", nil, true); frames(1)
		near("Zoom", camera.FieldOfView, stats.AimFov)
		eq("Zielfernrohr", Gun.Scoped, id == "Sniper"); eq("Zielen bremst", myChar.Humanoid.WalkSpeed, 11)
		if id ~= "Sniper" then
			local name = if s == "Scope" then "Dot" else "FrontPost"
			local part = model:FindFirstChild(name)
			local at = camera.CFrame:ToObjectSpace(part.CFrame).Position
			-- Arme und Haende duerfen beim Zielen nicht in die Visierlinie ragen
			for _, o in camera.Gun:GetChildren() do
				if o.Name == "LeftHand" or o.Name == "RightHand" then
					local c = camera.CFrame:PointToObjectSpace(o.Position)
					assert(o.ClassName == "MeshPart" or c.Z > 0 or c.Y + math.min(o.Size.X, o.Size.Y, o.Size.Z) / 2 < 0.02, "Arm verdeckt das Visier: " .. c.Y .. " " .. c.Z)
				end
			end
			local top = if name == "Dot" then at.Y else at.Y + part.Size.Y / 2
			if math.abs(at.X) > 0.02 or math.abs(top) > 0.03 or at.Z > -0.5 then fail(`{id} Visier schief: {at.X} {top} {at.Z}`) end
		end
		press("MouseButton2", nil, false); frames(0.6)
	end end end
end
end
-- Wand treffen, leeres Magazin laedt von selbst
rayHit = { Position = v3(0, 0, -10), Normal = v3(0, 1, 0), Instance = new("Part", "Floor", workspace.Map) }
fire("Equip", "Shotgun|None|None|None", 1); press("MouseButton1", nil, true)
local reloads = count("Reload"); frames(1); press("MouseButton1", nil, false); eq("laedt selbst nach", count("Reload"), reloads + 1)
fire("AmmoSync", 10)
-- Rueckstoss klingt ab
camera.CFrame = CFrame.new(0, 5, 0); fire("Equip", "Sniper|None|None|None", 6)
press("MouseButton1", nil, true); frames(0.1); press("MouseButton1", nil, false)
local up = camera.CFrame.LookVector.Y; frames(2)
if up < 0.02 or camera.CFrame.LookVector.Y >= up or camera.CFrame.LookVector.Y < 0 then fail("Rueckstoss", up, camera.CFrame.LookVector.Y) end
-- Andere Spieler
GunModel.build(Weapons.Default).Parent = foeChar
fire("ShotFx", foe, { v3(0, 0, 10), v3(1, 0, 10) }, 1); fire("ShotFx", foe, { v3(0, 0, 10) }, 0.2)
fire("HitMarker", false); fire("HitMarker", true)
for _, k in { "Killed", "Taken", "Returned", "Dropped", "Expired" } do fire("Feed", k, "Ben", "Red") end; fire("Feed", "Captured", "Ben", "Blue")
rayHit = nil; frames(0.2)
local rim = foeChar.HumanoidRootPart:FindFirstChild("Rim")
eq("Lichtkante bei freier Sicht", rim ~= nil and rim.Light.Enabled, true)
rayHit = { Position = v3(), Normal = v3(0, 1, 0), Instance = myChar.Head }; frames(0.2)
eq("keine Lichtkante durch Waende", rim.Light.Enabled, false)
-- Sprinten: nur vorwaerts, Schiessen bricht ab
local human = myChar.Humanoid
camera.CFrame = CFrame.new(0, 5, 0); human.FloorMaterial = Enum.Material.Concrete
fire("Equip", "AK|None|None|None", 24); human.MoveDirection = v3(0, 0, -1)
press("Keyboard", "LeftShift", true); frames(0.5); eq("sprintet", human.WalkSpeed, 25)
press("MouseButton1", nil, true); frames(0.5); eq("Schuss bricht Sprint ab", human.WalkSpeed, 17); eq("schiesst nach dem Sprint", Gun.Ammo < 24, true)
press("MouseButton1", nil, false); human.MoveDirection = v3(0, 0, 1); frames(0.3); eq("kein Sprint rueckwaerts", human.WalkSpeed, 17)
press("Keyboard", "LeftShift", false); human.FloorMaterial = Enum.Material.Air; frames(0.1); human.FloorMaterial = Enum.Material.Concrete; frames(0.5); human.MoveDirection = v3()
-- Trefferrichtung: Schuetze rechts heisst 90 Grad
fire("Hurt", v3(50, 5, 0)); frames(0.05)
local turned = false; for _, o in gui("Hud"):GetDescendants() do if o.ClassName == "Frame" and o.Visible and math.abs((o.Rotation or 0) - 90) < 0.5 then turned = true end end
eq("Trefferbogen", turned, true); frames(1.5)
-- Uniform und Umfallen
load(Shared.Uniform).dress(foeChar, "Blue"); assert(#foeChar.Gear:GetChildren() > 120, "Uniform unvollstaendig"); eq("eckiger Koerper versteckt", foeChar.Head.Transparency, 1)
for _, o in foeChar.Gear:GetChildren() do assert(not o.CanQuery and not o.CanCollide, "Ausruestung veraendert die Trefferflaeche") end
eq("Beschreibung", load(Shared.Uniform).description("Red").ClassName, "HumanoidDescription")
-- Durchgehendes Menschenmodell: Fuesse am Boden, Haende an der Waffe, egal wie importiert wurde
do
	local Pose = load(Shared.SoldierPose); importModel("SoldatBlau")
	local c = spawnCharacter(foe, v3(0, 3.15, -20)); load(Shared.Uniform).dress(c, "Blue")
	eq("keine Einzelteile mehr", c:FindFirstChild("Gear"), nil)
	local gun = GunModel.build(Weapons.Default); gun:ScaleTo(GunModel.CloseScale)
	for _, o in gun:GetChildren() do o.CFrame = c.UpperTorso.CFrame * GunModel.carry(Weapons.Default, true) * o.CFrame end
	gun.Parent = c; frames(0.1)
	local model = c:FindFirstChild("Soldier"); assert(model, "Menschenmodell fehlt")
	local bone = {}; for _, b in model:GetDescendants() do if b:IsA("Bone") then bone[string.gsub(b.Name, "Soldat_", "")] = b.WorldPosition end end
	near("Sohle am Boden", math.min(bone.LeftFoot.Y, bone.RightFoot.Y) - Rest.Joints.LeftFoot.Y * Pose.Scale, c.LeftFoot.Position.Y - c.LeftFoot.Size.Y / 2)
	for n, up in PARENT do near("Laenge " .. n, (bone[n] - bone[up]).Magnitude, (Rest.Joints[n] - Rest.Joints[up]).Magnitude * Pose.Scale) end
	assert((bone.Head - c.Head.Position).Magnitude < 0.9, "Kopf passt nicht zur Trefferflaeche")
	local solved = Pose.solve(setmetatable({}, { __index = function(_, k) return c[k] end }), { Left = gun.HoldNear, Right = gun.HoldRight })
	for s, hold in { Left = gun.HoldNear, Right = gun.HoldRight } do
		local gap = (solved[s .. "Hand"] * (Rest.Hands[s].Grip * Pose.Scale) - hold.Position).Magnitude
		if gap > 0.12 then fail(s .. " Hand erreicht die Waffe nicht", gap) end
	end
	for _, id in Weapons.Order do -- jede Waffe laesst sich mit beiden Haenden greifen
		local l = Weapons.sanitize({ Weapon = id }); local g = GunModel.build(l); g:ScaleTo(GunModel.CloseScale)
		for _, o in g:GetChildren() do o.CFrame = c.UpperTorso.CFrame * GunModel.carry(l, true) * o.CFrame end
		local s2 = Pose.solve(setmetatable({}, { __index = function(_, k) return c[k] end }), { Left = g.HoldNear, Right = g.HoldRight })
		for s, hold in { Left = g.HoldNear, Right = g.HoldRight } do
			local gap = (s2[s .. "Hand"] * (Rest.Hands[s].Grip * Pose.Scale) - hold.Position).Magnitude
			if gap > 0.12 then fail(id .. ": " .. s .. " Hand erreicht die Waffe nicht", gap) end
		end
	end
	for _, o in model:GetDescendants() do if o:IsA("BasePart") then assert(o.Anchored and not o.CanQuery and not o.CanCollide) end end
	c.Humanoid.Health = 0; c.LowerTorso.CFrame = c.LowerTorso.CFrame * CFrame.Angles(1.5, 0, 0); frames(0.1) -- umgefallen
	foe.Character = nil; frames(0.1); eq("Modell verschwindet mit der Figur", model.p.dead, true)
	c:Destroy(); RS.SoldatBlau:Destroy(); foe.Character = foeChar; frames(0.1)
end
-- Schaden zeigt roten Rand
local function edge() local lowest = 1; for _, f in gui("Damage"):GetChildren() do lowest = math.min(lowest, f.BackgroundTransparency) end return lowest end
eq("kein Rand", edge(), 1); myChar.Humanoid.Health = 60; frames(0.05); assert(edge() < 0.7, "roter Rand fehlt"); frames(3); eq("Rand weg", edge(), 1)
-- Menue: Maus frei, kein Schuss, Auswahl wird gesendet
press("Keyboard", "B", true); eq("Menue offen", Gun.MenuOpen, true)
local n = count("Shoot"); press("MouseButton1", nil, true); frames(0.5); press("MouseButton1", nil, false); eq("kein Schuss im Menue", count("Shoot"), n)
for _, text in { "Pumpgun", "Schalldämpfer", "Großes Magazin", "Visier" } do
	tap(text)
end
eq("Auswahl", Weapons.encode(sent[#sent][2]), "Shotgun|Silencer|BigMag|Scope")
frames(0.1); eq("eigene Waffe versteckt", camera:FindFirstChild("Gun"), nil); eq("Kamera im Menue", camera.CameraType.Name, "Scriptable")
tap("Start"); tap("Weiterspielen"); frames(0.1); eq("Menue zu", Gun.MenuOpen, false); eq("nur einmal eingestiegen", count("Play"), 1); eq("Waffe zurueck", camera:FindFirstChild("Gun") ~= nil, true)
tap("Menü" .. (if TOUCH then "" else " [M]")); eq("Knopf oeffnet", Gun.MenuOpen, true); press("Keyboard", "M", true); eq("M schliesst", Gun.MenuOpen, false); frames(0.1)
-- Handy
eq("Handy-Knoepfe", gui("TouchButtons") ~= nil, TOUCH)
if TOUCH then
	fire("Equip", "M4|None|None|None", 30); n = count("Shoot"); frames(0.1)
	local b, t = find(gui("TouchButtons"), "Feuer"), { UserInputType = Enum.UserInputType.Touch, KeyCode = Enum.KeyCode.Z }
	b.InputBegan:Fire(t); frames(0.5); b.InputEnded:Fire(t); assert(count("Shoot") > n + 2, "Feuerknopf"); n = count("Shoot"); frames(0.5); eq("losgelassen", count("Shoot"), n)
	find(gui("TouchButtons"), "Zielen").InputBegan:Fire(t); frames(0.5); eq("Zielen", Gun.Aiming, true)
end
-- Tod, Wiedereinstieg, Ergebnis
myChar.Humanoid.Health = 0; me:SetAttribute("RespawnAt", now + 5); frames(0.1)
eq("Waffe weg", camera:FindFirstChild("Gun"), nil); eq("Wartezeit", find(gui("Hud"), "Wieder dabei in 5") ~= nil, true)
myChar:Destroy(); me.Character = nil; frames(0.1); spawnCharacter(me, v3(0, 5, 0)); me:SetAttribute("RespawnAt", nil); fire("Equip", "AK|None|None|None", 24); frames(0.1)
eq("Waffe wieder da", camera:FindFirstChild("Gun") ~= nil, true)
State:SetAttribute("Winner", "Red"); phase("Result", 8); frames(0.1); eq("Sieger", find(gui("Hud"), "Team Rot gewinnt!") ~= nil, true)
State:SetAttribute("Winner", "Draw"); frames(0.1); eq("Unentschieden", find(gui("Hud"), "Unentschieden!") ~= nil, true)
me.Character:Destroy(); me.Character = nil; phase("Voting", 15); frames(20)
eq("Effekte aufgeraeumt", #workspace.Effects:GetChildren(), 0)
print(`Client {if TOUCH then "Handy" else "PC"}: ` .. (if failures == 0 then "ok" else failures .. " Fehler"))
if failures > 0 then error("Client-Test fehlgeschlagen") end
