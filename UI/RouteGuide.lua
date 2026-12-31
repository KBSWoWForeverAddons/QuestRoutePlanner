-- Quest Route Planner: Compact Route Guide HUD (matching Forever Writs Route style),
-- Navigation Arrow, Native Waypoints, and optional TomTom integration.
local _, QRP = ...

local Guide = {}
QRP.RouteGuide = Guide

local GUIDE_W = 310
local MAX_ROWS = 10
local MAX_LIST_H = 340
local NEAR_YARDS = 45
local ARRIVE_YARDS = 20

local guideFrame, arrowFrame
local mapCircleFrame, mapCircleHooked, activeCircleStep
local rows = {}
local scrollOffset = 0
local lastStepKey = nil
local activeTomTomUID = nil
local transportStepKey = nil
local transportArrived = false
local transportBoarded = false
local transportStreak = 0
local lastSamplePt, lastSampleTime = nil, nil

local STEP_ICONS = {
	fly            = "|TInterface\\GossipFrame\\TaxiGossipIcon:0|t ",
	flightPickup   = "|TInterface\\GossipFrame\\TaxiGossipIcon:0|t ",
	boat           = "|TInterface\\Icons\\INV_Misc_Anchor:0|t ",
	zeppelin       = "|TInterface\\Icons\\INV_Misc_Bomb_04:0|t ",
	road           = "|TInterface\\MINIMAP\\POIICONS:0:0:0:0:128:128:96:112:0:16|t ",
	hearth         = "|TInterface\\MINIMAP\\TRACKING\\Innkeeper:0|t ",
	teleport       = "|TInterface\\Icons\\Spell_Arcane_TeleportMoonglade:0|t ",
	buy            = "|TInterface\\Icons\\INV_Misc_Coin_01:0|t ",
	ah             = "|TInterface\\Icons\\INV_Misc_Coin_02:0|t ",
	bank           = "|TInterface\\Icons\\INV_Box_01:0|t ",
	craft          = "|TInterface\\Icons\\Trade_Engineering:0|t ",
	waterPrep      = "|TInterface\\Icons\\INV_Potion_17:0|t ",
	objective      = "|TInterface\\Icons\\INV_Sword_04:0|t ",
	pickup         = "|TInterface\\GossipFrame\\AvailableQuestIcon:0|t ",
	turnin         = "|TInterface\\GossipFrame\\ActiveQuestIcon:0|t ",
	book           = "|TInterface\\Icons\\INV_Misc_Book_09:0|t ",
	chainPickup    = "|TInterface\\GossipFrame\\AvailableQuestIcon:0|t ",
	chainBuy       = "|TInterface\\Icons\\INV_Misc_Coin_01:0|t ",
	chainObjective = "|TInterface\\Icons\\INV_Sword_04:0|t ",
	chainTurnin    = "|TInterface\\GossipFrame\\ActiveQuestIcon:0|t ",
}

local function Steps()
	if not (QRP.charDB and QRP.charDB.routeStarted) then return {} end
	return QRP.charDB.route or {}
end

local function Manual()
	if not QRP.charDB then return {} end
	QRP.charDB.manualSteps = QRP.charDB.manualSteps or {}
	return QRP.charDB.manualSteps
end

local GetStepTarget

local function SetWaypoint(step)
	pcall(function()
		local tMap, tX, tY = GetStepTarget(step)
		if not (tMap and tX and tY) then
			if C_Map and C_Map.ClearUserWaypoint then C_Map.ClearUserWaypoint() end
			return
		end
		if C_Map and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(tMap) then
			C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(tMap, tX / 100, tY / 100))
			if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
				C_SuperTrack.SetSuperTrackedUserWaypoint(true)
			end
		end
	end)
end

local IsStepDone

local function ArePriorStepsDone(index)
	for j = 1, index - 1 do
		if not IsStepDone(j) then return false end
	end
	return true
end

local function StepManualKey(s)
	if not s then return nil end
	if s.taskKey then return s.taskKey end
	if s.kind == "ah" or s.kind == "craft" or s.kind == "bank" or s.kind == "waterPrep" then
		return "prep:" .. s.kind
	end
	if s.questID then return tostring(s.kind) .. ":q:" .. tostring(s.questID) end
	if s.bookID then return "book:" .. tostring(s.bookID) end
	if s.fpID then return "fp:" .. tostring(s.fpID) end
	return tostring(s.kind) .. ":" .. tostring(s.label or "")
end

