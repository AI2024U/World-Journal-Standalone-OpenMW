-- Immediate Y + View chord, one activation until both buttons are released.
-- No timing threshold or frame-gap dependency. A blocked hold never opens later.
local M = {}
function M.new()
    return { armed = false }
end
function M.step(s, now, y, back, allowed)
    if allowed ~= true then
        s.armed = false
        return false
    end
    if not y and not back then
        s.armed = true
        return false
    end
    if not s.armed or not (y and back) then return false end
    s.armed = false
    return true
end
return M
