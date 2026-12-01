-- Stats-only, positionable overlay; stock API has no native Luck widget geometry.
local ui=require('openmw.ui')
local util=require('openmw.util')
local async=require('openmw.async')
local core=require('openmw.core')
local input=require('openmw.input')
local I=require('openmw.interfaces')
local M={}
local root,key,tick,placing,bg=nil,nil,nil,false,nil
local layer='XB77QuestRewardClaimR34'
local function clamp(n,lo,hi)return math.max(lo,math.min(hi,n))end
function M.hide()
    if root then root:destroy();root=nil end
    key=nil;tick=nil;placing=false
end
function M.move(e,a)
    if not root or not placing then return false end
    local k=input.KEY;local x,y=0,0
    if e.code==k.LeftArrow then x=-.006 elseif e.code==k.RightArrow then x=.006
    elseif e.code==k.UpArrow then y=-.006 elseif e.code==k.DownArrow then y=.006 else return false end
    a.x=clamp(a.x+x,0,.85);a.y=clamp(a.y+y,0,.94);key=nil;return true
end
function M.frame(n,a,claim)
    if n<1 then M.hide();return end
    local screen=ui.screenSize();local scale=math.min(screen.x/1920,screen.y/1080)
    -- Match the centered RedSun Stats left pane in the verified user screenshot.
    local w,h=math.max(1,math.floor(189*scale)),math.max(1,math.floor(23*scale))
    local x=clamp(math.floor(a.x*screen.x),0,math.max(0,screen.x-w))
    local y=clamp(math.floor(a.y*screen.y),0,math.max(0,screen.y-h))
    -- Inherit the game's configured normal menu font and size via MWUI.
    -- Only use a compact fallback if the standard template is unavailable.
    local templates=I.MWUI and I.MWUI.templates or {}
    local native=templates.textNormal
    local border=templates.bordersThick
    local k=table.concat({n,x,y,w,h,tostring(placing),tostring(native),tostring(border)},':')
    local t=math.floor(core.getRealTime()*8)
    if key==k and tick==t then return end
    local glow=.78+.22*(.5+.5*math.sin(core.getRealTime()*math.pi))
    local color=util.color.rgb(glow,.80*glow,.49*glow)
    if root and key==k then root.layout.content.label.props.textColor=color;root:update()
    else
        if root then root:destroy();root=nil end
        if not ui.layers.indexOf(layer) then ui.layers.insertAfter(ui.layers.indexOf('Windows') and 'Windows' or 'HUD',layer,{interactive=true}) end
        bg=bg or ui.texture{path='textures/xb77/quest_rewards/reward_button_p23f.png'}
        -- Concept B: reuse the original button texture and the game's thick
        -- rectangular border skin. Eight native-font black glyph copies
        -- form an outline; only the foreground changes brightness.
        local children={
            {name='bg',type=ui.TYPE.Image,props={size=util.vector2(w,h),resource=bg,ignorePointerEvents=true}},
        }
        if border then
            children[#children+1]={name='bronze_bevel',template=border,
                props={position=util.vector2(0,0),size=util.vector2(w,h),ignorePointerEvents=true,propagateEvents=true}}
        end
        local left,top=math.floor(5*scale),math.floor(2*scale)
        local label=placing and 'Arrows / right-click' or ('Collect XP Reward ('..n..')')
        local radius=math.max(1,math.floor(scale+.5))
        local function textLayer(name,dx,dy,c)
            return {name=name,type=ui.TYPE.Text,template=native,props={
                position=util.vector2(left+dx,top+dy),
                size=util.vector2(math.max(1,w-2*left),math.max(1,h-2*top)),
                text=label,textSize=not native and math.max(9,math.floor(12*scale+.5)) or nil,
                textColor=c,textShadow=false,autoSize=false,ignorePointerEvents=true,propagateEvents=true}}
        end
        local black=util.color.rgb(0,0,0)
        for dy=-1,1 do
            for dx=-1,1 do
                if dx~=0 or dy~=0 then
                    children[#children+1]=textLayer('outline_'..(dx+1)..'_'..(dy+1),dx*radius,dy*radius,black)
                end
            end
        end
        children[#children+1]=textLayer('label',0,0,color)
        root=ui.create{name='xb77_collect_xp_reward',layer=layer,type=ui.TYPE.Widget,
            props={position=util.vector2(x,y),size=util.vector2(w,h),ignorePointerEvents=false,propagateEvents=false},
            content=ui.content(children),
            events={mousePress=async:callback(function(e)
                if e and e.button==3 then placing=not placing;key=nil
                elseif not placing and (not e or not e.button or e.button==1) then claim() end
            end)}
        }
    end
    key=k;tick=t
end
return M
