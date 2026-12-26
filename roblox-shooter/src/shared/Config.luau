-- Alle Stellschrauben des Spiels. Hier darfst du frei ausprobieren.
return {
	MaxHealth = 100,
	RespawnTime = 5, -- Sekunden bis zum Wiedereinstieg (zum Testen auch mal 10)
	SpawnProtection = 3, -- Sekunden unverwundbar nach dem Einstieg
	RoundLength = 480, -- Sekunden pro Runde
	FlagsToWin = 3,
	FlagReturnTime = 20, -- liegende Flagge kehrt nach so vielen Sekunden heim
	VoteTime = 15,
	ResultTime = 8,
	MinPlayers = 1, -- 1, damit du allein testen kannst. Fuer das fertige Spiel eher 2
	FlagTouchDistance = 6, -- so nah muss man an Flagge oder Basis sein (Studs)
	KillHeight = -50, -- wer tiefer faellt, ist raus
	WalkSpeed = 17,
	SprintSpeed = 25,
	AimSpeed = 11,

	-- Grafik. Auf dem Handy sind Spiegelung und Kontaktschatten immer aus, damit es fluessig bleibt.
	Graphics = {
		Reflections = true, -- gespiegelte Map unter den Wasserbecken
		ContactShadows = true, -- weiche dunkle Raender am Boden (Ambient Occlusion)
		GroundFog = true,
		RimLight = true, -- Lichtkante an Spielern in Teamfarbe
	},

	Sounds = {
		Shot = "rbxasset://sounds/snap.mp3",
		Hit = "rbxasset://sounds/electronicpingshort.wav",
		Event = "rbxasset://sounds/bass.wav",
		Wind = "rbxasset://sounds/action_falling.mp3",
		Click = "rbxasset://sounds/clickfast.wav",
	},
}
