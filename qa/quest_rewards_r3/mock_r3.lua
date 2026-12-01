local root='Data/scripts/xb77/quest_rewards/'
local records,quests={},{}
for i=1,758 do local id=(i<=34 and 'mg_' or 'test_')..i;records[id]={id=id,questName=id};quests[id]={finished=false,stage=0} end
local p={cell=true};local gold,horns,credits,widgets=0,0,0,0
local g,pl
local globals={xb77qr_version=1,xb77qr_gold=200,xb77qr_major_xp=25,xb77qr_minor_xp=20,xb77qr_major_rate=.02,xb77qr_minor_rate=.01}
local now=0;local level=1;local stats={};local awarded={};local shown={}
local journalEnabled=false
local core={getRealTime=function()return now end,contentFiles={indexOf=function(name)if name=='WorldJournal.omwscripts' and not journalEnabled then return nil end;return 1 end},dialogue={journal={records=records}},stats={Skill={record=function(id)return {name=id}end}},sendGlobalEvent=function(_,d)g.eventHandlers.XB77QR_Ack_R1(d) end}
function p:sendEvent(_,item) pl.eventHandlers.XB77QR_Offer_R1(item) end
local world={players={p},mwscript={getGlobalVariables=function()return globals end},createObject=function(id,n)assert(id=='gold_001');return {moveInto=function()gold=gold+n end} end}
local stance=0
local types={Player={quests=function()return quests end,CONTROL_SWITCH={Controls='playercontrols'},getControlSwitch=function()return true end},Actor={stats={level=function()return {current=level} end},inventory=function()return {} end,isDead=function()return false end,STANCE={Nothing=0},getStance=function()return stance end},NPC={stats={skills=setmetatable({},{__index=function(_,id)return function() stats[id]=stats[id] or {base=10,progress=0};return stats[id] end end})},isWerewolf=function()return false end,record=function()return {class='test'} end,classes={record=function()return {majorSkills={'m1','m2','m3','m4','m5'},minorSkills={'n1','n2','n3','n4','n5'}} end}}}
local mode=nil;local statsVisible=false
local I={UI={MODE={Interface='Interface'},getMode=function()return mode end,isWindowVisible=function(n)return n=='Stats' and statsVisible end,addMode=function(m) mode=m end,removeMode=function(m)assert(mode==m);mode=nil end},SkillProgression={getSkillProgressRequirement=function()return 100 end,skillUsed=function(id,o)local s=types.NPC.stats.skills[id]();awarded[id]=(awarded[id] or 0)+o.skillGain;s.progress=s.progress+o.skillGain/100;if s.progress>=1 then s.base=s.base+1;s.progress=0 end;credits=credits+1 end}}
local KEY={F7=1,UpArrow=2,DownArrow=3,LeftArrow=4,RightArrow=5,Enter=6,Escape=7};local BUTTON={DPadUp=1,DPadDown=2,A=3,X=4,B=5,DPadLeft=6,DPadRight=7}
local pressed={}
local function content(t)for _,x in ipairs(t)do t[x.name]=x end;return t end
local ui={TYPE={Text='Text',Image='Image',Widget='Widget'},showMessage=function()end,texture=function(t)return t.path end,screenSize=function()return {x=1920,y=1080} end,content=content,layers={indexOf=function()return 1 end,insertAfter=function()end},create=function(l) widgets=widgets+1;shown[l.name]=l;return {layout=l,update=function()end,destroy=function()widgets=widgets-1;shown[l.name]=nil end} end}
local mods={core=core,world=world,types=types,self={object=p},ui=ui,util={vector2=function(x,y)return {x=x,y=y}end,color={rgb=function(...)return {...}end}},input={KEY=KEY,CONTROLLER_BUTTON=BUTTON,isControllerButtonPressed=function(k)return pressed[k] or false end},interfaces=I,async={callback=function(_,f)return f end},ambient={playSoundFile=function(path)assert(path=='sound/xb77/quest_rewards/quest_reward_horn_p23f.wav');horns=horns+1 end}}
for k,v in pairs(mods)do package.preload['openmw.'..k]=function()return v end end
for _,name in ipairs({'reward_menu','reward_policy','claim_progress','claim_button'})do package.preload['scripts.xb77.quest_rewards.'..name]=function()return dofile(root..name..'.lua') end end
g=dofile(root..'global.lua');pl=dofile(root..'player.lua')
local function tick(dt)now=now+(dt or 1);g.engineHandlers.onUpdate(dt or 1);pl.engineHandlers.onFrame() end
local function key(k)pl.engineHandlers.onKeyPress({code=KEY[k]}) end
quests.mg_1.finished=true;tick();assert(gold==0 and widgets==0)
assert(not g.engineHandlers.onSave().initialized)
journalEnabled=true;tick();assert(g.engineHandlers.onSave().initialized and gold==0)
journalEnabled=false;quests.mg_2.finished=true;tick();assert(gold==0 and pl.interface.pendingCount()==0)
journalEnabled=true
quests.mg_2.finished=true;tick();tick();assert(horns==1 and widgets==1)
key('Escape');tick();assert(widgets==0 and pl.interface.pendingCount()==1)
for i=1,30 do tick()end;assert(widgets==0 and horns==1)
local gs=g.engineHandlers.onSave();local ps=pl.engineHandlers.onSave()
ps.claimAnchor={x=.025,y=.43} -- simulate R3.1 legacy saved location
g.engineHandlers.onLoad(gs);pl.engineHandlers.onLoad(ps);tick();assert(pl.interface.pendingCount()==1 and widgets==0)
quests.mg_3.finished=true;quests.mg_4.finished=true;mode='Dialogue';tick();assert(gold==600 and pl.interface.pendingCount()==3)
mode=nil;tick();tick();assert(widgets==1);mode=nil;tick()
for i=1,4 do tick();if widgets==1 then key('Escape')end end
assert(pl.interface.pendingCount()==3)
-- Missing Stats visibility function must not suppress the claim route.
I.UI.isWindowVisible=nil
mode='Interface';statsVisible=false;tick() -- native Stats reports hidden
local row=shown.xb77_collect_xp_reward;assert(row and row.content.label.props.text=='Collect XP Reward (3)')
assert(row.props.position.x==748 and row.props.position.y==506,'claim row must align under Luck at reference resolution')
assert(row.props.size.x==189 and row.props.size.y==23 and row.content.label.props.textSize==12,'compact Stats button dimensions')
assert(row.events.mousePress,'claim row must be clickable')
-- Verify actual native template inheritance as well as the fallback above.
local defaultText={type=ui.TYPE.Text,props={textSize=12}}
local thickBorder={type=ui.TYPE.Widget,props={}}
I.MWUI={templates={textNormal=defaultText,bordersThick=thickBorder}}
tick()
row=shown.xb77_collect_xp_reward
assert(row and row.content.label.template==defaultText,'use standard Morrowind-style MWUI font')
assert(row.content.label.props.textSize==nil,'do not override native menu font size')
assert(row.events.mousePress,'native font claim row remains clickable')
assert(row.content.bronze_bevel.template==thickBorder,'use actual native thick border')
local outlines=0
for _,child in ipairs(row.content) do
    if child.name:match('^outline_') then
        outlines=outlines+1
        assert(child.template==defaultText and child.props.text==row.content.label.props.text)
        assert(child.props.textColor[1]==0 and child.props.textColor[2]==0 and child.props.textColor[3]==0)
        assert(child.props.ignorePointerEvents and child.props.textSize==nil)
    end
