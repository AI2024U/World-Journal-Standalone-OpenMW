-- P21: independent, read-only class-skill picker. No XP until explicit confirmation.
local ui=require('openmw.ui')
local util=require('openmw.util')
local async=require('openmw.async')
local input=require('openmw.input')
local I=require('openmw.interfaces')
local core=require('openmw.core')
local policy=require('scripts.xb77.quest_rewards.reward_policy')
local b=input.CONTROLLER_BUTTON
local M={}
local LAYER='XB77QuestRewardPickerP21'
local gold=util.color.rgb(.95,.77,.40)
local cream=util.color.rgb(.95,.88,.72)
local muted=util.color.rgb(.64,.59,.48)
local tex={}
local function texture(id)
    if not tex[id] then tex[id]=ui.texture{path='textures/xb77/quest_rewards/'..id..'.png'} end
    return tex[id]
end
function M.new(major,minor)
    return {major=major,minor=minor,chosen={},minorChoice=nil,column=1,row=1}
end
function M.count(s) local n=0;for _ in pairs(s.chosen) do n=n+1 end;return n end
function M.toggle(s,col,row)
    if col==1 and s.major[row] then
        local id=s.major[row]
        if s.chosen[id] then s.chosen[id]=nil elseif M.count(s)<3 then s.chosen[id]=true end
    elseif col==2 and s.minor[row] then s.minorChoice=s.minor[row] end
