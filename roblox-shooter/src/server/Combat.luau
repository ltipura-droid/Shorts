-- Waffen, Munition und Schaden. Der Client meldet Schuesse, entschieden wird hier.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Config = require(Shared.Config)
local Weapons = require(Shared.Weapons)
local ShotRules = require(Shared.ShotRules)
local GunModel = require(Shared.GunModel)
local Uniform = require(Shared.Uniform)

local Combat = {
	Active = false, -- nur waehrend einer Runde wird geschossen
	OnKill = nil :: ((Player, Player) -> ())?,
}

local MAX_ORIGIN_OFFSET = 12

type Fighter = {
	Loadout: Weapons.Loadout,
	Stats: any,
	Ammo: number,
	Rate: { Next: number },
	Reloading: boolean,
	Shield: ForceField?,
	Character: Model,
}

local chosen: { [Player]: Weapons.Loadout } = {}
local fighters: { [Player]: Fighter } = {}

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

local function isAlive(player: Player): boolean
	local humanoid = humanoidOf(player)
	return humanoid ~= nil and humanoid.Health > 0
end

local function dropShield(fighter: Fighter)
	if fighter.Shield then
		fighter.Shield:Destroy()
		fighter.Shield = nil
	end
end

-- Haengt die Waffe sichtbar vor den Koerper, damit andere sie sehen.
local function attachGun(character: Model, loadout: Weapons.Loadout)
	local old = character:FindFirstChild("Gun")
	if old then
		old:Destroy()
	end
	local owner = character:FindFirstChildOfClass("Humanoid")
	for _, child in if owner then owner:GetChildren() else {} do
		if child:IsA("IKControl") then
			child:Destroy()
		end
	end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	local gun = GunModel.build(loadout)
	local player = Players:GetPlayerFromCharacter(character)
	if Uniform.model(if player and player.Team then player.Team.Name else "Red") then
		gun:ScaleTo(GunModel.CloseScale)
		gun:PivotTo(torso.CFrame * GunModel.carry(loadout, true))
	else
		gun:PivotTo(torso.CFrame * GunModel.carry(loadout, false))
	end
	for _, part in gun:GetChildren() do
		if part:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = torso, part
			weld.Parent = part
		end
	end
	gun.Parent = character

	-- Haende greifen die Waffe (nur R15-Figuren haben dafuer passende Gelenke)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	for _, side in { "Right", "Left" } do
		local hand = character:FindFirstChild(side .. "Hand")
		local upper = character:FindFirstChild(side .. "UpperArm")
		if humanoid and hand and upper then
			local ik = Instance.new("IKControl")
			ik.Name = side .. "Grip"
			ik.Type = Enum.IKControlType.Position
			ik.ChainRoot = upper
			ik.EndEffector = hand
			ik.Target = gun:FindFirstChild(if side == "Left" then "HoldNear" else "HoldRight")
			ik.Parent = humanoid
		end
	end
end

local function equip(player: Player, fighter: Fighter)
	fighter.Loadout = chosen[player] or Weapons.sanitize(nil)
	fighter.Stats = Weapons.resolve(fighter.Loadout)
	fighter.Ammo = fighter.Stats.MagSize
	fighter.Reloading = false
	attachGun(fighter.Character, fighter.Loadout)
	Remotes.Equip:FireClient(player, Weapons.encode(fighter.Loadout), fighter.Ammo)
end

function Combat.spawned(player: Player, character: Model)
	local shield = Instance.new("ForceField")
	shield.Parent = character
	local fighter: Fighter = {
		Loadout = Weapons.sanitize(nil),
		Stats = nil,
		Ammo = 0,
		Rate = { Next = 0 },
		Reloading = false,
		Shield = shield,
		Character = character,
	}
	fighters[player] = fighter
	equip(player, fighter)
	task.delay(Config.SpawnProtection, dropShield, fighter)
end

function Combat.removed(player: Player)
	fighters[player] = nil
end

function Combat.left(player: Player)
	fighters[player] = nil
	chosen[player] = nil
end

local function playerFighter(player: Player): Fighter?
	local fighter = fighters[player]
	if Combat.Active and fighter and fighter.Character == player.Character and isAlive(player) then
		return fighter
	end
	return nil
end

