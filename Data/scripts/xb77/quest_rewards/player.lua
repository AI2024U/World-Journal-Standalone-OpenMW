-- R2: original P23F presentation, R1 save paths and reward delivery protocol.
local core=require('openmw.core')
local types=require('openmw.types')
local self=require('openmw.self')
local ui=require('openmw.ui')
local input=require('openmw.input')
local I=require('openmw.interfaces')
local menu=require('scripts.xb77.quest_rewards.reward_menu')
local policy=require('scripts.xb77.quest_rewards.reward_policy')
local progress=require('scripts.xb77.quest_rewards.claim_progress')
local button=require('scripts.xb77.quest_rewards.claim_button')
local function fresh() return {queue={},receipts={},order={},deferred={},celebrated={},claimAnchor={x=.390,y=.469,version=2}} end
local state=fresh()
local picker,request,requestAt,owned,delay=nil,nil,nil,false,0
local reported=false
local overlayError=false
local lastRStick=false
local manualId,activeId=nil,nil
local function log(s) print('[XB77 Quest Rewards R3.2] '..s) end
local function ack(id) core.sendGlobalEvent('XB77QR_Ack_R1',{id=id}) end
local function offer(item)
    if not core.contentFiles.indexOf('WorldJournal.omwscripts') then return end
    if type(item)~='table' or type(item.id)~='string' or type(item.config)~='table' then return end
    if state.receipts[item.id] and state.receipts[item.id].done then ack(item.id);return end
    if not state.queue[item.id] then
        state.queue[item.id]=item;state.order[#state.order+1]=item.id 
        log('queued popup '..item.id)
    end
end
local function close(remove)
    if picker then picker.close();picker=nil end
    local wasOwned=owned;owned=false;request=nil;requestAt=nil
    if remove and wasOwned and I.UI.getMode()==I.UI.MODE.Interface then I.UI.removeMode(I.UI.MODE.Interface) end
end
local function pendingCount()
    local n=0;for id in pairs(state.queue) do if not (state.receipts[id] and state.receipts[id].done) then n=n+1 end end;return n
end
local function nextPending(manual)
    for _,id in ipairs(state.order) do
        if state.queue[id] and not (state.receipts[id] and state.receipts[id].done) and (manual or not state.deferred[id]) then return id end
    end
end
local function journalBusy()
    local j=I.XB77WorldJournal
    return j and j.isBusy and j.isBusy()
end
-- Controller menus and custom UI can report Stats hidden even while Interface is open.
-- Make the claim entry available throughout the inventory Interface, not only Stats.
local function statsVisible()
    if not I.UI or I.UI.getMode()~=I.UI.MODE.Interface or journalBusy() then return false end
    local q=I.XB77QuickConsume
    if q and q.isBusy and q.isBusy() then return false end
    return true
end
local function journalEnabled()
    return core.contentFiles.indexOf('WorldJournal.omwscripts')~=nil and core.contentFiles.indexOf('WorldJournal.omwscripts')~=false
end
local function manualClaim(fromJournal)
    if not journalEnabled() or picker or request then return false end
    if state.applying then ui.showMessage('Quest XP allocation in progress. Close menus to resume.');return false end
    local id=nextPending(true)
    if not id then ui.showMessage('No unclaimed quest XP rewards.');return false end
    local mode=I.UI.getMode()
    -- A World Journal handoff is queued before it closes its own native mode.
    if fromJournal==true then
        if not journalBusy() then return false end
    elseif mode~=nil and not statsVisible() then return false end
    manualId=id;delay=0
    pcall(button.hide)
    log('manual claim requested '..id..' pending='..pendingCount())
    if not fromJournal and mode~=nil then I.UI.removeMode(I.UI.MODE.Interface) end
    return true
end
local function rateNow()return policy.rate(types.Actor.stats.level(self.object).current)end
local function safe()
    local a=self.object
    if not a or not a.cell or types.Actor.isDead(a) or types.NPC.isWerewolf(self) then return false end
    if not types.Player.getControlSwitch(a,types.Player.CONTROL_SWITCH.Controls) then return false end
    -- RedSun has the exact native combat check. Stock OpenMW uses the more
    -- conservative readied-weapon/spell gate; it is not a full combat query.
    local native=types.Player.xb77WorldJournalCombatClear
    if type(native)=='function' then return native(a)==true end
    return types.Actor.getStance(a)==types.Actor.STANCE.Nothing
end
local function classLists()
    local class=types.NPC.classes.record(types.NPC.record(self).class)
    if not class or #class.majorSkills<3 or #class.majorSkills>5 or #class.minorSkills<1 or #class.minorSkills>5 then return end
    local major,minor={},{}
    for _,id in ipairs(class.majorSkills) do major[#major+1]=id end
    for _,id in ipairs(class.minorSkills) do minor[#minor+1]=id end
    return major,minor
end
local function confirm(item,chosen,major,minor)
    local id=item.id
    if not state.queue[id] or #chosen~=4 then return false end
    local function contains(list,k) for _,v in ipairs(list) do if v==k then return true end end end
    local seen={}
    for i,k in ipairs(chosen) do if seen[k] or not contains(i<=3 and major or minor,k) then return false end;seen[k]=true end
    local receipt=state.receipts[id]
    if receipt and receipt.done then return false end
    if receipt and receipt.chosen then
        local locked={};for _,k in ipairs(receipt.chosen) do locked[k]=true end
        for _,k in ipairs(chosen) do if not locked[k] then ui.showMessage('Restore your previous four selections to resume this reward.');return false end end
    end
    local S=I.SkillProgression
    if not S or not S.getSkillProgressRequirement or not S.skillUsed then return false end
    receipt=receipt or {credited={},chosen=chosen};state.receipts[id]=receipt
    receipt.credited=receipt.credited or {};receipt.chosen=receipt.chosen or chosen
    receipt.rate=receipt.rate or rateNow();receipt.flat=receipt.flat or policy.MAJOR_XP
    state.applying=id;state.deferred[id]=nil
    close(true);activeId=nil;delay=core.getRealTime()+.75
    log('claim started '..id..' rate='..receipt.rate)
    return true
end
local function advance(now)
    local id=state.applying;local receipt=state.receipts[id]
    if not receipt or not state.queue[id] then state.applying=nil;return end
    if I.UI.getMode()~=nil or not safe() then return end
    local S=I.SkillProgression
    if not S or not S.getSkillProgressRequirement or not S.skillUsed then return end
    local result,reason=progress.step(receipt,function(k)
        local s=types.NPC.stats.skills[k](self.object);return s.base,s.progress
    end,S.getSkillProgressRequirement,function(k,amount)
        S.skillUsed(k,{skillGain=amount,source='xb77QuestReward'})
    end,now)
    if result=='done' then
        receipt.done=true;state.queue[id]=nil;state.deferred[id]=nil;state.applying=nil
        for i,k in ipairs(state.order) do if k==id then table.remove(state.order,i);break end end
        ack(id);delay=now+.75;ui.showMessage('Quest XP reward collected. '..pendingCount()..' remaining.')
    elseif result=='blocked' then
        state.applying=nil;state.deferred[id]=true
        log('allocation paused '..id..': '..tostring(reason));ui.showMessage('XP allocation paused; reward retained. Check OpenMW log.')
    end
end
local function deferCurrent()
    if activeId then state.deferred[activeId]=true end
    close(true);activeId=nil;delay=core.getRealTime()+.75
end
local function frame()
    if not I.UI then return end
    if not journalEnabled() then
        button.hide()
        if picker or request then close(true) end
        manualId=nil;activeId=nil
        return
    end
    local now=core.getRealTime()
    if not picker and not request and not state.applying and statsVisible() then
        local ok,err=pcall(button.frame,pendingCount(),state.claimAnchor,manualClaim)
        if not ok and not overlayError then
            overlayError=true;log('claim overlay unavailable: '..tostring(err)..'; use World Journal claim or F7')
            pcall(button.hide)
        end
        local b=input.CONTROLLER_BUTTON
        local pressed=b.RightStick and input.isControllerButtonPressed(b.RightStick) or false
        if pressed and not lastRStick and pendingCount()>0 then manualClaim(false) end
        lastRStick=pressed
    else pcall(button.hide);lastRStick=false end
    if state.applying then advance(now);return end
    if picker then
        if I.UI.getMode()~=I.UI.MODE.Interface then
            if activeId then state.deferred[activeId]=true end
            close(false);activeId=nil;delay=now+.75;return
        end
        picker.frame();return
    end
    if request then
        if I.UI.getMode()==I.UI.MODE.Interface then
            owned=true
            local item=state.queue[request];local major,minor=classLists()
            if not item or not major then close(true);delay=now+5;return end
            activeId=item.id
            local s=menu.new(major,minor)
            local receipt=state.receipts[item.id]
            if receipt and receipt.chosen then
                local chosen={};for _,k in ipairs(receipt.chosen) do chosen[k]=true end
                for _,k in ipairs(major) do if chosen[k] then s.chosen[k]=true end end
                for _,k in ipairs(minor) do if chosen[k] then s.minorChoice=k end end
            end
            local celebrate=not state.celebrated[item.id]
            picker=menu.attach(s,item.title or item.id,function(chosen)
                local ok,result=pcall(confirm,item,chosen,major,minor)
                if not ok then log('allocation error: '..tostring(result));ui.showMessage('Reward allocation interrupted; pending reward retained.');return false end
                return result
            end,deferCurrent,celebrate,(receipt and receipt.rate) or rateNow(),(receipt and receipt.flat) or policy.MAJOR_XP,pendingCount())
            state.celebrated[item.id]=true
            log('original P23F picker opened '..item.id)
        elseif I.UI.getMode()~=nil or now-requestAt>1 or now<requestAt then close(false);delay=now+5 end
        return
    end
    local j,q=I.XB77WorldJournal,I.XB77QuickConsume
    if (j and j.isBusy()) or (q and q.isBusy()) then return end
    local id=manualId or nextPending(false)
    if now<delay or I.UI.getMode()~=nil or not id or not state.queue[id] or not safe() or not classLists() or not I.SkillProgression then return end
    manualId=nil;request=id;requestAt=now;I.UI.addMode(I.UI.MODE.Interface,{windows={}})
end
local function guarded(fn,...)
    local ok,err=pcall(fn,...)
    if not ok then
        if activeId then state.deferred[activeId]=true end
        if state.applying then state.deferred[state.applying]=true;state.applying=nil end
        pcall(close,true);pcall(button.hide);activeId=nil;delay=core.getRealTime()+15;if not reported then log('picker error: '..tostring(err));reported=true end end
end
return {interfaceName='XB77RewardPicker',interface={isBusy=function() return picker~=nil or request~=nil or state.applying~=nil end,pendingCount=pendingCount,collect=manualClaim},engineHandlers={
    onFrame=function() guarded(frame) end,
    onControllerButtonPress=function(id) if picker then guarded(picker.press,id) end end,
    onKeyPress=function(e) if picker then guarded(picker.key,e) elseif statsVisible() and button.move(e,state.claimAnchor) then return elseif input.KEY.F7 and e.code==input.KEY.F7 then guarded(manualClaim,false) end end,
    onSave=function() return state end,
    onLoad=function(d) pcall(close,false);state=type(d)=='table' and d or fresh();state.queue=state.queue or {};state.receipts=state.receipts or {};state.order=state.order or {};local present={};for _,id in ipairs(state.order) do present[id]=true end;local missing={};for id in pairs(state.queue) do if not present[id] then missing[#missing+1]=id end end;table.sort(missing);for _,id in ipairs(missing) do state.order[#state.order+1]=id end;state.celebrated=state.celebrated or {};state.deferred=type(state.deferred)=='table' and state.deferred or {};state.claimAnchor=type(state.claimAnchor)=='table' and state.claimAnchor.version==2 and state.claimAnchor or {x=.390,y=.469,version=2};manualId=nil;activeId=nil;pcall(button.hide);delay=0;reported=false;overlayError=false;lastRStick=false;log('loaded pending='..pendingCount()) end
},eventHandlers={XB77QR_Offer_R1=offer}}
