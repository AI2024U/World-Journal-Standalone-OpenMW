-- R2: original P23F presentation, R1 save paths and reward delivery protocol.
local core=require('openmw.core')
local types=require('openmw.types')
local self=require('openmw.self')
local ui=require('openmw.ui')
local input=require('openmw.input')
local I=require('openmw.interfaces')
local menu=require('scripts.xb77.quest_rewards.reward_menu')
local function fresh() return {queue={},receipts={},order={},deferred=false,celebrated={}} end
local state=fresh()
local picker,request,requestAt,owned,delay=nil,nil,nil,false,0
local reported=false
local function log(s) print('[XB77 Quest Rewards R2] '..s) end
local function ack(id) core.sendGlobalEvent('XB77QR_Ack_R1',{id=id}) end
local function offer(item)
    if type(item)~='table' or type(item.id)~='string' or type(item.config)~='table' then return end
    if state.receipts[item.id] and state.receipts[item.id].done then ack(item.id);return end
    if not state.queue[item.id] then
        state.queue[item.id]=item;state.order[#state.order+1]=item.id;state.deferred=false
        log('queued popup '..item.id)
    end
end
local function close(remove)
    if picker then picker.close();picker=nil end
    local wasOwned=owned;owned=false;request=nil;requestAt=nil
    if remove and wasOwned and I.UI.getMode()==I.UI.MODE.Interface then I.UI.removeMode(I.UI.MODE.Interface) end
end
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
    receipt.credited=receipt.credited or {}
    for i,k in ipairs(chosen) do
        if not receipt.credited[k] then
            local xp=i<=3 and item.config.major or item.config.minor
            local rate=i<=3 and item.config.majorRate or item.config.minorRate
            local req=S.getSkillProgressRequirement(k)
            if type(req)~='number' or req<=0 or req~=req or req==math.huge then return false end
            local amount=xp+rate*req
            S.skillUsed(k,{skillGain=amount,source='xb77QuestReward'})
            receipt.credited[k]=true
            log('skill credited '..id..' '..k..' amount='..amount)
        end
    end
    receipt.done=true;state.queue[id]=nil
    for i,k in ipairs(state.order) do if k==id then table.remove(state.order,i);break end end
    ack(id);close(true);delay=core.getRealTime()+.75
    return true
end
local function frame()
    if not I.UI then return end
    local now=core.getRealTime()
    if picker then
        if I.UI.getMode()~=I.UI.MODE.Interface then close(false);delay=now+5;return end
        picker.frame();return
    end
    if request then
        if I.UI.getMode()==I.UI.MODE.Interface then
            owned=true
            local item=state.queue[request];local major,minor=classLists()
            if not item or not major then close(true);delay=now+5;return end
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
            end,function() close(true);delay=core.getRealTime()+15 end,celebrate)
            state.celebrated[item.id]=true
            log('original P23F picker opened '..item.id)
        elseif I.UI.getMode()~=nil or now-requestAt>1 or now<requestAt then close(false);delay=now+5 end
        return
    end
    local j,q=I.XB77WorldJournal,I.XB77QuickConsume
    if (j and j.isBusy()) or (q and q.isBusy()) then return end
    if now<delay or I.UI.getMode()~=nil or not state.order[1] or not state.queue[state.order[1]] or not safe() or not classLists() or not I.SkillProgression then return end
    request=state.order[1];requestAt=now;I.UI.addMode(I.UI.MODE.Interface,{windows={}})
end
local function guarded(fn,...)
    local ok,err=pcall(fn,...)
    if not ok then pcall(close,true);delay=core.getRealTime()+15;if not reported then log('picker error: '..tostring(err));reported=true end end
end
return {interfaceName='XB77RewardPicker',interface={isBusy=function() return picker~=nil or request~=nil end},engineHandlers={
    onFrame=function() guarded(frame) end,
    onControllerButtonPress=function(id) if picker then guarded(picker.press,id) end end,
    onKeyPress=function(e) if picker then guarded(picker.key,e) elseif e.code==input.KEY.F9 then state.deferred=false;delay=0 end end,
    onSave=function() return state end,
    onLoad=function(d) pcall(close,false);state=type(d)=='table' and d or fresh();state.queue=state.queue or {};state.receipts=state.receipts or {};state.order=state.order or {};state.celebrated=state.celebrated or {};state.deferred=false;delay=0;reported=false end
},eventHandlers={XB77QR_Offer_R1=offer}}
