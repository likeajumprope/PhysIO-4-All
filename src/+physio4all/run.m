function results = run(exampleID, options)
%RUN Execute selected stages of a PhysIO-4-All example.

arguments
    exampleID {mustBeTextScalar}
    options.Subject {mustBeTextScalar} = ""
    options.Run (1,1) {mustBeNumeric, mustBeInteger, mustBePositive, mustBeReal} = 1
    options.Preproc {mustBeTextScalar} = "preproc-001"
    options.GLM {mustBeTextScalar} = "glm-001"
    options.Assess {mustBeTextScalar} = "assess-001"
    options.Model {mustBeTextScalar} = ""
    options.Stages {mustBeText} = ...
        ["preprocess", "compute_physio", "fit_glm", "assess_physio"]
    options.DataRoot {mustBeTextScalar} = ""
    options.WorkRoot {mustBeTextScalar} = ""
    options.DerivativesRoot {mustBeTextScalar} = ""
    options.OverwriteFrom {mustBeTextScalar} = "none"
    options.QuickCheck (1,1) logical = false
    options.QuickCheckVolumes (1,1) double {mustBeInteger, mustBePositive, mustBeFinite} = 100
    options.DummyVolumes (1,1) double {mustBeInteger, mustBeNonnegative, mustBeFinite} = 0
    options.QuickCheckDummyVolumes (1,1) double {mustBeInteger, mustBeNonnegative, mustBeFinite} = 0
    options.EnableDiary (1,1) logical = true
    options.LogFile {mustBeTextScalar} = ""
    options.ComputeTsnrGains (1,1) logical
    options.NormalizeMaps (1,1) logical = false
    options.Verbose (1,1) logical = true
end

if options.QuickCheckDummyVolumes>0 && ~options.QuickCheck
    error("physio4all:QuickCheckDummyVolumes", ...
        "QuickCheckDummyVolumes requires QuickCheck=true; use DummyVolumes for full runs.");
end
if options.DummyVolumes>0 && options.QuickCheckDummyVolumes>0 && ...
        options.DummyVolumes~=options.QuickCheckDummyVolumes
    error("physio4all:ConflictingDummyVolumes", ...
        "DummyVolumes and QuickCheckDummyVolumes must agree when both are supplied.");
end
dummyVolumes = max(options.DummyVolumes,options.QuickCheckDummyVolumes);

example = physio4all.get_example(exampleID);
model = physio4all.get_model(example, options.Model);
example = physio4all.configure_model(example, model, options.Preproc, options.GLM, options.Assess);
if ~isfield(options, "ComputeTsnrGains")
    options.ComputeTsnrGains = example.assessment.computeTsnrGains;
end
subjectID = string(options.Subject);
if strlength(subjectID) == 0
    subjectID = example.defaultSubject;
end

dataRoot = resolveRoot(options.DataRoot, example.repoRoot, "data");
workRoot = resolveRoot(options.WorkRoot, example.repoRoot, "work");
derivativesRoot = resolveRoot( ...
    options.DerivativesRoot, example.repoRoot, "derivatives");
runLabel = sprintf("run-%02d", options.Run);
if options.QuickCheck
    runLabel = string(runLabel) + sprintf("_quickcheck-%04d", options.QuickCheckVolumes);
end
if dummyVolumes>0
    runLabel = string(runLabel) + sprintf("_dummy-%04d",dummyVolumes);
end
preprocID = example.preprocessing.id;
physioID = preprocID + "_" + model.id;
glmID = physioID + "_" + example.glm.id;
assessmentID = glmID + "_" + example.assessment.id;
workFolder = fullfile(workRoot, example.id, subjectID, runLabel, "preproc", preprocID);
derivativeRunFolder = fullfile(derivativesRoot, example.id, subjectID, runLabel);
preprocessFolder = fullfile(derivativeRunFolder, "preproc", preprocID);
physioFolder = fullfile(derivativeRunFolder, "physio", physioID);
glmFolder = fullfile(derivativeRunFolder, "glm", glmID);
assessmentFolder = fullfile(derivativeRunFolder, "assessment", assessmentID);

plan = physio4all.plan_stages(options.Stages, options.OverwriteFrom);
if options.NormalizeMaps && ~plan.required(4)
    error("physio4all:NormalizationStage", ...
        "NormalizeMaps requires the assess_physio stage, where contrasts are created.");
end

