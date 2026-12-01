-- P36: recorded current-stage evidence only. No quest mutation or future text.
local M={}
local prefix='scripts.xb77.world_journal.'
local d=require(prefix..'discovery_data')
local ruins=require(prefix..'ancient_ruins')
local registry=require(prefix..'quest_registry_p35')
local known={}
local function add(key,name,x,y,radius)
    if key=='arrow' then return end -- ambiguous common word, not a reliable ship/place clue
    local p={name=name,x=x,y=y,radius=radius or 12288}
    local old=known[key]
    if old==false then return end
    if old and (old.name:lower()~=name:lower() or old.x~=x or old.y~=y) then
        -- Prefer exact original registry point over base catalogue approximations.
        if old.original then return end
    end
    known[key]=p
end
for name,p in pairs(d.points) do add(name:lower(),name,p[1],p[2]) end
for name,r in pairs(ruins.byName) do add(name:lower(),name,r.x,r.y) end
-- Deduplicated place evidence from all three original masters, not restricted to base towns.
local candidates={}
for _,stages in pairs(registry) do for _,row in pairs(stages) do
    if row[1] and row[1]~='arrow' then
        local k=row[1];local old=candidates[k]
        local p={name=row[2],x=row[3],y=row[4],radius=row[5] or 12288,original=true}
        if old==nil then candidates[k]=p
        elseif old~=false and (old.x~=p.x or old.y~=p.y or old.name~=p.name) then candidates[k]=false end
    end
end end
for k,p in pairs(candidates) do if p then known[k]=p end end
local aliases={['ald’ruhn']='ald-ruhn',["ald'ruhn"]='ald-ruhn',['fort moonmoth']='moonmoth legion fort',['fort buckmoth']='buckmoth legion fort',['marandas']='marandus'}
for a,b in pairs(aliases) do if not known[a] and known[b] then known[a]=known[b] end end
local function normalize(s) return s:lower():gsub('%s+',' ') end
local function contains(s,k)
    local start=1
    while true do
        local a,b=s:find(k,start,true)
        if not a then return false end
        if not s:sub(a-1,a-1):match('[%w]') and not s:sub(b+1,b+1):match('[%w]') then return true end
        start=b+1
    end
end
function M.eligible(q) return q and not q.finished and type(q.id)=='string' end
local function result(p)
    if p.x and p.y then return nil,'Recorded search area: '..p.name,{x=p.x,y=p.y,radius=p.radius,name=p.name} end
    return nil,'Recorded location: '..p.name,{name=p.name,interior=true}
end
function M.resolve(q)
    if not M.eligible(q) then return nil end
    local latest=q.currentText
    if type(latest)~='string' or latest=='' then return nil end
    local s=normalize(latest)
    local stage=registry[q.id] and registry[q.id][q.stage]
    if stage and stage[1] and stage[1]~='arrow' and contains(s,stage[1]) then
        return result({name=stage[2],x=stage[3],y=stage[4],radius=stage[5] or 12288})
    end
    local hits,seen={},{}
    -- Unique recorded names only; remove embedded short names e.g. 'Caldera' in 'Caldera Mine'.
    local keys={};for k in pairs(known) do if contains(s,k) then keys[#keys+1]=k end end
    table.sort(keys,function(a,b) if #a==#b then return a<b end return #a>#b end)
    for i,k in ipairs(keys) do
        local nested=false;for j=1,i-1 do if contains(keys[j],k) then nested=true;break end end
        local p=known[k];local key=p.name:lower()
        if not nested and not seen[key] then seen[key]=true;hits[#hits+1]=p end
    end
    if #hits==1 then return result(hits[1]) end
    if #hits>1 then
        local names={};for _,p in ipairs(hits) do names[#names+1]=p.name end;table.sort(names)
        return nil,'Recorded places: '..table.concat(names,', '),{names=names,ambiguous=true}
    end
    return nil
end
return M
