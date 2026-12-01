-- P20: save-local, one reward per native finished quest ID.
local M={GOLD=200,MAJOR_FRACTION=.05,MAJOR_XP=100,MINOR_FRACTION=.05,MINOR_XP=100}
function M.rate(level)
    assert(type(level)=='number' and level==level and level>=1 and level<math.huge,'invalid level')
    return .05+.02*(math.floor(level)-1)
end
function M.new(saved)
    if type(saved)=='table' and saved.version==1 then
        return {version=1, initialized=saved.initialized==true, rewarded=saved.rewarded or {}, pending=saved.pending or {}}
    end
    return {version=1,initialized=false,rewarded={},pending={}}
end
function M.scan(state,quests,grant)
    local ids={}
    for key,q in pairs(quests) do
        local id=q.id or key
        if type(id)=='string' and q.finished==true then ids[#ids+1]=id:lower() end
    end
    table.sort(ids)
    if not state.initialized then
        for _,id in ipairs(ids) do state.rewarded[id]=true end
        state.initialized=true
        return 0
    end
    local n=0
    for _,id in ipairs(ids) do
        if not state.rewarded[id] and grant(id,M.GOLD) then
            state.rewarded[id]=true;state.pending[id]=true;n=n+1
        end
    end
    return n
end
function M.choose(major,minor,prefs)
    local function contains(list,id) for _,v in ipairs(list) do if v==id then return true end end return false end
    local used,out={},{}
    local function add(list,id,fraction,xp)
        if id==nil or id=='auto' then
            for _,candidate in ipairs(list) do if not used[candidate] then id=candidate;break end end
        end
        if not contains(list,id) or used[id] then return false end
        used[id]=true;out[#out+1]={id=id,fraction=fraction,xp=xp};return true
    end
    -- Reserve explicit choices before filling automatic slots.
    local reserved={}
    for i=1,4 do
        local id=prefs[i]
        if id and id~='auto' then
            if reserved[id] or not contains(i<=3 and major or minor,id) then return nil,'Choose distinct skills from their correct class categories.' end
            reserved[id]=true
        end
    end
    local function chooseAuto(list,id)
        if id and id~='auto' then return id end
        for _,v in ipairs(list) do if not reserved[v] and not used[v] then return v end end
    end
    for i=1,4 do
        local list=i<=3 and major or minor
        if not add(list,chooseAuto(list,prefs[i]),i<=3 and M.MAJOR_FRACTION or M.MINOR_FRACTION,i<=3 and M.MAJOR_XP or M.MINOR_XP) then return nil,'Not enough eligible skills.' end
    end
    return out
end
function M.credit(requirement,fraction,flat)
    if type(requirement)~='number' or requirement<=0 or requirement~=requirement or requirement==math.huge then return nil end
    return requirement*fraction+flat
end
function M.chunk(remaining,requirement,progress)
    if remaining<=0 or requirement<=0 then return 0 end
    -- A tiny tolerance prevents rounding just below a level threshold.
    return math.min(remaining,math.max(0,(1-math.min(1,math.max(0,progress)))*requirement)+.00001)
end
return M
