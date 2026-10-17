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
function ZGV:GetItemCount(itemID)
    itemID = tonumber(itemID)
    if not itemID then return 0 end

    local total = 0
    for bag = 0, 4 do
        local slots = GetContainerNumSlots(bag)
        for slot = 1, (slots or 0) do
            local link = GetContainerItemLink(bag, slot)
            if link then
                local linkID = tonumber(string.match(link, "item:(%d+)"))
                if linkID == itemID then
                    local _, count = GetContainerItemInfo(bag, slot)
                    total = total + (count or 1)
                end
            end
        end
    end
    return total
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
