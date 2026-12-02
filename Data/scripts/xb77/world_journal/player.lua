-- P4C: immediate activation; opt-in window prototype for the gameplay-tested P2R engine.
local core=require('openmw.core')
local input=require('openmw.input')
local I=require('openmw.interfaces')
local self=require('openmw.self')
local types=require('openmw.types')
local ui=require('openmw.ui')
local util=require('openmw.util')
local async=require('openmw.async')
local ambient=require('openmw.ambient')
local gate=require('scripts.xb77.world_journal.chord')
local quest=require('scripts.xb77.world_journal.quest_topics')
local exploration=require('scripts.xb77.world_journal.exploration_p32')
local cityInfo=require('scripts.xb77.world_journal.city_information')
local cityFocus=require('scripts.xb77.world_journal.city_focus_p37')
local ruins=require('scripts.xb77.world_journal.ancient_ruins')
ruins.inspect=false
cityInfo.directory=require('scripts.xb77.world_journal.directory_p33')
cityInfo.directoryPage=1
local cityIndex,cityScroll=1,1
cityInfo.explorer={data=require('scripts.xb77.world_journal.guild_door_data'),hover=require('scripts.xb77.world_journal.door_hover'),inspect=false}
do
    local validator=require('scripts.xb77.world_journal.atlas_guard_p34')
    local ok,atlas=pcall(require,'scripts.xb77.world_journal.local_atlas_p34')
    local vfsOK,vfs=pcall(require,'openmw.vfs')
    cityInfo.explorer.atlas=validator.validate(ok and atlas or nil,vfsOK and vfs.fileExists or nil)
    cityInfo.explorer.focused={}
    local count=0
    for _,name in ipairs(cityInfo.order) do
        local built,f=pcall(cityFocus.build,name,cityInfo.explorer.atlas[name],cityInfo.explorer.data.guilds[name],vfsOK and vfs or nil)
        if built and f then cityInfo.explorer.focused[name]=f;count=count+1 end
    end
    print('[XB77 World Journal R3.5] Focused settlement maps: '..count..'/28')
    if next(cityInfo.explorer.atlas)==nil then print('[XB77 World Journal P34] Native atlas not present; using existing maps') end
end
ruins.worldOverview=false
local mapAccess=false
local heldButtons={}
local keyboardY=false
local keyboardX=false
local buttonNames={'B','A','DPadUp','DPadDown','DPadLeft','DPadRight','LeftShoulder','RightShoulder'}
local map,nav
local footprints,cantonLayers
local mapFailed=false
local function diagnostic(message,visible)
    print('[World Journal Standalone] '..message)
    if visible then pcall(ui.showMessage,'World Journal: '..message) end
end
local v=util.vector2
local b=input.CONTROLLER_BUTTON
local state=gate.new()
local layer='XB77WorldJournalP4C'
local function ensureLayer()
    if not ui.layers.indexOf(layer) then
        local anchor=ui.layers.indexOf('Windows') and 'Windows' or 'HUD'
        ui.layers.insertAfter(anchor,layer,{interactive=true})
    end
end
local root,owned,opened=nil,false,false
local ownedMode=nil
local nativeJournalRegistered=false
local journalRegistrationAttempted=false
local inJournalCallback=false
local pendingJournalClose=false
local journalRequestPending=false
local journalRequestedAt=nil
local mapRequested,mapKeyHeld=false,false
local entries,selected,scroll,page={},1,1,1
local lists={Active={},Completed={}}
local questTab="Active"
local primary,detail,questCount,allQuests=nil,nil,0,{}
local questDirty=false
local snapshotValid=false
local pageCache=setmetatable({}, {__mode="k"})
local released,holdStart,holdKey,holdDone=false,nil,nil,false
local screenX,screenY=0,0
local render,close,move,changePage,zoomIn,zoomOut,cycleMarker
local active='Journal'
local seen={towns={},cantons={}}
local pendingSave=nil
local mapVisible=false
local announced=false
local function ensureMap()
    if nav then return true end
    if mapFailed then return false end
    local ok,m,n=pcall(function()
        return require('scripts.xb77.world_journal.map_data'),require('scripts.xb77.world_journal.navigation')
    end)
    if not ok then mapFailed=true; diagnostic('map unavailable: '..tostring(m),true); return false end
    map,nav=m,n
    local good,fp=pcall(require,'scripts.xb77.world_journal.city_footprints')
    footprints=good and fp or nil
    local layerOk,cl=pcall(require,'scripts.xb77.world_journal.canton_layers')
    if not layerOk then mapFailed=true; map,nav=nil,nil; diagnostic('canton layers unavailable: '..tostring(cl),true); return false end
    cantonLayers=cl
    local restored,value=pcall(nav.restore,pendingSave)
    if not restored then mapFailed=true; map,nav=nil,nil; diagnostic('map save error: '..tostring(value),true); return false end
    seen=value; pendingSave=nil
    return true
end
local city,focus,location=false,nil,nil
local drawnLocation=nil
local markerCache=nil
local labelCache=nil
local lastTrack=-math.huge
local pendingRender=false
local function track(now)
    if not ensureMap() then return false end
    local ok,loc=pcall(function() return nav.location(self.object.cell,self.object.position) end)
    if not ok then error(loc) end
    local discovered=loc and loc.settlement and not seen.towns[loc.settlement]
    nav.record(seen,loc)
    if ruins.record(self.object.cell,self.object.position) and opened and active=='Ruins' then pendingRender=true end
    if discovered then
        markerCache=nil; labelCache=nil
        if opened and active=='City' then pendingRender=true end
        if cityInfo.isCity(loc.settlement) then
            pcall(ui.showMessage,'Discovered: '..loc.settlement)
        end
    end
    -- Preserve discovery even while closed. Rebuild the visible map only if its
    -- actual rendered blip pixel or semantic location changes.
    local old=drawnLocation
    local changed=discovered or (not old)~=(not loc)
    if loc and old then
        changed=changed or loc.name~=old.name or loc.canton~=old.canton or loc.interior~=old.interior or loc.city~=old.city or loc.settlement~=old.settlement
        if mapVisible and not changed then
            local scale=math.min((screenX-16)/1920,(screenY-16)/1080)
            local bounds=city and map.city or map.world
            local half=city and 19 or 17
            local function pixel(l)
                if not l.x or (city and not l.city) then return nil end
                local u,w=nav.project(bounds,l.x,l.y)
                if not u then return nil end
                return math.floor((1060+u*692-half)*scale),math.floor((278+w*692-half)*scale)
            end
            local ax,ay=pixel(old); local bx,by=pixel(loc)
            changed=ax~=bx or ay~=by
        end
    end
    location=loc
    return changed
end
local function markerNames()
    if not markerCache then markerCache=nav.markerNames(seen) end
    return markerCache
end
local colors={blue=util.color.rgb(.28,.72,1),gold=util.color.rgb(.91,.74,.39),cream=util.color.rgb(.96,.87,.67),ink=util.color.rgb(.128,.08,.04),muted=util.color.rgb(.78,.73,.64)}
local textures={}
-- R3.6 enhanced city-only artwork and optional genuine city portraits.
local cityArtVfsOK,cityArtVfs=pcall(require,'openmw.vfs')
local cityArtCache={}
local function cityArt(name,fallback)
    if cityArtCache[name]==nil then
        local ok,exists=false,false
        if cityArtVfsOK then ok,exists=pcall(cityArtVfs.fileExists,'textures/xb77/world_journal/'..name..'.png') end
        cityArtCache[name]=ok and exists==true
    end
    return cityArtCache[name] and name or fallback
end
local function tex(name)
    if not textures[name] then textures[name]=ui.texture{path='textures/xb77/world_journal/'..name..'.png'} end
    return textures[name]
end
local warmNames={'frame','panel','selected','parchment','completed_haze','completed_haze','xbox_a'}
local warmIndex=1
local warmAfter=nil
local function warmJournal()
    if opened or warmIndex>#warmNames then return end
    local now=core.getRealTime()
    if not warmAfter then warmAfter=now+2; return end
    if now<warmAfter then return end
    warmAfter=now+.25
    pcall(tex,warmNames[warmIndex]); warmIndex=warmIndex+1
end
local function clearHover()
    if cityInfo.explorer.box then pcall(function()cityInfo.explorer.box:destroy()end);cityInfo.explorer.box=nil end
    cityInfo.explorer.door=nil;cityInfo.explorer.lastX=nil;cityInfo.explorer.lastY=nil;cityInfo.explorer.nextQuery=nil
end
local function destroy()
    clearHover();cityInfo.explorer.map=nil
    if root then local old=root; root=nil; pcall(function() old:destroy() end) end
end
-- Stock API only. Readied weapon/spell blocks opening; this is not the custom engine's combat query.
local function canOpen(expectedMode)
    local ok,clear,reason=pcall(function()
        if I.UI.getMode()~=expectedMode then return false,'menu active' end
        if not types.Player.getControlSwitch(self.object,types.Player.CONTROL_SWITCH.Controls) then return false,'player controls disabled' end
        if types.Actor.isDead(self.object) then return false,'player dead' end
        if types.Actor.getStance(self.object)~=types.Actor.STANCE.Nothing then return false,'sheathe weapon or spell first' end
        return true
    end)
    if not ok then return false,'stock API gate unavailable: '..tostring(clear) end
    return clear==true,reason
