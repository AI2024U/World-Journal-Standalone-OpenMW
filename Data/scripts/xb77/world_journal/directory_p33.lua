-- Read-only directory based on the existing Morrowind CELL catalog.
local M={}
local discovery=require('scripts.xb77.world_journal.discovery_data')
local patterns={'guild of fighters','guild of mages','mages guild','fighters guild','thieves guild','tradehouse','cornerclub','pawnbroker','alchemist','apothecary','bookseller','clothier','smith','trader','enchanter','healer','temple','inn','tavern','general goods','weaponsmith','outpost','silt strider','dock'}
local forbidden={'secret','hidden','private','storage','basement','bedroom','vault','prison','underworks','canalworks','quarters','tomb','cave','house','residence','warehouse'}
-- tradehouse is a public service; plain house is not an exclusion substring.
local function matchWord(s,w) return s:find('%f[%a]'..w..'%f[%A]')~=nil end
local function label(s) return (s:gsub('(%a)([%w]*)',function(a,b)return a:upper()..b end)) end
local rows={}
for cell,owner in pairs(discovery.interiors) do
    local suffix=cell:match('^[^,]+,%s*(.+)$')
    if suffix then
        local ok=false
        for _,word in ipairs(patterns) do if matchWord(suffix,word) then ok=true;break end end
        for _,word in ipairs(forbidden) do if matchWord(suffix,word) then ok=false;break end end
        if ok then rows[owner]=rows[owner] or {}; rows[owner][#rows[owner]+1]=label(suffix) end
    end
end
for _,list in pairs(rows) do table.sort(list) end
function M.list(name,seen)
    if not seen or not seen.towns or seen.towns[name]~=true then return {} end
    return rows[name] or {}
end
function M.page(name,seen,index,limit)
    local list=M.list(name,seen);limit=math.max(1,limit or 5)
    local count=math.max(1,math.ceil(#list/limit));index=math.max(1,math.min(count,index or 1))
    local out={};for i=(index-1)*limit+1,math.min(index*limit,#list) do out[#out+1]=list[i] end
    return out,index,count,#list
end
return M
