-- Drawing in order of depth: whatever stands lower on the screen is nearer, so is drawn
-- over what stands higher. That is what lets a hero walk behind a tree or in front of it
-- though everything is flat. Looks only; nothing here affects the fight.

local Depth = {}

-- `list` holds { y = the foot's height on screen, draw = fn, what = its argument }
function Depth.draw(list)
    for i, item in ipairs(list) do item.order = i end
    table.sort(list, function(a, b)
        if a.y ~= b.y then return a.y < b.y end
        return a.order < b.order
    end)
    for _, item in ipairs(list) do item.draw(item.what) end
end

return Depth
