-- Data-backed Vivec navigation. No game mutation; discovery is mod-local per save.
local data=require('scripts.xb77.world_journal.map_data')
local footprints=require('scripts.xb77.world_journal.city_footprints')
local M={}
local discovery=require('scripts.xb77.world_journal.discovery_data')
for name,point in pairs(discovery.points) do if not data.points[name] then data.points[name]=point end end
local canonical={}
for name in pairs(data.points) do canonical[name:lower()]=name end
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<1e9 end
function M.project(bounds,x,y)
    if not finite(x) or not finite(y) then return nil end
    local u=(x-bounds.left)/bounds.span; local v=(bounds.top-y)/bounds.span
    if u<0 or u>1 or v<0 or v>1 then return nil end
    return u,v
end
function M.location(cell,pos)
    if not cell then return nil end
    local name=cell.name or ''
    if cell.isExterior then
        if cell.worldSpaceId~='sys::default' or not pos or not finite(pos.x) or not finite(pos.y) then return nil end
        local x,y=pos.x,pos.y
        local city=name:lower()=='vivec' or name:lower():sub(1,7)=='vivec, '
        local town=canonical[name:lower()]
        -- Grid fallback only for unnamed cells, not an explicit conflicting mod name.
        if name=='' then town=discovery.cells[math.floor(x/8192)..','..math.floor(y/8192)] end
        local c=nil
        if city then
            local nearest=math.huge
            for _,id in ipairs(data.order) do
                local p=footprints[id]
                local dx,dy=math.abs(x-p[1]),math.abs(y-p[2]); local r=p[3]
                -- Approximate octagonal building footprint, not a native collision zone.
                local dist=dx*dx+dy*dy
                if dx<=r and dy<=r and dx+dy<=1.78*r and dist<nearest then nearest=dist;c=id end
            end
        end
        return {x=x,y=y,city=city,canton=c,settlement=city and 'Vivec' or town,interior=false,name=name}
    end
    local c=data.interiors[name:lower()]
    if c then
        local p=data.anchors[c]
        return {x=p[1],y=p[2],city=true,canton=c,settlement='Vivec',interior=true,name=name}
    end
    local town=discovery.interiors[name:lower()] or canonical[name:lower()]
    -- Interior coordinates are not exterior player positions. Only mark its confirmed settlement.
    return {name=name,interior=true,city=false,settlement=town}
end
function M.record(seen,loc)
    if not loc then return end
    if loc.settlement and data.points[loc.settlement] then seen.towns[loc.settlement]=true end
    if loc.canton and data.anchors[loc.canton] then seen.cantons[loc.canton]=true end
end
function M.restore(saved)
    local out={towns={},cantons={}}
    if type(saved)~='table' or saved.version~=1 then return out end
    for _,kind in ipairs({'towns','cantons'}) do
        local allowed=kind=='towns' and data.points or data.anchors
        if type(saved[kind])=='table' then
            for name in pairs(allowed) do if saved[kind][name]==true then out[kind][name]=true end end
        end
    end
    return out
end
function M.markerNames(seen)
    local list={}; for name in pairs(data.points) do if seen.towns[name] then list[#list+1]=name end end
    table.sort(list); return list
end
function M.canZoom(seen,focused) return focused=='Vivec' and seen.towns.Vivec==true end
return M
