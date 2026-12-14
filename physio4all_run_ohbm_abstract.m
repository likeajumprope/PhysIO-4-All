function studyJobs = physio4all_run_ohbm_abstract(options)
%PHYSIO4ALL_RUN_OHBM_ABSTRACT Process two full runs with three nuisance models.
%   physio4all_run_ohbm_abstract runs brainstem fMRI sub-46/run-01 and Fast fMRI
%   sub-01/run-01 with models 001 (recordings), 002 (aCompCor), and 007 (both).
%   All include six motion regressors. No task regressors are fitted.
%   physio4all_run_ohbm_abstract(PlanOnly=true) only displays the six jobs.
%   physio4all_run_ohbm_abstract(Examples="fastfmri") processes one dataset.
%   DummyVolumes=62 discards 62 stored volumes before all pipeline stages.
%   Use Examples="fastfmri" to apply this count only to that dataset.
%   GLM="glm-002" uses 20% masking (glm-001 retains the original 80%).
%   Assess="assess-003" exports motion-relative and conditional tSNR gains.
%   Use a separate OutputRoot for concurrent jobs from different datasets.
%
% Outputs: <OutputRoot>/status.csv, results.mat, figure2_inputs.csv and
% index.html linking QC previews, editable PhysIO figures and assessments.
% QC is exported before GLM fitting. Rerunning resumes compatible stages.
% Missing inputs are downloaded if DownloadMissing=true. Processing stays
% outside the repository. Use a separate MATLAB R2026b -batch process to
% keep the interactive desktop available; see README for the launch command.
%
% See also physio4all_run_study, physio4all_run
arguments
    options.PlanOnly (1,1) logical = false
    options.DownloadMissing (1,1) logical = true
    options.Examples (1,:) string {mustBeMember(options.Examples, ...
        ["brainstemfmri", "fastfmri"]), mustBeNonempty} = ["brainstemfmri", "fastfmri"]
    options.DataRoot (1,1) string = "C:\Users\kasperla\TEMP\physio4all\data"
    options.WorkRoot (1,1) string = "C:\Users\kasperla\TEMP\physio4all\work"
    options.DerivativesRoot (1,1) string = "C:\Users\kasperla\TEMP\physio4all\derivatives"
    options.OutputRoot (1,1) string = "C:\Users\kasperla\TEMP\physio4all\ohbm_abstract"
    options.GLM (1,1) string = "glm-001"
    options.Assess (1,1) string = ""
    options.DummyVolumes (1,1) double {mustBeInteger,mustBeNonnegative,mustBeFinite} = 0
end

studyJobs = table(repelem(["brainstemfmri"; "fastfmri"], 3), ...
    repelem(["sub-46"; "sub-01"], 3), ones(6,1), ...
    repmat(["model-001"; "model-002"; "model-007"], 2, 1), ...
    repmat(["assess-002"; "assess-001"; "assess-001"], 2, 1), ...
    VariableNames=["Example", "Subject", "Run", "Model", "Assess"]);
studyJobs = studyJobs(ismember(studyJobs.Example, options.Examples), :);
if strlength(options.Assess)>0
    studyJobs.Assess(:) = options.Assess;
end
studyJobs.GLM = repmat(options.GLM,height(studyJobs),1);
studyJobs.DummyVolumes = repmat(options.DummyVolumes,height(studyJobs),1);
nJobs = height(studyJobs);
disp(studyJobs);
if options.PlanOnly
    return
end
assert(strcmp(version('-release'), '2026b') && usejava('jvm'), ...
    'Use MATLAB R2026b with the configured Java 17 runtime.');