local function UpdateTransportState(step)
	if not (step and (step.kind == "boat" or step.kind == "zeppelin")) then
		transportStepKey = nil
		transportArrived = false
		transportBoarded = false
		transportStreak = 0
		lastSamplePt, lastSampleTime = nil, nil
		return false
	end
	local sk = StepManualKey(step) or (tostring(step.kind) .. ":" .. tostring(step.label or ""))
	if sk ~= transportStepKey then
		transportStepKey = sk
		transportArrived = false
		transportBoarded = false
		transportStreak = 0
		lastSamplePt, lastSampleTime = nil, nil
	end
	local dist = step.map and step.x and step.y and QRP.Travel.VectorFromPlayer(step.map, step.x, step.y)
	if QRP.Travel.IsOverOpenSea and QRP.Travel.IsOverOpenSea() then
		transportBoarded = true
		return true
	end
	if QRP.SafeCall(IsSwimming) then
		transportBoarded = false
		transportStreak = 0
		lastSamplePt, lastSampleTime = nil, nil
	end
	if dist and dist < ARRIVE_YARDS then
		transportArrived = true
	end
	if not transportBoarded then
		if QRP.SafeCall(UnitOnTaxi, "player") or QRP.SafeCall(IsFalling) or QRP.SafeCall(IsSwimming) then
			transportStreak = 0
			lastSamplePt, lastSampleTime = nil, nil
		else
			local now = GetTime and GetTime() or 0
			local pt = QRP.Travel.PlayerPoint()
			local curSpeed = QRP.SafeCall(GetUnitSpeed, "player")
			if pt and lastSamplePt and lastSampleTime and pt.inst == lastSamplePt.inst then
				local dt = now - lastSampleTime
				if dt >= 0.4 and dt <= 3.0 then
					local moved = QRP.Travel.Distance(lastSamplePt, pt)
					local worldSpeed = moved / dt
					if curSpeed and curSpeed < 0.5 and moved >= 3.0 and worldSpeed >= 4.0 and worldSpeed <= 35.0 then
						transportStreak = transportStreak + 1
						if transportStreak >= 2 then
							transportBoarded = true
						end
					else
						transportStreak = 0
					end
					lastSamplePt = pt
					lastSampleTime = now
				elseif dt > 3.0 then
					transportStreak = 0
					lastSamplePt = pt
					lastSampleTime = now
				end
			elseif pt then
				lastSamplePt = pt
				lastSampleTime = now
			end
		end
	end
	if not transportBoarded and dist and dist >= NEAR_YARDS then
		transportArrived = false
	end
	return transportBoarded or transportArrived
end

GetStepTarget = function(step)
	if not step then return nil, nil, nil, false end
	if step.kind == "fly" and QRP.SafeCall(UnitOnTaxi, "player") and step.destMap and step.destX and step.destY then
		return step.destMap, step.destX, step.destY, true
	end
	if (step.kind == "boat" or step.kind == "zeppelin") and (transportBoarded or transportArrived or (QRP.Travel.IsOverOpenSea and QRP.Travel.IsOverOpenSea())) then
		return nil, nil, nil, true
	end
	return step.map, step.x, step.y, false
end

IsStepDone = function(i)
	local s = Steps()[i]
	if not s then return false end
	local m = Manual()
	local mk = StepManualKey(s)
	if mk and m[mk] then return true end
	if QRP.freshPreview then return false end

	if s.isCompletedByPlayer or s.isOptionalLong or s.isOtherFaction then return true end
	if (s.kind == "turnin" or s.kind == "chainTurnin") and s.questID then
		if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and QRP.SafeCall(C_QuestLog.IsQuestFlaggedCompleted, s.questID) then
			return true
		end
	elseif (s.kind == "pickup" or s.kind == "chainPickup") and s.questID then
		if C_QuestLog and C_QuestLog.IsOnQuest and QRP.SafeCall(C_QuestLog.IsOnQuest, s.questID) then
			return true
		end
		if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and QRP.SafeCall(C_QuestLog.IsQuestFlaggedCompleted, s.questID) then
			return true
		end
	elseif s.kind == "book" and s.bookID then
		if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and QRP.SafeCall(C_QuestLog.IsQuestFlaggedCompleted, s.bookID) then
			return true
		end
		if QRP.LibraryBooks and QRP.LibraryBooks.IsBookCollectedOrTurnedIn and s.bookRef then
			if QRP.LibraryBooks.IsBookCollectedOrTurnedIn(s.bookRef) then return true end
		end
	elseif s.kind == "flightPickup" and s.fpID then
		if QRP.charDB and QRP.charDB.knownFlightNodes and QRP.charDB.knownFlightNodes[s.fpID] then
			return true
		end
	elseif (s.kind == "ah" or s.kind == "craft" or s.kind == "bank" or s.kind == "waterPrep") and type(s.items) == "table" and #s.items > 0 then
		for _, it in ipairs(s.items) do
			if QRP.BagCount(it.itemID) < (it.required or 1) then
				return false
			end
		end
		return true
	elseif s.kind == "road" and s.destMap then
		local p = QRP.Travel.PlayerPoint()
		if p and p.map == s.destMap and ArePriorStepsDone(i) then return true end
	elseif s.kind == "fly" and s.destMap then
		local p = QRP.Travel.PlayerPoint()
		if p and p.map == s.destMap and not QRP.SafeCall(UnitOnTaxi, "player") and ArePriorStepsDone(i) then return true end
	elseif (s.kind == "boat" or s.kind == "zeppelin") and s.destMap then
		if QRP.Travel.ActiveTransport and QRP.Travel.ActiveTransport() then return false end
		local p = QRP.Travel.PlayerPoint()
		if p and ArePriorStepsDone(i) then
			if p.map == s.destMap then return true end
			local fromPt = s.map and QRP.Travel.Point(s.map, s.x or 50, s.y or 50)
			local destPt = QRP.Travel.Point(s.destMap, s.destX or 50, s.destY or 50)
			if fromPt and destPt and fromPt.inst ~= destPt.inst and p.inst == destPt.inst then
				return true
			end
		end
	elseif (s.kind == "hearth" or s.kind == "teleport") and s.map then
		local p = QRP.Travel.PlayerPoint()
		if p and p.map == s.map and ArePriorStepsDone(i) then return true end
	end

	return false
