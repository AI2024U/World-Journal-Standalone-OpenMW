local root='Data/scripts/xb77/quest_rewards/'
local records,quests={},{}
for i=1,758 do local id=(i<=34 and 'mg_' or 'test_')..i;records[id]={id=id,questName=id};quests[id]={finished=false,stage=0} end
local p={cell=true};local gold,horns,credits,widgets=0,0,0,0
local g,pl
local globals={xb77qr_version=1,xb77qr_gold=200,xb77qr_major_xp=25,xb77qr_minor_xp=20,xb77qr_major_rate=.02,xb77qr_minor_rate=.01}
local now=0
local core={getRealTime=function()return now end,contentFiles={indexOf=function()return 1 end},dialogue={journal={records=records}},stats={Skill={record=function(id)return {name=id}end}},sendGlobalEvent=function(_,d)g.eventHandlers.XB77QR_Ack_R1(d) end}
function p:sendEvent(_,item) pl.eventHandlers.XB77QR_Offer_R1(item) end
local world={players={p},mwscript={getGlobalVariables=function()return globals end},createObject=function(id,n)assert(id=='gold_001');return {moveInto=function()gold=gold+n end} end}
local stance=0
local types={Player={quests=function()return quests end,CONTROL_SWITCH={Controls='playercontrols'},getControlSwitch=function()return true end},Actor={inventory=function()return {} end,isDead=function()return false end,STANCE={Nothing=0},getStance=function()return stance end},NPC={isWerewolf=function()return false end,record=function()return {class='test'} end,classes={record=function()return {majorSkills={'m1','m2','m3','m4','m5'},minorSkills={'n1','n2','n3','n4','n5'}} end}}}
local mode=nil
local I={UI={MODE={Interface='Interface'},getMode=function()return mode end,addMode=function(m) mode=m end,removeMode=function(m)assert(mode==m);mode=nil end},SkillProgression={getSkillProgressRequirement=function()return 100 end,skillUsed=function(id,o)assert(o.skillGain==(id:sub(1,1)=='m' and 27 or 21));credits=credits+1 end}}
local KEY={F9=1,UpArrow=2,DownArrow=3,LeftArrow=4,RightArrow=5,Enter=6,Escape=7};local BUTTON={DPadUp=1,DPadDown=2,A=3,X=4,B=5,DPadLeft=6,DPadRight=7}
local pressed={}
local function content(t)for _,x in ipairs(t)do t[x.name]=x end;return t end
local ui={TYPE={Text='Text',Image='Image',Widget='Widget'},showMessage=function()end,texture=function(t)return t.path end,screenSize=function()return {x=1920,y=1080} end,content=content,layers={indexOf=function()return 1 end,insertAfter=function()end},create=function(l) widgets=widgets+1;return {layout=l,update=function()end,destroy=function()widgets=widgets-1 end} end}
local mods={core=core,world=world,types=types,self={object=p},ui=ui,util={vector2=function(x,y)return {x=x,y=y}end,color={rgb=function(...)return {...}end}},input={KEY=KEY,CONTROLLER_BUTTON=BUTTON,isControllerButtonPressed=function(k)return pressed[k] or false end},interfaces=I,async={callback=function(_,f)return f end},ambient={playSoundFile=function(path)assert(path=='sound/xb77/quest_rewards/quest_reward_horn_p23f.wav');horns=horns+1 end}}
for k,v in pairs(mods)do package.preload['openmw.'..k]=function()return v end end
for _,name in ipairs({'reward_menu','reward_policy'})do package.preload['scripts.xb77.quest_rewards.'..name]=function()return dofile(root..name..'.lua') end end
g=dofile(root..'global.lua');pl=dofile(root..'player.lua')
local function tick(dt)now=now+(dt or 1);g.engineHandlers.onUpdate(dt or 1);pl.engineHandlers.onFrame() end
local function key(k)pl.engineHandlers.onKeyPress({code=KEY[k]}) end
quests.mg_1.finished=true;tick();assert(gold==0 and widgets==0)
quests.mg_2.finished=true;quests.mg_2.stage=30;quests.mg_3.finished=true;quests.mg_3.stage=150;quests.mg_4.finished=true;quests.mg_4.stage=70;mode='Dialogue';tick();assert(gold==600 and widgets==0 and credits==0)
mode=nil;stance=1;tick();assert(widgets==0 and horns==0)
stance=0;tick();tick();assert(widgets==1 and horns==1 and mode=='Interface')
key('Escape');tick();assert(widgets==0);key('F9');tick();tick();assert(widgets==1 and horns==1)
local function claim() key('Enter');key('DownArrow');key('Enter');key('DownArrow');key('Enter');key('RightArrow');key('Enter');key('F9') end
claim();assert(credits==4 and widgets==0);tick();tick();claim();tick();tick();claim();assert(credits==12 and gold==600 and horns==3)
local gs=g.engineHandlers.onSave();local ps=pl.engineHandlers.onSave();g.engineHandlers.onLoad(gs);pl.engineHandlers.onLoad(ps);tick();assert(gold==600 and credits==12 and widgets==0)
quests.mg_2.finished=false;tick();quests.mg_2.finished=true;tick();assert(gold==600 and credits==12 and horns==3)
print('PASS: native registry fixture, baseline, three completions, modal and stance gates, horn once per quest, defer and reopen, 600 gold and 12 exact skill credits, save/load and reopen suppression')