% Runs and models share a subject's segmentation. Only one writer may
% replace shared products at a time, including during an explicit overwrite.
subjectFolder = fullfile(derivativesRoot, example.id, subjectID);
lockFolder = fullfile(subjectFolder, ".physio4all-running");
[locked, message, id] = mkdir(lockFolder);
if ~locked || ~isempty(id)
    error("physio4all:SubjectBusy", "Cannot acquire %s: %s", lockFolder, message);
end
unlock = onCleanup(@() rmdir(lockFolder));

logFile = string(options.LogFile);
if options.EnableDiary
    if strlength(logFile) == 0
        logFile = physio4all.get_log_file( ...
            derivativeRunFolder, subjectID, options.Run, model.id);
    end
    logFolder = fileparts(logFile);
    if ~isfolder(logFolder)
        mkdir(logFolder);
    end
    diary(char(logFile));
    diaryCleanup = onCleanup(@stopDiary);
    fprintf("\n=== Pipeline invocation started: %s ===\n", ...
        char(datetime("now")));
else
    logFile = "";
end

initializeDependencies(example.repoRoot);

runInfo = physio4all.resolve_files( ...
    example, subjectID, options.Run, dataRoot);
runInfo = physio4all.select_volume_window(runInfo,dummyVolumes, ...
    QuickCheck=options.QuickCheck,QuickCheckVolumes=options.QuickCheckVolumes);
if options.Verbose
    fprintf("\n=== PhysIO-4-All: %s / %s / %s ===\n", ...
        example.id, subjectID, runLabel);
    fprintf("Model: %s (%s)\n", model.id, model.name);
    fprintf("BOLD: %s\n", runInfo.boldFile);
    fprintf("Volumes: %d, TR: %.3f s, physical/PhysIO slices: %d/%d\n", ...
        runInfo.nVolumes, runInfo.repetitionTime, ...
        runInfo.nSlices, runInfo.physioNSlices);
    fprintf("Source volumes: %d-%d of %d; discarded: %d (%.6f s)\n", ...
        runInfo.firstVolume, runInfo.lastVolume, runInfo.fullNVolumes, ...
        runInfo.dummyVolumes, runInfo.scanStartOffsetSeconds);
end

if plan.required(1)
    preprocInputs.bold = physio4all.input_signature(runInfo.boldFile, runInfo.datasetRoot);
    preprocInputs.json = physio4all.input_signature(runInfo.boldJsonFile, runInfo.datasetRoot);
    preprocInputs.nVolumes = runInfo.nVolumes;
    if dummyVolumes>0
        preprocInputs.firstVolume = runInfo.firstVolume;
    end
    preprocInputs.spm = string(spm('Version'));
    preprocessOutputs = physio4all.run_stage(preprocessFolder, example.preprocessing, ...
        preprocInputs, plan.overwrite(1), @(force) physio4all.preprocess( ...
        runInfo, example, workFolder, preprocessFolder, Overwrite=force, ...
        SmoothingFwhm=example.preprocessing.smoothingFwhm));
    source = physio4all.select_anatomy_source(runInfo, preprocessOutputs, example.preprocessing.anatomySource);
    preprocessOutputs.anatomy = physio4all.preprocess_anatomy( ...
        source, subjectFolder, preprocessOutputs, plan.overwrite(1));
end

if plan.required(2)
    physioSignature.cardiac = physio4all.input_signature(runInfo.cardiacFile, runInfo.datasetRoot);
    physioSignature.respiration = physio4all.input_signature(runInfo.respirationFile, runInfo.datasetRoot);
    physioSignature.timing = physio4all.input_signature(runInfo.scanTimingFile, runInfo.datasetRoot);
    physioSignature.preprocessing = physio4all.input_signature(preprocessOutputs.checkpointFile);
    if runInfo.nVolumes<runInfo.fullNVolumes && ...
            ismember(example.physio.method,["recordings","recordings+acompcor"])
        physioSignature.windowTiming = "physio-native-v1";
    end
    if dummyVolumes>0
        physioSignature.firstVolume = runInfo.firstVolume;
        physioSignature.nVolumes = runInfo.nVolumes;
    end
    if ismember(example.physio.method, ["acompcor", "recordings+acompcor"])
        % Replacing the anatomical inputs also invalidates a cached PCA fit.
        anatomy = preprocessOutputs.anatomy;
        physioSignature.transform = physio4all.input_signature(anatomy.transformFile);
        physioSignature.wm = physio4all.input_signature(anatomy.tissueFiles(1));
        physioSignature.csf = physio4all.input_signature(anatomy.tissueFiles(2));
    end
    physioOutputs = physio4all.run_stage(physioFolder, example.physio, ...
        physioSignature, plan.overwrite(2), @(force) physio4all.compute_physio( ...
        runInfo, preprocessOutputs, example, physioFolder, Overwrite=force));
