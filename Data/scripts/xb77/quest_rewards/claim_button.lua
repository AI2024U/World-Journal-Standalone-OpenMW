-- Stats-only, positionable overlay; stock API has no native Luck widget geometry.
local ui=require('openmw.ui')
local util=require('openmw.util')
local async=require('openmw.async')
local core=require('openmw.core')
local input=require('openmw.input')
local M={}
local root,key,tick,placing,bg=nil,nil,nil,false,nil
local layer='XB77QuestRewardClaimR31'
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
    local w,h=math.max(175,math.floor(270*scale)),math.max(32,math.floor(42*scale))
    local x=clamp(math.floor(a.x*screen.x),0,math.max(0,screen.x-w))
    local y=clamp(math.floor(a.y*screen.y),0,math.max(0,screen.y-h))
    local k=table.concat({n,x,y,w,h,tostring(placing)},':')
    local t=math.floor(core.getRealTime()*8)
    if key==k and tick==t then return end
    local glow=.68+.32*(.5+.5*math.sin(core.getRealTime()*math.pi))
    local color=util.color.rgb(glow,.79*glow,.38*glow)
    if root and key==k then root.layout.content.label.props.textColor=color;root:update()
    else
        if root then root:destroy();root=nil end
        if not ui.layers.indexOf(layer) then ui.layers.insertAfter(ui.layers.indexOf('Windows') and 'Windows' or 'HUD',layer,{interactive=true}) end
        bg=bg or ui.texture{path='textures/xb77/quest_rewards/reward_button_p23f.png'}
        root=ui.create{name='xb77_collect_xp_reward',layer=layer,type=ui.TYPE.Widget,
            props={position=util.vector2(x,y),size=util.vector2(w,h),ignorePointerEvents=false,propagateEvents=false},
            content=ui.content{
                {name='bg',type=ui.TYPE.Image,props={size=util.vector2(w,h),resource=bg,ignorePointerEvents=true}},
                {name='label',type=ui.TYPE.Text,props={position=util.vector2(7,4),size=util.vector2(w-14,h-8),text=placing and 'Arrows to move; right-click to lock' or ('Collect XP Reward ('..n..')'),textSize=math.max(12,math.floor((placing and 15 or 21)*scale)),textColor=color,autoSize=false,ignorePointerEvents=true}}
            },
            events={mousePress=async:callback(function(e)
                if e and e.button==3 then placing=not placing;key=nil
                elseif not placing and (not e or not e.button or e.button==1) then claim() end
            end)}
        }
    end
    key=k;tick=t
end
return M