end
local blockedReported=false
local function loadEntries()
    local result,count,groups=quest.collect(core,types.Player,self.object)
    questCount,allQuests=count,groups
    lists={Active={},Completed={}}
    for _,e in ipairs(result) do local list=lists[e.finished and "Completed" or "Active"]; list[#list+1]=e end
    snapshotValid=true
    if primary and (not groups[primary] or groups[primary].finished) then primary=nil end
    questDirty=false
    return lists[questTab]
end
-- Never discard journal text. Split at UTF-8 character boundaries and prefer whitespace.
local function pages(text,completed)
    local maxChars,maxLines=270,9
    if completed then maxChars,maxLines=190,7 end
    local out={}; local start=1; local length=#text
    while start<=length do
        local limit=start; local chars=0; local lines=0
        while limit<=length and chars<maxChars and lines<maxLines do
            local c=text:byte(limit)
            if c==10 then lines=lines+1 end
            limit=limit+((c<128 or c>=248) and 1 or c>=240 and 4 or c>=224 and 3 or c>=192 and 2 or 1)
            chars=chars+1
        end
        if limit>length then out[#out+1]=text:sub(start); break end
        local prefix=text:sub(start,limit-1)
        local cut=prefix:match('^.*()%s')
        if not cut or cut<math.min(60,#prefix/2) then cut=#prefix end
        out[#out+1]=text:sub(start,start+cut-1); start=start+cut
    end
    if #out==0 then out[1]='' end
    return out
end
-- Each collected entry is an immutable snapshot. Paginate only on demand.
local function entryPages(e)
    local cached=pageCache[e]
    if not cached then cached=pages(e.text,e.finished==true); pageCache[e]=cached end
    return cached
end
local function refreshEntries()
    local selectedId=entries[selected] and entries[selected].id
    local detailId=detail and detail.id
    local ok,data=pcall(loadEntries)
    if not ok then
        -- Do not retain a stale objective on API failure; keep the prior readable history.
        allQuests={}; questDirty=false; snapshotValid=false
        diagnostic('quest refresh error: '..tostring(data),false)
        return
    end
    entries=data; selected=1
    for i,e in ipairs(entries) do if e.id==selectedId then selected=i;break end end
    scroll=math.max(1,math.min(scroll,selected))
    if selected>scroll+9 then scroll=selected-9 end
    detail=detailId and allQuests[detailId] or nil
    if detail and detail.finished~=(questTab=="Completed") then detail=nil end
    page=detail and math.max(1,math.min(page,#entryPages(detail))) or 1
end
local function safeRender()
    local ok,err=pcall(render)
    if not ok and mapVisible then
        mapVisible=false; city=false; focus=nil; active='Journal'
        diagnostic('map render error; restoring Journal: '..tostring(err),true)
        ok,err=pcall(render)
    end
    if not ok then diagnostic('window error: '..tostring(err),true); close() end
end
-- Instant tab changes retain the original parchment/fire sound only.
local function applyTab(target)
    questTab=target; entries=lists[target]; selected=1; scroll=1; page=1
    detail=entries[1]; holdStart=nil; holdKey=nil; holdDone=true
    safeRender()
end
local function switchTab(target)
    if not opened or active~='Journal' or target==questTab then return end
    if target~='Active' and target~='Completed' then return end
    applyTab(target)
    pcall(ambient.playSoundFile,'sound/xb77/world_journal/burning_page.wav',{volume=.32,scale=false})
end
local function activateTopic()
    if active~="Journal" then return end
    if entries[selected] then detail=entries[selected]; page=1; safeRender() end
end
local function trackTopic()
    if active~="Journal" then return end
    if questDirty then refreshEntries() end
    local e=entries[selected]
    if not e or e.finished or not allQuests[e.id] then ui.showMessage('Select an active quest to track'); return end
    primary=e.id; detail=e; page=1
    ui.showMessage('This quest is now being tracked'); safeRender()
end
local function selectPane(pane)
    if (pane=='City' or pane=='Ruins') and ((active~='Map' and active~='City' and active~='Ruins') or not mapAccess or not nav) then return end
    cityInfo.explorer.inspect=false; ruins.inspect=false; active=pane
    if pane=='Journal' then mapAccess=false; mapVisible=false; city=false end
    if pane=='City' or pane=='Ruins' then city=false; mapVisible=ensureMap() end
    if questDirty then refreshEntries() end
    if pane=='Map' then mapVisible=ensureMap() end
    safeRender()
end
local function clearWindow()
    cityInfo.explorer.inspect=false;ruins.inspect=false;clearHover()
    opened=false; keyboardY=false;keyboardX=false;mapAccess=false; mapVisible=false; destroy(); state=gate.new(); released=false; holdStart=nil; holdKey=nil; holdDone=false; city=false; focus=nil; pendingRender=false
    owned=false; ownedMode=nil
end
close=function()
    local modeToRemove=owned and ownedMode or nil
    clearWindow()
    if modeToRemove then
        if inJournalCallback then pendingJournalClose=true; return end
        for _,mode in ipairs(I.UI.modes) do
            if mode==modeToRemove then I.UI.removeMode(mode); break end
        end
    end
end
move=function(delta)
    if not opened or active~="Journal" or #entries==0 then return end
    local nextSelected=math.max(1,math.min(#entries,selected+delta))
    if nextSelected==selected then return end
    selected=nextSelected
    if selected<scroll then scroll=selected end
    if selected>scroll+9 then scroll=selected-9 end
    safeRender()
end
changePage=function(delta)
    if not opened or active~="Journal" or not detail then return end
    local nextPage=math.max(1,math.min(#entryPages(detail),page+delta))
    if nextPage~=page then page=nextPage; safeRender() end
end
zoomIn=function()
    if not opened or active~='Map' or not mapVisible or not nav or city then return end
    if nav.canZoom(seen,focus) then city=true;safeRender();return end
    if mapAccess and cityInfo.visible(seen,focus) then
        for i,name in ipairs(cityInfo.order) do if name==focus then
            cityIndex=i;cityScroll=math.max(1,i-9);cityInfo.directoryPage=1
            selectPane('City');return
        end end
    end
end
zoomOut=function()
    if opened and city then city=false; focus='Vivec'; safeRender() end
end
cycleMarker=function(delta)
    if city or not mapVisible or not nav then return end
    local names=markerNames(); if #names==0 then return end
    local index=0; for i,name in ipairs(names) do if name==focus then index=i end end
    if index==0 then index=delta>0 and 0 or 1 end
    focus=names[(index+delta-1)%#names+1]; safeRender()
end
local function chooseCity(delta)
    if active~='City' then return end
    cityInfo.explorer.inspect=false;cityInfo.directoryPage=1;cityIndex=math.max(1,math.min(#cityInfo.order,cityIndex+delta))
    if cityIndex<cityScroll then cityScroll=cityIndex end
    if cityIndex>cityScroll+9 then cityScroll=cityIndex-9 end
    safeRender()
end
local function cityToMap()
    if active~='City' then return end
    local name=cityInfo.order[cityIndex]
    if cityInfo.visible(seen,name) then focus=name end
    cityInfo.explorer.inspect=false;active='Map';safeRender()
end
-- P31 R1: keep each render closure below LuaJIT LJ_MAX_UPVAL=60.
local function finishCanvas(screen,x0,y0,pos,content)
        destroy()
        root=ui.create{name='xb77_world_journal_p4c_root',layer=layer,type=ui.TYPE.Widget,
            props={position=v(0,0),size=screen,ignorePointerEvents=false,propagateEvents=false},
            content=ui.content({{name='xb77_world_journal_canvas',type=ui.TYPE.Widget,
                props={position=v(x0,y0),size=pos(1920,1080),ignorePointerEvents=false,propagateEvents=false},content=ui.content(content)}})}
        if mapVisible then drawnLocation=location end
end
local function drawQuestClueInset(image,text,q,area,search,description,bounds,mx,my,ms)
    local view=require('scripts.xb77.world_journal.quest_view_p36')
    local mode=view.classify(q,area,search,bounds)
    if mode=='none' or mode=='world' then return end
    if mode=='solstheim' then
        local x,y,w=mx+ms-370,my+ms-380,360
        image('dlc_clue_panel',x,y,w,370,'panel')
        text('dlc_clue_title',x+10,y+8,w-20,34,'Solstheim | clue overview',21,colors.gold,false)
        local px,py,ps=x+22,y+50,292
        local b=view.solstheimBounds
        local function project(a,c) return px+(a-b.left)/b.span*ps,py+(b.top-c)/b.span*ps end
        local rect=exploration.mistRect(area,b,px,py,ps)
        if rect then image('dlc_mist',rect.x,rect.y,rect.w,rect.h,'quest_mist_p35',rect) end
        -- Only the recorded quest's location is revealed; other undiscovered landmarks stay hidden.
        local cx,cy=project(area.x,area.y)
        image('dlc_exclamation',cx-12,cy-15,24,30,'quest_exclamation_p35')
        text('dlc_location',x+10,y+313,w-20,24,search.name,18,colors.cream,true)
        text('dlc_note',x+10,y+340,w-20,24,'Coordinate overview, not terrain',15,colors.gold,false)
        return
    end
    local x,y,w,h=mx+22,my+ms-174,ms-44,158
    image('recorded_clue_panel',x,y,w,h,'panel')
    image('recorded_clue_exclamation',x+14,y+12,26,34,'quest_exclamation_p35')
    local heading=mode=='interior' and 'Recorded location | local map not available'
        or mode=='ambiguous' and 'Recorded clues | multiple possible areas'
        or mode=='offmap' and 'Recorded search area | outside Vvardenfell map'
        or 'Recorded clue | location not established'
    text('recorded_clue_title',x+48,y+14,w-60,32,heading,21,colors.gold,true)
    local clue=description or 'Read the recorded quest entry.'
    if mode=='offmap' and search and search.name then clue=search.name end
    text('recorded_clue_text',x+16,y+52,w-32,92,clue,21,colors.cream,true)
end
local function drawWorldMap(image,text,hit,mapHit,vivecGuildBadges)
    if mapVisible and nav then
    if city then
        image('city_nameplate',962,195,460,78,'city_nameplate')
        text('map_title',980,199,424,39,'Vivec City',36,colors.blue,false)
    else
        text('map_title',972,205,420,48,'Vvardenfell',36,colors.gold,false)
    end
    local mx,my,ms=1060,278,692
    local bounds=city and map.city or map.world
    image('terrain',mx,my,ms,ms,city and 'vivec_map' or 'world_map')
    local function coords(x,y)
        local u,w=nav.project(bounds,x,y)
        if u then return mx+u*ms,my+w*ms end
    end
    if city then
        local c=location and location.city and location.canton or nil
        local zone=c and ((c=='Foreign Quarter' or c=='Palace of Vivec') and c or c..' Canton') or (location and location.city and 'Canals / passage' or 'Outside Vivec City')
        text('city_zone',980,239,424,31,zone,26,colors.cream,false)
        -- City-only focus: keep terrain, bridges, text and blip sharp.
        -- Inactive tiles have premultiplied Gaussian blur and 70% alpha baked in.
        for _,id in ipairs(map.order) do
            local tile=cantonLayers[id]
            local focused=id==c
            local left,top,right,bottom=tile[1],tile[2],tile[3],tile[4]
            image('canton_art_'..id,mx+left/2048*ms,my+top/2048*ms,(right-left)/2048*ms,(bottom-top)/2048*ms,'canton_'..tile[5]..(focused and '_sharp' or '_soft'))
        end
        local footprint=c and footprints and footprints[c]
        if footprint then
            local gx,gy=coords(footprint[1],footprint[2]); local r=footprint[3]/bounds.span*ms*1.13
            if gx then image('current_canton_glow',gx-r,gy-r,2*r,2*r,'canton_glow') end
        end
        vivecGuildBadges(mx,my,ms)
        -- P9: no canton labels on the city artwork, including discovered locations.
        -- The top-left city_zone is the sole dynamic canton name.
        image('city_back_bg',1440,204,400,56,'selected')
        image('city_back_a',1452,213,38,38,'xbox_a')
        text('city_back_label',1500,217,325,38,'Back to Vvardenfell',24,colors.gold,false)
        hit('city_back',1440,204,400,56,zoomOut)
        if location and location.interior and location.city then text('map_help',960,285,94,170,'Interior\nCanton',18,colors.cream,true) end
    else
        local q=primary and allQuests[primary]
        local target,description,search=quest.objective(q)
        local area=exploration.area(q,target,description,search)
        local view=require('scripts.xb77.world_journal.quest_view_p36')
        local mode=view.classify(q,area,search,bounds)
        if mode=='world' then
            local rect=exploration.mistRect(area,bounds,mx,my,ms)
            if rect then
                image('primary_search_mist',rect.x,rect.y,rect.w,rect.h,'quest_mist_p35',rect)
            end
        end
        local labels={}
        for _,name in ipairs(markerNames()) do
            local a=map.points[name]; local x,y=coords(a[1],a[2]); if x then
                local chosen=focus==name and active=='Map'
                image('settlement_zone_'..name,x-14,y-14,28,28,'settlement_glow')
                image('marker_'..name,x-8,y-8,16,16,chosen and 'marker_focus' or 'marker')
                labels[#labels+1]={name=name,x=x,y=y,chosen=chosen}
                local function choose()
                    if active=='Map' and focus~=name then focus=name; pendingRender=true end
                end
                mapHit('hit_'..name,x-14,y-14,28,28,function() choose(); if mapAccess then zoomIn() end end,choose)
            end
        end
        -- Prefer focused label, then stable alphabetical order. Avoid overlaps where space permits.
        local labelFocus=active=='Map' and focus or false
        if not labelCache or labelCache.names~=markerCache or labelCache.focus~=labelFocus then
        table.sort(labels,function(a,b) if a.chosen~=b.chosen then return a.chosen end;return a.name<b.name end)
        local occupied={}
        for _,l in ipairs(labels) do
            local w=math.min(210,math.max(65,#l.name*10+14)); local h=23
            local candidates={{l.x+10,l.y-28},{l.x-w-10,l.y-28},{l.x+10,l.y+9},{l.x-w-10,l.y+9},{l.x-w/2,l.y-51},{l.x-w/2,l.y+29}}
            local best,bestOverlap=nil,math.huge
            for _,p in ipairs(candidates) do
                local x=math.max(mx,math.min(mx+ms-w,p[1]));local y=math.max(my,math.min(my+ms-h,p[2]));local overlap=0
                for _,o in ipairs(occupied) do overlap=overlap+math.max(0,math.min(x+w,o[1]+o[3])-math.max(x,o[1]))*math.max(0,math.min(y+h,o[2]+o[4])-math.max(y,o[2])) end
                if overlap<bestOverlap then best={x,y,w,h};bestOverlap=overlap end
                if overlap==0 then break end
            end
            best.name=l.name; best.chosen=l.chosen; occupied[#occupied+1]=best
        end
        labelCache={names=markerCache,focus=labelFocus,positions=occupied}
        end
        for _,l in ipairs(labelCache.positions) do
            text('settlement_name_'..l.name,l[1]+3,l[2],l[3]-6,l[4],l.name,l.chosen and 20 or 17,colors.blue,false)
        end
        if mode=='world' then
            local px,py=coords(area.x,area.y)
            if px then image('primary_quest_exclamation',math.max(mx,math.min(mx+ms-32,px-16)),math.max(my,math.min(my+ms-40,py-20)),32,40,'quest_exclamation_p35') end
        end
        drawQuestClueInset(image,text,q,area,search,description,bounds,mx,my,ms)
        if active=='Map' and nav.canZoom(seen,focus) then
            image('vivec_zoom_bg',1440,204,400,56,'selected')
            image('vivec_zoom_a',1452,213,38,38,'xbox_a')
            text('vivec_zoom_label',1500,217,325,38,'Explore Vivec City',24,colors.gold,false)
            hit('vivec_zoom',1440,204,400,56,zoomIn)
            text('map_help',962,285,92,200,'A: zoom',18,colors.cream,true)
        else
            text('map_help',962,285,92,300,mapAccess and 'D-pad:\nUp/Down towns\nA: local map\nRight: City info' or 'Hold Y:\nCity info',18,colors.cream,true)
        end
    end
    if not city and primary then
        local target,description,search=quest.objective(allQuests[primary])
        local summary=description or 'Objective location unknown'
        local area=exploration.area(allQuests[primary],target,description,search)
        local kind=require('scripts.xb77.world_journal.quest_view_p36').classify(allQuests[primary],area,search,bounds)
        if kind=='solstheim' then summary=summary..' (Solstheim)' elseif kind=='offmap' then summary=summary..' (outside current map)' end
        image('primary_objective_icon',970,243,18,24,'quest_exclamation_p35')
        text('primary_objective',993,244,435,34,summary,16,colors.gold,true)
    end
    if location and location.x and (not city or location.city) then
        local x,y=coords(location.x,location.y)
        if x then local size=city and 38 or 34; image('player_blip',x-size/2,y-size/2,size,size,'player_dunmer') end
    end
    local locLabel=location and (location.interior and (location.canton and ('Interior: '..location.canton) or ('Interior: '..(location.name~='' and location.name or 'unknown'))) or (location.name~='' and location.name or 'Exterior')) or 'Location unavailable'
    if not city then text('current_location',962,705,92,250,locLabel,18,colors.gold,true) end
    else
        text('map_title',972,205,420,48,'World Map',36,colors.gold,false)
        text('map_notice',980,295,840,260,mapFailed and 'Map unavailable. Journal remains usable. See OpenMW log.' or 'Hold Y or select World Map to load the map.',28,colors.cream,true)
    end
end
local function drawAncientRuins(image,text,hit,button,mapHit,overview)
        image('ruins_list',60,190,348,788,'panel_list');image('ruins_details',440,190,478,788,'panel');image('ruins_map_panel',950,190,910,788,'panel')
        text('ruins_title',76,205,316,38,'Ancient Ruins',29,colors.gold,false)
        for j,label in ipairs({'Dwemer','Daedric','Strongholds'}) do
            local cat=j
            local x=72+(j-1)*108
            image('ruin_cat_bg'..j,x,250,104,62,ruins.category==j and 'selected' or 'panel_button')
            text('ruin_cat_text'..j,x+3,270,101,35,label,17,colors.gold,false)
            hit('ruin_cat_hit'..j,x,250,104,62,function()ruins.setCategory(cat);safeRender()end)
        end
        text('ruins_bumpers',76,319,318,28,'LB / RB: Categories',20,colors.gold,false)
        local list=ruins.entries[ruins.category]
        hit('ruin_wheel_area',72,352,324,500,function()end)
        for row=0,9 do
            local i=ruins.scroll+row;local entry=list[i]
            if entry then
                local yy=352+row*50
                image('ruin_row'..row,72,yy,324,46,i==ruins.index and 'selected' or 'panel_button')
                image('ruin_icon'..row,78,yy+4,36,36,ruins.icons[entry.category])
                text('ruin_name'..row,120,yy+8,268,32,entry.name..(ruins.seen[entry.name] and '' or ' [Locked]'),19,ruins.seen[entry.name] and colors.blue or colors.muted,false)
                hit('ruin_hit_'..row,72,yy,324,46,function()ruins.choose(i);safeRender()end)
            end
        end
        button('ruin_prev',72,910,155,52,'Previous',function()ruins.move(-1);safeRender()end,false)
        button('ruin_next',236,910,160,52,'Next',function()ruins.move(1);safeRender()end,false)
        local entry=ruins.current();local found=entry and ruins.seen[entry.name]
        if entry then
            text('ruin_heading',458,210,442,72,entry.name,36,colors.blue,true)
            text('ruin_type',458,285,442,55,ruins.groups[entry.category],26,colors.gold,false)
            image('ruin_large',575,350,208,208,ruins.icons[entry.category])
            text('ruin_state',458,572,442,48,found and 'Discovered' or 'Undiscovered',26,colors.gold,false)
            local desc=entry.category==1 and 'Ancient Dwemer complex. Explore the ruins of the vanished dwarves.' or entry.category==2 and 'Ancient Daedric shrine. Remnants of Daedric worship.' or 'Ancient Dunmer stronghold with a Propylon Chamber. An appropriate index is required for travel.'
            text('ruin_info',458,630,442,180,found and desc or 'Visit this ruin to unlock its map location and information.',24,colors.cream,true)
            if found then text('ruin_hint',458,815,442,100,'Exterior area. Not an exact quest objective.',20,colors.gold,true) end
        end
        text('ruins_map_title',975,205,510,55,found and not ruins.worldOverview and (entry.name..' - local map') or 'Ancient Ruins - Vvardenfell',29,colors.blue,false)
        if found then button('ruins_view',1490,205,344,50,ruins.worldOverview and 'Local overview' or 'World overview',function()ruins.worldOverview=not ruins.worldOverview;safeRender()end,false) end
        local mx,my,ms=1060,278,650
        if found and not ruins.worldOverview then
            overview(entry.name,mx,my,ms,entry)
            text('ruins_local_note',975,940,850,30,cityInfo.explorer.atlas[entry.name] and 'OpenMW-rendered exterior | Original building geometry' or 'Entrance vicinity only | Detailed geometry pending',20,colors.gold,false)
        else
        image('ruins_terrain',mx,my,ms,ms,'world_map')
        for _,marker in ipairs(ruins.markers(map.world,ms)) do
            local e=marker.entry;local px,py=mx+marker.u*ms,my+marker.v*ms
            if e==entry then image('ruin_focus',px-24,py-24,48,48,'marker_focus') end
            image('ruins_map_'..e.category..'_'..e.index,px-18,py-18,36,36,ruins.icons[e.category])
            if e==entry then text('ruin_map_label',math.max(mx,math.min(mx+ms-190,px+22)),math.max(my,py-24),190,34,e.name,20,colors.gold,false) end
            mapHit('ruin_map_hit_'..e.category..'_'..e.index,px-18,py-18,36,36,function()ruins.select(e);safeRender()end,function()if ruins.current()~=e then ruins.select(e);pendingRender=true end end)
        end
        text('ruins_map_note',975,940,850,30,'Discovered ruins only | General entrance areas',20,colors.gold,false)
        end
        image('ruins_footer_bg',145,1007,1630,49,'panel_button')
        text('ruins_footer',165,1018,1590,32,ruins.inspect and 'D-pad / arrows: map cursor | A/Enter or B: return to list' or 'LB/RB or Q/E: category | Up/Down / wheel: scroll | A/Enter: inspect map | Left: cities | B: map',20,colors.gold,true)
    return mx,my,ms
end
render=function()
    if not opened then return end
    pendingRender=false
    ensureLayer()
    local screen=ui.screenSize(); screenX,screenY=screen.x,screen.y
    local s=math.min((screen.x-16)/1920, (screen.y-16)/1080)
    assert(s>0,'invalid screen size')
    local x0=math.floor((screen.x-1920*s)/2); local y0=math.floor((screen.y-1080*s)/2)
    local content={}
    local function pos(x,y) return v(math.floor(x*s),math.floor(y*s)) end
    local function image(name,x,y,w,h,texture,crop)
        local resource=tex(texture)
        if crop and (crop.l>0 or crop.t>0 or crop.r<1 or crop.b<1) then
            local n=256 -- actual quest_mist_p32.png dimensions verified by package test
            local l,t=math.floor(crop.l*n),math.floor(crop.t*n)
            local rr,bb=math.min(n,math.ceil(crop.r*n)),math.min(n,math.ceil(crop.b*n))
            if rr>l and bb>t then resource=ui.texture{path='textures/xb77/world_journal/'..texture..'.png',offset=v(l,t),size=v(rr-l,bb-t)} end
        end
        content[#content+1]={name=name,type=ui.TYPE.Image,props={position=pos(x,y),size=pos(w,h),resource=resource,ignorePointerEvents=true}}
    end
    local function overview(name,mx,my,ms,ruin)
        local a=cityInfo.explorer.atlas[name]
        if a then
            image('p33_atlas_terrain',mx,my,ms,ms,a.asset)
        else
            a=exploration.bounds(name,map.world,2048,ruin)
            if not a then return end
            local cache='p32_overview_'..name
            if not textures[cache] then textures[cache]=ui.texture{path='textures/xb77/world_journal/world_map.png',offset=v(a.x,a.y),size=v(a.size,a.size)} end
            content[#content+1]={name='p32_area_terrain',type=ui.TYPE.Image,props={position=pos(mx,my),size=pos(ms,ms),resource=textures[cache],ignorePointerEvents=true}}
        end
        local pt=ruin and {ruin.x,ruin.y} or map.points[name]
        local u,w=nav.project(a,pt[1],pt[2])
        if u then image('p32_area_marker',mx+u*ms-8,my+w*ms-8,16,16,'marker_focus') end
        if location and not location.interior and location.x then
            local px,py=nav.project(a,location.x,location.y)
            if px and px>.025 and px<.975 and py>.025 and py<.975 then image('p32_area_player',mx+px*ms-12,my+py*ms-12,24,24,'player_dunmer') end
        end
    end
    -- P29: grouped guild badges indicate the canton, never an exact exterior door.
    local function vivecGuildBadges(mx,my,ms)
        if not cityInfo.visible(seen,'Vivec') then return end
        local groups={}
        for _,g in ipairs(cityInfo.explorer.data.guilds.Vivec or {}) do
            local canton=map.interiors[g.cell:lower()]
            if canton and cantonLayers[canton] then
                groups[canton]=groups[canton] or {};local group=groups[canton];group[#group+1]=g
            end
        end
        for _,canton in ipairs(map.order) do
            local group=groups[canton]
            if group then
                local tile=cantonLayers[canton];local center=mx+(tile[1]+tile[3])/4096*ms
                local size,gap=30,14
                local width=#group*size+(#group-1)*gap
                local yy=my+tile[2]/2048*ms-4
                for j,g in ipairs(group) do
                    image('vivec_guild_'..g.kind,center-width/2+(j-1)*(size+gap),yy,size,size,g.texture)
                end
            end
        end
    end
    local function text(name,x,y,w,h,value,size,color,wrap)
        content[#content+1]={name=name,type=ui.TYPE.Text,props={position=pos(x,y),size=pos(w,h),text=value,textSize=math.max(9,math.floor(size*s)),textColor=color,autoSize=false,multiline=wrap or false,wordWrap=wrap or false,ignorePointerEvents=true}}
    end
    local function hit(name,x,y,w,h,fn)
        local events={mousePress=async:callback(function(m) if opened and not input.isControllerButtonPressed(b.A) and (not m or not m.button or m.button==1) then fn() end end)}
        if name:sub(1,9)=='ruin_hit_' or name=='ruin_wheel_area' then
            events.mouseWheel=async:callback(function(e) if opened and active=='Ruins' and not ruins.inspect and e and e.delta and e.delta.y~=0 then ruins.move(e.delta.y>0 and -1 or 1);safeRender() end end)
        end
        content[#content+1]={name=name,type=ui.TYPE.Widget,props={position=pos(x,y),size=pos(w,h),ignorePointerEvents=false,propagateEvents=false},events=events}
    end
    local function mapHit(name,x,y,w,h,fn,focusFn)
        content[#content+1]={name=name,type=ui.TYPE.Widget,props={position=pos(x,y),size=pos(w,h),ignorePointerEvents=false,propagateEvents=false},events={
            mousePress=async:callback(function(m) if opened and not input.isControllerButtonPressed(b.A) and (not m or not m.button or m.button==1) then fn() end end),
            mouseMove=async:callback(function() if opened then focusFn() end end),
            focusGain=async:callback(function() if opened then focusFn() end end)}}
    end
    local function button(name,x,y,w,h,label,fn,chosen)
        image(name..'_bg',x,y,w,h,chosen and 'selected' or 'panel_button')
        text(name..'_label',x+12,y+5,w-24,h-8,label,name:match('^entry%d+$') and 20 or 24,colors.gold,name:match('^entry%d+$')~=nil)
        hit(name,x,y,w,h,fn)
    end
    local function finish() finishCanvas(screen,x0,y0,pos,content) end
    -- Exclusive World Journal claim entry; independent of native Stats visibility.
    if active=='Journal' then
        local rewards=I.XB77RewardPicker
        local count=rewards and rewards.pendingCount and rewards.pendingCount() or 0
        if count>0 then
            button('collect_xp',440,111,510,55,'R3 / Collect XP Reward ('..count..')',function()
                if rewards.collect(true) then close() end
            end,true)
        end
    end
    image('frame',0,0,1920,1080,'frame')
    button('close',1676,111,174,55,'B / Close',close,false)
    button('journal',65,111,350,55,'X  Journal',function() selectPane('Journal') end,active=='Journal')
    if mapAccess and (active=='Map' or active=='City' or active=='Ruins') then
        button('map',441,111,360,55,'Y  World Map',function() selectPane('Map') end,active=='Map')
        button('city_information',810,111,390,55,'City Information',function() selectPane('City') end,active=='City')
        button('ancient_ruins',1208,111,460,55,'Ancient Ruins',function() selectPane('Ruins') end,active=='Ruins')
    else
        button('map',971,111,350,55,'Y  World Map',function() selectPane('Map') end,active=='Map')
    end
    if active=='Ruins' then
        local mx,my,ms=drawAncientRuins(image,text,hit,button,mapHit,overview)
        finish();ruins.mapRect={x=x0+pos(mx,my).x,y=y0+pos(mx,my).y,w=pos(ms,ms).x,h=pos(ms,ms).y};return
    end
    if active=='City' then
        image('list',60,190,348,788,'panel_list');image('city_details',440,190,478,788,'panel');image('city_map_panel',950,190,910,788,'panel')
        text('list_title',76,207,316,38,'Cities of Vvardenfell',26,colors.gold,false)
        for row=0,9 do
            local i=cityScroll+row;local name=cityInfo.order[i]
            if name then
                local yy=259+row*59
                image('city_row_'..row,72,yy,324,52,i==cityIndex and 'selected' or 'panel_button')
                local unlocked=cityInfo.visible(seen,name)
                local citySize=#name>17 and 20 or 23
                if unlocked then
                    text('city_name_'..row,85,yy+10,300,32,name,citySize,colors.blue,false)
                else
                    text('city_name_'..row,85,yy+2,300,27,name,citySize,colors.blue,false)
                    text('city_lock_'..row,85,yy+28,300,22,'[Locked]',16,colors.muted,false)
                end
                hit('city_select_'..row,72,yy,324,52,function()cityInfo.explorer.inspect=false;cityInfo.directoryPage=1;cityIndex=i;safeRender()end)
            end
        end
        button('city_up',72,910,155,52,'Previous',function()chooseCity(-1)end,false)
        button('city_down',236,910,160,52,'Next',function()chooseCity(1)end,false)
        local name=cityInfo.order[cityIndex];local info=cityInfo.entries[name]
        text('city_heading',458,211,443,67,name,#name>17 and 32 or (#name>13 and 38 or 46),colors.blue,false)
        text('city_map_title',973,205,850,52,name..' - City Map',36,colors.blue,false)
        if not cityInfo.visible(seen,name) then
            text('city_locked',458,309,434,180,'Undiscovered.\nVisit this city to unlock its information.',28,colors.gold,true)
            text('map_locked',1020,480,770,110,'City map locked until first visit.',32,colors.gold,true)
        else
            local y=295
            local portrait=cityArt('city_overview_r36/'..name:lower():gsub('[^%w]+','_'),name=='Balmora' and 'city_balmora_view' or nil)
            if portrait then image('city_view',458,y,442,179,portrait);y=y+195 end
            local descriptionHeight=portrait and 155 or 235
            text('city_description',458,y,442,descriptionHeight,info.description,portrait and 22 or 25,colors.cream,true)
            y=y+descriptionHeight+5
            local guilds=cityInfo.explorer.data.guilds[name]
            if guilds and cityInfo.directoryPage==1 then
                text('city_landmarks_heading',458,y,442,38,'Guild locations',27,colors.gold,false)
                for j,g in ipairs(guilds) do
                    local yy=y+40+(j-1)*60
                    image('guild_icon_'..j,458,yy,42,42,g.texture)
                    text('guild_name_'..j,510,yy,390,28,g.label,22,colors.gold,false)
                    local cellLabel=g.cell:gsub('^[^,]+, ','')
                    if name=='Vivec' then
                        cellLabel=g.kind=='thieves' and 'Foreign Quarter - Canalworks' or 'Foreign Quarter - Plaza'
                    end
                    text('guild_cell_'..j,510,yy+27,390,29,cellLabel,18,colors.cream,true)
                end
            else
                text('city_landmarks_heading',458,y,442,38,cityInfo.directoryPage>1 and 'Service directory' or 'Notable locations',27,colors.gold,false)
                local list=info.landmarks
                if cityInfo.directoryPage>1 then list=cityInfo.directory.page(name,seen,cityInfo.directoryPage-1,3) end
                for j,landmark in ipairs(list) do if y+42+(j-1)*39<900 then text('city_landmark_'..j,460,y+42+(j-1)*39,437,36,landmark,20,colors.cream,true) end end
            end
            local _,_,pages,total=cityInfo.directory.page(name,seen,1,3)
            if total>0 then
                local maxPage=pages+1
                button('directory_prev',458,910,205,48,cityInfo.directoryPage==1 and 'Overview' or ('Services '..(cityInfo.directoryPage-1)..'/'..pages),function()cityInfo.directoryPage=math.max(1,cityInfo.directoryPage-1);safeRender()end,false)
                button('directory_next',673,910,225,48,'More services',function()cityInfo.directoryPage=math.min(maxPage,cityInfo.directoryPage+1);safeRender()end,false)
            end
            local mx,my,ms=1060,278,650
            if name=='Vivec' then
                image('city_terrain',mx,my,ms,ms,cityArt('city_r36/vivec_map','vivec_map'))
                for _,id in ipairs(map.order) do local tile=cantonLayers[id];local a,b,c,d=tile[1],tile[2],tile[3],tile[4]
                    local art='canton_'..tile[5]..'_sharp'
                    image('city_tile_'..id,mx+a/2048*ms,my+b/2048*ms,(c-a)/2048*ms,(d-b)/2048*ms,cityArt('city_r36/'..art,art)) end
                vivecGuildBadges(mx,my,ms)
                text('map_source',975,940,850,30,'Guild badges: general canton locations',20,colors.gold,false)
            elseif name=='Seyda Neen' then
                image('city_terrain',mx,my,ms,ms,cityArt('city_r36/city_seyda_neen','city_seyda_neen'))
                text('map_source',975,940,850,30,'Original terrain | Hover over an entrance',20,colors.gold,false)
                text('seyda_services',458,835,442,90,'No local Fighters, Mages or Thieves Guild hall.',20,colors.gold,true)
            elseif name=='Balmora' then
                image('city_terrain',1010,278,790,646,cityArt('city_r36/city_balmora_doors','city_balmora_doors'));text('map_source',975,940,850,30,'Native map | Hover over an entrance',20,colors.gold,false)
                -- Finish destroys the old UI; install new map bounds after finish below.

            elseif cityInfo.explorer.focused[name] then
                local f=cityInfo.explorer.focused[name]
                local cache='p37_city_'..name
                if not textures[cache] then
                    local enhanced=cityArt('city_r36/'..f.asset:match('[^/]+$'),nil)
                    textures[cache]=enhanced and tex(enhanced) or ui.texture{path=f.path,offset=v(f.x,f.y),size=v(f.size,f.size)}
                end
                content[#content+1]={name='p37_city_terrain',type=ui.TYPE.Image,props={position=pos(mx,my),size=pos(ms,ms),resource=textures[cache],ignorePointerEvents=true}}
                for i,d in ipairs(f.doors) do image('p37_door_'..i,mx+d.u*ms-4,my+d.v*ms-4,8,8,'marker') end
                local badges=cityFocus.layout(f,ms)
                for j,g in ipairs(badges) do
                    local leader=cityArt('city_r36/leader_'..g.kind,'marker')
                    local count=math.max(1,math.ceil(math.sqrt((g.x-g.px)^2+(g.y-g.py)^2)/2.5))
                    for k=0,count do local t=k/count;image('p37_leader_'..j..'_'..k,mx+g.px+(g.x-g.px)*t-2.5,my+g.py+(g.y-g.py)*t-2.5,5,5,leader) end
                    image('p37_guild_'..j,mx+g.x-18,my+g.y-18,36,36,g.texture)
                end
                if location and not location.interior and location.x and location.y then
                    local u,w=nav.project(f,location.x,location.y)
                    if u and u>.025 and u<.975 and w>.025 and w<.975 then image('p37_city_player',mx+u*ms-12,my+w*ms-12,24,24,'player_dunmer') end
                end
                text('map_source',975,940,850,30,'Native settlement map | Hover over entrances and guilds',20,colors.gold,false)
            else
                overview(name,mx,my,ms)
                text('map_source',975,940,850,30,cityInfo.explorer.atlas[name] and 'OpenMW-rendered exterior | Original building geometry' or 'Recorded exterior-cell overview | Detailed geometry pending',20,colors.gold,false)
            end
        end
        image('footer_bg',145,1007,1630,49,'panel_button')
        text('footer',165,1018,1590,32,cityInfo.explorer.inspect and 'D-pad / arrows: cursor | B: city list | Hold X: Journal' or 'Up/Down: cities | LB/RB or Q/E: services | Right: ruins | A: inspect | B: map',22,colors.gold,false)
        finish()
        if cityInfo.visible(seen,name) and cityInfo.explorer.data.maps[name] then
            local localAreas=name=='Seyda Neen'
            local p=localAreas and pos(1060,278) or pos(1010,278)
            local z=localAreas and pos(650,650) or pos(790,646)
            cityInfo.explorer.map={x=x0+p.x,y=y0+p.y,w=z.x,h=z.y,doors=cityInfo.explorer.data.maps[name],scale=s,radius=8}
        elseif cityInfo.visible(seen,name) and cityInfo.explorer.focused[name] then
            local p,z=pos(1060,278),pos(650,650)
            local _,doors=cityFocus.layout(cityInfo.explorer.focused[name],650)
            cityInfo.explorer.map={x=x0+p.x,y=y0+p.y,w=z.x,h=z.y,doors=doors,scale=s,radius=8}
        elseif cityInfo.visible(seen,name) and name~='Vivec' and cityInfo.explorer.atlas[name] then
            local p,z=pos(1060,278),pos(650,650)
            cityInfo.explorer.map={x=x0+p.x,y=y0+p.y,w=z.x,h=z.y,doors=cityInfo.explorer.atlas[name].doors,scale=s,radius=8}
        end
        return
    end
    image('list',60,190,348,788,'panel_list')
    -- P14V: baked grayscale completion paper avoids alpha blending and one extra draw.
    local completed=detail and detail.finished==true
    image(completed and 'completed_haze' or 'paper',440,190,478,788,completed and 'completed_haze' or 'parchment')
    image('map_panel',950,190,910,788,'panel')
    text('list_title',76,207,316,38,questTab=='Completed' and 'Completed Quests' or 'Active Quests',26,colors.gold,false)
    if active=='Journal' then
        image('active_tab_bg',441,111,248,55,questTab=='Active' and 'selected' or 'panel_button')
        text('active_tab',452,123,230,38,'LB  Active ('..#lists.Active..')',20,colors.gold,false)
        image('completed_tab_bg',697,111,264,55,questTab=='Completed' and 'selected' or 'panel_button')
        text('completed_tab',708,123,248,38,'RB  Completed ('..#lists.Completed..')',20,colors.gold,false)
    end
    for row=0,9 do
        local i=scroll+row; local e=entries[i]
        if e then
            local yy=259+row*59
            if primary==e.id and not e.finished then
                image('entry'..row..'_bg',72,yy,324,52,selected==i and 'selected' or 'panel_button')
                image('entry'..row..'_primary',80,yy+8,20,32,'quest_exclamation_p35')
                text('entry'..row..'_label',106,yy+5,280,44,e.title,20,colors.gold,true)
                hit('entry'..row,72,yy,324,52,function() if active=='Journal' then selected=i; activateTopic() end end)
            else
                button('entry'..row,72,yy,324,52,e.title,function() if active=='Journal' then selected=i; activateTopic() end end,selected==i)
            end
        end
    end
    button('list_up',72,910,155,52,'Previous',function() move(-1) end,false)
    button('list_down',236,910,160,52,'Next',function() move(1) end,false)
    local e=detail
    if e then
        local chunks=entryPages(e)
        -- P14U: native finished state only; static assets, no additional polling.
        text('entry_title',462,217,434,86,cityInfo.highlight(e.title,'#21140A','#165DA8'),30,colors.ink,true)
        if e.finished then
            local date='Day '..tostring(e.day or '?')..' |'
            local offset=math.min(244,math.max(103,#date*12+8))
            text('entry_meta',462,310,offset,58,date,23,colors.ink,false)
            text('entry_status',462+offset,310,434-offset,58,'Completed',23,util.color.rgb(.09,.29,.13),false)
        else
            text('entry_meta',462,310,434,58,'Day '..tostring(e.day or '?')..' | '..e.status,23,colors.ink,true)
        end
        text('entry_text',462,377,434,e.finished and 350 or 470,cityInfo.highlight(chunks[page] or '','#21140A','#165DA8'),30,colors.ink,true)
        if e.finished then text('completion_label',564,740,230,112,'Completed',30,util.color.rgb(.09,.29,.13),true) end
        text('entry_page',462,862,434,32,'Page '..page..' / '..#chunks,23,colors.ink,false)
    else
        text('empty',462,237,434,110,#entries>0 and 'Select a Quest Topic and press A to open it.' or 'No quest topics recorded yet.',28,colors.ink,true)
        text('empty_help',462,380,434,220,questTab=='Active' and 'D-pad: choose a quest\nA: read recorded history\nHold X: track one quest' or 'D-pad: choose a quest\nA: read completed history',24,colors.ink,true)
    end
    local slots=questTab=='Completed' and tostring(#lists.Completed)..' completed quests' or tostring(questCount)..' active quests'
    if not snapshotValid then slots='Quest count unavailable' end
    text('quest_slots',76,850,316,27,slots,21,colors.gold,false)
    button('page_prev',455,910,215,52,'< Page',function() changePage(-1) end,false)
    button('page_next',681,910,222,52,'Page >',function() changePage(1) end,false)
    drawWorldMap(image,text,hit,mapHit,vivecGuildBadges)
    image('footer_bg',145,1007,1630,49,'panel_button')
    text('footer',165,1018,1590,32,(nativeJournalRegistered and 'Journal key: Journal' or 'Y + Select: open')..'  |  '..(active=='Journal' and 'A: details  |  Hold X: track  |  Hold Y: Map  |  LB/RB: quest tabs  |  D-pad: navigate' or 'Hold X: Journal  |  Up/Down: towns  |  Right: City Information')..'  |  B: back',22,colors.gold,true)
    finish()
end
-- Native Journal mode is the primary entry point when supported. Keep the
-- established Interface-mode fallback for engines without the replacement API.
local function showJournal(mode)
    if opened then return true end
    questTab='Active'
    local ok,data=pcall(loadEntries)
    if not ok then diagnostic('journal API error: '..tostring(data),true); return false end
    entries=data; selected=1; scroll=1; page=1; detail=nil; active='Journal'; mapVisible=false; city=false; focus=location and location.settlement or nil
    mapAccess=false;cityIndex=1;cityScroll=1;cityInfo.directoryPage=1;ruins.worldOverview=false;heldButtons={};owned=true; ownedMode=mode; opened=true; released=false; holdStart=nil; holdKey=nil; holdDone=false
    if mapRequested then
        mapRequested=false; active='Map'; mapAccess=true; mapVisible=ensureMap()
    end
    diagnostic('activation accepted; opening '..active,false)
    safeRender()
    return opened
end
local function nativeShow()
    journalRequestPending=false; journalRequestedAt=nil
    if I.UI.getMode()~=I.UI.MODE.Journal or pendingJournalClose then return end
    inJournalCallback=true
    local allowed,reason=canOpen(I.UI.MODE.Journal)
    if not allowed then
        mapRequested=false
        diagnostic('blocked: '..tostring(reason),true)
        pendingJournalClose=true
    elseif not showJournal(I.UI.MODE.Journal) then
        mapRequested=false
        pendingJournalClose=true
    end
    inJournalCallback=false
end
local function nativeHide()
    mapRequested=false
    -- The UI service owns the mode stack; never remove a mode from its hide callback.
    if ownedMode==I.UI.MODE.Journal then clearWindow() end
    journalRequestPending=false; journalRequestedAt=nil
    -- A blocked window can be dismissed before our deferred removal runs.
    -- Never carry its close request into a later, unrelated Journal session.
    if I.UI.getMode()~=I.UI.MODE.Journal then pendingJournalClose=false end
end
local function registerNativeJournal()
    if journalRegistrationAttempted then return end
    journalRegistrationAttempted=true
    -- Do not disable the vanilla window on unsupported engines or during missing dependency errors.
    local ok,registered=pcall(function()
        if type(I.UI.registerWindow)~='function' or not I.UI.MODE.Journal or not I.UI.WINDOW or not I.UI.WINDOW.Journal then return false end
        I.UI.registerWindow(I.UI.WINDOW.Journal,nativeShow,nativeHide)
        return true
    end)
    nativeJournalRegistered=ok and registered==true
end
local function open(wantMap)
    if opened or journalRequestPending then return end
    local allowed,reason=canOpen()
    if not allowed then diagnostic('blocked: '..tostring(reason),true); return end
    mapRequested=wantMap==true
    if nativeJournalRegistered then
        journalRequestPending=true; journalRequestedAt=core.getRealTime()
        local ok,err=pcall(I.UI.addMode,I.UI.MODE.Journal)
        if not ok then mapRequested=false; journalRequestPending=false; journalRequestedAt=nil; diagnostic('mode error: '..tostring(err),true) end
        return
    end
    local modeOk,err=pcall(I.UI.addMode,I.UI.MODE.Interface,{windows={}})
    if not modeOk then mapRequested=false; diagnostic('mode error: '..tostring(err),true); return end
    if not showJournal(I.UI.MODE.Interface) then mapRequested=false; I.UI.removeMode(I.UI.MODE.Interface) end
end
local function attempt(now,y,back)
    -- Releasing both buttons re-arms the latch without querying native combat every idle frame.
    -- A partial or full chord still passes the real native gate before it can open.
    if not y and not back then
        blockedReported=false
        gate.step(state,now,y,back,true)
        return
    end
    if not state.armed then return end
    local allowed,reason=canOpen()
    if y and back and not allowed and not blockedReported then
        blockedReported=true; diagnostic('blocked: '..tostring(reason),true)
    end
    if gate.step(state,now,y,back,allowed) then open() end
end
local dispatch
local function setInspect(value)
    cityInfo.explorer.inspect=value and cityInfo.explorer.map~=nil
    if cityInfo.explorer.inspect then ui.setCursorPosition(v(cityInfo.explorer.map.x+cityInfo.explorer.map.w/2,cityInfo.explorer.map.y+cityInfo.explorer.map.h/2)) end
    safeRender()
end
local function updateHover(now)
    local dt=cityInfo.explorer.time and math.max(0,math.min(.05,now-cityInfo.explorer.time)) or 0;cityInfo.explorer.time=now
    if not opened or active~='City' or not cityInfo.explorer.map then return end
    local m=cityInfo.explorer.map;local p=ui.getCursorPosition()
    if cityInfo.explorer.inspect then
        local function down(id,key) return input.isControllerButtonPressed(id) or input.isKeyPressed(key) end
        local dx=(down(b.DPadRight,input.KEY.RightArrow) and 1 or 0)-(down(b.DPadLeft,input.KEY.LeftArrow) and 1 or 0)
        local dy=(down(b.DPadDown,input.KEY.DownArrow) and 1 or 0)-(down(b.DPadUp,input.KEY.UpArrow) and 1 or 0)
        if dx~=0 or dy~=0 then
            local x=math.max(m.x,math.min(m.x+m.w-1,p.x+dx*dt*340*m.scale));local y=math.max(m.y,math.min(m.y+m.h-1,p.y+dy*dt*340*m.scale))
            p=v(x,y);ui.setCursorPosition(p)
        end
    end
    -- Controller motion stays frame-smooth. Only changed cursor pixels trigger a bounded 30Hz lookup.
    local px,py=math.floor(p.x),math.floor(p.y)
    if px==cityInfo.explorer.lastX and py==cityInfo.explorer.lastY then return end
    if cityInfo.explorer.nextQuery and now<cityInfo.explorer.nextQuery and now>=cityInfo.explorer.nextQuery-1/30 then return end
    cityInfo.explorer.lastX=px;cityInfo.explorer.lastY=py;cityInfo.explorer.nextQuery=now+1/30
    local door=cityInfo.explorer.hover.nearest(m.doors,(p.x-m.x)/m.w,(p.y-m.y)/m.h,m.w,m.h,math.max(4,(m.radius or 8)*m.scale))
    if door==cityInfo.explorer.door then return end
    if not door then
        -- Hide without discarding the cached last cursor coordinates or the tooltip element.
        if cityInfo.explorer.box then
            cityInfo.explorer.box.layout.props.position=v(-10000,-10000)
            cityInfo.explorer.box:update()
        end
        cityInfo.explorer.door=nil;return
    end
    cityInfo.explorer.door=door
    local w=math.floor(420*m.scale);local h=math.floor(58*m.scale)
    local x=math.min(m.x+m.w-w,math.max(m.x,p.x+12));local y=math.max(m.y,math.min(m.y+m.h-h,p.y-h-8))
    local label=door.label or door.cell:gsub('^[^,]+, ','')
    if cityInfo.explorer.box then
        local e=cityInfo.explorer.box
        e.layout.props.position=v(x,y);e.layout.content['door_label'].props.text=label;e:update()
        return
    end
    cityInfo.explorer.box=ui.create{name='xb77_door_tooltip' ,layer=layer,type=ui.TYPE.Widget,props={position=v(x,y),size=v(w,h),ignorePointerEvents=true},content=ui.content({
        {type=ui.TYPE.Image,props={size=v(w,h),resource=tex('panel_button'),ignorePointerEvents=true}},
        {name='door_label',type=ui.TYPE.Text,props={position=v(8,5),size=v(w-16,h-10),text=label,textSize=math.max(10,math.floor(24*m.scale)),textColor=colors.cream,autoSize=false,multiline=true,wordWrap=true,ignorePointerEvents=true}}
    })}
end
local lastQuestCheck=-math.huge
local journalSignature=nil
local function questSignature()
    local journal=types.Player.journal(self.object)
    local states=types.Player.quests(self.object)
    local parts={}
    for id,q in pairs(states) do parts[#parts+1]=tostring(id)..':'..tostring(q.stage)..':'..tostring(q.finished) end
    table.sort(parts)
    return tostring(#journal.journalTextEntries)..'|'..table.concat(parts,'|')
end
local function frame()
    registerNativeJournal()
    if pendingJournalClose then
        pendingJournalClose=false
        journalRequestPending=false
        if I.UI.getMode()==I.UI.MODE.Journal then I.UI.removeMode(I.UI.MODE.Journal) end
        return
    end
    local now=core.getRealTime()
    -- A queued mode request may be discarded by the engine during a mode change.
    -- Release only the local request latch; never force another open or pop a mode.
    if journalRequestPending and journalRequestedAt and
        (now<journalRequestedAt or now-journalRequestedAt>=1) and I.UI.getMode()~=I.UI.MODE.Journal then
        mapRequested=false; journalRequestPending=false; journalRequestedAt=nil
    end
    if input.KEY.M and not input.isKeyPressed(input.KEY.M) then mapKeyHeld=false end
    local y,back=input.isControllerButtonPressed(b.Y),input.isControllerButtonPressed(b.Back)
    if opened then y=y or keyboardY end
    if not announced then
        announced=true; diagnostic(nativeJournalRegistered and 'Standalone loaded; native Journal replacement / Select'  or 'loaded; Y + Select instant / F10 diagnostic',false)
    end
    if I.UI.getMode()==nil and not y and not back then warmJournal() end
    local wasOpen=opened
    if not opened then attempt(now,y,back) end
    -- Map work is independent of activation. A failed map cannot stop input.
    local moved=false
    if not mapFailed and (now<lastTrack or now-lastTrack>=.20) then
        lastTrack=now
        local ok,result=pcall(track,now)
        if ok then moved=result else
            if not mapFailed then diagnostic('map tracking error: '..tostring(result),true) end
            mapFailed=true; mapVisible=false; map,nav=nil,nil
            if opened then pendingRender=true end
        end
    end
    if not opened or not wasOpen then return end
    if active=='Journal' and b.RightStick then
        local down=input.isControllerButtonPressed(b.RightStick)
        if down and not heldButtons[b.RightStick] then
            local rewards=I.XB77RewardPicker
            if rewards and rewards.pendingCount and rewards.pendingCount()>0 and rewards.collect(true) then close();return end
        end
        heldButtons[b.RightStick]=down
    end
    if I.UI.getMode()~=ownedMode then
        if ownedMode==I.UI.MODE.Journal then clearWindow() else close() end; return
    end
    if now<lastQuestCheck or now-lastQuestCheck>=.5 then
        lastQuestCheck=now
        local ok,sig=pcall(questSignature)
        if ok then
            if journalSignature and journalSignature~=sig then questDirty=true end
            journalSignature=sig
        end
    end
    if questDirty then refreshEntries(); pendingRender=true end
    local screen=ui.screenSize(); if screen.x~=screenX or screen.y~=screenY or pendingRender or (mapVisible and active~='City' and active~='Ruins' and moved) then pendingRender=false; safeRender() end
    local x=input.isControllerButtonPressed(b.X) or keyboardX
    if not x and not y and not back then
        updateHover(now)
        if active=='Ruins' and ruins.inspect and ruins.mapRect then
            local dt=ruins.lastCursorTime and math.max(0,math.min(.05,now-ruins.lastCursorTime)) or 0
            local function down(id,k) return input.isControllerButtonPressed(id) or input.isKeyPressed(k) end
            local dx=(down(b.DPadRight,input.KEY.RightArrow) and 1 or 0)-(down(b.DPadLeft,input.KEY.LeftArrow) and 1 or 0)
            local dy=(down(b.DPadDown,input.KEY.DownArrow) and 1 or 0)-(down(b.DPadUp,input.KEY.UpArrow) and 1 or 0)
            if dx~=0 or dy~=0 then local m=ruins.mapRect;local p=ui.getCursorPosition();local speed=math.max(180,m.w*.75)*dt;ui.setCursorPosition(v(math.max(m.x,math.min(m.x+m.w-1,p.x+dx*speed)),math.max(m.y,math.min(m.y+m.h-1,p.y+dy*speed)))) end
            ruins.lastCursorTime=now
        else ruins.lastCursorTime=nil end
    else clearHover();ruins.lastCursorTime=nil end
    if not released then
        local any=y or back or x
        for _,n in ipairs(buttonNames) do local id=b[n];if id then heldButtons[id]=input.isControllerButtonPressed(id);any=any or heldButtons[id] end end
        if not any then released=true end
        return
    end
    local key=(x and not y and 'Journal') or (y and not x and not back and 'Map') or nil
    if key~=holdKey then holdKey=key; holdStart=key and now or nil; holdDone=false end
    if holdStart and not holdDone and now-holdStart>=.35 then
        holdDone=true
        if key=='Journal' and active=='Journal' then trackTopic()
        elseif key=='Map' then mapAccess=true;selectPane('Map')
        else selectPane(key) end
    end
    for _,n in ipairs(buttonNames) do
        local id=b[n]
        if id then
            local down=input.isControllerButtonPressed(id)
            local edge=down and not heldButtons[id]
            heldButtons[id]=down
            if edge and not x and not y and not back and opened then dispatch(id) end
        end
    end
end
local function press(id)
    if not opened then
        if id==b.Y or id==b.Back then
            diagnostic('raw controller press: '..(id==b.Y and 'Y' or 'Select/View'),false)
            local y=id==b.Y or input.isControllerButtonPressed(b.Y)
            local back=id==b.Back or input.isControllerButtonPressed(b.Back)
            if y and back then attempt(core.getRealTime(),y,back) end
        end
        return
    end
    -- Navigation is edge-polled even when native UI consumes button events.
end
dispatch=function(id)
    if active=='Ruins' then
        if ruins.inspect then
            if id==b.B or id==b.A then ruins.inspect=false;safeRender() end
            return
        end
        if id==b.LeftShoulder then ruins.setCategory(ruins.category-1);safeRender()
        elseif id==b.RightShoulder then ruins.setCategory(ruins.category+1);safeRender()
        elseif id==b.DPadUp then ruins.move(-1);safeRender()
        elseif id==b.DPadDown then ruins.move(1);safeRender()
        elseif id==b.DPadLeft then selectPane('City')
        elseif id==b.B then selectPane('Map')
        elseif id==b.A and ruins.mapRect then
            ruins.inspect=true;local m=ruins.mapRect;ui.setCursorPosition(v(m.x+m.w/2,m.y+m.h/2));safeRender()
        end
        return
    end
    if active=='City' then
        if cityInfo.explorer.inspect then if id==b.B or id==b.A then setInspect(false) end;return end
        if id==b.B or id==b.X or id==b.DPadLeft then cityToMap()
        elseif id==b.DPadUp then chooseCity(-1) elseif id==b.DPadDown then chooseCity(1)
        elseif id==b.DPadRight then selectPane('Ruins')
        elseif id==b.LeftShoulder or id==b.RightShoulder then
            local _,_,pages=cityInfo.directory.page(cityInfo.order[cityIndex],seen,1,3)
            cityInfo.directoryPage=math.max(1,math.min(pages+1,cityInfo.directoryPage+(id==b.RightShoulder and 1 or -1)));safeRender()
        elseif id==b.A then setInspect(true) end
        return
    end
    if id==b.B then if city then zoomOut() elseif active=='Map' then selectPane('Journal') else close() end;return end
    if active=='Map' then
        if id==b.A then if city then zoomOut() else zoomIn() end
        elseif id==b.DPadRight and mapAccess and not city then selectPane('City')
        elseif id==b.DPadUp or id==b.DPadLeft then cycleMarker(-1)
        elseif id==b.DPadDown or id==b.DPadRight then cycleMarker(1) end
        return
    end
    if id==b.RightShoulder then switchTab('Completed') elseif id==b.LeftShoulder then switchTab('Active')
    elseif id==b.A then activateTopic() elseif id==b.DPadUp then move(-1) elseif id==b.DPadDown then move(1)
    elseif id==b.DPadLeft then changePage(-1) elseif id==b.DPadRight then changePage(1) end
end
local function key(e)
    -- M is XB77's explicit map shortcut; stock RC1 has no Map action.
    if input.KEY.M and e.code==input.KEY.M and not e.withAlt and not e.withCtrl and not e.withShift and not e.withSuper then
        if mapKeyHeld then return end
        mapKeyHeld=true
        if opened and I.UI.getMode()==ownedMode then
            mapAccess=true; city=false; selectPane('Map')
        elseif I.UI.getMode()==nil then
            open(true)
        end
        return
    end
    if not opened then
        if input.KEY.F10 and e.code==input.KEY.F10 then
            local allowed,reason=canOpen()
            if allowed then diagnostic('F10 diagnostic accepted',false); open()
            else diagnostic('F10 blocked: '..tostring(reason),true) end
        end
        return
    end
    if active=='Journal' and input.KEY.F7 and e.code==input.KEY.F7 then
        local rewards=I.XB77RewardPicker
        if rewards and rewards.collect and rewards.collect(true) then close() end
        return
    end
    if e.code==input.KEY.Y then keyboardY=true;return end
    if e.code==input.KEY.X then keyboardX=true;return end
    if e.code==input.KEY.Escape then dispatch(b.B); return end
    if active=='Ruins' then
        if ruins.inspect then if e.code==input.KEY.Enter then dispatch(b.A) end;return end
        if e.code==input.KEY.Q then dispatch(b.LeftShoulder) elseif e.code==input.KEY.E then dispatch(b.RightShoulder)
        elseif e.code==input.KEY.UpArrow then dispatch(b.DPadUp) elseif e.code==input.KEY.DownArrow then dispatch(b.DPadDown)
        elseif e.code==input.KEY.LeftArrow then dispatch(b.DPadLeft) elseif e.code==input.KEY.Enter then dispatch(b.A) end
        return
    end
    if active=='City' then
        if e.code==input.KEY.Enter then setInspect(not cityInfo.explorer.inspect);return end
        if e.code==input.KEY.Q then dispatch(b.LeftShoulder);return elseif e.code==input.KEY.E then dispatch(b.RightShoulder);return end
        if cityInfo.explorer.inspect then return end
        if e.code==input.KEY.UpArrow then chooseCity(-1) elseif e.code==input.KEY.DownArrow then chooseCity(1) elseif e.code==input.KEY.LeftArrow then cityToMap() elseif e.code==input.KEY.RightArrow then selectPane('Ruins') end
        return
    end
    if active=='Map' then
        if e.code==input.KEY.Enter then dispatch(b.A)
        elseif e.code==input.KEY.RightArrow and mapAccess and not city then selectPane('City')
        elseif e.code==input.KEY.UpArrow or e.code==input.KEY.LeftArrow then cycleMarker(-1)
        elseif e.code==input.KEY.DownArrow or e.code==input.KEY.RightArrow then cycleMarker(1) end
        return
    end
    if e.code==input.KEY.UpArrow then move(-1) elseif e.code==input.KEY.DownArrow then move(1)
    elseif e.code==input.KEY.LeftArrow then changePage(-1) elseif e.code==input.KEY.RightArrow then changePage(1) end
end
local function reset(saved)
    ruins.restore(saved);ruins.inspect=false
    mapRequested=false; mapKeyHeld=false
    cityInfo.explorer.inspect=false;cityInfo.explorer.time=nil;clearHover()
    mapAccess=false;heldButtons={};keyboardY=false;keyboardX=false;cityIndex=1;cityScroll=1;cityInfo.directoryPage=1;ruins.worldOverview=false;questTab="Active"; lists={Active={},Completed={}}; blockedReported=false; destroy(); opened=false; owned=false; state=gate.new(); released=false; holdStart=nil; holdKey=nil; holdDone=false; city=false; focus=nil; pendingRender=false; mapVisible=false; announced=false
    primary=type(saved)=='table' and type(saved.primaryQuest)=='string' and saved.primaryQuest or nil; detail=nil; questCount=0; allQuests={}
    questDirty=false; snapshotValid=false; pageCache=setmetatable({}, {__mode="k"})
    drawnLocation=nil; markerCache=nil; labelCache=nil; entries={}; selected=1; scroll=1; page=1
    ownedMode=nil; nativeJournalRegistered=false; journalRegistrationAttempted=false; inJournalCallback=false; pendingJournalClose=false; journalRequestPending=false; journalRequestedAt=nil
    lastQuestCheck=-math.huge; journalSignature=nil; warmAfter=nil; pendingSave=saved; map,nav=nil,nil; mapFailed=false; seen={towns={},cantons={}}; location=nil; lastTrack=-math.huge
end
local function save()
    if pendingSave and not nav then return {version=1,towns=pendingSave.towns,cantons=pendingSave.cantons,ruins=ruins.seen,primaryQuest=primary} end
    return {version=1,towns=seen.towns,cantons=seen.cantons,ruins=ruins.seen,primaryQuest=primary}
end
return {interfaceName="XB77WorldJournal",interface={isBusy=function() return opened or journalRequestPending or pendingJournalClose end},engineHandlers={onFrame=frame,onControllerButtonPress=press,onKeyPress=key,onKeyRelease=function(e) if e.code==input.KEY.M then mapKeyHeld=false elseif e.code==input.KEY.Y then keyboardY=false elseif e.code==input.KEY.X then keyboardX=false end end,onLoad=reset,onSave=save},eventHandlers={UiModeChanged=function(e) if opened and ownedMode==I.UI.MODE.Interface and I.UI.getMode()~=ownedMode then close() end end}}
