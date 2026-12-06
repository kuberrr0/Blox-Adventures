--!nonstrict
-- Key bindings shown in the controls panel (F1). Controllers bind these through ContextActionService.
return {
	{ Action = "Light", Keys = { Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2 }, Label = "LMB", Desc = "Light attack (combo)" },
	{ Action = "Heavy", Keys = { Enum.KeyCode.F, Enum.KeyCode.ButtonR1 }, Label = "F", Desc = "Heavy attack" },
	{ Action = "Block", Keys = { Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonL2 }, Label = "RMB", Desc = "Block (tap just before a hit to parry)" },
	{ Action = "Dodge", Keys = { Enum.KeyCode.Q, Enum.KeyCode.ButtonB }, Label = "Q", Desc = "Dodge roll" },
	{ Action = "Sprint", Keys = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 }, Label = "Shift", Desc = "Sprint / gallop" },
	{ Action = "Grab", Keys = { Enum.KeyCode.G, Enum.KeyCode.ButtonX }, Label = "G", Desc = "Grab, then LMB slam or G throw" },
	{ Action = "Finisher", Keys = { Enum.KeyCode.X, Enum.KeyCode.ButtonY }, Label = "X", Desc = "Finisher on a weakened enemy" },
	{ Action = "LockOn", Keys = { Enum.KeyCode.T, Enum.UserInputType.MouseButton3, Enum.KeyCode.ButtonR3 }, Label = "T", Desc = "Lock on" },
	{ Action = "Bow", Keys = { Enum.KeyCode.R, Enum.KeyCode.ButtonL1 }, Label = "R", Desc = "Hold to draw bow, release to fire" },
	{ Action = "Hook", Keys = { Enum.KeyCode.C, Enum.KeyCode.DPadUp }, Label = "C", Desc = "Chainhook" },
	{ Action = "Eat", Keys = { Enum.KeyCode.V, Enum.KeyCode.DPadRight }, Label = "V", Desc = "Quick-eat food (heal)" },
	{ Action = "Lantern", Keys = { Enum.KeyCode.L, Enum.KeyCode.DPadDown }, Label = "L", Desc = "Lantern" },
	{ Action = "Whistle", Keys = { Enum.KeyCode.H, Enum.KeyCode.DPadLeft }, Label = "H", Desc = "Whistle for your mount" },
	{ Action = "Menu", Keys = { Enum.KeyCode.M, Enum.KeyCode.ButtonSelect }, Label = "M", Desc = "Menu (gear, skills, quests, map)" },
	{ Action = "Cursor", Keys = { Enum.KeyCode.LeftAlt }, Label = "Alt", Desc = "Free the mouse cursor" },
	{ Action = "Help", Keys = { Enum.KeyCode.F1 }, Label = "F1", Desc = "Show / hide controls" },
}
