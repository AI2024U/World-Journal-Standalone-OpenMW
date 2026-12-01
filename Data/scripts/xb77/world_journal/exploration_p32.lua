-- Read-only area hints and overview bounds. No save schema or native changes.
local M={}
local data=require('scripts.xb77.world_journal.discovery_data')
local ruins=require('scripts.xb77.world_journal.ancient_ruins')
local CELL=8192
local function finite(x) return type(x)=='number' and x==x and math.abs(x)<1e9 end
function M.area(q,target,description,search)
    if not q or q.finished then return nil end
    if search and finite(search.x) and finite(search.y) then
        return {x=search.x,y=search.y,radius=search.radius or CELL*2,description=description}
    end
    if target then
        local p=data.points[target]
        local r=ruins.byName[target]
        if p then return {x=p[1],y=p[2],radius=CELL*1.5,description=description} end
        if r then return {x=r.x,y=r.y,radius=CELL*1.5,description=description} end
    end
end
-- Exact recorded base-quest stage only, additionally require the recorded clue.
-- Shared general search area north of the known Marandus anchor, NOT a cave entrance.
function M.reviewed(q)
    if not q or q.finished or type(q.history)~='table' then return nil end
    local latest=q.history[#q.history]
    if type(latest)~='string' then return nil end
    local text=latest:lower()
    -- Earlier text is used only as context for exact, reviewed quest stages.
    if q.id=='mg_paydues' or q.id=='mg_joinus' then text=table.concat(q.history,' '):lower() end
    local function has(s) return text:find(s,1,true)~=nil end
    if q.id=='mg_paydues' then
        if q.stage==50 and has('balmora') and has('ranis') then return 'Balmora','Return to Ranis in Balmora' end
        if (q.stage==10 or q.stage==30 or q.stage==40) and has('punabi') and (has('marandas') or has('marandus')) and has('lake') then
            local p=ruins.byName.Marandus
            return nil,'Search area: trails north of Marandus',{x=p.x,y=p.y+CELL,radius=CELL*2.5}
        end
    elseif q.id=='mg_joinus' then
        if q.stage==30 and has('balmora') and has('ranis') then return 'Balmora','Report to Ranis in Balmora' end
        if q.stage==10 and has('sulipund') and has('lake') and has('stronghold') then
            local p=ruins.byName.Marandus
            return nil,'Search area: trails north of Marandus',{x=p.x,y=p.y+CELL,radius=CELL*2.5}
        end
    elseif q.id=='mg_dwarves' and q.stage==10 then
        return false,'Investigate the mystery; no recorded geographical clue'
    end
    return nil
end
-- Square crop contains ALL catalogued exterior cells belonging to the settlement.
-- For ruins with only entrance records, use an explicitly labelled vicinity view.
function M.bounds(name,world,textureSize,ruin)
    local l,t,r,b
    for key,owner in pairs(data.cells) do
        if owner==name and not ruin then
            local x,y=key:match('^(-?%d+),(-?%d+)$');x,y=tonumber(x),tonumber(y)
            if x and y then
                l=math.min(l or math.huge,x*CELL);r=math.max(r or -math.huge,(x+1)*CELL)
                b=math.min(b or math.huge,y*CELL);t=math.max(t or -math.huge,(y+1)*CELL)
            end
        end
    end
    local exact=l~=nil
    if not exact then
        local p=ruin and {ruin.x,ruin.y} or data.points[name]
        if not p then return nil end
        l,r,b,t=p[1]-CELL,p[1]+CELL,p[2]-CELL,p[2]+CELL
    end
    local pad=CELL*.25
    local size=math.ceil((math.max(r-l,t-b)+2*pad)/world.span*textureSize)
    size=math.min(textureSize,math.max(1,size))
    local x=math.floor(((l+r)/2-world.left)/world.span*textureSize-size/2)
    local y=math.floor((world.top-(t+b)/2)/world.span*textureSize-size/2)
    x=math.max(0,math.min(textureSize-size,x));y=math.max(0,math.min(textureSize-size,y))
    return {x=x,y=y,size=size,exact=exact,left=world.left+x/textureSize*world.span,top=world.top-y/textureSize*world.span,span=size/textureSize*world.span}
end
-- Crop the fog instead of dropping an area touching the map edge.
function M.mistRect(area,bounds,mx,my,ms)
    if not area or not finite(area.x) or not finite(area.y) or not finite(area.radius) or area.radius<=0 then return nil end
    local cx=mx+(area.x-bounds.left)/bounds.span*ms
    local cy=my+(bounds.top-area.y)/bounds.span*ms
    local r=area.radius/bounds.span*ms
    local x,y=math.max(mx,cx-r),math.max(my,cy-r)
    local right,bottom=math.min(mx+ms,cx+r),math.min(my+ms,cy+r)
    if right<=x or bottom<=y then return nil end
    local l,t=(x-(cx-r))/(2*r),(y-(cy-r))/(2*r)
    local rr,bb=(right-(cx-r))/(2*r),(bottom-(cy-r))/(2*r)
    return {x=x,y=y,w=right-x,h=bottom-y,l=l,t=t,r=rr,b=bb}
end
return M