end
function M.selection(s)
    if M.count(s)~=3 or not s.minorChoice or s.chosen[s.minorChoice] then return nil end
    local out={};for _,id in ipairs(s.major) do if s.chosen[id] then out[#out+1]=id end end
    out[4]=s.minorChoice;return out
end
function M.move(s,dx,dy)
    if dx~=0 then s.column=math.max(1,math.min(2,s.column+dx)) end
    local list=s.column==1 and s.major or s.minor
    s.row=math.max(1,math.min(#list,s.row+dy))
end
local function skillName(id)
    local ok,name=pcall(function() return core.stats.Skill.record(id).name end)
    return ok and name or id
end
function M.attach(s,title,confirm,defer,celebrate,rate,flat,pending)
    rate=rate or policy.MAJOR_FRACTION;flat=flat or policy.MAJOR_XP;pending=pending or 1
    local root,screenX,screenY,armed
    local closed=false
    -- A can be consumed by the native GUI; use its physical state as a fallback.
    -- A held from dialogue cannot select until released. Event and poll share a latch.
    local aLatched=input.isControllerButtonPressed(b.A) and true or false
    local aReady=not aLatched
    local lastA=-math.huge
    local fxStart=nil
    local fxIndex=nil
    local fxReady=false
    if celebrate then
        local ok,err=pcall(function()
            for i=0,12 do texture(('quest_spark_p23e_%02d'):format(i)) end
        end)
        fxReady=ok
        if ok then fxStart=core.getRealTime() else print('[XB77 WJ P23F] preload failed: '..tostring(err)) end
    end
    -- P23D: 174 * 1.6, positioned on the full-screen root to avoid panel clipping.
    local fxSize=174*1.6
    local function fxFrame()
        if not fxStart then return nil end
        return math.min(12,math.max(0,math.floor((core.getRealTime()-fxStart)*12)))
    end
    local function fxAsset(i) return ('quest_spark_p23e_%02d'):format(i) end
    local function destroy() if root then root:destroy();root=nil end end
    local function close() closed=true;destroy() end
    local function accept()
        local selection=M.selection(s)
        if selection and confirm(selection) then close() end
    end
    local function later() defer();close() end
    local render
    local function selectA(source)
        if closed or not aReady or aLatched then return end
        aLatched=true;lastA=core.getRealTime()
        M.toggle(s,s.column,s.row)
        print(('[XB77 WJ P23F] A select source=%s column=%d row=%d major=%d minor=%s'):format(source,s.column,s.row,M.count(s),tostring(s.minorChoice)))
        render()
    end
    render=function()
        if closed then return end
        local screen=ui.screenSize();screenX,screenY=screen.x,screen.y
        local scale=math.min(screen.x/1920,screen.y/1080)
        local function v(x,y)return util.vector2(math.floor(x*scale),math.floor(y*scale)) end
        local items={}
        local function img(id,x,y,w,h,asset)items[#items+1]={name=id,type=ui.TYPE.Image,props={position=v(x,y),size=v(w,h),resource=texture(asset),ignorePointerEvents=true}}end
        local function txt(id,x,y,w,h,value,size,color)items[#items+1]={name=id,type=ui.TYPE.Text,props={position=v(x,y),size=v(w,h),text=value,textSize=math.max(11,math.floor(size*scale)),textColor=color,autoSize=false,multiline=true,wordWrap=true,ignorePointerEvents=true}}end
        local function hit(id,x,y,w,h,fn)items[#items+1]={name=id,type=ui.TYPE.Widget,props={position=v(x,y),size=v(w,h),ignorePointerEvents=false,propagateEvents=false},events={mousePress=async:callback(function(m)if not closed and not input.isControllerButtonPressed(b.A) and core.getRealTime()-lastA>.12 and (not m or not m.button or m.button==1) then fn() end end)}}end
        img('reward_frame',0,0,1160,760,'reward_panel_p23f')
        img('reward_header',18,18,1124,80,'reward_button_p23f')
        txt('title',44,31,900,50,'Quest Completed — Choose Reward Skills',34,gold)
        txt('quest',44,113,900,78,title..'  |  +200 bonus gold  |  '..pending..' pending',25,cream)
        txt('major_heading',44,205,510,48,'Major skills: '..M.count(s)..(' / 3  (+%g%% +%g XP each)'):format(rate*100,flat),24,gold)
        txt('minor_heading',598,205,510,48,'Minor skill: '..(s.minorChoice and '1' or '0')..(' / 1  (+%g%% +%g XP)'):format(rate*100,flat),24,gold)
        for col,list in ipairs({s.major,s.minor}) do
            for row,id in ipairs(list) do
                local x=col==1 and 44 or 598;local y=260+(row-1)*66
                local checked=(col==1 and s.chosen[id]) or (col==2 and s.minorChoice==id)
                local focus=s.column==col and s.row==row
                img('skill_bg_'..col..'_'..row,x,y,510,58,focus and 'reward_focus_p23f' or 'reward_button_p23f')
                txt('skill_'..col..'_'..row,x+15,y+10,480,48,(checked and '[X]  ' or '[ ]  ')..skillName(id),27,checked and gold or cream)
                hit('pick_'..col..'_'..row,x,y,510,58,function()s.column=col;s.row=row;M.toggle(s,col,row);render()end)
            end
        end
        txt('build_id',920,584,190,32,'XB77 P23F',18,muted)
        local valid=M.selection(s)~=nil
        img('confirm_bg',44,621,510,60,valid and 'reward_focus_p23f' or 'reward_button_p23f')
        txt('confirm',60,635,480,38,valid and 'X / Confirm reward' or 'Select exactly 3 major and 1 minor',25,valid and gold or muted)
        hit('confirm_hit',44,621,510,60,accept)
        img('later_bg',598,621,510,60,'reward_button_p23f')
        txt('later',615,635,480,38,'B / Later (XP retained)',25,gold)
        hit('later_hit',598,621,510,60,later)
        txt('help',44,700,1072,40,'D-pad / arrows: navigate    A / Enter: select    X / F9: confirm    B / Esc: later',22,cream)
        local index=fxFrame()
        local origin=util.vector2(math.floor((screen.x-1160*scale)/2),math.floor((screen.y-760*scale)/2))
        local children={{name='reward_canvas',type=ui.TYPE.Widget,props={position=origin,size=v(1160,760),ignorePointerEvents=false,propagateEvents=false},content=ui.content(items)}}
        if index then
            local ok,asset=pcall(texture,fxAsset(index))
            if ok then
                local side=math.floor(fxSize*scale+.5)
                local x=math.max(0,math.min(screen.x-side,math.floor(origin.x+1120*scale-side/2)))
                local y=math.max(0,math.min(screen.y-side,math.floor(origin.y+54*scale-side/2)))
                children[#children+1]={name='celebration_fx',type=ui.TYPE.Image,props={position=util.vector2(x,y),size=util.vector2(side,side),resource=asset,ignorePointerEvents=true,propagateEvents=true}}
                fxIndex=index
            else fxStart=nil;print('[XB77 WJ P23F] celebration texture unavailable: '..tostring(asset)) end
        end
        if not ui.layers.indexOf(LAYER) then ui.layers.insertAfter(ui.layers.indexOf('Windows') and 'Windows' or 'HUD',LAYER,{interactive=true}) end
        destroy()
        root=ui.create{name='xb77_reward_picker_p21',layer=LAYER,type=ui.TYPE.Widget,props={position=util.vector2(0,0),size=screen,ignorePointerEvents=false,propagateEvents=false},content=ui.content(children)}
    end
    render()
    if fxReady and fxStart then
        -- Start the clock after initial widget creation; loading cannot skip the flash.
        fxStart=core.getRealTime()
        print('[XB77 WJ P23F] celebration visual mounted, 278 logical px at 1080p')
    end
    if celebrate then
        local ok,err=pcall(function()
            require('openmw.ambient').playSoundFile('sound/xb77/quest_rewards/quest_reward_horn_p23f.wav',{volume=.90,scale=false})
        end)
        print('[XB77 WJ P23F] celebration horn '..(ok and 'played' or ('unavailable: '..tostring(err))))
    end
    return {close=close,frame=function()
        if closed then return end
        local size=ui.screenSize();if size.x~=screenX or size.y~=screenY then render() end
        local index=fxFrame()
        if index and index~=fxIndex then
            local ok,err=pcall(function()
                local item=root.layout.content['celebration_fx']
                item.props.resource=texture(fxAsset(index));root:update();fxIndex=index
            end)
            if not ok then
                print('[XB77 WJ P23F] celebration visual unavailable: '..tostring(err))
                fxStart=nil;render()
            elseif index==12 then fxStart=nil;print('[XB77 WJ P23F] celebration visual finished') end
        end
        if input.isControllerButtonPressed(b.A) then selectA('poll')
        else aReady=true;aLatched=false end
        if not armed then armed=not(input.isControllerButtonPressed(b.X) or input.isControllerButtonPressed(b.B)) end
    end,press=function(id)
        if closed then return end
        if id==b.A then selectA('event');return elseif id==b.X then if armed then accept() end;return elseif id==b.B then if armed then later() end;return
        elseif id==b.DPadUp then M.move(s,0,-1) elseif id==b.DPadDown then M.move(s,0,1) elseif id==b.DPadLeft then M.move(s,-1,0) elseif id==b.DPadRight then M.move(s,1,0) else return end
        render()
    end,key=function(e)
        if closed then return end
        local k=input.KEY
        if e.code==k.Escape then later();return elseif e.code==k.F9 then accept();return
        elseif (k.Return and e.code==k.Return) or (k.Enter and e.code==k.Enter) then M.toggle(s,s.column,s.row)
        elseif e.code==k.UpArrow then M.move(s,0,-1) elseif e.code==k.DownArrow then M.move(s,0,1) elseif e.code==k.LeftArrow then M.move(s,-1,0) elseif e.code==k.RightArrow then M.move(s,1,0) else return end
        render()
    end}
end
return M
