-- General helpers.

-- Referenced by Guide.lua's DoCond (startlevel/endlevel checks) and Parser.lua's level
-- condition, but never actually defined until now -- a pre-existing gap, not new scope.
-- "Precise" = integer level + current XP-bar fraction, for smooth progress display.
function ZGV:GetPlayerPreciseLevel()
    local level = UnitLevel("player")
    if not level or level >= (ZGV.maxlevel or 60) then return level end
    local xp, xpmax = UnitXP("player"), UnitXPMax("player")
    if not xpmax or xpmax == 0 then return level end
    return level + (xp / xpmax)
end

function ZGV.FormatLevel(level)
    return tostring(math.floor(level))
end

-- The retail/Wrath GetItemCount API doesn't exist on 1.12.1 -- bags have to be scanned by
-- hand via GetContainerNumSlots/GetContainerItemLink/GetContainerItemInfo (all plain
-- vanilla API). Bags 0-4 only (backpack + the 4 external bag slots vanilla has); doesn't
-- count the bank, matching the "am I currently carrying N of these" intent of collect/
-- trash goals and the itemcount() condition function.
--
-- One scan records every carried item's count and its first bag and slot, by item ID, and
-- serves every question until the bags change: ZGV:ForgetBagContents, called on BAG_UPDATE
-- (Item-Upgrades.lua), drops it. A render asks for several items, the guide progress walk for
-- every collect goal of the guide.
local bagCounts, bagSlots

local function ReadBags()
    bagCounts, bagSlots = {}, {}
    for bag = 0, 4 do
        for slot = 1, (GetContainerNumSlots(bag) or 0) do
            local link = GetContainerItemLink(bag, slot)
            local id = link and tonumber(string.match(link, "item:(%d+)"))
            if id then
                local _, count = GetContainerItemInfo(bag, slot)
                bagCounts[id] = (bagCounts[id] or 0) + (count or 1)
                if not bagSlots[id] then bagSlots[id] = { bag, slot } end
            end
        end
    end
end

function ZGV:GetItemCount(itemID)
    itemID = tonumber(itemID)
    if not itemID then return 0 end
    if not bagCounts then ReadBags() end
    return bagCounts[itemID] or 0
end

-- The first bag and slot holding the item, from the same scan. For display only: an action that
-- uses or moves the item reads the bags itself, since BAG_UPDATE may not have arrived yet.
function ZGV:GetBagItemSlot(itemID)
    itemID = tonumber(itemID)
    if not itemID then return end
    if not bagCounts then ReadBags() end
    local pos = bagSlots[itemID]
    if pos then return pos[1], pos[2] end
end

function ZGV:ForgetBagContents()
    bagCounts, bagSlots = nil, nil
end

-- The player's spellbook by spell name: the index of the spell's highest rank. Read once and
-- kept until SPELLS_CHANGED (ZGV:ForgetSpellbook). As with the bag slots, an index is only for
-- display and completion checks; casting or picking up a spell looks it up again.
local spellbook

function ZGV:GetSpellbookIndex(name)
    if not name then return end
    if not spellbook then
        spellbook = {}
        for i = 1, 300 do
            local spell = GetSpellName(i, BOOKTYPE_SPELL)
            if not spell then break end
            spellbook[spell] = i
        end
    end
    return spellbook[name]
end

function ZGV:ForgetSpellbook()
    spellbook = nil
end

-- Neither client has IsIndoors. The minimap keeps its outdoor zoom in the minimapZoom cvar and its
-- indoor zoom in minimapInsideZoom, and Minimap:SetZoom updates only the one for where the player
-- is. As Astrolabe and LibHereBeDragons-Pins do: when the two are equal, the zoom is moved one
-- level and back, and whichever cvar followed tells the answer. SetZoom fires no event. The answer
-- is kept until MINIMAP_UPDATE_ZOOM (entering or leaving a building) or a zone change.
local indoors
function ZGV:IsIndoors()
    if IsIndoors then return IsIndoors() and true or false end
    if indoors == nil then
        local zoom = Minimap:GetZoom()
        if GetCVar("minimapZoom") == GetCVar("minimapInsideZoom") then
            if zoom < 2 then Minimap:SetZoom(zoom + 1) else Minimap:SetZoom(zoom - 1) end
        end
        indoors = tonumber(GetCVar("minimapZoom")) ~= Minimap:GetZoom()
        Minimap:SetZoom(zoom)
    end
    return indoors
end

function ZGV:ForgetIndoors()
    indoors = nil
end

function ZGV:OnMinimapZoomUpdate()
    indoors = nil
    ZGV:UpdateFrame()
end
ZGV:RegisterEvent("MINIMAP_UPDATE_ZOOM", "OnMinimapZoomUpdate")
