-- R3.5 settlement-focused view of the original P34 OpenMW-rendered atlas.
-- Crop offsets are integer source PNG pixels, reviewed against the original maps.
-- No discovery, world map, Vivec canton, or quest data is modified.
local M={}
local crops={
    ["Suran"]={511,908,695,2048},
    ["Ald-ruhn"]={842,714,891,2048},
    ["Caldera"]={1106,567,485,2048},
    ["Sadrith Mora"]={456,739,1309,2048},
    ["Tel Aruhn"]={454,452,425,1536},
    ["Maar Gan"]={553,479,527,1536},
    ["Khuul"]={654,753,388,2048},
    ["Gnisis"]={180,218,1141,2048},
    ["Ald Velothi"]={482,534,501,1536},
    ["Buckmoth Legion Fort"]={490,695,388,1536},
    ["Dagon Fel"]={508,535,546,1536},
    ["Ebonheart"]={410,206,908,2048},
    ["Ghostgate"]={590,444,388,1536},
    ["Gnaar Mok"]={610,678,388,1536},
    ["Hla Oad"]={456,667,388,1536},
    ["Molag Mar"]={1034,542,499,2048},
    ["Moonmoth Legion Fort"]={532,419,388,1536},
    ["Pelagiad"]={415,620,604,2048},
    ["Tel Branora"]={613,312,947,2048},
    ["Tel Fyr"]={412,362,388,1536},
    ["Tel Mora"]={479,625,388,1536},
    ["Tel Vos"]={582,571,388,1536},
    ["Vos"]={667,717,490,2048},
    ["Wolverine Hall"]={416,557,388,1536},
    ["Ahemmusa Camp"]={644,643,314,1536},
    ["Erabenimsun Camp"]={573,591,310,1536},
    ["Urshilaku Camp"]={687,675,317,1536},
    ["Zainab Camp"]={587,702,306,1536},
}
local function starts(s,p) return s:sub(1,#p)==p end
local function localDoor(name,cell)
    local c,n=cell:lower(),name:lower()
    if name=='Tel Fyr' then return starts(c,'tower of tel fyr,') end
    if name=='Wolverine Hall' then return starts(c,'sadrith mora, wolverine hall') and not c:find(": fighter's guild",1,true) end
    -- The Fighter's Guild exterior reference in the broad atlas is a prison marker,
    -- not an entrance. Both guilds use verified Wolverine Hall exterior doors below.
    if name=='Sadrith Mora' and c:find("wolverine hall: fighter's guild",1,true) then return false end
    if name=='Ald-ruhn' and c=='morvayn manor' then return true end
    if name=='Ald Velothi' and starts(c,'fair helas,') then return true end
    if name=='Caldera' and (c:find('mining company',1,true) or c:find('mining guard',1,true) or c:find('slave shack',1,true) or c:find('mining bunkhouse',1,true)) then return false end
    if name=='Gnisis' and (c:find('eggmine',1,true) or c:find('underground stream',1,true)) then return false end
    if name=='Dagon Fel' and (c:find('sorkvild',1,true) or c:find('andre maul',1,true)) then return false end
    if name=='Tel Vos' and c:find('dungeon',1,true) then return false end
    return c==n or starts(c,n..',')
end
function M.pngSize(vfs,path)
    if not vfs or not vfs.open then return nil end
    local f=vfs.open(path);if not f then return nil end
    local ok,b=pcall(function()return f:read(24)end);pcall(function()f:close()end)
    if not ok or type(b)~='string' or #b~=24 or b:sub(1,8)~='\137PNG\r\n\26\n' or b:sub(13,16)~='IHDR' then return nil end
    local function uint(i)local a,b1,c,d=b:byte(i,i+3);return ((a*256+b1)*256+c)*256+d end
    return uint(17),uint(21)
end
-- Actual exterior doors of Wolverine Hall (Morrowind.esm); these lead to
-- its interior hall, then the appropriate guild. Not direct guild doors.
local hall={fighters={148772,27732},mages={148720,28192}}
function M.build(name,a,guilds,vfs)
    local c=crops[name];if not c or not a or not a.native then return nil end
    local x,y,n,N=c[1],c[2],c[3],c[4]
    local path='textures/xb77/world_journal/'..a.asset..'.png'
    local w,h=M.pngSize(vfs,path)
    if w~=N or h~=N or x<0 or y<0 or x+n>N or y+n>N then return nil end
    local f={asset=a.asset,path=path,x=x,y=y,size=n,sourceSize=N,left=a.left+x/N*a.span,top=a.top-y/N*a.span,span=n/N*a.span,doors={},guilds={}}
    for _,d in ipairs(a.doors) do
        local u,v=(d.u*N-x)/n,(d.v*N-y)/n
        if u>=0 and u<=1 and v>=0 and v<=1 and localDoor(name,d.cell) then
            f.doors[#f.doors+1]={u=u,v=v,cell=d.cell,label=d.cell:gsub('^[^,]+, ','')}
        end
    end
    if #f.doors==0 then return nil end
    for _,g in ipairs(guilds or {}) do
        local anchor=nil
        local hp=(name=='Sadrith Mora' or name=='Wolverine Hall') and hall[g.kind] or nil
        if hp then
            local u,v=(hp[1]-f.left)/f.span,(f.top-hp[2])/f.span
            -- Require a matching original exterior hall doorway within 3 world units.
            local best=(3/f.span)^2
            for _,d in ipairs(f.doors) do
                local dist=(u-d.u)^2+(v-d.v)^2
                if d.cell=='Sadrith Mora, Wolverine Hall' and dist<best then anchor=d;best=dist end
            end
        else
            for _,d in ipairs(f.doors) do if d.cell:lower()==g.cell:lower() then anchor=d;break end end
        end
        if anchor then
            f.guilds[#f.guilds+1]={u=anchor.u,v=anchor.v,cell=g.cell,label=g.label..(hp and ' - via Wolverine Hall' or ''),texture=g.texture,kind=g.kind}
        end
    end
    return f
end
-- Non-overlapping badges are displaced from real entrances; their leaders
-- and hover aliases both use the same original, transformed entrance point.
function M.layout(f,ms)
    local badges,hover={},{}
    local shifts={{-45,-36},{45,36},{45,-36},{-45,36},{0,-52},{0,52},{-60,0},{60,0}}
    for _,g in ipairs(f.guilds) do
        local px,py=g.u*ms,g.v*ms;local bx,by=nil,nil
        local best=math.huge
        for _,s in ipairs(shifts) do
            local x=math.max(21,math.min(ms-21,px+s[1]));local y=math.max(21,math.min(ms-21,py+s[2]))
            local score=0
            for _,o in ipairs(badges) do if math.abs(x-o.x)<42 and math.abs(y-o.y)<42 then score=score+1000 end end
            for _,d in ipairs(f.doors) do if math.abs(x-d.u*ms)<21 and math.abs(y-d.v*ms)<21 then score=score+1 end end
            if score<best then bx,by,best=x,y,score end
            if score==0 then break end
        end
        badges[#badges+1]={x=bx,y=by,px=px,py=py,texture=g.texture,kind=g.kind}
        hover[#hover+1]={u=g.u,v=g.v,cell=g.cell,label=g.label,aliasU=bx/ms,aliasV=by/ms,aliasRadius=20/ms}
    end
    for _,d in ipairs(f.doors) do hover[#hover+1]=d end
    return badges,hover
end
return M
