-- Hauptmenue: Start (eigener Soldat), Waffen, Aussehen, Shop und Rangliste.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local State = ReplicatedStorage:WaitForChild("State")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Weapons = require(Shared:WaitForChild("Weapons"))
local Catalog = require(Shared:WaitForChild("Catalog"))
local Texts = require(Shared:WaitForChild("Texts"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Gun = require(script.Parent:WaitForChild("Gun"))
local Showroom = require(script.Parent:WaitForChild("Showroom"))

local Menu = {}
local player = Players.LocalPlayer
local PAGES = { "Start", "Waffen", "Aussehen", "Shop", "Rangliste" }
local GREEN = Color3.fromRGB(82, 116, 62)
local MUTED = Color3.fromRGB(176, 180, 176)
local LEFT = Enum.TextXAlignment.Left
local PANEL = 560

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

function Menu.start()
	local choice: any = table.clone(Weapons.Default)
	local page, ranking = "Start", "Flags"
	local picked: string? = nil -- im Shop angetippte Uniform
	local ready = false

	local gui = Ui.screen("Menu", 20)
	local hint = Ui.button({
		Text = if UserInputService.TouchEnabled then Texts.Menu else Texts.MenuKey,
		Position = UDim2.new(0, 14, 0, 64), Size = UDim2.fromOffset(130, 40), Visible = false,
	}, gui)
	local root = Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Active = true }, gui)
	local shade = Ui.make("Frame", { Size = UDim2.new(1, 0, 0, 110), BackgroundColor3 = Color3.new(0, 0, 0) }, root)
	Ui.make("UIGradient", {
		Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
	}, shade)

	-- Reiter oben. Modal gibt in der Ich-Perspektive den Mauszeiger frei
	local bar = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(700, 50), BackgroundTransparency = 1,
	}, root)
	local tabs: { [string]: { Button: any, Line: any } } = {}
	local pages: { [string]: any } = {}
	for i, name in PAGES do
		local tab = Ui.button({
			Text = (Texts.Page :: any)[name], Modal = true, BackgroundColor3 = Ui.Dark, BackgroundTransparency = 0.25,
			Position = UDim2.fromOffset((i - 1) * 140, 0), Size = UDim2.fromOffset(136, 48),
		}, bar)
		local line = Ui.make("Frame", { Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = Ui.Accent }, tab)
		tabs[name] = { Button = tab, Line = line }
		pages[name] = Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, root)
	end
	local coins = Ui.label({
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -40, 0, 74), Size = UDim2.fromOffset(300, 30),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Ui.Accent,
	}, root)

	local function panel(name: string, height: number): any
		local frame = Ui.make("Frame", {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -40, 0, 112), Size = UDim2.fromOffset(PANEL, height),
			BackgroundColor3 = Ui.Dark, BackgroundTransparency = 0.18,
		}, pages[name])
		Ui.round(frame, 6)
		return frame
	end
	local function text(parent: any, x: number, y: number, w: number, h: number, props: { [string]: any }): any
		props.Position, props.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
		props.TextXAlignment = props.TextXAlignment or LEFT
		return Ui.label(props, parent)
	end
	local function mark(button: any, on: boolean)
		button.BackgroundColor3 = if on then Ui.Accent else Ui.Panel
		button.TextColor3 = if on then Ui.Dark else Ui.White
	end

	-- Start ----------------------------------------------------------------------------------------
	local start = pages.Start
	local card = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 40, 1, -40), Size = UDim2.fromOffset(300, 150),
		BackgroundColor3 = Ui.Dark, BackgroundTransparency = 0.25,
	}, start)
	Ui.round(card, 6)
	text(card, 18, 12, 264, 30, { Text = player.DisplayName, TextSize = 24, TextTruncate = Enum.TextTruncate.AtEnd })
	local totals: { [string]: any } = {}
	for i, stat in Catalog.Stats do
		local x = 18 + (i - 1) * 92
		totals[stat] = text(card, x, 56, 88, 40, { TextSize = 32 })
		text(card, x, 98, 88, 20, { Text = (Texts.Stat :: any)[stat], TextSize = 14, TextColor3 = MUTED })
	end
	local play = Ui.button({
		TextSize = 34, BackgroundColor3 = GREEN, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -40, 1, -40), Size = UDim2.fromOffset(300, 82),
	}, start)
	local status = Ui.label({
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -40, 1, -132), Size = UDim2.fromOffset(420, 26), TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, start)
	local carried = Ui.label({
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -40, 1, -160), Size = UDim2.fromOffset(420, 24), TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = MUTED,
	}, start)
	local unsaved = Ui.label({
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 40, 1, -196), Size = UDim2.fromOffset(420, 22), TextSize = 14,
		Text = Texts.Unsaved, TextXAlignment = LEFT, TextColor3 = Ui.Accent, Visible = false,
	}, start)

	-- Waffen ---------------------------------------------------------------------------------------
	local arms = panel("Waffen", 548)
	local options: { { Button: any, Slot: string, Id: string } } = {}
	local title = text(arms, 24, 88, 512, 34, { TextSize = 28 })
	local bars: { { Fill: any, Value: any, Read: (any) -> (number, string) } } = {}
	local function row(slot: string, ids: { string }, y: number, left: number, names: any)
		local width = (PANEL - 24 - left + 8) / #ids
		for i, id in ids do
			local b = Ui.button({
				Text = names[id].Name, TextSize = 16, TextWrapped = true,
				Position = UDim2.fromOffset(left + (i - 1) * width, y), Size = UDim2.fromOffset(width - 8, 52),
			}, arms)
			table.insert(options, { Button = b, Slot = slot, Id = id })
		end
	end
	row("Weapon", Weapons.Order, 24, 24, Weapons.List)
	for i, entry in {
		{ Texts.Bar.Damage, function(s: any) return s.Damage / 30, tostring(s.Damage) end },
		{ Texts.Bar.Rate, function(s: any) return s.FireRate / 9, string.format("%.1f/s", s.FireRate) end },
		{ Texts.Bar.Magazine, function(s: any) return s.MagSize / 45, tostring(s.MagSize) end },
		{ Texts.Bar.Reload, function(s: any) return 1.1 / s.ReloadTime, string.format("%.1f s", s.ReloadTime) end },
		{ Texts.Bar.Range, function(s: any) return math.sqrt(s.Range / 700), tostring(math.floor(s.Range)) end },
	} :: { { any } } do
		local y = 130 + (i - 1) * 30
		text(arms, 24, y, 130, 24, { Text = entry[1], TextSize = 16, TextColor3 = MUTED })
		local back = Ui.make("Frame", { Position = UDim2.fromOffset(160, y + 9), Size = UDim2.fromOffset(300, 6), BackgroundColor3 = Ui.Panel }, arms)
		local fill = Ui.make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.Accent }, back)
		local value = text(arms, 470, y, 66, 24, { TextSize = 16, TextXAlignment = Enum.TextXAlignment.Right })
		table.insert(bars, { Fill = fill, Value = value, Read = entry[2] })
	end
	for i, slot in Weapons.Slots do
		local y = 296 + (i - 1) * 64
		text(arms, 24, y, 100, 52, { Text = (Texts.Slot :: any)[slot], TextSize = 18 })
		row(slot, Weapons.AttachmentOrder[slot], y, 130, Weapons.Attachments[slot])
	end
	text(arms, 24, 496, 512, 40, { Text = Texts.LoadoutHint, TextSize = 14, TextColor3 = MUTED, TextWrapped = true })

	-- Karten fuer Aussehen und Shop ------------------------------------------------------------------
	local function cards(name: string, ids: { string }, click: (string) -> ()): (any, { [string]: { Button: any, Note: any } })
		local frame = panel(name, 516)
		text(frame, 24, 18, 512, 30, { Text = (Texts.Page :: any)[name], TextSize = 26 })
		local list = {}
		for i, id in ids do
			local look = Catalog.Looks[id]
			local b = Ui.button({
				Text = "", Position = UDim2.fromOffset(24 + ((i - 1) % 3) * 174, 62 + (i - 1) // 3 * 172), Size = UDim2.fromOffset(164, 162),
			}, frame)
			for k, color in look.Colors do -- Farben des Musters
				Ui.make("Frame", {
					Position = UDim2.fromOffset(10 + (k - 1) * 36, 10), Size = UDim2.fromOffset(36, 78), BackgroundColor3 = Color3.fromRGB(table.unpack(color)),
				}, b)
			end
			text(b, 10, 94, 146, 26, { Text = look.Name, TextSize = 19 })
			local note = text(b, 10, 122, 146, 24, { TextSize = 15 })
			list[id] = { Button = b, Note = note }
			b.Activated:Connect(function()
				click(id)
			end)
		end
		return frame, list
	end
	local refresh: () -> ()
	local lookPanel, lookCards = cards("Aussehen", Catalog.Order, function(id)
		if Catalog.owns(player:GetAttribute("Owned"), id) then
			picked = nil
			Remotes.SetLook:FireServer(id)
		else
			picked = id -- nur anprobieren
		end
		refresh()
	end)
	text(lookPanel, 24, 416, 512, 60, { Text = Texts.LookHint, TextSize = 15, TextColor3 = MUTED, TextWrapped = true })
	local wares = {}
	for _, id in Catalog.Order do
		if Catalog.Looks[id].Price > 0 then
			table.insert(wares, id)
		end
	end
	local shopPanel, shopCards = cards("Shop", wares, function(id)
		picked = id
		refresh()
	end)
	local buy = Ui.button({ Position = UDim2.fromOffset(24, 412), Size = UDim2.fromOffset(512, 50), TextSize = 22 }, shopPanel)
	text(shopPanel, 24, 470, 512, 36, {
		Text = string.format(Texts.Earn, Catalog.Reward.Kills, Catalog.Reward.Flags, Catalog.Reward.Wins), TextSize = 14, TextColor3 = MUTED,
	})

	-- Rangliste ------------------------------------------------------------------------------------
	local board = panel("Rangliste", 548)
	local kinds: { [string]: any } = {}
	for i, stat in Catalog.Stats do
		kinds[stat] = Ui.button({
			Text = (Texts.Stat :: any)[stat], TextSize = 18, Position = UDim2.fromOffset(24 + (i - 1) * 174, 20), Size = UDim2.fromOffset(164, 44),
		}, board)
	end
	local rows: { { Back: any, Place: any, Name: any, Value: any } } = {}
	for i = 1, Catalog.BoardSize do
		local back = Ui.make("Frame", { Position = UDim2.fromOffset(24, 76 + (i - 1) * 40), Size = UDim2.fromOffset(512, 36), BackgroundColor3 = Ui.Panel, BackgroundTransparency = 0.4 }, board)
		Ui.round(back, 3)
		table.insert(rows, {
			Back = back,
			Place = text(back, 14, 0, 40, 36, { Text = tostring(i), TextSize = 18, TextColor3 = if i <= 3 then Ui.Accent else MUTED }),
			Name = text(back, 60, 0, 330, 36, { TextSize = 18, TextTruncate = Enum.TextTruncate.AtEnd }),
			Value = text(back, 400, 0, 98, 36, { TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right }),
		})
	end
	local nobody = text(board, 24, 230, 512, 40, { Text = Texts.BoardEmpty, TextSize = 18, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Center })
	local mine = text(board, 24, 486, 512, 40, { TextSize = 18 })

	local function refreshBoard()
		local live = {}
		for _, other in Players:GetPlayers() do
			local value = other:GetAttribute(ranking)
			if type(value) == "number" then
				table.insert(live, { Id = other.UserId, Name = other.Name, Value = value })
			end
		end
		local list = Catalog.board(State:GetAttribute("Board_" .. ranking), live)
		for i, r in rows do
			local entry = list[i]
			r.Back.Visible = entry ~= nil
			if entry then
				r.Name.Text, r.Value.Text = entry.Name, tostring(entry.Value)
				r.Back.BackgroundColor3 = if entry.Id == player.UserId then GREEN else Ui.Panel
			end
		end
		nobody.Visible = #list == 0
		mine.Text = string.format(Texts.Mine, number(ranking), (Texts.Stat :: any)[ranking])
		for stat, button in kinds do
			mark(button, stat == ranking)
		end
	end

	function refresh()
		local shown = Menu.Open
		root.Visible = shown
		hint.Visible = not shown
		for name, tab in tabs do
			pages[name].Visible = name == page
			tab.Line.Visible = name == page
			tab.Button.TextColor3 = if name == page then Ui.Accent else Ui.White
		end
		coins.Text = string.format(Texts.Coins, number("Coins"))
		for _, stat in Catalog.Stats do
			totals[stat].Text = tostring(number(stat))
		end
		play.Text = if ready then Texts.Resume else Texts.Play
		carried.Text = string.format(Texts.Carried, Weapons.List[choice.Weapon].Name)
		unsaved.Visible = player:GetAttribute("Unsaved") == true

		local stats = Weapons.resolve(choice)
		title.Text = Weapons.List[choice.Weapon].Name
		for _, entry in options do
			mark(entry.Button, choice[entry.Slot] == entry.Id)
		end
		for _, b in bars do
			local share, value = b.Read(stats)
			b.Fill.Size = UDim2.fromScale(math.clamp(share, 0.03, 1), 1)
			b.Value.Text = value
		end

		local owned, worn = player:GetAttribute("Owned"), player:GetAttribute("Look") or Catalog.Default
		for name, list in { Aussehen = lookCards, Shop = shopCards } do
			for id, entry in list do
				local has = Catalog.owns(owned, id)
				entry.Note.Text = if id == worn then Texts.Worn elseif has then Texts.Owned else string.format(Texts.Coins, Catalog.Looks[id].Price)
				entry.Note.TextColor3 = if id == worn then Ui.Accent elseif has then MUTED else Ui.White
				entry.Button.BackgroundColor3 = if id == picked then Color3.fromRGB(96, 98, 86) elseif id == worn and name == "Aussehen" then GREEN else Ui.Panel
			end
		end
		local price = if picked then Catalog.Looks[picked].Price else 0
		local canBuy = false
		if not picked then
			buy.Text = Texts.Pick
		elseif picked == worn then
			buy.Text = Texts.Worn
		elseif Catalog.owns(owned, picked) then
			buy.Text = Texts.Wear
			canBuy = true
		elseif number("Coins") < price then
			buy.Text = string.format(Texts.TooExpensive, price - number("Coins"))
		else
			buy.Text = string.format(Texts.Buy, price)
			canBuy = true
		end
		buy.BackgroundColor3 = if canBuy then GREEN else Ui.Panel
		buy.TextColor3 = if canBuy then Ui.White else MUTED
		refreshBoard()

		Showroom.Open = shown
		Showroom.Loadout = table.clone(choice)
		Showroom.Weapon = page == "Waffen"
		Showroom.Look = if page == "Shop" or page == "Aussehen" then picked else nil
		Showroom.Panel = if not shown then 0 elseif page == "Start" then 160 else PANEL + 50
	end

	local function show(open: boolean, name: string?)
		Menu.Open = open
		Gun.MenuOpen = open
		page = name or page
		picked = nil
		Showroom.Yaw = 0
		refresh()
		task.spawn(function() -- Spielerliste und Chat von Roblox wuerden die Tafeln verdecken
			pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not open)
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, not open)
			end)
		end)
	end
	local function leave()
		if not ready then
			ready = true
			Remotes.Play:FireServer()
		end
		show(false)
	end

	for name, tab in tabs do
		tab.Button.Activated:Connect(function()
			show(true, name)
		end)
	end
	for _, entry in options do
		entry.Button.Activated:Connect(function()
			choice[entry.Slot] = entry.Id
			refresh()
			Remotes.SetLoadout:FireServer(choice)
		end)
	end
	for stat, button in kinds do
		button.Activated:Connect(function()
			ranking = stat
			refresh()
		end)
	end
	buy.Activated:Connect(function()
		if not picked then
			return
		elseif Catalog.owns(player:GetAttribute("Owned"), picked) then
			Remotes.SetLook:FireServer(picked)
		elseif number("Coins") >= Catalog.Looks[picked].Price then
			Remotes.Buy:FireServer(picked)
		end
	end)
	play.Activated:Connect(leave)
	hint.Activated:Connect(function()
		show(true, "Start")
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local wanted = if input.KeyCode == Enum.KeyCode.B then "Waffen" elseif input.KeyCode == Enum.KeyCode.M then "Start" else nil
		if not wanted then
			return
		elseif Menu.Open and (page == wanted or wanted == "Start") and ready then
			show(false)
		else
			show(true, wanted)
		end
	end)

	-- Soldat oder Waffe mit Maus oder Finger drehen
	local dragging: any = nil
	local lastX = 0
	root.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, lastX = input, input.Position.X
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseMovement) then
			Showroom.Yaw += (input.Position.X - lastX) * 0.01
			lastX = input.Position.X
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = nil
		end
	end)

	for _, name in { "Coins", "Flags", "Kills", "Wins", "Look", "Owned", "Unsaved" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	local waited = 0
	RunService.Heartbeat:Connect(function(dt)
		waited += dt
		if not Menu.Open or waited < 0.25 then
			return
		end
		waited = 0
		local phase = State:GetAttribute("Phase")
		local left = math.max(0, math.ceil((State:GetAttribute("EndsAt") or 0) - workspace:GetServerTimeNow()))
		status.Text = if phase == "Playing" then string.format(Texts.StatusPlaying, left // 60, left % 60)
			elseif phase == "Voting" then string.format(Texts.StatusVoting, left)
			elseif phase == "Result" then Texts.StatusResult
			else Texts.StatusWaiting
		if page == "Rangliste" then
			refreshBoard()
		end
	end)
	show(true, "Start")
end

Menu.Open = false

return Menu
