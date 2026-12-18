-- Temporary independent read-only loaders; never retries gameplay grants.
local E=require('bots/FuncLib/systems/log').emit
E('[NORMAL74204_LOADER] phase=begin')
for _,name in ipairs({'ohaitem742state','ohacapabilities74202','ohamap742survey','ohaprobe74203','ohapugnainterface742'})do
 local ok,why=pcall(function()dofile('bots/'..name)end)
 E('[NORMAL74204_LOADER] name='..name..' ok='..tostring(ok)..' why='..tostring(why))
end
