--!strict
-- StudMap: helpers for building bright studded maps from code, plus a seeded obby section generator
-- and a server-side kill brick / checkpoint handler.
-- Place at: ServerScriptService/Server/StudMap (Rojo: src/server/StudMap.luau)
-- Run the builders from the command bar, through the Studio MCP server, or once at server start.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

export type MapPalette = {
	platform: Color3,
	platformAlt: Color3,
	hazard: Color3,
	checkpoint: Color3,
	ground: Color3,
}

export type PartProps = {
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	studs: boolean?,
	tag: string?,
	name: string?,
	parent: Instance,
}

export type ObbyProps = {
	origin: CFrame,
	seed: number,
	jumps: number,
	firstStage: number?, -- stage number of this section's first checkpoint; defaults to 1
	palette: MapPalette,
	parent: Instance,
}

local KILL_TAG = "KillBrick"
local CHECKPOINT_TAG = "Checkpoint"
local CHECKPOINT_EVERY = 6
local HAZARD_EVERY = 4
local PLATFORM_SIZE = Vector3.new(8, 1, 8)
local MIN_GAP = 4
local MAX_GAP = 9
local MAX_RISE = 2.5
local MAX_SIDE_STEP = 6
local CHECKPOINT_SPAWN_HEIGHT = 4
local CHARACTER_WAIT_SECONDS = 10

local StudMap = {}

--[=[
	A preset palette in the Studded Classic colors. Copy and edit for each zone.
]=]
StudMap.classicPalette = {
	platform = Color3.fromHex("1E63D6"),
	platformAlt = Color3.fromHex("FFC21A"),
	hazard = Color3.fromHex("E23B2E"),
	checkpoint = Color3.fromHex("2BB24C"),
	ground = Color3.fromHex("6FBF4A"),
} :: MapPalette

--[=[
	Creates one anchored part. `studs` puts classic studs on top and inlets underneath.
]=]
function StudMap.part(props: PartProps): Part
	local part = Instance.new("Part")
	part.Name = props.name or "Brick"
	part.Anchored = true
	part.Size = props.size
	part.CFrame = props.cframe
	part.Color = props.color
	part.Material = props.material or Enum.Material.Plastic
	if props.studs ~= false then
		part.TopSurface = Enum.SurfaceType.Studs
		part.BottomSurface = Enum.SurfaceType.Inlet
	end
	if props.tag then
		CollectionService:AddTag(part, props.tag)
	end
	part.Parent = props.parent
	return part
end

