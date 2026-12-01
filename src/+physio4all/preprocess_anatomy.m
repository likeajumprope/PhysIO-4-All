function anatomy = preprocess_anatomy(anatomicalFile, subjectFolder, preprocessing, overwrite)
%PREPROCESS_ANATOMY Segment a T1w or the run mean and establish image geometry.
%   T1w maps can be shared across runs. Mean-EPI maps belong to one run.

arguments
    anatomicalFile (1,1) string
    subjectFolder (1,1) string
    preprocessing (1,1) struct
    overwrite (1,1) logical
end
useMean = anatomicalFile == preprocessing.meanBoldFile;
name = "T1w";
if useMean
    name = "meanBOLD";
end
anatomy.sourceType = name;
anatomy.sourceFile = anatomicalFile;
batch = segmentationBatch(anatomicalFile);
if useMean
    folder = fullfile(preprocessing.outputFolder, "seg-meanBOLD");
else
    folder = fullfile(subjectFolder, "anat", "seg-T1w");
end
inputs.source = physio4all.input_signature(anatomicalFile);
inputs.template = physio4all.input_signature(fullfile(spm('Dir'), 'tpm', 'TPM.nii'));
settings = batch{1}.spm.spatial.preproc;
settings.channel = rmfield(settings.channel, 'vols'); % Source belongs to inputs.
anatomy = physio4all.run_stage(folder, settings, inputs, overwrite, ...
    @(force) segmentSource(anatomy, batch, folder, force));
if useMean
    % Segmentation leaves the tissue maps on the source grid.
    anatomy.sourceToBold = eye(4);
    anatomy.transformFile = "";
else
    anatomy = registerT1(anatomy, preprocessing, overwrite);
end

