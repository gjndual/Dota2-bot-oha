-- Team regrouping is owned by push_campaign/skirmish/base defence.
-- Do not let the separate native assembly mode hold a fully ready hero at
-- home while those shared owners have already released it to ordinary play.
-- No action is cleared here; casting, survival and task execution keep their owners.
function GetDesire()return 0 end
