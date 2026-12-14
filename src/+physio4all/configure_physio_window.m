function batch = configure_physio_window(batch,runInfo)
%CONFIGURE_PHYSIO_WINDOW Let PhysIO model the retained acquisition directly.
%   Keeps motion and noise ROIs enabled: all regressor blocks are assembled
%   by PhysIO for Nscans retained images, without subsequent row selection.
arguments
    batch (1,1) struct
    runInfo (1,1) struct
end
if runInfo.nVolumes==runInfo.fullNVolumes, return; end
firstVolume = 1;
if isfield(runInfo,'firstVolume'), firstVolume = runInfo.firstVolume; end
discarded = firstVolume-1;
batch.scan_timing.sqpar.Nscans = runInfo.nVolumes;
switch lower(string(batch.log_files.vendor))
    case "bids"
        metadata = jsondecode(fileread(runInfo.scanTimingFile));
        batch.log_files.align_scan = 'first';
        batch.scan_timing.sqpar.Nprep = 0;
        if any(strcmpi(string(metadata.Columns),'trigger'))
            % Preserve measured triggers: PhysIO excludes the dummy events.
            batch.scan_timing.sqpar.Ndummies = discarded;
        else
            % fastfmri has no triggers. Use the JSON's StartTime plus the
            % explicit offset, and count nominal scans from the new origin.
            offset = batch.log_files.relative_start_acquisition;
            if isempty(offset), offset = 0; end
            batch.log_files.relative_start_acquisition = ...
                offset + discarded*runInfo.repetitionTime;
            batch.scan_timing.sync = struct('nominal',struct([]));
            batch.scan_timing.sqpar.Ndummies = 0;
        end
    case "siemens_tics"
        % The Info log supplies actual scan events on the physiology clock.
        % Select those events inside PhysIO rather than shifting that clock.
        header = fileread(runInfo.scanTimingFile);
        count = regexp(header,'(?m)^NumVolumes\s*=\s*(\d+)','tokens','once');
        if isempty(count) || str2double(count{1})<runInfo.fullNVolumes
            error('physio4all:ScanTimingVolumeCount', ...
                'Siemens Info log must report at least the full BOLD volume count.');
        end
        preparation = 0;
        if strcmpi(batch.log_files.align_scan,'last')
            preparation = str2double(count{1})-runInfo.fullNVolumes;
        end
        batch.scan_timing.sqpar.Nprep = preparation+discarded;
        batch.scan_timing.sqpar.Ndummies = 0;
    otherwise
        error('physio4all:UnsupportedRecordingWindow', ...
            'Retained-window synchronization is not configured for vendor %s.', ...
            batch.log_files.vendor);
end
end