--[=[
	A checkered stud floor made of `tilesX` x `tilesZ` tiles, alternating two colors.
	Big tiles keep the part count low; 16 to 32 studs per tile is a good start.
]=]
function StudMap.floor(
	origin: CFrame,
	tilesX: number,
	tilesZ: number,
	tileSize: number,
	colors: { Color3 },
	parent: Instance
): Model
	local model = Instance.new("Model")
	model.Name = "StudFloor"
	for x = 0, tilesX - 1 do
		for z = 0, tilesZ - 1 do
			local offset = Vector3.new((x - (tilesX - 1) / 2) * tileSize, 0, (z - (tilesZ - 1) / 2) * tileSize)
			StudMap.part({
				name = "Tile",
				size = Vector3.new(tileSize, 1, tileSize),
				cframe = origin * CFrame.new(offset),
				color = colors[(x + z) % #colors + 1],
				parent = model,
			})
		end
	end
	model.Parent = parent
	return model
end

--[=[
	Generates an obby section: platforms with seeded random gaps, rises and side steps, a hazard strip
	every few jumps (tagged KillBrick) and a checkpoint every few jumps (tagged Checkpoint).
	The same seed always builds the same section. Returns the model.
	Stage numbers must be unique in the place: give the next section
	firstStage = this section's firstStage + jumps // 6.
]=]
function StudMap.obbySection(props: ObbyProps): Model
	local random = Random.new(props.seed)
	local model = Instance.new("Model")
	model.Name = `ObbySection_{props.seed}`

	local cursor = props.origin
	for jump = 1, props.jumps do
		local isCheckpoint = jump % CHECKPOINT_EVERY == 0
		local color = if isCheckpoint
			then props.palette.checkpoint
			elseif jump % 2 == 0 then props.palette.platformAlt
			else props.palette.platform

		local stage = (props.firstStage or 1) + jump // CHECKPOINT_EVERY - 1
		local platform = StudMap.part({
			name = if isCheckpoint then `Checkpoint{stage}` else `Platform{jump}`,
			size = PLATFORM_SIZE,
			cframe = cursor,
			color = color,
			tag = if isCheckpoint then CHECKPOINT_TAG else nil,
			parent = model,
		})
		if isCheckpoint then
			platform:SetAttribute("Stage", stage)
		end

		if jump % HAZARD_EVERY == 0 and not isCheckpoint then
			-- A thin neon strip across the middle: readable, avoidable, always the hazard color.
			StudMap.part({
				name = "Hazard",
				size = Vector3.new(PLATFORM_SIZE.X, 0.4, 1.5),
				cframe = cursor * CFrame.new(0, PLATFORM_SIZE.Y / 2 + 0.2, 0),
				color = props.palette.hazard,
				material = Enum.Material.Neon,
				studs = false,
				tag = KILL_TAG,
				parent = model,
			})
		end

		local gap = random:NextNumber(MIN_GAP, MAX_GAP)
		local rise = random:NextNumber(0, MAX_RISE)
		local side = random:NextNumber(-MAX_SIDE_STEP, MAX_SIDE_STEP)
		cursor = cursor * CFrame.new(side, rise, -(PLATFORM_SIZE.Z + gap))
	end

	model.Parent = props.parent
	return model
end

local function characterHumanoid(hit: BasePart): (Player?, Humanoid?)
	local character = hit.Parent
	if not character or not character:IsA("Model") then
		return nil, nil
	end
	local player = Players:GetPlayerFromCharacter(character)
	return player, character:FindFirstChildOfClass("Humanoid")
end

local function findCheckpoint(stage: number): BasePart?
	for _, part in CollectionService:GetTagged(CHECKPOINT_TAG) do
		if part:IsA("BasePart") and part:GetAttribute("Stage") == stage then
			return part
		end
	end
	return nil
end

-- CharacterAdded can fire before the character is in the workspace and before the engine has moved
-- it to a spawn, so wait for both and then one more frame before moving it.
local function moveToCheckpoint(player: Player, character: Model)
	local stage = player:GetAttribute("Stage")
	local checkpoint = if typeof(stage) == "number" then findCheckpoint(stage) else nil
	if not checkpoint then
		return
	end
	if not character:IsDescendantOf(workspace) then
		character.AncestryChanged:Wait()
	end
	if not character:WaitForChild("HumanoidRootPart", CHARACTER_WAIT_SECONDS) then
		return
	end
	task.wait()
	if player.Character == character then
		local height = checkpoint.Size.Y / 2 + CHECKPOINT_SPAWN_HEIGHT
		character:PivotTo(checkpoint.CFrame * CFrame.new(0, height, 0))
	end
end

local function respawnAtCheckpoints()
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			moveToCheckpoint(player, character)
		end)
		if player.Character then
			task.spawn(moveToCheckpoint, player, player.Character)
		end
	end

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

--[=[
	Server only. Kills players who touch KillBrick parts, remembers the highest Checkpoint each
	player touched (the "Stage" attribute on the player) and respawns them there. Works for parts
	added later, so streamed or generated sections are covered.
]=]
function StudMap.startHazards()
	local function onKillBrick(instance: Instance)
		if not instance:IsA("BasePart") then
			return
		end
		instance.Touched:Connect(function(hit: BasePart)
			local _, humanoid = characterHumanoid(hit)
			if humanoid and humanoid.Health > 0 then
				humanoid.Health = 0
			end
		end)
	end

	local function onCheckpoint(instance: Instance)
		if not instance:IsA("BasePart") then
			return
		end
		instance.Touched:Connect(function(hit: BasePart)
			local player = characterHumanoid(hit)
			local stage = instance:GetAttribute("Stage")
			if not player or typeof(stage) ~= "number" then
				return
			end
			local saved = player:GetAttribute("Stage")
			local current = if typeof(saved) == "number" then saved else 0
			if stage > current then
				player:SetAttribute("Stage", stage)
			end
		end)
	end

	for _, part in CollectionService:GetTagged(KILL_TAG) do
		onKillBrick(part)
	end
	CollectionService:GetInstanceAddedSignal(KILL_TAG):Connect(onKillBrick)

	for _, part in CollectionService:GetTagged(CHECKPOINT_TAG) do
		onCheckpoint(part)
	end
	CollectionService:GetInstanceAddedSignal(CHECKPOINT_TAG):Connect(onCheckpoint)

	respawnAtCheckpoints()
end

return StudMap
