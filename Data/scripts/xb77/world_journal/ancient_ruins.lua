-- P31: independent Ancient Ruins registry, selection and save-local discovery.
-- Entrance coordinates from the original-goty-hd Morrowind.esm-derived catalog.
local M={groups={'Dwemer Ruins','Daedric Ruins','Strongholds'},icons={'ruin_dwemer','ruin_daedric','ruin_propylon'},entries={{},{},{}},byName={},seen={},category=1,index=1,scroll=1}
local rows={
{"Aleft",-55972,13431,1},
{"Arkngthand",3553,-15807,1},
{"Arkngthunch-Sturdumz",-103975,117215,1},
{"Bthanchend",-12009,88253,1},
{"Bthuand",35968,128960,1},
{"Bthungthumz",-36134,134019,1},
{"Dagoth Ur",19020,70382,1},
{"Druscashti",-45786,140863,1},
{"Endusal",14439,61247,1},
{"Galom Daeus",68405,6208,1},
{"Mzahnch",71171,-74446,1},
{"Mzanchend",77885,20058,1},
{"Mzuleft",54117,175796,1},
{"Nchardahrk",65154,165823,1},
{"Nchardumz",127039,-38102,1},
{"Nchuleft",65973,104211,1},
{"Nchuleftingth",86516,-17961,1},
{"Nchurdamz",142624,-45440,1},
{"Odrosal",26300,60943,1},
{"Tureynulal",33264,74805,1},
{"Vemynal",3412,87635,1},
{"Addadshashanammu",-64776,6366,2},
{"Ald Daedroth",94553,167771,2},
{"Ald Sotha",55454,-72746,2},
{"Almurbalarammi",133142,-68767,2},
{"Ashalmawia",-76279,124863,2},
{"Ashalmimilkala",-63540,-9505,2},
{"Ashunartes",30294,-21918,2},
{"Ashurnibibi",-56083,-29913,2},
{"Assalkushalit",20450,92973,2},
{"Assarnatamat",4681,5447,2},
{"Assurdirapal",597,173764,2},
{"Assurnabitashpi",-35110,150263,2},
{"Bal Fell",73328,-96524,2},
{"Bal Ur",51972,-37119,2},
{"Dushariran",-49771,80506,2},
{"Ebernanit",4109,143231,2},
{"Esutanamus",118281,93674,2},
{"Kaushtarari",150042,6825,2},
{"Kushtashpi",78628,135206,2},
{"Maelkashishi",-43037,108706,2},
{"Onnissiralis",-2181,183173,2},
{"Ramimilk",-3642,37437,2},
{"Shashpilamat",142547,-34577,2},
{"Tusenend",117677,-9355,2},
{"Ularradallaku",11627,68846,2},
{"Yansirramus",103955,38081,2},
{"Yasammidan",-118403,116192,2},
{"Zaintiraris",105587,-75372,2},
{"Zergonipal",45034,127074,2},
{"Andasreth",-67571,47485,3},
{"Berandas",-78397,76484,3},
{"Falasmaryon",-10791,126775,3},
{"Falensarano",75264,52736,3},
{"Hlormaren",-46389,-4683,3},
{"Indoranyon",118706,77365,3},
{"Marandus",37825,-21487,3},
{"Rotheran",54621,152996,3},
{"Telasero",77117,-54004,3},
{"Valenvaryon",-2390,153628,3},
}
for _,r in ipairs(rows) do
 local e={name=r[1],x=r[2],y=r[3],category=r[4]};local list=M.entries[e.category];list[#list+1]=e;e.index=#list;M.byName[e.name]=e
end
function M.restore(saved)
 M.seen={};M.category=1;M.index=1;M.scroll=1
 if type(saved)=='table' and type(saved.ruins)=='table' then for n in pairs(M.byName) do if saved.ruins[n]==true then M.seen[n]=true end end end
end
function M.record(cell,pos)
 if not cell then return false end
 local name=(cell.name or ''):lower();local exterior=cell.isExterior
 if exterior and cell.worldSpaceId~='sys::default' then return false end
 for _,r in ipairs(rows) do
  local n=r[1];local low=n:lower()
  if not M.seen[n] then
   local named=name==low or name:sub(1,#low+1)==low..','
   local near=exterior and pos and type(pos.x)=='number' and type(pos.y)=='number' and ((pos.x-r[2])^2+(pos.y-r[3])^2<=1400^2)
   if named or near then M.seen[n]=true;return true end
  end
 end
 return false
end
function M.choose(i)
 local list=M.entries[M.category];M.index=math.max(1,math.min(#list,i))
 if M.index<M.scroll then M.scroll=M.index end
 if M.index>M.scroll+9 then M.scroll=M.index-9 end
end
function M.move(delta) M.choose(M.index+delta) end
function M.setCategory(i) M.category=(i-1)%3+1;M.index=1;M.scroll=1 end
function M.select(e) if e and M.seen[e.name] then if M.category~=e.category then M.setCategory(e.category) end;M.choose(e.index) end end
function M.current() return M.entries[M.category][M.index] end
-- Keep map icons at real anchor points. When close together, show only one at overview scale, selected entry wins; the list remains fully accessible.
function M.markers(bounds,span)
 local out={};local function add(e)
  if not e or not M.seen[e.name] then return end
  local u=(e.x-bounds.left)/bounds.span;local v=(bounds.top-e.y)/bounds.span
  if u<0 or u>1 or v<0 or v>1 then return end
  for _,p in ipairs(out) do if ((p.u-u)*span)^2+((p.v-v)*span)^2<44^2 then return end end
  out[#out+1]={entry=e,u=u,v=v}
 end
 add(M.current());for _,list in ipairs(M.entries) do for _,e in ipairs(list) do if e~=M.current() then add(e) end end end
 return out
end
return M