local function blockedByMap(from: Vector3, to: Vector3): boolean
	local offset = to - from
	if offset.Magnitude < 0.1 then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Map }
	local result = workspace:Raycast(from, offset, params)
	return result ~= nil and (result.Position - to).Magnitude > 1.5
end

local function damage(attacker: Player, victim: Player, amount: number)
	local humanoid = humanoidOf(victim)
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local before = humanoid.Health
	humanoid:TakeDamage(amount) -- achtet selbst auf den ForceField-Schutz
	if humanoid.Health >= before then
		return
	end
	local killed = humanoid.Health <= 0
	Remotes.HitMarker:FireClient(attacker, killed)
	local from = if attacker.Character then attacker.Character:FindFirstChild("HumanoidRootPart") else nil
	if from and from:IsA("BasePart") then -- zeigt dem Getroffenen, woher der Schuss kam
		Remotes.Hurt:FireClient(victim, from.Position)
	end
	if killed and Combat.OnKill then
		Combat.OnKill(attacker, victim)
	end
end

-- origin: Kamera, direction: Blickrichtung, ends: Endpunkte der Kugeln, hits: { { Player, Vector3 } }
local function onShoot(player: Player, origin: any, direction: any, ends: any, hits: any)
	local fighter = playerFighter(player)
	if not fighter or fighter.Reloading or fighter.Ammo <= 0 then
		return
	end
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or type(ends) ~= "table" or type(hits) ~= "table" then
		return
	end
	if not ShotRules.isFinite(origin) or not ShotRules.isUnit(direction) then
		return
	end
	local head = fighter.Character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") or (head.Position - origin).Magnitude > MAX_ORIGIN_OFFSET then
		return
	end
	if blockedByMap(head.Position, origin) then
		return
	end
	local stats = fighter.Stats
	if not ShotRules.allow(fighter.Rate, os.clock(), stats.Interval) then
		return
	end
	fighter.Ammo -= 1
	dropShield(fighter)

	local tracers = {}
	for i = 1, stats.Pellets do
		local point = ends[i]
		if typeof(point) == "Vector3" and ShotRules.isFinite(point) and (point - origin).Magnitude <= stats.Range + 1 then
			table.insert(tracers, point)
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Remotes.ShotFx:FireClient(other, player, tracers, stats.Volume)
		end
	end

	-- Eine Kugel trifft hoechstens einen Gegner, die Schrotflinte mehrere, aber jeden nur einmal
	local done: { [Player]: boolean } = {}
	for i = 1, stats.Pellets do
		local hit = hits[i]
		local victim = if type(hit) == "table" then hit[1] else nil
		local point = if type(hit) == "table" then hit[2] else nil
		if typeof(victim) == "Instance" and victim:IsA("Player") and typeof(point) == "Vector3"
			and not done[victim] and victim.Team ~= player.Team and isAlive(victim)
		then
			local root = (victim.Character :: Model):FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart")
				and ShotRules.plausible(origin, direction, point, root.Position, stats.Range, stats.Spread)
				and not blockedByMap(origin, point)
			then
				done[victim] = true
				damage(player, victim, stats.Damage)
			end
		end
	end
end

local function onReload(player: Player)
	local fighter = playerFighter(player)
	if not fighter or fighter.Reloading then
		return
	end
	if fighter.Ammo >= fighter.Stats.MagSize then
		Remotes.AmmoSync:FireClient(player, fighter.Ammo)
		return
	end
	fighter.Reloading = true
	local stats = fighter.Stats
	task.delay(stats.ReloadTime, function()
		-- Waffe gewechselt oder neu eingestiegen: dieses Nachladen zaehlt nicht mehr
		if fighters[player] == fighter and fighter.Stats == stats then
			fighter.Reloading = false
			fighter.Ammo = stats.MagSize
			Remotes.AmmoSync:FireClient(player, fighter.Ammo)
		end
	end)
end

local function onSetLoadout(player: Player, raw: any)
	chosen[player] = Weapons.sanitize(raw)
	local fighter = playerFighter(player)
	if fighter and fighter.Shield then -- frisch eingestiegen: sofort wechseln
		equip(player, fighter)
	end
end

function Combat.start()
	Remotes.Shoot.OnServerEvent:Connect(onShoot)
	Remotes.Reload.OnServerEvent:Connect(onReload)
	Remotes.SetLoadout.OnServerEvent:Connect(onSetLoadout)
end

return Combat
