-- Submit native skill XP in threshold-sized chunks; persist uncredited balance.
local M={}
function M.step(r,read,requirement,apply,now)
    r.remaining=r.remaining or {};r.credited=r.credited or {}
    for _,id in ipairs(r.chosen) do
        if not r.credited[id] then
            local base,p=read(id)
            if type(base)~='number' or type(p)~='number' or base~=base or p~=p then return 'blocked','invalid stat' end
            local f=r.inFlight
            if f then
                if f.id~=id then return 'blocked','receipt order mismatch' end
                if base>f.base or (base==f.base and p>f.progress+1e-9) then
                    r.remaining[id]=math.max(0,r.remaining[id]-f.amount);r.inFlight=nil
                    if r.remaining[id]<=1e-7 then r.credited[id]=true end
                    return 'working'
                end
                if now>=f.at and now-f.at<2 then return 'waiting' end
                return 'blocked','native XP update not observed; receipt retained'
            end
            if base>=100 then r.credited[id]=true;r.remaining[id]=0;return 'working' end
            local req=requirement(id)
            if type(req)~='number' or req<=0 or req~=req or req==math.huge then return 'blocked','invalid requirement' end
            if r.remaining[id]==nil then r.remaining[id]=r.flat+r.rate*req end
            if r.remaining[id]<=1e-7 then r.credited[id]=true;return 'working' end
            local amount=math.min(r.remaining[id],math.max(.00001,(1-math.max(0,math.min(1,p)))*req+.00001))
            r.inFlight={id=id,base=base,progress=p,amount=amount,at=now}
            apply(id,amount)
            return 'working'
        end
    end
    return 'done'
end
return M