end
assert(outlines==8,'full black glyph outline')
level=5;row.events.mousePress({button=1});statsVisible=false;tick();tick();assert(shown.xb77_reward_picker_p21)
local function claim()key('Enter');key('DownArrow');key('Enter');key('DownArrow');key('Enter');key('RightArrow');key('UpArrow');key('UpArrow');key('Enter');key('F7')end
claim();for i=1,40 do tick()end
assert(pl.interface.pendingCount()==2 and gold==600)
for _,id in ipairs({'m1','m2','m3','n1'})do assert(type(awarded[id])=='number' and math.abs(awarded[id]-113)<.0001,'first claim: '..id);assert(stats[id].base==11)end
-- Native Journal handoff must retain a request until Journal closes.
mode='Journal';I.XB77WorldJournal={isBusy=function()return mode=='Journal'end}
assert(pl.interface.collect(true));tick();assert(not shown.xb77_reward_picker_p21)
mode=nil;tick();tick();claim();for i=1,40 do tick()end;assert(pl.interface.pendingCount()==1)
key('F7');tick();tick();claim();for i=1,40 do tick()end;assert(pl.interface.pendingCount()==0 and gold==600)
for _,id in ipairs({'m1','m2','m3','n1'})do assert(type(awarded[id])=='number' and math.abs(awarded[id]-339)<.0001,'third claim: '..id)end
assert(horns==3)
gs=g.engineHandlers.onSave();ps=pl.engineHandlers.onSave();g.engineHandlers.onLoad(gs);pl.engineHandlers.onLoad(ps);tick();assert(pl.interface.pendingCount()==0 and gold==600)
quests.mg_2.finished=false;tick();quests.mg_2.finished=true;tick();assert(pl.interface.pendingCount()==0)
local P=require('scripts.xb77.quest_rewards.reward_policy')
assert(math.abs(P.rate(1)-.05)<1e-9 and math.abs(P.rate(2)-.07)<1e-9 and math.abs(P.rate(50)-1.03)<1e-9)
print('PASS R3.4: Concept B thick native border and outlined glyphs, native menu typography inheritance, compact Luck-row position and migration, missing Stats API, hidden Stats, Journal handoff, persistent queue, scaling, threshold carryover, three quests, no duplicates')
