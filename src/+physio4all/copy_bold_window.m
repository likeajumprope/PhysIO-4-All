function copy_bold_window(runInfo,destination,firstVolume)
%COPY_BOLD_WINDOW Copy a contiguous raw-data window before motion estimation.
% Source indices are one-based; no source image headers are modified.
arguments
    runInfo (1,1) struct
    destination (1,1) string
    firstVolume (1,1) double {mustBeInteger,mustBePositive,mustBeFinite} = 1
end
lastVolume = firstVolume+runInfo.nVolumes-1;
if runInfo.nVolumes<1 || lastVolume>runInfo.fullNVolumes
    error('physio4all:InvalidVolumeWindow','Requested window exceeds the source run.');
end
if firstVolume==1 && runInfo.nVolumes==runInfo.fullNVolumes
    copyfile(runInfo.boldFile,destination);
else
    scans = arrayfun(@(k) sprintf('%s,%d',runInfo.boldFile,k), ...
        (firstVolume:lastVolume)',UniformOutput=false);
    spm_file_merge(char(scans),char(destination),0,runInfo.repetitionTime);
end
end
