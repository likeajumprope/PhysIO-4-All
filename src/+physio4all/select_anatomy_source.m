function source = select_anatomy_source(runInfo, preprocessing, policy)
%SELECT_ANATOMY_SOURCE Choose the subject T1w or the unsmoothed run mean.
arguments
    runInfo (1,1) struct
    preprocessing (1,1) struct
    policy (1,1) string {mustBeMember(policy, ["preferT1w","meanBOLD"])} = "preferT1w"
end
source = preprocessing.meanBoldFile;
if policy == "preferT1w" && isfield(runInfo, "anatomicalFile") && strlength(runInfo.anatomicalFile) > 0
    source = runInfo.anatomicalFile;
end
end