end

if plan.required(3)
    glmInputs.regressors = physio4all.input_signature(physioOutputs.regressorsFile);
    glmInputs.bold = physio4all.input_signature(preprocessOutputs.glmBoldFile);
    glmInputs.boldToDisplay = preprocessOutputs.anatomy.boldToDisplay;
    % Execution-only memory preferences do not change the statistical model
    % and must not invalidate existing fits/provenance from earlier versions.
    glmSettings = example.glm;
    if isfield(glmSettings,'runtime'), glmSettings = rmfield(glmSettings,'runtime'); end
    glmOutputs = physio4all.run_stage(glmFolder, glmSettings, glmInputs, ...
        plan.overwrite(3), @(force) physio4all.fit_glm( ...
        runInfo, preprocessOutputs, physioOutputs, example, glmFolder, Overwrite=force));
end

if plan.required(4)
    assessInputs.fit = physio4all.input_signature(glmOutputs.residualMeanSquareFile);
    assessmentOutputs = physio4all.run_stage(assessmentFolder, example.assessment, ...
        assessInputs, plan.overwrite(4), @(force) physio4all.assess_physio( ...
        runInfo, preprocessOutputs, physioOutputs, glmOutputs, example, assessmentFolder, ...
        ComputeTsnrGains=options.ComputeTsnrGains, Overwrite=force));
    if options.NormalizeMaps
        assessmentOutputs.standardSpace = physio4all.normalize_maps( ...
            preprocessOutputs.anatomy, glmOutputs, assessmentOutputs, options.ComputeTsnrGains, ...
            fullfile(derivativeRunFolder, "standard_space", assessmentID));
    end
end

results.example = example;
results.model = model;
results.plan = plan;
results.runInfo = runInfo;
results.paths.dataRoot = string(dataRoot);
results.paths.workRoot = string(workRoot);
results.paths.derivativesRoot = string(derivativesRoot);
results.paths.logFile = logFile;
results.quickCheck.enabled = options.QuickCheck;
results.quickCheck.requestedVolumes = options.QuickCheckVolumes;
results.quickCheck.processedVolumes = runInfo.nVolumes;
results.quickCheck.fullRunVolumes = runInfo.fullNVolumes;
results.quickCheck.discardedVolumes = dummyVolumes;
results.quickCheck.firstSourceVolume = runInfo.firstVolume;
results.quickCheck.lastSourceVolume = runInfo.lastVolume;
results.volumeSelection.discardedVolumes = dummyVolumes;
results.volumeSelection.firstSourceVolume = runInfo.firstVolume;
results.volumeSelection.lastSourceVolume = runInfo.lastVolume;
results.volumeSelection.onsetOffsetSeconds = runInfo.scanStartOffsetSeconds;
if exist("preprocessOutputs", "var")
    results.preprocess = preprocessOutputs;
end
if exist("physioOutputs", "var")
    results.physio = physioOutputs;
end
if exist("glmOutputs", "var")
    results.glm = glmOutputs;
end
if exist("assessmentOutputs", "var")
    results.assessment = assessmentOutputs;
end
fprintf("=== Pipeline invocation completed: %s ===\n", ...
    char(datetime("now")));

end

function initializeDependencies(repoRoot)
% Avoid repeatedly rebuilding SPM's registry during a model comparison.
persistent initializedRoot
expectedSpm = fullfile(repoRoot, "external", "spm", "spm.m");
expectedPhysio = fullfile(repoRoot, "external", "PhysIO", "tapas_physio_new.m");
if isempty(initializedRoot) || initializedRoot ~= string(repoRoot) || ...
        ~strcmpi(which('spm'), expectedSpm) || ...
        ~strcmpi(which('tapas_physio_new'), expectedPhysio) || ...
        ~isstruct(cfg_util('tag2mod_cfg_id', 'spm.tools.physio'))
    physio4all_setup();
    % An existing SPM session can retain another installation's toolbox
    % directory even after setup has put the pinned spm.m first on path.
    spm_get_defaults('tbx.dir', {fullfile(spm('Dir'), 'toolbox')});
    spm_jobman("initcfg");
    initializedRoot = string(repoRoot);
end
end

function stopDiary()
fprintf("=== Pipeline invocation ended: %s ===\n", ...
    char(datetime("now")));
diary("off");
end

function rootPath = resolveRoot(requestedPath, repoRoot, defaultName)
if strlength(string(requestedPath)) == 0
    rootPath = fullfile(repoRoot, defaultName);
else
    rootPath = string(requestedPath);
end
end
