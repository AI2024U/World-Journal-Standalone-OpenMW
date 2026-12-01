-- P24A conservative recorded-journal destination resolver. English only.
local M={}
local names
local prefixes={'i must travel to ','i must go to ','i need to travel to ','i need to go to ',
    'i should travel to ','i should go to ','i must return to ','i need to return to ',
    'i have been told to travel to ','i have been told to go to ','i have been asked to travel to ',
    'travel to ','go to ','return to ',
    'i have to travel to ','i have to go to ','i have to return to ',
    'i am to travel to ','i am to go to ','i am to return to ',
    'i should return to ','i have been asked to go to ','i have been asked to return to ',
    'i must visit ','i need to visit ','i should visit ','visit '}
local function destinations()
    if not names then
        names={}
        local data=require('scripts.xb77.world_journal.discovery_data')
        for name in pairs(data.points) do names[name:lower()]=name end
    end
    return names
end
function M.resolve(q)
    if not q or q.finished or not q.history then return nil end
    local line=q.history[#q.history]
    if type(line)~='string' or #line>8192 then return nil end
    -- Require a standalone, unqualified directive. Never infer from older entries,
    -- mentions, negation, directions relative to a place, or ambiguous clauses.
    line=line:lower():gsub('%s+',' '):match('^%s*(.-)%s*$')
    local last=line:gsub('[%.!]$',''):match('([^%.!?]+)$')
    if not last then return nil end
    last=last:match('^%s*(.-)%s*$')
    -- Questions, quotes, hypotheticals, and conditionals are not supported.
    if line:find('[?";]') or line:find('%f[%a]if%f[%A]') or line:find('%f[%a]unless%f[%A]') or line:find('%f[%a]instead%f[%A]') or line:find('%f[%a]before%f[%A]') or line:find('%f[%a]after%f[%A]') or line:find('%f[%a]until%f[%A]') or line:find('%f[%a]might%f[%A]') then return nil end
    -- Do not resolve conflicting or compound instructions in a single entry.
    local previous=line:gsub('[%.!]$',''):sub(1,-#last-1)
    for _,prefix in ipairs(prefixes) do
        if previous:find(prefix,1,true) then return nil end
    end
    for _,prefix in ipairs(prefixes) do
        if last:sub(1,#prefix)==prefix then
            local name=destinations()[last:sub(#prefix+1)]
            if name then return name,'Journal destination: '..name..' (area)' end
        end
    end
    return nil
end
return M
