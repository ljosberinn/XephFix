local addonName, Private = ...

table.insert(Private.LoginFnQueue, function()
	if not XephUISaved.UIScale then
		return
	end

	local expectedScale = 768 / 1440
	local currentWidth, currentHeight = GetPhysicalScreenSize()

	local frame = CreateFrame("Frame")

	local function Scale(scaleNumber)
		local numberedScale = tonumber(scaleNumber) or 1.0

		-- Validate scale
		if numberedScale <= 0.001 or numberedScale > 1 then
			numberedScale = 1.0
		end

		-- Checked at call time because every caller may run after a delay that combat can start within.
		if InCombatLockdown() then
			frame:RegisterEvent("PLAYER_REGEN_ENABLED")
			return
		end

		C_CVar.SetCVar("uiScale", numberedScale)
		UIParent:SetScale(numberedScale)
	end

	frame:RegisterEvent("LOADING_SCREEN_DISABLED")
	frame:RegisterEvent("UI_SCALE_CHANGED")
	frame:RegisterEvent("DISPLAY_SIZE_CHANGED")

	frame:SetScript("OnEvent", function(self, event, ...)
		if event == "PLAYER_REGEN_ENABLED" then
			self:UnregisterEvent("PLAYER_REGEN_ENABLED")
			Scale(expectedScale)
		elseif event == "LOADING_SCREEN_DISABLED" then
			self:UnregisterEvent("LOADING_SCREEN_DISABLED")

			C_Timer.After(0.5, function()
				Scale(expectedScale)
			end)
		elseif event == "UI_SCALE_CHANGED" then
			C_Timer.After(0.1, function()
				local current = tonumber(C_CVar.GetCVar("uiScale"))

				if math.abs(current - expectedScale) > 0.001 then
					Scale(expectedScale)
				end
			end)
		elseif event == "DISPLAY_SIZE_CHANGED" then
			local newWidth, newHeight = GetPhysicalScreenSize()

			if newWidth ~= currentWidth or newHeight ~= currentHeight then
				print(
					string.format("Resolution changed from %dx%d to %dx%d", currentWidth, currentHeight, newWidth,
						newHeight
					))
				currentWidth, currentHeight = newWidth, newHeight
				-- Reapply saved scale
				Scale(expectedScale)
				print("UI Scale reapplied: " .. string.format("%.2f", expectedScale))
			end
		end
	end)
end)
