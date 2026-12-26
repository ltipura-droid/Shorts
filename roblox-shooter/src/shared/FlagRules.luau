-- Zustand der beiden Flaggen, ganz ohne Roblox-Objekte.
export type Flag = { Status: string, Carrier: any, DroppedAt: number }
export type Flags = { [string]: Flag }

local FlagRules = {}

local function home(flag: Flag)
	flag.Status, flag.Carrier, flag.DroppedAt = "Home", nil, 0
end

function FlagRules.new(): Flags
	return {
		Red = { Status = "Home", Carrier = nil, DroppedAt = 0 },
		Blue = { Status = "Home", Carrier = nil, DroppedAt = 0 },
	}
end

-- Ein Spieler beruehrt die Flagge von flagTeam: "Taken", "Returned" oder nil
function FlagRules.touchFlag(flags: Flags, flagTeam: string, player: any, playerTeam: string): string?
	local flag = flags[flagTeam]
	if flag.Status == "Carried" then
		return nil
	end
	if playerTeam ~= flagTeam then
		flag.Status, flag.Carrier = "Carried", player
		return "Taken"
	elseif flag.Status == "Dropped" then
		home(flag)
		return "Returned"
	end
	return nil
end

-- Ein Spieler steht in der Basis von baseTeam. Gibt das Team der eroberten Flagge zurueck.
function FlagRules.touchBase(flags: Flags, player: any, baseTeam: string): string?
	local enemy = if baseTeam == "Red" then "Blue" else "Red"
	if flags[enemy].Carrier == player and player ~= nil then
		home(flags[enemy])
		return enemy
	end
	return nil
end

function FlagRules.drop(flags: Flags, player: any, now: number): string?
	for team, flag in flags do
		if flag.Status == "Carried" and flag.Carrier == player then
			flag.Status, flag.Carrier, flag.DroppedAt = "Dropped", nil, now
			return team
		end
	end
	return nil
end

function FlagRules.sendHome(flags: Flags, team: string)
	home(flags[team])
end

function FlagRules.expire(flags: Flags, now: number, returnTime: number): { string }
	local returned = {}
	for team, flag in flags do
		if flag.Status == "Dropped" and now - flag.DroppedAt >= returnTime then
			home(flag)
			table.insert(returned, team)
		end
	end
	return returned
end

return FlagRules
