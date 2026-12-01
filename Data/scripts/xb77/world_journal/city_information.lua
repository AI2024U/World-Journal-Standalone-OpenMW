-- P26: actual original Morrowind CELL names; no quest spoilers.
local M={}
M.order={"Vivec","Balmora","Suran","Ald-ruhn","Seyda Neen","Caldera","Sadrith Mora","Tel Aruhn","Maar Gan","Khuul","Gnisis","Ald Velothi","Buckmoth Legion Fort","Dagon Fel","Ebonheart","Ghostgate","Gnaar Mok","Hla Oad","Molag Mar","Moonmoth Legion Fort","Pelagiad","Tel Branora","Tel Fyr","Tel Mora","Tel Vos","Vos","Wolverine Hall","Ahemmusa Camp","Erabenimsun Camp","Urshilaku Camp","Zainab Camp"}
M.entries={
  ["Vivec"]={description="The holy city of the Tribunal. Great cantons are linked by canals and bridges; the Temple and Foreign Quarter are centers of worship and trade.", landmarks={"Guild of Fighters","Guild of Mages","High Fane","Hall of Justice"}},
  ["Balmora"]={description="A House Hlaalu town along the Odai River, with guild halls, merchants, trainers and a silt strider landing.", landmarks={"Guild of Fighters","Guild of Mages","South Wall Cornerclub","Hlaalu Council Manor"}},
  ["Suran"]={description="A House Hlaalu settlement on Lake Masobi. Traders, a temple and silt strider travel serve the surrounding farmlands.", landmarks={"Suran Temple","Suran Tradehouse","Garothmuk gro-Muzgub: Smith","Ralds Oril: Trader"}},
  ["Ald-ruhn"]={description="A House Redoran stronghold dominated by Skar, the giant shell sheltering the Manor District. Guild halls and traders serve the Ashlands.", landmarks={"Guild of Fighters","Guild of Mages","Manor District","Redoran Council Hall"}},
  ["Seyda Neen"]={description="An Imperial port on the Bitter Coast. Census and Excise processes arrivals; Arrille trades supplies and offers services upstairs. The lighthouse guides ships, and Darvame Hleran operates the silt strider.", landmarks={"Arrille's Tradehouse", "Census and Excise Office", "Census and Excise Warehouse", "Grand Pharos Lighthouse", "Silt Strider service", "Arrival dock and local residences"}},
  ["Caldera"]={description="An Imperial mining town near the West Gash, with merchants and a Mages Guild hall.", landmarks={"Guild of Mages","Verick Gemain: Trader"}},
  ["Sadrith Mora"]={description="A Telvanni town of mushroom towers, markets and harbor facilities.", landmarks={"Dirty Muriel's Cornerclub","Gateway Inn","Gateway Inn: North Wing","Gateway Inn: South Wing"}},
  ["Tel Aruhn"]={description="A Telvanni settlement centered on a mushroom tower and trade.", landmarks={"Aryne Telnim: Smith","Ferele Athram: Trader"}},
  ["Maar Gan"]={description="A Redoran settlement in the Ashlands with a notable Tribunal shrine.", landmarks={"Andus Tradehouse"}},
  ["Khuul"]={description="A fishing village on the northwestern coast with boat and silt strider travel.", landmarks={"Thongar's Tradehouse"}},
  ["Gnisis"]={description="A northern settlement with a temple, fort and nearby egg mine.", landmarks={"Temple","Fort Darius","Madach Tradehouse"}},
  ["Ald Velothi"]={description="A small coastal settlement in the West Gash.", landmarks={}},
  ["Buckmoth Legion Fort"]={description="An Imperial Legion fort near Ald-ruhn.", landmarks={}},
  ["Dagon Fel"]={description="A remote fishing settlement in the Sheogorad region.", landmarks={"Heifnir: Trader"}},
  ["Ebonheart"]={description="An Imperial administrative and harbor settlement south of Vivec.", landmarks={"Grand Council Chambers","Grand Council Chambers Tower"}},
  ["Ghostgate"]={description="A fortified Temple settlement at the approach to Red Mountain.", landmarks={"Temple"}},
  ["Gnaar Mok"]={description="A fishing village on the Bitter Coast.", landmarks={}},
  ["Hla Oad"]={description="A small Bitter Coast harbor village.", landmarks={}},
  ["Molag Mar"]={description="A Temple settlement in the southeastern Molag Amur region.", landmarks={"Temple","Saetring the Nord: Smith","Vasesius Viciulus: Trader"}},
  ["Moonmoth Legion Fort"]={description="An Imperial Legion fort east of Balmora.", landmarks={}},
  ["Pelagiad"]={description="An Imperial fort and village in the Ascadian Isles.", landmarks={"Fort Pelagiad","Mebestien Ence: Trader"}},
  ["Tel Branora"]={description="A Telvanni island settlement in the southeast.", landmarks={"Fadase Selvayn: Trader","Sethan's Tradehouse"}},
  ["Tel Fyr"]={description="A remote Telvanni tower on an island near the eastern coast.", landmarks={}},
  ["Tel Mora"]={description="A Telvanni settlement in the northeast.", landmarks={"Berwen: Trader","Radras: Smith"}},
  ["Tel Vos"]={description="A Telvanni stronghold near Vos, combining Imperial and Telvanni architecture.", landmarks={}},
  ["Vos"]={description="A farming settlement near Tel Vos.", landmarks={"Varo Tradehouse","Varo Tradehouse Entrance","Varo Tradehouse Storage"}},
  ["Wolverine Hall"]={description="An Imperial fort adjoining Sadrith Mora, with guild facilities.", landmarks={}},
}
for _,name in ipairs({'Ahemmusa Camp','Erabenimsun Camp','Urshilaku Camp','Zainab Camp'}) do
    M.entries[name]={description='Ashlander settlement. The recorded exterior cells are available after discovery.',landmarks={}}
end
function M.isCity(name) return M.entries[name]~=nil end
function M.visible(seen,name) return M.isCity(name) and seen and seen.towns and seen.towns[name]==true end
-- Longest names first (Tel Mora / Mora etc.); no substring matching inside words.
local nameOrder={};for _,name in ipairs(M.order) do nameOrder[#nameOrder+1]=name end
table.sort(nameOrder,function(a,b)return #a>#b end)
local cache={};local nCache=0
function M.highlight(raw,reset,blue)
    if type(raw)~='string' then return raw end
    local key=reset..blue..raw
    if cache[key] then return cache[key] end
    local lower=raw:lower();local out={};local pos=1
    while pos<=#raw do
        local first,last=nil,nil
        for _,name in ipairs(nameOrder) do
            local a,b=lower:find(name:lower(),pos,true)
            while a and (raw:sub(a-1,a-1):match('[%w_]') or raw:sub(b+1,b+1):match('[%w_]')) do
                a,b=lower:find(name:lower(),b+1,true)
            end
            if a and (not first or a<first or (a==first and b>last)) then first,last=a,b end
        end
        if not first then out[#out+1]=raw:sub(pos):gsub('#','##');break end
        out[#out+1]=raw:sub(pos,first-1):gsub('#','##')
        out[#out+1]=blue..raw:sub(first,last)..reset
        pos=last+1
    end
    local value=table.concat(out)
    if nCache>=256 then cache={};nCache=0 end
    cache[key]=value;nCache=nCache+1;return value
end
return M
