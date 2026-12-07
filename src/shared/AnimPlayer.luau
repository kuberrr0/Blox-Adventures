--!nonstrict
-- Plays the keyframe clips in shared/AnimClips on any R15 rig by writing Motor6D.Transform after Roblox's own
-- Animator each frame. Client-side and purely visual: needs no uploaded animation ids. (For other players to see
-- *your* attack swings in a live game, upload the matching KeyframeSequences and set Config/Animations.)
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Clips = require(ReplicatedStorage.Shared.AnimClips)

local AnimPlayer = {}

local JOINT_PART = {
	Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head",
	RightShoulder = "RightUpperArm", RightElbow = "RightLowerArm", RightWrist = "RightHand",
	LeftShoulder = "LeftUpperArm", LeftElbow = "LeftLowerArm", LeftWrist = "LeftHand",
	RightHip = "RightUpperLeg", RightKnee = "RightLowerLeg", RightAnkle = "RightFoot",
	LeftHip = "LeftUpperLeg", LeftKnee = "LeftLowerLeg", LeftAnkle = "LeftFoot",
}

local rad = math.rad
local active = {} -- [model] = { motors = {}, tracks = { [name] = track } }

local function ease(style, a)
	if style == "Linear" then
		return a
	elseif style == "Quad" then
		return 1 - (1 - a) * (1 - a)
	end
	return a < 0.5 and 4 * a * a * a or 1 - (-2 * a + 2) ^ 3 / 2
end

local function keyCF(key, joint)
	local j = key.J[joint]
	if not j then
		return CFrame.identity
	end
	local p, r = j[1], j[2]
	return CFrame.new(p) * CFrame.Angles(rad(r.X), rad(r.Y), rad(r.Z))
end

local function sample(clip, t, joint)
	local keys = clip.Keys
	if #keys == 1 or t <= keys[1].T then
		return keyCF(keys[1], joint)
	end
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if t <= b.T then
			local f = (b.T > a.T) and (t - a.T) / (b.T - a.T) or 1
			return keyCF(a, joint):Lerp(keyCF(b, joint), ease(b.E, f))
		end
	end
	return keyCF(keys[#keys], joint)
end

local function motorsOf(model)
	local m = {}
	for joint, partName in JOINT_PART do
		local part = model:FindFirstChild(partName)
		local motor = part and part:FindFirstChild(joint)
		if motor and motor:IsA("Motor6D") then
			m[joint] = motor
		end
	end
	return m
end

-- Play a clip. opts: speed, fade (seconds), loop (override), hold (stay on the last frame until stopped),
-- weight (0..1), length (stretch the clip to this duration), priority (higher draws on top; default from the
-- clip: locomotion 0, traversal/riding 1, actions 2), fadeOut (non-looping clips start blending out this long
-- before their end so they hand back to whatever is underneath without snapping)
local order = 0
function AnimPlayer.play(model, clipName, opts)
	local clip = Clips[clipName]
	if not model or not clip then
		return nil
	end
	opts = opts or {}
	local state = active[model]
	if not state then
		state = { motors = motorsOf(model), tracks = {}, freezeUntil = 0 }
		active[model] = state
		model.AncestryChanged:Connect(function(_, parent)
			if not parent then
				active[model] = nil
			end
		end)
	end
	local speed = opts.speed or 1
	if opts.length and opts.length > 0 then
		speed = clip.Length / opts.length
	end
	order += 1
	local old = state.tracks[clipName]
	local track = {
		clip = clip, t = 0, speed = speed, fade = opts.fade or 0.08, weight = old and old.weight or 0, target = opts.weight or 1,
		looped = opts.loop == nil and clip.Looped or opts.loop, stopping = false, hold = opts.hold,
		priority = opts.priority or clip.Priority or 2, order = order, fadeOut = opts.fadeOut or clip.FadeOut or 0.12,
	}
	state.tracks[clipName] = track
	return track
end

-- Fade a playing clip's weight toward w (0..1) without restarting it (used to blend locomotion).
function AnimPlayer.setWeight(model, clipName, w, fade)
	local state = active[model]
	local track = state and state.tracks[clipName]
	if track then
		track.target = w
		if fade then
			track.fade = fade
		end
	end
end

-- Freeze every clip on a model for a moment (hit-stop on impact).
function AnimPlayer.hitstop(model, duration)
	local state = active[model]
	if state then
		state.freezeUntil = math.max(state.freezeUntil, os.clock() + duration)
	end
end

function AnimPlayer.stop(model, clipName, fade)
	local state = active[model]
	local track = state and state.tracks[clipName]
	if track then
		track.stopping = true
		track.fade = fade or track.fade
	end
end

function AnimPlayer.time(model, clipName)
	local state = active[model]
	local track = state and state.tracks[clipName]
	return track and track.t or nil
end

function AnimPlayer.isPlaying(model, clipName)
	local state = active[model]
	local track = state and state.tracks[clipName]
	return track ~= nil and not track.stopping
end

function AnimPlayer.setSpeed(model, clipName, speed)
	local state = active[model]
	local track = state and state.tracks[clipName]
	if track then
		track.speed = speed
	end
end

local function byPriority(a, b)
	if a.priority ~= b.priority then
		return a.priority < b.priority
	end
	return a.order < b.order
end

local list = {}
local function step(dt)
	local now = os.clock()
	for model, state in active do
		if not model.Parent then
			active[model] = nil
			continue
		end
		local tdt = now < state.freezeUntil and 0 or dt
		table.clear(list)
		for name, track in state.tracks do
			track.t += tdt * track.speed
			local len = track.clip.Length
			if track.t >= len then
				if track.looped then
					track.t %= len
				else
					track.t = len
					if not track.hold then
						track.stopping = true
					end
				end
			elseif not track.looped and not track.hold and not track.stopping and len > track.fadeOut * 2
				and track.t >= len - track.fadeOut then
				-- start handing back early so the end of the clip blends into what's underneath
				track.stopping = true
				track.fade = track.fadeOut
			end
			local rate = dt / math.max(track.fade, 0.01)
			if track.stopping then
				track.weight -= rate
				if track.weight <= 0 then
					state.tracks[name] = nil
					continue
				end
			elseif track.weight < track.target then
				track.weight = math.min(track.target, track.weight + rate)
			elseif track.weight > track.target then
				track.weight = math.max(track.target, track.weight - rate)
			end
			if track.weight > 0.001 then
				table.insert(list, track)
			end
		end
		table.sort(list, byPriority)
		for _, track in list do
			local w = math.clamp(track.weight, 0, 1)
			local first = track.clip.Keys[1].J
			for joint, motor in state.motors do
				if first[joint] then
					motor.Transform = motor.Transform:Lerp(sample(track.clip, track.t, joint), w)
				end
			end
		end
		if next(state.tracks) == nil then
			active[model] = nil
		end
	end
end

if RunService:IsClient() then
	RunService.Stepped:Connect(function(_, dt)
		step(dt)
	end)
end

return AnimPlayer
