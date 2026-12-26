-- Prueft Schuesse, die ein Client meldet. Der Client koennte manipuliert sein.
local ShotRules = {}

local RATE_SLACK = 0.12 -- Sekunden, die ein Schuss durch Netzwerkruckeln zu frueh kommen darf
local BODY_TOLERANCE = 10 -- Studs, die sich ein Ziel durch Verzoegerung verschoben haben darf
local ANGLE_TOLERANCE = 3 -- Grad

export type Vec = { X: number, Y: number, Z: number }

local function length(x: number, y: number, z: number): number
	return math.sqrt(x * x + y * y + z * z)
end

function ShotRules.isFinite(v: any): boolean
	local n = length(v.X, v.Y, v.Z)
	return n == n and n < 1e6
end

function ShotRules.isUnit(v: any): boolean
	local n = length(v.X, v.Y, v.Z)
	return n == n and math.abs(n - 1) < 0.01
end

function ShotRules.allow(state: { Next: number }, now: number, interval: number): boolean
	if now < state.Next - RATE_SLACK then
		return false
	end
	state.Next = math.max(state.Next, now) + interval
	return true
end

function ShotRules.plausible(origin: any, direction: any, hit: any, body: any, range: number, spread: number): boolean
	if not (ShotRules.isFinite(origin) and ShotRules.isFinite(hit) and ShotRules.isUnit(direction)) then
		return false
	end
	local dx, dy, dz = hit.X - origin.X, hit.Y - origin.Y, hit.Z - origin.Z
	local distance = length(dx, dy, dz)
	if distance > range + 1 then
		return false
	end
	if length(hit.X - body.X, hit.Y - body.Y, hit.Z - body.Z) > BODY_TOLERANCE then
		return false
	end
	if distance < 1 then
		return true
	end
	local cos = (dx * direction.X + dy * direction.Y + dz * direction.Z) / distance
	return cos >= math.cos(math.rad(spread + ANGLE_TOLERANCE))
end

return ShotRules
