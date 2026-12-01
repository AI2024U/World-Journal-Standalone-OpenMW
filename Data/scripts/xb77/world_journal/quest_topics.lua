-- Read-only quest view. Never modifies native journal stages or dialogue results.
local M={LIMIT=10} -- page size only; never restrict native quests
local infoStages=require('scripts.xb77.world_journal.quest_info_stages_p36')
local clues=require('scripts.xb77.world_journal.quest_clues_p35')
local names=require('scripts.xb77.world_journal.quest_titles')
local objectives=require('scripts.xb77.world_journal.objective_stages')
local hints=require('scripts.xb77.world_journal.objective_hint_p24')
local exploration=require('scripts.xb77.world_journal.exploration_p32')
local function trim(s) return (s:gsub('^%s+',''):gsub('%s+$','')) end
local function record(core,kind,id)
    local ok,r=pcall(function() return core.dialogue[kind].records[id] end)
    return ok and r or nil
end
local function title(core,id,text)
    local r=record(core,'journal',id)
    if r and type(r.questName)=='string' and trim(r.questName)~='' then return r.questName end
    if names[id] then return names[id] end
    local s=trim((text or ''):gsub('%s+',' '))
    -- No internal ID as a display name; use a clearly labelled excerpt if the master has no name.
    local out,n={},0
    for word in s:gmatch('%S+') do if n+#word+1>46 then break end;out[#out+1]=word;n=n+#word+1 end
    return #out>0 and ('Journal: '..table.concat(out,' ')..'…') or 'Unnamed quest'
end
local function referenced(script)
    local ids={}
    for line in (script or ''):gmatch('[^\r\n]+') do
        line=line:gsub(';.*',''):lower()
        for cmd,id in line:gmatch('([%a]+)%s*,?%s*"?([%w_%-]+)"?%s*,?%s*%-?%d+') do
            if cmd=='journal' or cmd=='setjournalindex' then ids[id]=true end
        end
    end
    return ids