physio4all_setup;
spm('defaults', 'fmri');
spm_jobman('initcfg');
spm_get_defaults('cmdline', true);
oldVisibility = get(groot, 'DefaultFigureVisible');
restoreVisibility = onCleanup(@() set(groot, 'DefaultFigureVisible', oldVisibility));
set(groot, 'DefaultFigureVisible', 'off');
if ~isfolder(options.OutputRoot), mkdir(options.OutputRoot); end
studyJobs.Status = repmat("pending", nJobs, 1);
studyJobs.Volumes = nan(nJobs,1);
studyJobs.Regressors = nan(nJobs,1);
studyJobs.DesignRank = nan(nJobs,1);
studyJobs.ResidualDF = nan(nJobs,1);
studyJobs.ElapsedSeconds = nan(nJobs,1);
studyJobs.QCFolder = strings(nJobs,1);
studyJobs.AssessmentFolder = strings(nJobs,1);
studyJobs.Error = strings(nJobs,1);
studyResults = cell(nJobs,1);
figureInputs = table;
writeProgress;
for jobIndex = 1:height(studyJobs)
    job = studyJobs(jobIndex,:);
    jobClock = tic;
    fprintf('\nOHBM job %d/%d: %s %s run-%02d %s | %s\n', ...
        jobIndex, nJobs, job.Example, job.Subject, job.Run, job.Model, string(datetime('now')));
    studyJobs.Status(jobIndex) = "running";
    writeProgress;
    try
        % Validate recordings even for the aCompCor-only model.
        example = physio4all.get_example(job.Example);
        recordingModel = physio4all.get_model(example, "model-001");
        example = physio4all.configure_model(example, recordingModel);
        if mod(jobIndex-1, 3) == 0
            try
                physio4all.resolve_files(example, job.Subject, job.Run, options.DataRoot);
            catch missingInputs
                if ~options.DownloadMissing, rethrow(missingInputs); end
                fprintf('Checking/downloading inputs after: %s\n', missingInputs.message);
                physio4all_download_example_data(job.Example, ...
                    str2double(extractAfter(job.Subject, "sub-")), options.DataRoot, false);
                physio4all.resolve_files(example, job.Subject, job.Run, options.DataRoot);
            end
        end
        args = { 'Subject', job.Subject, 'Run', job.Run, 'Model', job.Model, ...
            'Preproc', "preproc-001", 'GLM', job.GLM, 'Assess', job.Assess, ...
            'DataRoot', options.DataRoot, 'WorkRoot', options.WorkRoot, ...
            'DerivativesRoot', options.DerivativesRoot, 'QuickCheck', false, ...
            'DummyVolumes', job.DummyVolumes, ...
            'OverwriteFrom', "none", 'EnableDiary', true, ...
            'ComputeTsnrGains', true, 'Verbose', true };
        prepared = physio4all_run(job.Example, args{:}, Stages="compute_physio");
        qcRun = job.Example + "_" + job.Subject + "_run-01";
        if job.DummyVolumes>0
            qcRun = qcRun + sprintf('_dummy-%04d',job.DummyVolumes);
        end
        qcFolder = fullfile(options.OutputRoot, "qc", qcRun, job.Model);
        physio4all.export_qc(prepared, qcFolder);
        studyJobs.QCFolder(jobIndex) = qcFolder;
        studyJobs.Status(jobIndex) = "fitting";
        writeProgress;
        result = physio4all_run(job.Example, args{:});
        studyResults{jobIndex} = result;
        reg = readmatrix(result.physio.regressorsFile);
        fitted = load(result.glm.spmFile, 'SPM');
        SPM = fitted.SPM;
        assert(size(reg,1) == result.runInfo.fullNVolumes-job.DummyVolumes, ...
            'Expected one regressor row per retained volume.');
        studyJobs.Volumes(jobIndex) = size(reg,1);
        studyJobs.Regressors(jobIndex) = size(reg,2);
        studyJobs.DesignRank(jobIndex) = rank(SPM.xX.X);
        studyJobs.ResidualDF(jobIndex) = SPM.xX.erdf;
        studyJobs.AssessmentFolder(jobIndex) = result.assessment.outputFolder;
        names = result.example.assessment.tsnrContrastNames;
        for contrast = reshape(names, 1, [])
            index = tapas_physio_check_get_xcon_index(SPM, char(contrast));
            assert(index > 0, 'Missing requested contrast.');
            [~, mapName, mapExtension] = fileparts(string(SPM.xCon(index).Vspm.fname));
            mapFile = fullfile(SPM.swd, mapName + mapExtension);
            assert(isfile(mapFile), 'Missing F-map image.');
            row = table(job.Example, job.Subject, job.Run, job.Model, contrast, ...
                string(mapFile), ...
                SPM.xCon(index).eidf, SPM.xX.erdf, ...
                VariableNames=["Example","Subject","Run","Model","Contrast", ...
                "FMap","NumeratorDF","ResidualDF"]);
            figureInputs = [figureInputs; row]; %#ok<AGROW>
        end
        if mod(jobIndex, 3) == 0
            verifyMatchedModels(studyResults(jobIndex-2:jobIndex));
        end
        studyJobs.Status(jobIndex) = "completed";
    catch exception
        studyJobs.Status(jobIndex) = "failed";
        studyJobs.Error(jobIndex) = string(getReport(exception, 'extended', 'hyperlinks', 'off'));
        fprintf(2, '%s\n', studyJobs.Error(jobIndex));
    end
    studyJobs.ElapsedSeconds(jobIndex) = toc(jobClock);
    writeProgress;
    close all force