% SPM stores a source-world to template-world affine in the segmentation.
% Keep its nearest proper rotation; anchor the rigid frame at the native
% point that the full affine maps to MNI [0 0 0].
segment = load(anatomy.segmentationFile, "Affine");
affine = segment.Affine / anatomy.sourceToBold;
[u,~,v] = svd(affine(1:3,1:3));
rotation = u * diag([1 1 sign(det(u*v'))]) * v';
origin = affine \ [0;0;0;1];
anatomy.boldToDisplay = [rotation, -rotation*origin(1:3); 0 0 0 1];

% The report background and SPM results must use the same mm coordinates.
% Change a copy of the small mean image's header; no voxel interpolation.
displayKey = physio4all.cache_key(anatomy.boldToDisplay);
displayFolder = fullfile(preprocessing.outputFolder, "coreg");
if ~isfolder(displayFolder)
    mkdir(displayFolder);
end
anatomy.displayMean = fullfile(displayFolder, displayKey + "_mean.nii");
if ~isfile(anatomy.displayMean)
    pending = string(tempname(displayFolder)) + ".nii";
    copyfile(preprocessing.meanBoldFile, pending);
    mat = spm_get_space(char(pending));
    spm_get_space(char(pending), anatomy.boldToDisplay * mat);
    movefile(pending, anatomy.displayMean, 'f');
end
end

function anatomy = segmentSource(anatomy, batch, folder, force)
name = anatomy.sourceType;
anatomy.tissueFiles = fullfile(folder, ["c2"; "c3"] + name + ".nii");
anatomy.biasCorrectedFile = fullfile(folder, "m" + name + ".nii");
anatomy.segmentationFile = fullfile(folder, name + "_seg8.mat");
required = [anatomy.tissueFiles; anatomy.biasCorrectedFile; anatomy.segmentationFile];
if ~force && all(isfile(required))
    fprintf('Reusing native WM/CSF probability maps: %s\n', folder);
    return
end
% SPM writes next to the input image and records its location in seg8.mat.
% Use a copy at a stable path, including when the source is a run mean.
if ~isfolder(folder)
    mkdir(folder);
end
field = fullfile(folder, "y_" + name + ".nii");
if isfile(field)
    delete(field); % Derived from the segmentation being replaced.
end
sourceCopy = fullfile(folder, name + ".nii");
copyfile(anatomy.sourceFile, sourceCopy, 'f');
batch{1}.spm.spatial.preproc.channel.vols = cellstr(sourceCopy);
fprintf('Segmenting %s: %s\n', name, anatomy.sourceFile);
spm_jobman('run', batch);
if ~all(isfile(required))
    error("physio4all:IncompleteSegmentation", "Missing segmentation products in %s.", folder);
end
end

function anatomy = registerT1(anatomy, preprocessing, overwrite)
anatomy.biasCorrectedT1 = anatomy.biasCorrectedFile;
% BOLD realignment only registers volumes within a run. Estimate the
% between-modality transform from the whole bias-corrected T1. spm_coreg
% returns parameters without modifying the shared anatomical headers.
estimate = spm_get_defaults('coreg.estimate');
registration.t1 = physio4all.input_signature(anatomy.biasCorrectedT1);
registration.reference = physio4all.input_signature(preprocessing.meanBoldFile);
registration.settings = estimate;
coregFolder = fullfile(preprocessing.outputFolder, "coreg");
if ~isfolder(coregFolder)
    mkdir(coregFolder);
end
anatomy.transformFile = fullfile(coregFolder, physio4all.cache_key(registration) + ".mat");
if isfile(anatomy.transformFile) && ~overwrite
    fprintf('Reusing T1w-to-mean-BOLD transform: %s\n', anatomy.transformFile);
else
    parameters = spm_coreg(char(preprocessing.meanBoldFile), char(anatomy.biasCorrectedT1), estimate);
    % SPM estimates reference-to-source parameters. Invert for mapping
    % T1 world coordinates into BOLD world coordinates (see spm_run_coreg).
    t1ToBold = spm_matrix(parameters) \ eye(4);
    pending = string(tempname(coregFolder)) + ".mat";
    save(pending, "t1ToBold", "registration");
    movefile(pending, anatomy.transformFile, 'f');
end
% A small view on the mean-BOLD grid makes alignment inspectable while the
% original high-resolution T1 and its subject-space header remain reusable.
anatomy.alignedT1 = replace(anatomy.transformFile, ".mat", "_T1w.nii");
transform = load(anatomy.transformFile, "t1ToBold");
anatomy.sourceToBold = transform.t1ToBold;
if ~isfile(anatomy.alignedT1) || overwrite
    source = spm_vol(char(anatomy.biasCorrectedT1));
    source.mat = transform.t1ToBold * source.mat;
    ref = spm_vol(char(preprocessing.meanBoldFile));
    pending = string(tempname(coregFolder)) + ".nii";
    output = struct('fname', char(pending), 'dim', ref.dim, 'mat', ref.mat, ...
        'dt', [spm_type('float32') 0], 'pinfo', [1;0;0]);
    spm_imcalc(source, output, 'i1', {0,0,1,'float32'});
    movefile(pending, anatomy.alignedT1, 'f');
end
end

function batch = segmentationBatch(anatomicalFile)
tpmFile = fullfile(spm('Dir'), 'tpm', 'TPM.nii');
segment.channel.vols = cellstr(anatomicalFile);
segment.channel.biasreg = 0.001;
segment.channel.biasfwhm = 60;
% Save the bias-corrected T1w and native c2 (WM) and c3 (CSF) posteriors.
segment.channel.write = [0 1];
gaussians = [1 1 2 3 4 2];
for tissue = 1:6
    segment.tissue(tissue).tpm = {sprintf('%s,%d', tpmFile, tissue)};
    segment.tissue(tissue).ngaus = gaussians(tissue);
    segment.tissue(tissue).native = [ismember(tissue, [2 3]) 0];
    segment.tissue(tissue).warped = [0 0];
end
segment.warp.mrf = 1;
segment.warp.cleanup = 1;
segment.warp.reg = [0 0.001 0.5 0.05 0.2];
segment.warp.affreg = 'mni';
segment.warp.fwhm = 0;
segment.warp.samp = 3;
segment.warp.write = [0 0];
batch{1}.spm.spatial.preproc = segment;
end
