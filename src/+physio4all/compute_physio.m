function outputs = compute_physio(runInfo, preprocessOutputs, ...
        example, outputFolder, options)
%COMPUTE_PHYSIO Compute physiological nuisance regressors with PhysIO.

arguments
    runInfo (1,1) struct
    preprocessOutputs (1,1) struct
    example (1,1) struct
    outputFolder {mustBeTextScalar}
    options.Overwrite (1,1) logical = false
end

outputFolder = string(outputFolder);
if options.Overwrite && isfolder(outputFolder)
    rmdir(outputFolder, "s");
end
if ~isfolder(outputFolder)
    mkdir(outputFolder);
end

physioFile = fullfile(outputFolder, "physio.mat");
regressorsFile = fullfile(outputFolder, "multiple_regressors.txt");

if ~isfile(physioFile) || ~isfile(regressorsFile)
    usesTissues = ismember(example.physio.method, ["acompcor", "recordings+acompcor"]);
    usesRecordings = ismember(example.physio.method, ["recordings", "recordings+acompcor"]);
    if usesTissues
        sharedMasks = physio4all.prepare_noise_rois(preprocessOutputs, example.physio);
        % PhysIO writes its final ROIs beside its input masks and names PCA
        % loading maps after them. Keep these diagnostics analysis-specific.
        roiFolder = fullfile(outputFolder, "noise_rois");
        if ~isfolder(roiFolder)
            mkdir(roiFolder);
        end
        prefix = physio4all.cache_key(outputFolder);
        preprocessOutputs.noiseRoiFiles = fullfile(roiFolder, prefix + ["_wm.nii"; "_csf.nii"]);
        for tissue = 1:numel(sharedMasks)
            copyfile(sharedMasks(tissue), preprocessOutputs.noiseRoiFiles(tissue));
        end
    end
    matlabbatch = physio4all.build_physio_batch( ...
        runInfo, preprocessOutputs, example, outputFolder);
    isRecordingExcerpt = usesRecordings && runInfo.nVolumes < runInfo.fullNVolumes;
    if isRecordingExcerpt
        % Synchronize against the complete acquisition, particularly for
        % vendors aligned to its end. Then select the FIRST N scan rows.
        movement = matlabbatch{1}.spm.tools.physio.model.movement.yes;
        matlabbatch{1}.spm.tools.physio.model.movement = struct('no', struct([]));
        matlabbatch{1}.spm.tools.physio.scan_timing.sqpar.Nscans = runInfo.fullNVolumes;
        noiseRois = [];
        if usesTissues
            % PCA and motion describe the excerpt, whereas the recordings
            % must be synchronized against the complete acquisition first.
            noiseRois = matlabbatch{1}.spm.tools.physio.model.noise_rois.yes;
            matlabbatch{1}.spm.tools.physio.model.noise_rois = struct('no', struct([]));
        end
    end
    spm_jobman("run", matlabbatch);
    if isRecordingExcerpt
        finishRecordingExcerpt(physioFile, regressorsFile, movement, ...
            noiseRois, runInfo.nVolumes);
    end
    if usesTissues
        % PhysIO writes PCA loading maps beside its BOLD input. Move these
        % diagnostics into the model output after each extraction.
        moveNoiseLoadingMaps(preprocessOutputs, outputFolder);
    end
end
regressors = readmatrix(regressorsFile);
if size(regressors, 1) ~= runInfo.nVolumes || ...
        any(~isfinite(regressors), "all")
    error("physio4all:InvalidRegressors", ...
        "PhysIO regressors must have one finite row per BOLD volume. " + ...
        "Inspect the inputs and recompute with " + ...
        "OverwriteFrom=""compute_physio"" in the pipeline.");
end

outputs.outputFolder = outputFolder;
outputs.physioFile = string(physioFile);
outputs.regressorsFile = string(regressorsFile);

end

function moveNoiseLoadingMaps(preprocessing, outputFolder)
sourceFolder = fileparts(preprocessing.realignedBoldFile);
destinationFolder = fullfile(outputFolder, "noise_rois");
if ~isfolder(destinationFolder)
    mkdir(destinationFolder);
end
for roiFile = reshape(string(preprocessing.noiseRoiFiles), 1, [])
    [~, roiName] = fileparts(roiFile);
    maps = dir(fullfile(sourceFolder, "pc*_scores_noiseROI_" + roiName + ".nii"));
    for mapIndex = 1:numel(maps)
        movefile(fullfile(maps(mapIndex).folder, maps(mapIndex).name), ...
            fullfile(destinationFolder, maps(mapIndex).name), 'f');
    end
end
end

function finishRecordingExcerpt(physioFile, regressorsFile, movement, noiseRois, nVolumes)
data = load(physioFile, "physio");
physio = data.physio;
physio.model.R = physio.model.R(1:nVolumes, :);
if ~isempty(noiseRois)
    noiseRois.include = true;
    [noiseR, physio.model.noise_rois, physio.verbose] = ...
        tapas_physio_create_noise_rois_regressors(noiseRois, physio.verbose);
    % Match PhysIO's full-run order: recordings, noise ROIs, movement.
    physio.model.R = [physio.model.R, noiseR];
    physio.model.R_column_names = [physio.model.R_column_names, ...
        repmat({'Noise ROIs'}, 1, size(noiseR, 2))];
end
movement.include = true;
movement.file_realignment_parameters = movement.file_realignment_parameters{1};
[motionR, movement] = tapas_physio_create_movement_regressors( ...
    movement, struct('level', 0));
names = [repmat({'Movement'}, 1, movement.order), ...
    repmat({'Motion outliers'}, 1, size(motionR, 2)-movement.order)];
physio.model.R = [physio.model.R, motionR];
physio.model.R_column_names = [physio.model.R_column_names, names];
physio.model.movement = movement;
physio.scan_timing.sqpar.Nscans = nVolumes;
physio.quickCheck.nVolumes = nVolumes;
physio.quickCheck.recordingTiming = "synchronized to full acquisition before selecting first N rows";
R = physio.model.R;
save(physioFile, "physio");
save(regressorsFile, 'R', '-ascii', '-double', '-tabs');
end
