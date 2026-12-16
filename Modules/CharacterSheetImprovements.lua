local addonName, Private = ...

table.insert(Private.LoginFnQueue, function()
	if not XephUISaved.CharacterSheetImprovements then
		return
	end

	-- Tyfon Character Sheet
	local characterOpen = false

	-- itemIDs for async loading
	---@type table<number, { unit: string, slot: number }>
	local itemInfoRequested = {}

	-- Hooking NotifyInspect to remember the unit last inspected
	-- This will be used async when INSPECT_READY is called
	local inspecting = false
	---@type string|nil
	local lastInspectUnit = nil
	---@type string|nil
	local lastInspectGuid = nil

	hooksecurefunc("NotifyInspect", function(unit)
		if unit == "mouseover" or unit == GetUnitName("player") then
			return
		end

		lastInspectUnit = unit
		lastInspectGuid = UnitGUID(unit)
	end)

	---@type table<number, string>
	local slotNameMap = {
		[Enum.InventoryType.IndexHeadType] = "Head",
		[Enum.InventoryType.IndexNeckType] = "Neck",
		[Enum.InventoryType.IndexShoulderType] = "Shoulder",
		[Enum.InventoryType.IndexBodyType] = "Shirt",
		[Enum.InventoryType.IndexChestType] = "Chest",
		[Enum.InventoryType.IndexWaistType] = "Waist",
		[Enum.InventoryType.IndexLegsType] = "Legs",
		[Enum.InventoryType.IndexFeetType] = "Feet",
		[Enum.InventoryType.IndexWristType] = "Wrist",
		[Enum.InventoryType.IndexHandType] = "Hands",
		[Enum.InventoryType.IndexFingerType] = "Finger0",
		[Enum.InventoryType.IndexTrinketType] = "Finger1",
		[Enum.InventoryType.IndexWeaponType] = "Trinket0",
		[Enum.InventoryType.IndexShieldType] = "Trinket1",
		[Enum.InventoryType.IndexRangedType] = "Back",
		[Enum.InventoryType.IndexCloakType] = "MainHand",
		[Enum.InventoryType.Index2HweaponType] = "SecondaryHand",
		[Enum.InventoryType.IndexTabardType] = "Tabard",
	}

	---@param slot number
	---@param itemLink string
	---@return boolean
	local function SlotIsEnchantable(slot, itemLink)
		if Private.IsClassicForever then
			return false -- todo
		end

		-- shields and held-in-off-hand items are armor and can't be enchanted
		if slot == INVSLOT_OFFHAND then
			local classID = select(6, C_Item.GetItemInfoInstant(itemLink))
			return classID == Enum.ItemClass.Weapon
		end

		return slot == Enum.InventoryType.IndexHeadType
			or slot == Enum.InventoryType.IndexShoulderType
			or slot == Enum.InventoryType.IndexChestType
			or slot == Enum.InventoryType.IndexLegsType
			or slot == Enum.InventoryType.IndexFeetType
			or slot == Enum.InventoryType.IndexFingerType
			or slot == Enum.InventoryType.IndexTrinketType
			or slot == Enum.InventoryType.IndexCloakType
	end

	---@param unit string
	---@param slot number
	---@return string?
	local function GetSlotFrameName(unit, slot)
		return slotNameMap[slot]
			and string.format("%s%sSlot", unit == "player" and "Character" or "Inspect", slotNameMap[slot])
			or nil
	end

	-- Returns true if the slot is on the right side of the character panel
	---@param slot number
	---@return boolean
	local function IsRightSide(slot)
		return slot == Enum.InventoryType.IndexWaistType
			or slot == Enum.InventoryType.IndexLegsType
			or slot == Enum.InventoryType.IndexFeetType
			or slot == Enum.InventoryType.IndexHandType
			or slot == Enum.InventoryType.IndexFingerType
			or slot == Enum.InventoryType.IndexTrinketType
			or slot == Enum.InventoryType.IndexWeaponType
			or slot == Enum.InventoryType.IndexShieldType
			or slot == Enum.InventoryType.IndexCloakType
	end

	---@class CharacterSheetSlotFrames
	---@field LevelText FontString
	---@field EnchantText FontString
	---@field GemFrames [Button, Button, Button]

	---@type table<string, CharacterSheetSlotFrames>
	local slotFrames = {}

	---@param slot number
	---@param slotFrameName string
	---@return FontString, FontString, [Button, Button, Button]
	local function SetupFrames(slot, slotFrameName)
		local existingFrames = slotFrames[slotFrameName]

		if existingFrames then
			return existingFrames.LevelText, existingFrames.EnchantText, existingFrames.GemFrames
		end

		local rightSide = IsRightSide(slot)
		local framePoint = rightSide and "RIGHT" or "LEFT"
		local parentPoint = rightSide and "LEFT" or "RIGHT"
		local offsetX = rightSide and -10 or 9

		---@type Frame
		local parentFrame = _G[slotFrameName]

		local LevelText = _G[slotFrameName .. "XephIlvl"]
		if LevelText == nil then
			LevelText = parentFrame:CreateFontString(slotFrameName .. "XephIlvl", "ARTWORK", "GameTooltipText")

			if slot == 16 or slot == 17 then -- weapons put the ilvl on top
				LevelText:SetPoint("BOTTOM", parentFrame, "TOP", 0, 5)
			else
				LevelText:SetPoint(framePoint, parentFrame, parentPoint, offsetX, 0)
			end

			LevelText:SetFont(LevelText:GetFont(), 12)
			LevelText:SetShadowColor(0, 0, 0)
			LevelText:SetShadowOffset(1, -1)
		end

		local EnchantText = _G[slotFrameName .. "XephEnchant"]
		if EnchantText == nil then
			EnchantText = parentFrame:CreateFontString(slotFrameName .. "XephEnchant", "ARTWORK", "GameTooltipText")
			EnchantText:SetPoint(framePoint, parentFrame, parentPoint, offsetX, -12)
			EnchantText:SetFont(EnchantText:GetFont(), 10)
			EnchantText:SetShadowColor(0, 0, 0)
			EnchantText:SetShadowOffset(1, -1)
		end

		local ilvlSpacingX = 27
		local GemFrames = {}

		for i = 1, 3 do
			GemFrames[i] = _G[slotFrameName .. "XephGem" .. i]

			if GemFrames[i] == nil then
				GemFrames[i] = CreateFrame("Button", slotFrameName .. "XephGem" .. i, parentFrame,
					"UIPanelButtonTemplate")
				GemFrames[i]:SetSize(14, 14)
			end

			if slot == 16 or slot == 17 then
				GemFrames[i]:SetPoint("BOTTOM", parentFrame, "TOP", -14 + (15 * (i - 1)), 18)
			else
				local gemOffsetX = rightSide and offsetX - (15 * (i - 1)) or offsetX + (15 * (i - 1))
				gemOffsetX = rightSide and gemOffsetX - ilvlSpacingX or gemOffsetX + ilvlSpacingX
				GemFrames[i]:SetPoint(framePoint, parentFrame, parentPoint, gemOffsetX, 0)
			end
		end

		slotFrames[slotFrameName] = { LevelText = LevelText, EnchantText = EnchantText, GemFrames = GemFrames }

		return LevelText, EnchantText, GemFrames
	end

	local missingEnchantsLabel = "cheap fuck"
	local ENCHANT_PATTERN = ENCHANTED_TOOLTIP_LINE:gsub("%%s", "(.+)")
	local ITEM_LEVEL_PATTERN = ITEM_LEVEL:gsub("%%d", "(%%d+)")

	-- GetItemInfo can succeed while the link's tooltip data is still loading,
	-- so incomplete slots are rescanned once TOOLTIP_DATA_UPDATE delivers it
	---@type table<number, { unit: string, slot: number }>
	local pendingTooltipData = {}

	---@param unit string
	---@param slot number
	---@param itemLink string
	---@param initialItemLevel number
	---@return number, string
	local function ParseItemLevelAndEnchant(unit, slot, itemLink, initialItemLevel)
		local tooltipData = C_TooltipInfo.GetHyperlink(itemLink)

		if tooltipData == nil then
			return initialItemLevel, ""
		end

		local enchant = ""
		local itemLevelFound = false

		for _, line in ipairs(tooltipData.lines) do
			local leftText = line.leftText or ""
			local foundEnchant = leftText:match(ENCHANT_PATTERN)

			if foundEnchant ~= nil then
				local qualityPosition = string.find(foundEnchant, "|A:")

				if qualityPosition ~= nil then
					qualityPosition = qualityPosition - 2
					foundEnchant = string.sub(foundEnchant, 1, qualityPosition)
					enchant = foundEnchant:gsub("^.-%s%-%s", "")
				else
					enchant = foundEnchant
				end
			end

			local foundLevel = leftText:match(ITEM_LEVEL_PATTERN)

			if foundLevel then
				initialItemLevel = foundLevel
				itemLevelFound = true
			end
		end

		-- Every equippable item lists an item level, so its absence means the data is still loading
		if not itemLevelFound then
			pendingTooltipData[tooltipData.dataInstanceID] = { unit = unit, slot = slot }
			return initialItemLevel, ""
		end

		if enchant == "" and SlotIsEnchantable(slot, itemLink) then
			enchant = missingEnchantsLabel
		end

		return initialItemLevel, enchant
	end

	---@type FontString|nil
	local AverageItemLevelText = nil

	---@param unit string
	---@param slot number
	local function UpdateSlot(unit, slot)
		if unit == nil or slot == nil then
			return
		end

		local slotFrameName = GetSlotFrameName(unit, slot)
		if slotFrameName == nil or _G[slotFrameName] == nil then
			return
		end

		if not UnitIsUnit("player", unit) and slot == Enum.InventoryType.IndexHeadType then
			if AverageItemLevelText == nil then
				AverageItemLevelText = InspectModelFrame:CreateFontString("XephAvgIlvl", "OVERLAY", "GameTooltipText")
				AverageItemLevelText:SetPoint("TOP", InspectModelFrame, "TOP", 0, -5)
				AverageItemLevelText:SetShadowColor(0, 0, 0)
				AverageItemLevelText:SetShadowOffset(1, -1)
			end

			local averageLevel = C_PaperDollInfo.GetInspectItemLevel(unit)

			AverageItemLevelText:SetText("|cFFFFFFFF" .. averageLevel .. "|r")
			AverageItemLevelText:Show()
		end

		local LevelText, EnchantText, GemFrames = SetupFrames(slot, slotFrameName)
		local itemLink = GetInventoryItemLink(unit, slot)

		local _, itemQuality, initialItemLevel
		if itemLink ~= nil and itemLink ~= "" then
			_, _, itemQuality, initialItemLevel = C_Item.GetItemInfo(itemLink)

			if initialItemLevel == nil then
				local itemId = C_Item.GetItemInfoInstant(itemLink)
				itemInfoRequested[itemId] = { unit = unit, slot = slot }
			end
		end

		-- clear all if no item equipped or its info is still loading, so the
		-- previously inspected player's values don't linger
		if initialItemLevel == nil then
			LevelText:SetText("")
			EnchantText:SetText("")

			for i = 1, 3 do
				GemFrames[i]:Hide()
			end

			return
		end

		local itemLevel, enchant = ParseItemLevelAndEnchant(unit, slot, itemLink, initialItemLevel)

		-- -- set iLvl
		local colorInfo = ColorManager.GetColorDataForItemQuality(itemQuality)
		LevelText:SetText(colorInfo.hex .. itemLevel .. "|r")
		LevelText:Show()

		-- set enchant
		local color = enchant == missingEnchantsLabel and "FFFF0000" or "FF00FF00"

		-- find and strip existing color
		local newColor, coloredEnchant = enchant:match("|c(%x%x%x%x%x%x%x%x)(.+)|r") -- hex codes
		if coloredEnchant == nil then
			newColor, coloredEnchant = enchant:match("|c(n.+:)(.+)|r")         -- named color
		end
		if coloredEnchant then
			color = newColor
			enchant = coloredEnchant
		end

		-- need to check for quality symbols
		local qualityStart = string.find(enchant, "|A")
		local quality = ""
		if qualityStart then
			quality = string.sub(enchant, qualityStart)
			enchant = string.sub(enchant, 1, qualityStart - 1)
		end

		local maxLength = 18
		if maxLength > 0 and strlen(enchant) > maxLength then
			enchant = format("%." .. maxLength .. "s", enchant) .. "..."
		end
		enchant = enchant .. quality
		EnchantText:SetText("|c" .. color .. enchant .. "|r")
		EnchantText:Show()

		-- set gems
		local gemCount = C_Item.GetItemNumSockets(itemLink)
		for i = 1, 3 do
			if i <= gemCount then
				local gemId = C_Item.GetItemGemID(itemLink, i)

				if gemId ~= nil then
					-- todo: this taints
					-- local gem = Item:CreateFromItemID(gemId)
					local gemIcon = C_Item.GetItemIconByID(gemId)
					-- local _, gemLink = C_Item.GetItemInfo(gemId)
					GemFrames[i]:SetNormalTexture(gemIcon)
					GemFrames[i]:Show()

					-- Gem may not be loaded even if the item is, load async
					-- gem:ContinueOnItemLoad(function()
					-- GemFrames[i]:SetScript("OnEnter", function()
					-- 	GameTooltip:SetOwner(GemFrames[i], "ANCHOR_CURSOR")
					-- 	GameTooltip:SetHyperlink(gemLink)
					-- 	GameTooltip:Show()
					-- end)
					-- GemFrames[i]:SetScript("OnLeave", function()
					-- 	GameTooltip:Hide()
					-- end)
					-- end)
				else
					GemFrames[i]:SetNormalTexture("Interface\\ITEMSOCKETINGFRAME\\UI-EmptySocket-Prismatic.blp")
					-- GemFrames[i]:SetScript("OnEnter", nil)
					-- GemFrames[i]:SetScript("OnLeave", nil)
					GemFrames[i]:Show()
				end
			else
				GemFrames[i]:Hide()
			end
		end
	end

	---@param unit string
	local function UpdateAllSlots(unit)
		for slot = Enum.InventoryType.IndexHeadType, Enum.InventoryType.IndexTabardType do
			UpdateSlot(unit, slot)
		end
	end

	local eventFrame = CreateFrame("Frame")

	-- These fire constantly for tooltips and items of every other origin, so they are only listened to while a panel is
	-- open. Opening one rescans all of its slots, so nothing is missed in between.
	local function UpdateEventRegistration()
		if characterOpen then
			eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
			eventFrame:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
		else
			eventFrame:UnregisterEvent("PLAYER_EQUIPMENT_CHANGED")
			eventFrame:UnregisterEvent("UNIT_INVENTORY_CHANGED")
		end

		if characterOpen or inspecting then
			eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
			eventFrame:RegisterEvent("TOOLTIP_DATA_UPDATE")
		else
			eventFrame:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
			eventFrame:UnregisterEvent("TOOLTIP_DATA_UPDATE")
			table.wipe(itemInfoRequested)
			table.wipe(pendingTooltipData)
		end
	end

	---@param isOpen boolean
	local function SetCharacterOpen(isOpen)
		characterOpen = isOpen
		UpdateEventRegistration()
	end

	---@param isInspecting boolean
	local function SetInspecting(isInspecting)
		inspecting = isInspecting
		UpdateEventRegistration()
	end

	---@type table<number, true>
	local queuedPlayerSlots = {}
	local isPlayerUpdateQueued = false

	local function UpdateQueuedPlayerSlots()
		isPlayerUpdateQueued = false

		if characterOpen then
			for slot in pairs(queuedPlayerSlots) do
				UpdateSlot("player", slot)
			end
		end

		table.wipe(queuedPlayerSlots)
	end

	-- Swapping an equipment set fires both events once per piece, and one of them covers every slot.
	local function QueuePlayerUpdate()
		if isPlayerUpdateQueued then
			return
		end

		isPlayerUpdateQueued = true
		RunNextFrame(UpdateQueuedPlayerSlots)
	end

	hooksecurefunc("PaperDollFrame_UpdateStats", function()
		local maxItemLevel, equippedItemLevel = GetAverageItemLevel()
		local str = maxItemLevel == equippedItemLevel and string.format("%.2f", equippedItemLevel)
			or string.format("%.2f/%.2f", equippedItemLevel, maxItemLevel)

		CharacterStatsPane.ItemLevelFrame.Value:SetText(str)
	end)

	-- instead of using triggers, just run when the character frame is shown
	PaperDollFrame:HookScript("OnShow", function(self)
		if characterOpen then -- OnShow can be called multiple times?
			return
		end

		SetCharacterOpen(true)
		UpdateAllSlots("player")
	end)

	PaperDollFrame:HookScript("OnHide", function(self)
		SetCharacterOpen(false)
	end)

	-- inspect is delay loaded, but we can hook functions instead
	do
		local inspectHooked = false

		hooksecurefunc("InspectFrame_LoadUI", function()
			if not inspectHooked then
				InspectPaperDollFrame:HookScript("OnShow", function(self)
					SetInspecting(true)
				end)
				InspectPaperDollFrame:HookScript("OnHide", function(self)
					SetInspecting(false)
				end)
				inspectHooked = true
			end

			SetInspecting(true)
		end)
	end

	eventFrame:RegisterEvent("INSPECT_READY")

	eventFrame:SetScript("OnEvent", function(_, event, ...)
		if event == "PLAYER_EQUIPMENT_CHANGED" then
			local slotId = ...
			if slotId == nil then
				return
			end

			queuedPlayerSlots[slotId] = true
			QueuePlayerUpdate()
		elseif event == "INSPECT_READY" then
			-- Fired, possibly multiple times, when inspect data is ready
			if not inspecting then
				return
			end

			local inspectGuid = ...
			if inspectGuid == nil or inspectGuid ~= lastInspectGuid or lastInspectUnit == nil then
				return
			end

			UpdateAllSlots(lastInspectUnit)
		elseif event == "GET_ITEM_INFO_RECEIVED" then
			-- GetItemInfo for uncached item data is ready
			local itemId = ...
			if itemId == nil or itemInfoRequested[itemId] == nil then
				return
			end

			local request = itemInfoRequested[itemId]
			itemInfoRequested[itemId] = nil
			UpdateSlot(request.unit, request.slot)
		elseif event == "UNIT_INVENTORY_CHANGED" then
			-- needed for item enchants
			for slot = Enum.InventoryType.IndexHeadType, Enum.InventoryType.IndexTabardType do
				queuedPlayerSlots[slot] = true
			end

			QueuePlayerUpdate()
		elseif event == "TOOLTIP_DATA_UPDATE" then
			local dataInstanceId = ...

			if dataInstanceId == nil or pendingTooltipData[dataInstanceId] == nil then
				return
			end

			local request = pendingTooltipData[dataInstanceId]
			pendingTooltipData[dataInstanceId] = nil
			UpdateSlot(request.unit, request.slot)
		end
	end)
end)
