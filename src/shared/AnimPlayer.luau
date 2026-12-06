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
-- weight (0..1), length (stretch the clip to this duration)
function AnimPlayer.play(model, clipName, opts)
	local clip = Clips[clipName]
	if not model or not clip then
		return nil
	end
	opts = opts or {}
	local state = active[model]
	if not state then
		state = { motors = motorsOf(model), tracks = {} }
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
	local track = {
		clip = clip, t = 0, speed = speed, fade = opts.fade or 0.08, weight = 0, target = opts.weight or 1,
		looped = opts.loop == nil and clip.Looped or opts.loop, stopping = false, hold = opts.hold,
	}
	state.tracks[clipName] = track
	return track
end

function AnimPlayer.stop(model, clipName, fade)
	local state = active[model]
	local track = state and state.tracks[clipName]
	if track then
		track.stopping = true
		track.fade = fade or track.fade
	end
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

local function step(dt)
	for model, state in active do
		if not model.Parent then
			active[model] = nil
			continue
		end
		local any = false
		for name, track in state.tracks do
			track.t += dt * track.speed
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
			end
			local rate = dt / math.max(track.fade, 0.01)
			if track.stopping then
				track.weight -= rate
				if track.weight <= 0 then
					state.tracks[name] = nil
					continue
				end
			else
				track.weight = math.min(track.target, track.weight + rate)
			end
			any = true
			for joint, motor in state.motors do
				if track.clip.Keys[1].J[joint] then
					local cf = sample(track.clip, track.t, joint)
					local w = math.clamp(track.weight, 0, 1)
					motor.Transform = motor.Transform:Lerp(cf, w)
				end
			end
		end
		if not any and next(state.tracks) == nil then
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