end
disp(studyJobs(:, [1:5 6:10]));
assert(all(studyJobs.Status == "completed"), ...
    'Some OHBM analyses failed; inspect status.csv and rerun to resume.');
fprintf('\nAll requested OHBM analyses completed. QC still requires human review: %s\n', ...
    fullfile(options.OutputRoot, 'index.html'));

    function writeProgress
        writetable(studyJobs, fullfile(options.OutputRoot, 'status.csv'));
        save(fullfile(options.OutputRoot, 'results.mat'), ...
            'studyJobs', 'studyResults', 'figureInputs', 'options');
        if ~isempty(figureInputs)
            writetable(figureInputs, fullfile(options.OutputRoot, 'figure2_inputs.csv'));
        end
        fid = fopen(fullfile(options.OutputRoot, 'index.html'), 'w');
        assert(fid >= 0, 'Cannot write QC index.');
        closeFile = onCleanup(@() fclose(fid));
        fprintf(fid, '<!doctype html><meta charset="utf-8"><title>OHBM analysis and QC</title>');
        fprintf(fid, '<h1>OHBM analysis and QC</h1><p>Updated %s. Refresh for progress.</p>', string(datetime('now')));
        fprintf(fid, '<p>Full runs after discarding %d initial stored volumes; models 001 (recordings), 002 (aCompCor), 007 (both), all with motion. Human QC is pending.</p>', options.DummyVolumes);
        fprintf(fid, '<p>Figure columns: 001 All Phys; 002 Noise Rois; 007 Recordings; 007 Noise Rois. F maps test conditional effects, not variance explained.</p>');
        fprintf(fid, '<p>Assessment previews: p&lt;0.001 uncorrected, extent 0. tSNR comparisons follow the assessment preset; assess-003 includes gains relative to motion and conditional gains from adding recording or aCompCor regressors.</p>');
        fprintf(fid, '<p><a href="status.csv">Status CSV</a> | <a href="figure2_inputs.csv">F maps and degrees of freedom</a></p>');
        for k = 1:height(studyJobs)
            fprintf(fid, '<h2>%s %s %s: %s</h2>', studyJobs.Example(k), ...
                studyJobs.Subject(k), studyJobs.Model(k), studyJobs.Status(k));
            if strlength(studyJobs.QCFolder(k)) > 0
                fprintf(fid, '<a href="%s/index.html">QC plots and sources</a> ', ...
                    fileURL(studyJobs.QCFolder(k)));
            end
            if strlength(studyJobs.AssessmentFolder(k)) > 0
                fprintf(fid, '| <a href="%s">Assessment maps and reports</a>', ...
                    fileURL(studyJobs.AssessmentFolder(k)));
            end
        end
    end
end

function verifyMatchedModels(results)
assert(all(~cellfun(@isempty, results)), 'Three completed models are required for a matched comparison.');
reg = cellfun(@(r) readmatrix(r.physio.regressorsFile), results, UniformOutput=false);
% PhysIO order: 20 recording, 10 tissue, then 6 motion regressors.
assert(isequal(cellfun(@(r) size(r,2), reg), [26;16;36]), 'Unexpected model dimensions.');
assert(isequal(reg{1}(:,end-5:end), reg{2}(:,end-5:end)) && ...
    isequal(reg{1}(:,end-5:end), reg{3}(:,end-5:end)), 'Motion columns differ.');
assert(max(abs(reg{1}(:,1:20)-reg{3}(:,1:20)), [], 'all') < 1e-8, ...
    'Recording regressors differ across models.');
% PCA signs may differ. Compare tissue column spaces instead of signs.
roiA = reg{2}(:,1:10); roiB = reg{3}(:,21:30);
assert(norm(roiA-roiB*(pinv(roiB)*roiA), 'fro') / max(norm(roiA,'fro'),eps) < 1e-7, ...
    'aCompCor column spaces differ across models.');
assert(results{1}.preprocess.glmBoldFile == results{2}.preprocess.glmBoldFile && ...
    results{1}.preprocess.glmBoldFile == results{3}.preprocess.glmBoldFile, ...
    'Models did not use the same preprocessed BOLD input.');
end

function url = fileURL(filename)
url = "file:///" + replace(replace(replace(string(filename), "\", "/"), "%", "%25"), " ", "%20");
end
