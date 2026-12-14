function runInfo = select_volume_window(runInfo,dummyVolumes,options)
%SELECT_VOLUME_WINDOW Select stored BOLD volumes for every pipeline stage.
%   Dummy volumes count images present at the start of the source NIfTI,
%   not scanner preparation volumes already omitted from that file.
arguments
    runInfo (1,1) struct
    dummyVolumes (1,1) double {mustBeInteger,mustBeNonnegative,mustBeFinite} = 0
    options.QuickCheck (1,1) logical = false
    options.QuickCheckVolumes (1,1) double {mustBeInteger,mustBePositive,mustBeFinite} = 100
end
if dummyVolumes>=runInfo.fullNVolumes
    error('physio4all:NoRetainedVolumes','Dummy count must leave at least one volume.');
end
runInfo.dummyVolumes = dummyVolumes;
runInfo.firstVolume = dummyVolumes+1;
runInfo.nVolumes = runInfo.fullNVolumes-dummyVolumes;
if options.QuickCheck
    runInfo.nVolumes = min(runInfo.nVolumes,options.QuickCheckVolumes);
end
runInfo.lastVolume = dummyVolumes+runInfo.nVolumes;
runInfo.scanStartOffsetSeconds = dummyVolumes*runInfo.repetitionTime;
end
