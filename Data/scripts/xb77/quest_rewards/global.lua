local core=require('openmw.core')
local world=require('openmw.world')
local types=require('openmw.types')
local state={initialized=false,ledger={},pending={}}
local ids,elapsed,ready={},0,false
local cfg
local function log(s) print('[XB77 Quest Rewards R1] '..s) end
local function setup(p)
    for _,name in ipairs({'Morrowind.esm','Tribunal.esm','Bloodmoon.esm','XB77_Quest_Rewards.esm'}) do
        if not core.contentFiles.indexOf(name) then error('missing required content: '..name) end
    end
    local v=world.mwscript.getGlobalVariables(p)
    if v.xb77qr_version~=1 then error('Quest Rewards ESM version missing or mismatched') end
    cfg={gold=v.xb77qr_gold,major=v.xb77qr_major_xp,minor=v.xb77qr_minor_xp,majorRate=v.xb77qr_major_rate,minorRate=v.xb77qr_minor_rate}
    local mg=0
    for _,rec in pairs(core.dialogue.journal.records) do
        local id=rec.id:lower()
        if id~='11111 test journal' then
            ids[#ids+1]=id
            if id:match('^mg_') then mg=mg+1 end
        end
    end
    table.sort(ids)
    log('native journal registry='..#ids..' Mages Guild prefix='..mg)
    if #ids<700 or mg<30 then log('WARNING: native journal coverage unexpectedly low; check master files') end
    ready=true
end
local function scan(p)
    local quests=types.Player.quests(p)
    -- Baseline on first install only; do not repay already finished quests.
    local baseline=not state.initialized
    for _,id in ipairs(ids) do
        local q=quests[id]
        if q and q.finished and not state.ledger[id] then
            if baseline then state.ledger[id]='baseline'
            else
                local rec=core.dialogue.journal.records[id]
                state.ledger[id]='pending'
                state.pending[id]={id=id,title=(rec.questName and rec.questName~='' and rec.questName or id),stage=q.stage,config=cfg,goldPaid=false}
                log('detected '..id..' stage='..tostring(q.stage))
            end
        end
    end
    state.initialized=true
    if baseline then log('existing completed quests baselined without retroactive payout') end
    for id,item in pairs(state.pending) do
        if not item.goldPaid then
            world.createObject('gold_001',item.config.gold):moveInto(types.Actor.inventory(p))
            item.goldPaid=true
            log('gold granted '..id..' amount='..item.config.gold)
        end
        p:sendEvent('XB77QR_Offer_R1',item)
    end
end
local function update(dt)
    elapsed=elapsed+dt
    if elapsed<1 then return end
    elapsed=0
    -- R3 is an exclusive World Journal feature. Never award or baseline
    -- while its manifest is disabled. Keep existing saved receipts intact.
    if not core.contentFiles.indexOf('WorldJournal.omwscripts') then return end
    local p=world.players[1]
    if not p then return end
    if not ready then setup(p) end
    scan(p)
end
local function ack(data)
    if type(data)=='table' and type(data.id)=='string' and state.pending[data.id] and state.pending[data.id].goldPaid then
        state.pending[data.id]=nil
        state.ledger[data.id]='paid'
        log('confirmed skill receipt '..data.id)
    end
end
return {engineHandlers={onUpdate=update,onSave=function() return state end,onLoad=function(d) state=d or {initialized=false,ledger={},pending={}};ready=false;ids={};elapsed=0 end},eventHandlers={XB77QR_Ack_R1=ack}}