end
M.referenced=referenced
function M.collect(core,player,object)
    local journal=player.journal(object)
    local rawStates=player.quests(object)
    local states={}
    for id,q in pairs(rawStates) do
        local key=q.id or id
        if type(key)=="string" then states[key:lower()]=q end
    end
    local groups,order={},{}
    local function group(id)
        id=id:lower()
        if not groups[id] then groups[id]={id=id,history={},recorded={},dialogue={}};order[#order+1]=groups[id] end
        return groups[id]
    end
    local list=journal.journalTextEntries
    for i=1,#list do local e=list[i];if type(e.questId)=='string' and e.questId~='' then
        local g=group(e.questId);g.history[#g.history+1]=e.text or '';g.recorded[#g.recorded+1]={id=e.id,text=e.text or ''};g.day=e.day;g.latest=i
    end end
    for id,q in pairs(states) do if q.started and type(q.id or id)=='string' then group(q.id or id) end end
    local active=0
    for _,g in ipairs(order) do
        local q=states[g.id];g.finished=q and q.finished==true or false;g.stage=q and q.stage or nil
        -- Match actual recorded INFO ID to the CURRENT effective native stage.
        -- Do not read unrecorded future journal prose or reuse an old objective.
        local raw=record(core,'journal',g.id)
        local stageByInfo={}
        if raw and raw.infos then
            for _,info in ipairs(raw.infos) do
                if not info.isQuestName and type(info.questStage)=='number' and type(info.id)=='string' then
                    stageByInfo[info.id:lower()]=info.questStage
                end
            end
        end
        local audited=infoStages[g.id] or {}
        for i=#g.recorded,1,-1 do
            local entry=g.recorded[i]
            local id=type(entry.id)=='string' and entry.id:lower()
            local stage=id and (stageByInfo[id] or (not raw and audited[id]))
            if g.stage~=nil and stage==g.stage and entry.text~='' then
                g.currentText=entry.text;g.currentInfoId=id;g.currentHistory={}
                for j=1,i do g.currentHistory[j]=g.recorded[j].text end
                break
            end
        end
        g.title=title(core,g.id,g.history[1]);g.status=g.finished and 'Completed' or 'In progress'
        if not g.finished then active=active+1 end
    end
    -- Link only dialogue actually recorded in this save, and only exact quest IDs in result scripts.
    -- No speculative quest text from future branches. Older unrelated conversations remain in native journal.
    if #order>0 then
        for topicId,topic in pairs(journal.topics or {}) do
            local raw=record(core,'topic',topicId)
            if raw then
                -- Only retain records for actually recorded dialogue. Cache parsed
                -- references within this snapshot, never across load orders/saves.
                local wanted,infos,links={},{},{}
                for _,e in ipairs(topic.entries) do wanted[e.id]=true end
                for _,info in ipairs(raw.infos) do if wanted[info.id] then infos[info.id]=info end end
                for _,e in ipairs(topic.entries) do
                    local info=infos[e.id]
                    if info then
                        local refs=links[e.id]
                        if not refs then refs=referenced(info.resultScript); links[e.id]=refs end
                        for id in pairs(refs) do
                            local g=groups[id];if g then g.dialogue[#g.dialogue+1]=(e.actor or 'NPC')..' — '..(topic.name or topicId)..'\n'..(e.text or '') end
                        end
                    end
                end
            end
        end
    end
    table.sort(order,function(a,b)
        if a.finished~=b.finished then return not a.finished end
        if (a.latest or 0)~=(b.latest or 0) then return (a.latest or 0)>(b.latest or 0) end
        return a.id<b.id
    end)
    local out={}
    for i,g in ipairs(order) do
        local body=table.concat(g.history,'\n\n')
        if #g.dialogue>0 then body=body..'\n\nRecorded NPC dialogue\n\n'..table.concat(g.dialogue,'\n\n') end
        g.text=body~='' and body or 'No journal text recorded yet.'
        out[#out+1]=g -- Ten visible rows, never truncate recorded history.
    end
    return out,active,groups
end
-- P20: when no reviewed coordinate exists, expose a short excerpt from the
-- player's own recorded journal instead of inventing a map location.
local function recordedHint(q)
    local h=q.currentText or (q.history and q.history[#q.history])
    if type(h)~='string' then return 'No verified objective coordinate for this stage' end
    h=trim(h:gsub('%s+',' '))
    if h=='' then return 'No verified objective coordinate for this stage' end
    local out,n={},0
    for word in h:gmatch('%S+') do
        if n+#word+1>48 then break end
        out[#out+1]=word;n=n+#word+1
    end
    if #out==0 then return 'Read recorded quest details; location unverified' end
    local excerpt=table.concat(out,' ')
    return (q.currentText and 'Journal: ' or 'Last recorded entry: ')..excerpt..(#excerpt<#h and '…' or '')
end
-- Explicit, stage-specific known destinations only. Town centre is an area marker, not an exact NPC coordinate.
function M.markerEligible(q) return q~=nil and not q.finished and type(q.id)=='string' end
function M.objective(q)
    if not q or q.finished then return nil end
    if not M.markerEligible(q) then return nil,recordedHint(q) end
    if not q.currentText then return nil,recordedHint(q) end
    -- Existing reviewed resolvers receive current-stage text, not an unrelated latest entry.
    local original=q
    q=setmetatable({history={q.currentText}},{__index=original})
    local reviewed,desc,area=exploration.reviewed(setmetatable({history=original.currentHistory or q.history},{__index=original}))
    if reviewed~=nil or area then return reviewed or nil,desc,area end
    local s=q.stage
    local stages=objectives[q.id]
    if stages then
        local row=stages[s]
        if row and row[1] then return row[1],row[2] end
        local target,description=hints.resolve(q)
        if target then return target,description end
        local t,d,a=clues.resolve(q)
        if t or d or a then return t,d,a end
        return nil,(row and row[2]) or recordedHint(q)
    end
    if q.id=='a1_1_findspymaster' and (s==1 or s==2 or s==5 or s==10 or s==11 or s==12 or s==14 or s==18 or s==20 or s==22) then return 'Balmora','Known destination: Balmora (Caius Cosades)' end
    if q.id=='ms_fargothring' and s==10 then return 'Seyda Neen','Known area: Seyda Neen (Fargoth)' end
    if q.id=='mg_bcshrooms' and s==10 then
        return nil,'Search area: Bitter Coast swamps (south of Balmora, west of the Odai)',{texture='bitter_coast_mist_p14q',x=-28672,y=-61440}
    end
    -- P14M: exact original journal stages, settlement-scale markers only.
    if q.id=='fg_rathunt' and (s==10 or s==50) then return 'Balmora','Known area: Balmora (Drarayne Thelas)' end
    if q.id=='fg_sottilde' and s==10 then return 'Balmora','Known area: Balmora (South Wall)' end
    if q.id=='mg_stolenreport' and s==10 then return 'Balmora','Known area: Balmora (Mages Guild)' end
    if q.id=='hr_taxcollector' and s==10 then return 'Gnisis','Known area: Gnisis (Hetman Abelmawia)' end
    if q.id=='il_giantnetch' and s==10 then return 'Gnaar Mok','Known area: Gnaar Mok (breeding netch)' end
    if q.id=='fg_suranbandits' and s==10 then return 'Suran','Known area: Suran (Serjo Avon Oran)' end
    local target,description=hints.resolve(q)
    if target then return target,description end
    local t,d,a=clues.resolve(q)
    if t or d or a then return t,d,a end
    return nil,recordedHint(q)
end
return M
