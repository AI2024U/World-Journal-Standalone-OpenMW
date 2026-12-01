-- Validate optional native atlas. Never change save data or other scripts.
local M={}
local function finite(v) return type(v)=='number' and v==v and math.abs(v)<1e9 end
function M.validate(atlas,exists)
    local valid={}
    if type(atlas)~='table' or type(exists)~='function' then return valid end
    for name,a in pairs(atlas) do
        if type(name)=='string' and type(a)=='table' and a.native==true and type(a.asset)=='string'
            and a.asset:match('^local_atlas_p34/area_%d%d%d$') and finite(a.left) and finite(a.top)
            and finite(a.span) and a.span>=8192 and a.span<=8192*16 and type(a.doors)=='table' then
            local ok,present=pcall(exists,'textures/xb77/world_journal/'..a.asset..'.png')
            if ok and present==true then
                local doors={}
                for _,d in ipairs(a.doors) do
                    if type(d)=='table' and finite(d.u) and finite(d.v) and d.u>=0 and d.u<=1 and d.v>=0 and d.v<=1 and type(d.cell)=='string' then
                        doors[#doors+1]={u=d.u,v=d.v,cell=d.cell}
                    end
                end
                valid[name]={native=true,asset=a.asset,left=a.left,top=a.top,span=a.span,doors=doors}
            end
        end
    end
    return valid
end
return M
