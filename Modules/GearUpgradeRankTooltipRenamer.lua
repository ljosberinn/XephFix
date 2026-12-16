local addonName, Private = ...

table.insert(Private.LoginFnQueue, function()
	if not XephUISaved.GearUpgradeRankTooltipRenamer then
		return
	end

	-- Gear Upgrade Rank Tooltip Renamer
	local CRESTS = {
		[0] = { shortName = "Adventurer", color = HEIRLOOM_BLUE_COLOR, achievement = 61809 },
		[1] = { shortName = "Veteran", color = UNCOMMON_GREEN_COLOR, achievement = 42767 },
		[2] = { shortName = "Champion", color = RARE_BLUE_COLOR, achievement = 42768 },
		[3] = { shortName = "Hero", color = ITEM_EPIC_COLOR, achievement = 42769 },
		[4] = { shortName = "Myth", color = ITEM_LEGENDARY_COLOR, achievement = 42770 },
	}

	-- Upgrade tiers with crest change points
	-- ([i]=CRESTS[x]) where i = the upgrade level where crest type changes
	-- i=4 means to upgrade from rank 4 to the next rank.
	local UPGRADE_TIERS = {
		{
			name = "Adventurer",
			minIlvl = 266,
			maxIlvl = 282,
			maxUpgrade = 6,
			color = WHITE_FONT_COLOR,
		},
		{
			name = "Veteran",
			minIlvl = 279,
			maxIlvl = 295,
			maxUpgrade = 6,
			color = UNCOMMON_GREEN_COLOR,
		},
		{
			name = "Champion",
			minIlvl = 292,
			maxIlvl = 308,
			maxUpgrade = 6,
			color = RARE_BLUE_COLOR,
		},
		{
			name = "Hero",
			minIlvl = 305,
			maxIlvl = 321,
			maxUpgrade = 6,
			color = ITEM_EPIC_COLOR,
		},
		{
			name = "Myth",
			minIlvl = 318,
			maxIlvl = 334,
			maxUpgrade = 6,
			color = ITEM_LEGENDARY_COLOR,
		},
	}

	-- Get tier data based on item level and upgrade level
	---@param ilvl number
	---@param current number
	---@param total number
	local function GetUpgradeTierData(ilvl, current, total)
		for _, tier in ipairs(UPGRADE_TIERS) do
			if ilvl >= tier.minIlvl and ilvl <= tier.maxIlvl and total == tier.maxUpgrade then
				-- Calculate expected ilvl for current upgrade level
				local step = (tier.maxIlvl - tier.minIlvl) / (tier.maxUpgrade - 1)
				local expectedIlvl = tier.minIlvl + (current - 1) * step
				local diff = math.abs(ilvl - expectedIlvl)

				if diff <= step then
					return tier
				end
			end
		end

		return nil
	end

	local UPGRADE_LINE_PATTERN = ITEM_UPGRADE_TOOLTIP_FORMAT_STRING:gsub("%%s %%d/%%d", "(%%D+) (%%d+)/(%%d+)")
	local RANGE_COLOR_MARKUP = CreateColor(157 / 256, 157 / 256, 157 / 256):GenerateHexColorMarkup()

	---@param tooltip GameTooltip
	---@return FontString? line
	---@return string? tier
	---@return string? current
	---@return string? total
	local function FindUpgradeLine(tooltip)
		for lineIndex = 1, tooltip:NumLines() do
			local line = tooltip:GetLeftLine(lineIndex)
			local text = line:GetText()

			if text and not issecretvalue(text) then
				local tier, current, total = text:match(UPGRADE_LINE_PATTERN)

				if tier then
					return line, tier, current, total
				end
			end
		end

		return nil
	end

	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
		-- Most items have no upgrade line, so the item itself is only resolved once there is one.
		local line, tier, current, total = FindUpgradeLine(tooltip)

		if not line then
			return
		end

		local _, itemLink = TooltipUtil.GetDisplayedItem(tooltip)

		if not itemLink then
			return
		end

		--Create ItemMixin from itemLink
		local item = Item:CreateFromItemLink(itemLink)

		if item:IsItemEmpty() then
			return
		end

		local tierData = GetUpgradeTierData(tonumber(item:GetCurrentItemLevel()), tonumber(current), tonumber(total))

		if not tierData then
			return
		end

		line:SetText(
			string.format(
				"%s%d/%d %s|r %s(%d-%d)|r",
				tierData.color:GenerateHexColorMarkup(),
				current,
				total,
				tier,
				RANGE_COLOR_MARKUP,
				tierData.minIlvl,
				tierData.maxIlvl
			)
		)
		line:Show()
	end)
end)
