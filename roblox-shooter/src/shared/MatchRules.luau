local MatchRules = {}

function MatchRules.pickTeam(red: number, blue: number): string
	return if red <= blue then "Red" else "Blue"
end

-- So viele Spieler muessen von Rot nach Blau wechseln (negativ: andersherum).
function MatchRules.surplus(red: number, blue: number): number
	local diff = red - blue
	return if diff >= 0 then diff // 2 else -(-diff // 2)
end

function MatchRules.winner(red: number, blue: number, target: number, timeUp: boolean): string?
	if red >= target or (timeUp and red > blue) then
		return "Red"
	elseif blue >= target or (timeUp and blue > red) then
		return "Blue"
	end
	return if timeUp then "Draw" else nil
end

function MatchRules.countVotes(options: { string }, votes: { [any]: string }): { [string]: number }
	local counts = {}
	for _, id in options do
		counts[id] = 0
	end
	for _, id in votes do
		if counts[id] then
			counts[id] += 1
		end
	end
	return counts
end

-- random(n) liefert eine Zahl von 1 bis n und entscheidet bei Gleichstand.
function MatchRules.voteWinner(options: { string }, votes: { [any]: string }, random: (number) -> number): string
	local counts, best, top = MatchRules.countVotes(options, votes), -1, {}
	for _, id in options do
		if counts[id] > best then
			best, top = counts[id], { id }
		elseif counts[id] == best then
			table.insert(top, id)
		end
	end
	return top[random(#top)]
end

return MatchRules