end

local function CurrentStepIndex()
	local list = Steps()
	for i = 1, #list do
		if not IsStepDone(i) then return i end
	end
	return nil
end

local function UpdateMapCircle(step)
	activeCircleStep = step
	pcall(function()
		if not (WorldMapFrame and WorldMapFrame.GetCanvas) then return end
		if not mapCircleHooked then
			mapCircleHooked = true
			if WorldMapFrame.HookScript then
				WorldMapFrame:HookScript("OnShow", function()
					UpdateMapCircle(activeCircleStep)
				end)
			end
			if hooksecurefunc and WorldMapFrame.OnMapChanged then
				hooksecurefunc(WorldMapFrame, "OnMapChanged", function()
					UpdateMapCircle(activeCircleStep)
				end)
			end
		end

		local tMap, tX, tY = GetStepTarget(step)
		if not (guideFrame and guideFrame:IsShown() and WorldMapFrame:IsShown() and step and tMap and tX and tY) then
			if mapCircleFrame then mapCircleFrame:Hide() end
			return
		end
		if not (WorldMapFrame.GetMapID and WorldMapFrame:GetMapID() == tMap) then
			if mapCircleFrame then mapCircleFrame:Hide() end
			return
		end

		local canvas = WorldMapFrame:GetCanvas()
		if not canvas then return end
		local cw, ch = canvas:GetWidth(), canvas:GetHeight()
		if not (cw and ch and cw > 0 and ch > 0) then return end

		if not mapCircleFrame then
			local f = CreateFrame("Frame", "QRP_MapTargetCircle", canvas)
			f:EnableMouse(false)
			f:SetFrameLevel((canvas:GetFrameLevel() or 1) + 20)

			local mask = f:CreateMaskTexture()
			mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			mask:SetAllPoints()

			local fill = f:CreateTexture(nil, "ARTWORK")
			fill:SetAllPoints()
			fill:SetColorTexture(0.20, 0.85, 1.0, 0.08)
			fill:AddMaskTexture(mask)
			f.Fill = fill

			local ring = f:CreateTexture(nil, "OVERLAY")
			ring:SetAllPoints()
			ring:SetTexture("Interface\\Minimap\\Ping\\ping2")
			ring:SetBlendMode("ADD")
			ring:SetVertexColor(0.25, 0.90, 1.0, 0.65)
			f.Ring = ring

			local lbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			lbl:SetFont(GameFontNormal:GetFont(), 11, "OUTLINE")
			lbl:SetPoint("BOTTOM", f, "TOP", 0, 2)
			lbl:SetTextColor(0.45, 0.95, 1.0)
			f.Label = lbl

			mapCircleFrame = f
		end

		local size
		if step.kind == "objective" or step.kind == "chainObjective" then
			size = math.max(26, math.min(52, (step.areaRadius or 3.2) * 1.4 * cw / 100))
		else
			size = 24
		end
		mapCircleFrame:SetSize(size, size)
		mapCircleFrame:ClearAllPoints()
		mapCircleFrame:SetPoint("CENTER", canvas, "TOPLEFT", (tX / 100) * cw, -(tY / 100) * ch)
		if step.mobLevelText and step.mobLevelText ~= "" then
			mapCircleFrame.Label:SetText(step.mobLevelText)
			mapCircleFrame.Label:Show()
		else
			mapCircleFrame.Label:Hide()
		end
		mapCircleFrame:Show()
	end)
end

