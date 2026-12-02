local M={}
function M.nearest(doors,u,v,w,h,radius)
    if u<0 or u>1 or v<0 or v>1 then return nil end
    -- Guild badges are deliberate larger click/hover targets. Preserve legacy entrance aliases.
    local badge,bd=nil,math.huge
    for _,door in ipairs(doors or {}) do
        if door.aliasU and door.aliasRadius then
            local d=((u-door.aliasU)*w)^2+((v-door.aliasV)*h)^2
            if d<(door.aliasRadius*math.min(w,h))^2 and d<bd then badge,bd=door,d end
        end
    end
    if badge then return badge end
    local best,dist=nil,radius*radius
    for _,door in ipairs(doors or {}) do
        local d=((u-door.u)*w)^2+((v-door.v)*h)^2
        if door.aliasU then d=math.min(d,((u-door.aliasU)*w)^2+((v-door.aliasV)*h)^2) end
        if d<dist then best,dist=door,d end
    end
    return best
end
return M
