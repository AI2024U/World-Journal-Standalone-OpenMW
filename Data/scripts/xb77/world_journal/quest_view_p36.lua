-- Display classification. Known DLC coordinates never masquerade as Vvardenfell terrain.
local M={}
local registry=require('scripts.xb77.world_journal.quest_registry_p35')
local names={['fort frostmoth']=true,['raven rock']=true,['skaal village']=true,['thirsk']=true,['brodir grove region']=true}
local points={}
for _,stages in pairs(registry) do for _,row in pairs(stages) do
    if #row==5 and names[row[2]:lower()] then points[row[2]]={x=row[3],y=row[4],radius=row[5]} end
end end
M.solstheimPoints=points
local l,t,r,b
for _,p in pairs(points) do
    l=math.min(l or math.huge,p.x-p.radius);r=math.max(r or -math.huge,p.x+p.radius)
    t=math.max(t or -math.huge,p.y+p.radius);b=math.min(b or math.huge,p.y-p.radius)
end
if l then local span=math.max(r-l,t-b);M.solstheimBounds={left=(l+r-span)/2,top=(t+b+span)/2,span=span} end
function M.classify(q,area,search,bounds)
    if not q or q.finished then return 'none' end
    if area then
        if search and search.name and names[search.name:lower()] and M.solstheimBounds then return 'solstheim' end
        if area.x<bounds.left or area.x>bounds.left+bounds.span or area.y>bounds.top or area.y<bounds.top-bounds.span then return 'offmap' end
        return 'world'
    end
    if search and search.interior then return 'interior' end
    if search and search.ambiguous then return 'ambiguous' end
    return 'unknown'
end
return M
