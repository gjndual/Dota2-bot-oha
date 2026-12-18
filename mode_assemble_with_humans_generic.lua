--7.42: the established team_roam callback is the sole Tormentor executor.
-- Do not retain a second five-hero/level gate, random waiting walk, or fabricated
-- kill timestamp. Native reload may call this mode's Think before GetDesire.
function GetDesireHelper()return 0,'shared_tormentor_team_roam_owner'end
function GetDesire()return 0 end
function Think()end
function OnStart()end
function OnEnd()end
