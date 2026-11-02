-- On the first login after the 1.12.1 client starts, addon files run before the player unit
-- exists: UnitFactionGroup("player") is nil, and the faction check at the top of each guide file
-- would drop the file. Guide files are not edited and the UI is not reloaded, so the guides wait
-- here until the faction is known.
--
-- A guide file's check is answered with the faction in that file's own name, read from the
-- stack, which lets the file run. Its RegisterGuide calls are held, and ZGV:OnEnable registers
-- the ones of the real faction and puts every replaced function back.
if UnitFactionGroup("player") then return end

local RealUnitFactionGroup = UnitFactionGroup
local RealRegisterGuide = ZGV.RegisterGuide
local RealOnEnable = ZGV.OnEnable

local heldGuides = {}
local fileFaction

local function GuideFileFaction()
    local stack = debugstack()
    if string.find(stack, "Guides[\\/][^\\/:]*Horde") then return "Horde" end
    if string.find(stack, "Guides[\\/][^\\/:]*Alliance") then return "Alliance" end
end

UnitFactionGroup = function(unit)
    if unit == "player" then
        local faction = GuideFileFaction()
        if faction then
            fileFaction = faction
            return faction
        end
    end
    return RealUnitFactionGroup(unit)
end

function ZGV:RegisterGuide(title, header, data)
    tinsert(heldGuides, { faction = fileFaction, title = title, header = header, data = data })
end

function ZGV:OnEnable()
    local faction = RealUnitFactionGroup("player")
    if not faction then
        ZGV:ScheduleTimer(function() ZGV:OnEnable() end, 0.1)
        return
    end

    UnitFactionGroup = RealUnitFactionGroup
    ZGV.RegisterGuide = RealRegisterGuide
    ZGV.OnEnable = RealOnEnable

    for _, guide in ipairs(heldGuides) do
        if guide.faction == faction then
            ZGV:RegisterGuide(guide.title, guide.header, guide.data)
        end
    end
    heldGuides = nil

    ZGV:OnEnable()
end