function Guide.Clear()
	if QRP.RoutePlanner then QRP.RoutePlanner.SelectNone() end
	if QRP.charDB then
		QRP.charDB.route = {}
		QRP.charDB.routeStarted = false
		QRP.charDB.manualSteps = {}
	end
	scrollOffset = 0
	lastStepKey = nil
	transportStepKey = nil
	transportArrived = false
	transportBoarded = false
	transportStreak = 0
	lastSamplePt, lastSampleTime = nil, nil
	SetWaypoint(nil)
	UpdateMapCircle(nil)
	QRP.ScheduleRecompute(0.01)
end

local function CreateGuideFrame()
	if guideFrame then return guideFrame end

	local bd = {
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	}

	local g = CreateFrame("Frame", "QRP_RouteGuide", UIParent, "BackdropTemplate")
	g:SetWidth(GUIDE_W)
	g:SetHeight(120)
	g:SetPoint("RIGHT", UIParent, "RIGHT", -50, 100)
	g:SetMovable(true)
	g:EnableMouse(true)
	g:RegisterForDrag("LeftButton")
	g:SetClampedToScreen(true)
	g:SetBackdrop(bd)
	g:SetBackdropColor(0.07, 0.07, 0.09, 0.94)
	g:SetBackdropBorderColor(0.25, 0.55, 0.70, 1)
	g:Hide()

	if QRP.db and QRP.db.guidePos then
		local p = QRP.db.guidePos
		g:ClearAllPoints()
		g:SetPoint(p.point or "RIGHT", UIParent, p.relPoint or "RIGHT", p.x or -50, p.y or 100)
	end

	-- Header bar (matching Forever Writs Route)
	local hdr = CreateFrame("Frame", nil, g, "BackdropTemplate")
	hdr:SetHeight(24)
	hdr:SetPoint("BOTTOMLEFT", g, "TOPLEFT", 0, -1)
	hdr:SetPoint("BOTTOMRIGHT", g, "TOPRIGHT", 0, -1)
	hdr:SetBackdrop(bd)
	hdr:SetBackdropColor(0.04, 0.08, 0.12, 0.98)
	hdr:SetBackdropBorderColor(0.25, 0.55, 0.70, 1)
	hdr:EnableMouse(true)
	hdr:RegisterForDrag("LeftButton")

	local title = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("LEFT", 8, 0)
	title:SetText("Quest Route")
	g.Title = title

	local closeBtn = CreateFrame("Button", nil, hdr, "UIPanelCloseButton")
	closeBtn:SetSize(20, 20)
	closeBtn:SetPoint("RIGHT", -2, 0)
	closeBtn:SetScript("OnClick", function() Guide.Hide() end)

	local minBtn = CreateFrame("Button", nil, hdr)
	minBtn:SetSize(16, 16)
	minBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
	minBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	g.MinBtn = minBtn

	local function UpdateMinBtnTexture()
		local collapsed = QRP.db and QRP.db.guideCollapsed
		if collapsed then
			minBtn:SetNormalTexture("Interface\\Buttons\\UI-Panel-ExpandButton-Up")
		else
			minBtn:SetNormalTexture("Interface\\Buttons\\UI-Panel-CollapseButton-Up")
		end
	end
	UpdateMinBtnTexture()

	minBtn:SetScript("OnClick", function()
		if not QRP.db then QRP.db = {} end
		QRP.db.guideCollapsed = not QRP.db.guideCollapsed
		UpdateMinBtnTexture()
		Guide.Refresh()
	end)
	minBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText((QRP.db and QRP.db.guideCollapsed) and "Expand Route" or "Minimize Route")
		GameTooltip:Show()
	end)
	minBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local clearBtn = CreateFrame("Button", nil, hdr)
	clearBtn:SetSize(16, 16)
	clearBtn:SetPoint("RIGHT", minBtn, "LEFT", -4, 0)
	clearBtn:SetNormalTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
	clearBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	clearBtn:SetScript("OnClick", function() Guide.Clear() end)
	clearBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Clear Route")
		GameTooltip:Show()
	end)
	clearBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local planBtn = CreateFrame("Button", nil, hdr)
	planBtn:SetSize(16, 16)
	planBtn:SetPoint("RIGHT", clearBtn, "LEFT", -6, 0)
	planBtn:SetNormalTexture("Interface\\Icons\\INV_Misc_Map_01")
	planBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	planBtn:SetScript("OnClick", function()
		if QRP.PlannerWindow then QRP.PlannerWindow.Toggle() end
	end)
	planBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Open Quest Selector")
		GameTooltip:Show()
	end)
	planBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local countText = hdr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	countText:SetPoint("RIGHT", planBtn, "LEFT", -6, 0)
	g.Count = countText

	local bagBadge = CreateFrame("Frame", nil, hdr)
	bagBadge:SetSize(46, 18)
	bagBadge:SetPoint("RIGHT", countText, "LEFT", -8, 0)
	bagBadge:EnableMouse(true)
	bagBadge.Text = bagBadge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	bagBadge.Text:SetPoint("RIGHT", 0, 0)
	bagBadge:SetScript("OnEnter", function(self)
		local free, total = 0, 0
		if QRP.FreeBagSlots then
			free, total = QRP.FreeBagSlots()
		end
		local thresh = (QRP.db and QRP.db.bagSpaceThreshold ~= nil) and QRP.db.bagSpaceThreshold or 10
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(string.format("Real Free Bag Slots: %d / %d", free, total), 1, 1, 1)
		GameTooltip:AddLine("Excludes reagent & specialty bags", 0.7, 0.7, 0.7)
		if thresh > 0 then
			GameTooltip:AddLine(string.format("Turn-in pressure threshold: %d (/qrp bags <N>)", thresh), 0.45, 0.85, 1)
			if free < thresh then
				GameTooltip:AddLine("Low bag space: prioritizing nearby turn-ins", 1, 0.75, 0.25)
			end
		else
			GameTooltip:AddLine("Bag-space routing disabled (/qrp bags <N>)", 0.7, 0.7, 0.7)
		end
		GameTooltip:Show()
	end)
	bagBadge:SetScript("OnLeave", function() GameTooltip:Hide() end)
	g.BagBadge = bagBadge

	-- Top summary bar: ETA + Speed
	local summary = CreateFrame("Frame", nil, g, "BackdropTemplate")
	summary:SetHeight(18)
	summary:SetPoint("TOPLEFT", g, "TOPLEFT", 2, -2)
	summary:SetPoint("TOPRIGHT", g, "TOPRIGHT", -2, -2)
	summary:SetBackdrop({ bgFile = "Interface\\BUTTONS\\WHITE8X8" })
	summary:SetBackdropColor(0.06, 0.14, 0.19, 0.95)
	summary.Eta = summary:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	summary.Eta:SetPoint("LEFT", 6, 0)
	summary.Eta:SetTextColor(0.45, 0.92, 1)
	summary.Speed = summary:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	summary.Speed:SetPoint("RIGHT", -6, 0)
	summary.Speed:SetTextColor(0.75, 0.85, 0.75)
	g.Summary = summary

	local function SaveGuidePos()
		g:StopMovingOrSizing()
		if QRP.db then
			local p, _, rp, x, y = g:GetPoint()
			QRP.db.guidePos = { point = p, relPoint = rp, x = x, y = y }
		end
	end
	g:SetScript("OnDragStart", function() g:StartMoving() end)
	g:SetScript("OnDragStop", SaveGuidePos)
	hdr:SetScript("OnDragStart", function() g:StartMoving() end)
	hdr:SetScript("OnDragStop", SaveGuidePos)

	g:EnableMouseWheel(true)
	g:SetScript("OnMouseWheel", function(_, delta)
		scrollOffset = scrollOffset - delta
		Guide.Refresh()
	end)

	for r = 1, MAX_ROWS do
		local row = CreateFrame("Button", nil, g, "BackdropTemplate")
		row:SetBackdrop({ bgFile = "Interface\\BUTTONS\\WHITE8X8" })
		row:RegisterForClicks("RightButtonUp")
		row:SetScript("OnClick", function(_, btn)
			if btn ~= "RightButton" or not row.stepIndex then return end
			local list = Steps()
			local s = list[row.stepIndex]
			if not s or not QRP.charDB then return end

			if s.kind == "book" and s.bookID then
				QRP.charDB.skippedOptionals = QRP.charDB.skippedOptionals or {}
				QRP.charDB.skippedOptionals["book:" .. tostring(s.bookID)] = true
				if QRP.charDB.manualBooks then
					QRP.charDB.manualBooks[s.bookID] = nil
				end
				QRP.Print("Skipped book: %s", s.title or "")
			elseif s.kind == "flightPickup" and s.fpID then
				QRP.charDB.skippedOptionals = QRP.charDB.skippedOptionals or {}
				QRP.charDB.skippedOptionals["fp:" .. tostring(s.fpID)] = true
				QRP.Print("Skipped flight point: %s", s.title or "")
			elseif s.isOptionalChain and s.questID then
				QRP.charDB.deselectedQuests = QRP.charDB.deselectedQuests or {}
				QRP.charDB.deselectedQuests[s.questID] = true
				QRP.Print("Skipped optional chain quest: %s", s.title or ("Quest #" .. s.questID))
			else
				local qid, qTitle
				for k = row.stepIndex, #list do
					if list[k].questID then
						qid = list[k].questID
						qTitle = list[k].title
						break
					end
				end
				if qid then
					QRP.charDB.deferredQuests = QRP.charDB.deferredQuests or {}
					QRP.charDB.deferredQuests[qid] = true
					QRP.Print("Deferred '%s' to end of route.", qTitle or ("Quest #" .. qid))
				end
			end

			if QRP.RoutePlanner then QRP.RoutePlanner.InvalidateCache() end
			QRP.ScheduleRecompute(0.01)
		end)
		row:SetScript("OnEnter", function(self)
			if not row.stepIndex then return end
			local s = Steps()[row.stepIndex]
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:SetText((s and s.label) or "Route Step", 1, 0.82, 0)
			if s and s.mobLevelText and s.mobLevelText ~= "" then
				GameTooltip:AddLine(string.format("Target: %s (%s)", s.npcName or "Area", s.mobLevelText), 0.45, 0.95, 1.0)
			end
			if s and s.tip and s.tip ~= "" then
				for line in (s.tip .. "\n"):gmatch("([^\n]*)\n") do
					if line ~= "" then
						GameTooltip:AddLine(line, 0.95, 0.95, 0.95, true)
					end
				end
				GameTooltip:AddLine(" ")
			end
			GameTooltip:AddLine("Checkbox: Mark step done", 0.8, 0.8, 0.8)
			GameTooltip:AddLine("Right-click: Defer quest / skip optional step", 0.4, 0.9, 1.0)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)

		row.Num = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		row.Num:SetPoint("TOPLEFT", 6, -5)
		row.Num:SetWidth(20)
		row.Num:SetJustifyH("LEFT")

		row.Text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.Text:SetPoint("TOPLEFT", 26, -5)
		row.Text:SetWidth(GUIDE_W - 58)
		row.Text:SetJustifyH("LEFT")
		row.Text:SetJustifyV("TOP")
		row.Text:SetSpacing(2)

		row.Check = CreateFrame("Button", nil, row)
		row.Check:SetSize(16, 16)
		row.Check:SetPoint("TOPRIGHT", -6, -4)
		row.Check:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
		row.Check:SetScript("OnClick", function()
			if not row.stepIndex then return end
			local s = Steps()[row.stepIndex]
			local k = StepManualKey(s)
			local m = Manual()
			if k then
				m[k] = true
			end
			if s and s.kind == "flightPickup" and s.fpID and QRP.charDB then
				QRP.charDB.skippedOptionals = QRP.charDB.skippedOptionals or {}
				QRP.charDB.skippedOptionals["fp:" .. tostring(s.fpID)] = true
			elseif s and s.kind == "book" and s.bookID and QRP.charDB then
				QRP.charDB.skippedOptionals = QRP.charDB.skippedOptionals or {}
				QRP.charDB.skippedOptionals["book:" .. tostring(s.bookID)] = true
			end
			if QRP.RoutePlanner and QRP.RoutePlanner.InvalidateCache then
				QRP.RoutePlanner.InvalidateCache()
			end
			QRP.ScheduleRecompute(0.01)
			Guide.Refresh()
		end)
		rows[r] = row
	end

	-- Draggable Navigation Arrow (matching Forever Writs Route)
	local a = CreateFrame("Frame", "QRP_RouteArrow", UIParent)
	a:SetSize(44, 44)
	a:SetPoint("TOP", UIParent, "TOP", 0, -120)
	a:SetMovable(true)
	a:EnableMouse(true)
	a:RegisterForDrag("LeftButton")
	a:SetClampedToScreen(true)
	a:SetScript("OnDragStart", a.StartMoving)
	a:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if QRP.db then
			local p, _, rp, x, y = self:GetPoint()
			QRP.db.arrowPos = { point = p, relPoint = rp, x = x, y = y }
		end
	end)
	if QRP.db and QRP.db.arrowPos then
		local ap = QRP.db.arrowPos
		a:ClearAllPoints()
		a:SetPoint(ap.point or "TOP", UIParent, ap.relPoint or "TOP", ap.x or 0, ap.y or -120)
	end

	a.Tex = a:CreateTexture(nil, "ARTWORK")
	a.Tex:SetAllPoints()
	a.Tex:SetTexture("Interface\\Minimap\\MinimapArrow")
	a.Text = a:CreateFontString(nil, "OVERLAY")
	a.Text:SetFont(GameFontNormal:GetFont(), 11, "OUTLINE")
	a.Text:SetPoint("TOP", a, "BOTTOM", 0, -4)
	a.Text:SetJustifyH("CENTER")
	a:Hide()
	arrowFrame = a

	local poll = 0
	g:SetScript("OnUpdate", function(_, elapsed)
		poll = poll + elapsed
		if poll > 0.6 then
			poll = 0
			Guide.Refresh()
		end
	end)

	local tick = 0
	a:SetScript("OnUpdate", function(self, elapsed)
		tick = tick + elapsed
		if tick < 0.04 then return end
		tick = 0

		local curIdx = CurrentStepIndex()
		local step = curIdx and Steps()[curIdx]
		local targetMap, targetX, targetY, inTransit = GetStepTarget(step)
		if not (targetMap and targetX and targetY) then
			self.Tex:SetAlpha(0)
			self.Text:SetText("")
			return
		end

		local dist, angle = QRP.Travel.VectorFromPlayer(targetMap, targetX, targetY)
		if not dist then
			self.Tex:SetAlpha(angle == "continent" and 0.35 or 0)
			self.Tex:SetRotation(0)
			local reason = (angle == "continent") and (inTransit and "|cff66ccffIn Transit|r" or "|cffff6633Other Continent|r") or "..."
			self.Text:SetText((step.label or "Target") .. "\n" .. reason)
			return
		end

		-- Hide arrow while actively farming an objective once in the area or progress has started
		if (step.kind == "objective" or step.kind == "chainObjective") and step.questID then
			local hasProgress = false
			if C_QuestLog and C_QuestLog.GetQuestObjectives then
				local objs = QRP.SafeCall(C_QuestLog.GetQuestObjectives, step.questID)
				if type(objs) == "table" then
					for _, o in ipairs(objs) do
						if (o.numFulfilled or 0) > 0 then
							hasProgress = true
							break
						end
					end
				end
			end
			if hasProgress or dist < 80 then
				self.Tex:SetAlpha(0)
				self.Text:SetText("")
				return
			end
		end

		if dist < ARRIVE_YARDS then
			self.Tex:SetAlpha(0)
			self.Text:SetText("")
			if step.kind == "boat" or step.kind == "zeppelin" then
				if not transportArrived then
					transportArrived = true
					Guide.Refresh()
				end
			elseif step.kind == "road" then
				local rk = StepManualKey(step)
				if rk then Manual()[rk] = true end
				Guide.Refresh()
			end
			return
		end

		local facing = GetPlayerFacing and GetPlayerFacing()
		if not facing then
			self.Tex:SetAlpha(0)
			self.Text:SetText(string.format("%s\n|cff66ff99%d yd|r", step.label or "Target", math.floor(dist + 0.5)))
			return
		end
		self.Tex:SetAlpha(1)
		self.Tex:SetRotation(angle - facing)

		local spd = QRP.Travel.PlayerGroundSpeed()
		local eta = dist / math.max(1, spd)
		self.Text:SetText(string.format("%s\n|cff66ff99%d yd|r |cffaaaaaa(%s)|r", step.label or "Target", math.floor(dist + 0.5), QRP.FormatTime(eta)))

		if dist < NEAR_YARDS and step.kind == "road" then
			local rk = StepManualKey(step)
			if rk then Manual()[rk] = true end
			Guide.Refresh()
		end
	end)

	guideFrame = g
	return g
