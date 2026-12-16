local addonName, Private = ...

table.insert(Private.LoginFnQueue, function()
	if not XephUISaved.TargetShield then
		return
	end

	local frame = CreateFrame("Frame", "XephUITargetShieldTracker", UIParent)

	frame:SetSize(100, 24)
	frame:SetPoint("CENTER", UIParent, "CENTER", 0, 100)
	frame:RegisterEvent("PLAYER_TARGET_CHANGED")
	frame:RegisterUnitEvent("UNIT_ABSORB_AMOUNT_CHANGED", "target")

	frame.text = frame:CreateFontString(nil, "OVERLAY", "GameTooltipText")
	frame.text:SetPoint("CENTER", frame)
	frame.text:SetFontHeight(18)

	local isUpdateQueued = false

	local function Update()
		isUpdateQueued = false

		if
			not UnitExists("target")
			or UnitIsPlayer("target")
			or (UnitIsFriend("player", "target") and not UnitCanAttack("player", "target"))
		then
			frame:SetAlpha(0)
			return
		end

		local total = UnitGetTotalAbsorbs("target")

		frame.text:SetText(string.format("ABSORB: %s", AbbreviateNumbers(total)))
		frame.text:ClearAllPoints()
		frame.text:SetPoint("CENTER", frame)
		frame:SetAlpha(total)
	end

	frame:SetScript("OnEvent", function()
		if isUpdateQueued then
			return
		end

		isUpdateQueued = true
		C_Timer.After(0.33, Update)
	end)
end)