end

function Guide.Refresh()
	if not (guideFrame and guideFrame:IsShown()) then return end
	local list = Steps()
	local total = #list
	local curIdx = CurrentStepIndex()

	local curStep = curIdx and list[curIdx]
	UpdateTransportState(curStep)
	local tMap, tX, tY = GetStepTarget(curStep)
	local stepKey = curStep and string.format("%d:%s:%s:%.1f:%.1f", curIdx, tostring(curStep.kind), tostring(tMap or 0), tX or 0, tY or 0) or nil
	if stepKey ~= lastStepKey then
		lastStepKey = stepKey
		SetWaypoint(curStep)
	end
	UpdateMapCircle(curStep)

	local doneCount = 0
	local remSecs = 0
	for i = 1, total do
		if IsStepDone(i) then
			doneCount = doneCount + 1
		else
			remSecs = remSecs + (list[i].secs or 0)
		end
	end

	guideFrame.Count:SetText(total > 0 and string.format("%d/%d", doneCount, total) or "0/0")
	if guideFrame.BagBadge and guideFrame.BagBadge.Text then
		local freeBags = (QRP.FreeBagSlots and QRP.FreeBagSlots()) or 0
		local thresh = (QRP.db and QRP.db.bagSpaceThreshold ~= nil) and QRP.db.bagSpaceThreshold or 10
		guideFrame.BagBadge.Text:SetText(string.format("Bags:%d", freeBags))
		if thresh > 0 and freeBags <= 4 then
			guideFrame.BagBadge.Text:SetTextColor(1.0, 0.35, 0.25)
		elseif thresh > 0 and freeBags < thresh then
			guideFrame.BagBadge.Text:SetTextColor(1.0, 0.82, 0.25)
		else
			guideFrame.BagBadge.Text:SetTextColor(0.75, 0.90, 0.75)
		end
		local w = guideFrame.BagBadge.Text:GetStringWidth() or 42
		guideFrame.BagBadge:SetWidth(math.max(42, w + 4))
	end
	local spd, spdLabel = QRP.Travel.PlayerGroundSpeed()
	guideFrame.Summary.Eta:SetText(total > 0 and ("Route ETA: " .. QRP.FormatTime(remSecs)) or "No route")
	guideFrame.Summary.Speed:SetText(string.format("%s (%.1f yd/s)", spdLabel or "On foot", spd or 7.0))

	if total == 0 then
		for r = 1, MAX_ROWS do rows[r]:Hide() end
		guideFrame:SetHeight(48)
		if arrowFrame then arrowFrame:Hide() end
		return
	end

	if arrowFrame then
		if QRP.db == nil or QRP.db.showArrow ~= false then
			arrowFrame:Show()
		else
			arrowFrame:Hide()
		end
	end

	-- Collapsed (minimized) mode: keep only the compact header bar visible
	if QRP.db and QRP.db.guideCollapsed then
		for r = 1, MAX_ROWS do rows[r]:Hide() end
		if guideFrame.Summary then guideFrame.Summary:Hide() end
		guideFrame:SetBackdropColor(0, 0, 0, 0)
		guideFrame:SetBackdropBorderColor(0, 0, 0, 0)
		guideFrame:SetHeight(1)
		if guideFrame.MinBtn then
			guideFrame.MinBtn:SetNormalTexture("Interface\\Buttons\\UI-Panel-ExpandButton-Up")
		end
		return
	else
		if guideFrame.Summary then guideFrame.Summary:Show() end
		guideFrame:SetBackdropColor(0.07, 0.07, 0.09, 0.94)
		guideFrame:SetBackdropBorderColor(0.25, 0.55, 0.70, 1)
		if guideFrame.MinBtn then
			guideFrame.MinBtn:SetNormalTexture("Interface\\Buttons\\UI-Panel-CollapseButton-Up")
		end
	end

	local anchor = curIdx or 1
	local maxOff = math.max(0, total - 1)
	if scrollOffset > maxOff then scrollOffset = maxOff end
	if scrollOffset < 0 then scrollOffset = 0 end

	local startIdx = math.max(1, math.min(anchor + scrollOffset, total))
	local yOff = -22
	local usedH = 24

	for r = 1, MAX_ROWS do
		local row = rows[r]
		local idx = startIdx + r - 1
		local s = list[idx]
		if not s or usedH >= MAX_LIST_H then
			row:Hide()
		else
			local done = IsStepDone(idx)
			local isCur = (idx == curIdx)
			row.stepIndex = idx
			row.Num:SetText(string.format("%d.", idx))

			local text = (STEP_ICONS[s.kind] or "") .. (s.label or s.kind)
			if (s.kind == "fly" or s.kind == "boat" or s.kind == "zeppelin" or s.kind == "road" or s.kind == "hearth" or s.kind == "teleport") and s.secs and s.secs > 0 then
				text = text .. string.format(" |cff99bbff(~%s)|r", QRP.FormatTime(s.secs))
			end
			local zLabel = (s.map == 1416 and s.x and s.y) and QRP.MapName(s.map, s.x, s.y) or s.zoneName
			if zLabel then
				text = text .. "\n|cff888888" .. zLabel .. (s.x and s.y and string.format(" (%.1f, %.1f)", s.x, s.y) or "") .. "|r"
			end
			row.Text:SetText(done and ("|cff666666" .. text .. "|r") or text)

			local th = math.max(24, (row.Text:GetStringHeight() or 14) + 10)
			row:SetHeight(th)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", guideFrame, "TOPLEFT", 2, yOff)
			row:SetPoint("TOPRIGHT", guideFrame, "TOPRIGHT", -2, yOff)

			if isCur then
				row:SetBackdropColor(0.10, 0.24, 0.34, 0.90)
			elseif done then
				row:SetBackdropColor(0.05, 0.06, 0.07, 0.55)
			else
				row:SetBackdropColor(0.07, 0.08, 0.11, 0.75)
			end

			row.Check:SetNormalTexture(done and "Interface\\Buttons\\UI-CheckBox-Check" or "Interface\\Buttons\\UI-CheckBox-Up")
			row:Show()
			yOff = yOff - th - 1
			usedH = usedH + th + 1
		end
	end

	guideFrame:SetHeight(math.max(56, usedH + 4))
end

function Guide.Show()
	local g = CreateGuideFrame()
	g:Show()
	if QRP.charDB then QRP.charDB.guideOpen = true end
	scrollOffset = 0
	Guide.Refresh()
end

function Guide.Hide()
	if guideFrame then guideFrame:Hide() end
	if arrowFrame then arrowFrame:Hide() end
	if QRP.charDB then QRP.charDB.guideOpen = false end
	SetWaypoint(nil)
	UpdateMapCircle(nil)
end

function Guide.Toggle()
	local g = CreateGuideFrame()
	if g:IsShown() then
		Guide.Hide()
	else
		Guide.Show()
	end
end
