%PHYSIO4ALL_RUN_STUDY Master script for the matched seven-model study.
% Run this script to inspect studySelection, studySubjects, studyRuns,
% and studyJobs (one row per model/run analysis).
% By default it only prepares the plan: no downloads or processing occur.
% Set downloadData=true to fetch inputs; set executeStudy=true to process.
% All models use the same participants, full runs, and stage configurations.
% Each subject is downloaded, checked, and processed before the next one.
%
% Completeness means that every configured run has cardiac, respiratory,
% and timing metadata. This is a file-availability selection, not signal QC.
% Inventory checked 2026-12-01 against OpenNeuro snapshot 1.0.0 and OSF:
%   https://openneuro.org/datasets/ds004808/versions/1.0.0
%   https://osf.io/td5kp/
%   https://openneuro.org/datasets/ds004645/versions/1.0.0
% Brainstem fMRI: exclude sub-33/sub-45 (no logs), sub-32 (run 4 lacks RESP),
% and sub-37 (runs 1/2 lack RESP), including their otherwise complete runs.
% Fast fMRI: exclude sub-09 (rest run 2 lacks physiology).
% Only the two configured rest runs are included for Fast fMRI.
%
% See also physio4all_run, physio4all_download_example_data

%% Settings: inspect the plan before enabling downloads or processing
downloadData = false;
executeStudy = false;

repoRoot = string(fileparts(mfilename('fullpath')));
processingRoot = "C:\Users\kasperla\TEMP\physio4all";
dataRoot = fullfile(processingRoot, "data");
workRoot = fullfile(processingRoot, "work");
derivativesRoot = fullfile(processingRoot, "derivatives");
% Inputs must follow <dataRoot>/openneuro/<accession>/sub-XX/.
% Point dataRoot at an existing complete input tree to reuse downloads.

models = compose("model-%03d", 1:7);
preprocID = "preproc-001";
glmID = "glm-001";
assessID = "assess-001";

%% Freeze the complete-participant cohort for every model
studySelection = table( ...
    ["brainstemfmri"; "fastfmri"], ...
    {setdiff(23:46, [32 33 37 45]); setdiff(1:15, 9)}, ...
    {1:4; 1:2}, ...
    VariableNames=["Example", "SubjectNumbers", "RunNumbers"]);
% Counts refer to volumes present in the source NIfTI, before realignment.
% Set per dataset, e.g. [0;62] to discard 62 volumes only for fastfmri.
studySelection.DummyVolumes = [0;0];

studySubjects = table('Size', [0 3], ...
    'VariableTypes', {'string', 'string', 'double'}, ...
    'VariableNames', {'Example', 'Subject', 'SubjectNumber'});
studyRuns = table('Size', [0 3], ...
    'VariableTypes', {'string', 'string', 'double'}, ...
    'VariableNames', {'Example', 'Subject', 'Run'});
for datasetIndex = 1:height(studySelection)
    for subjectNumber = studySelection.SubjectNumbers{datasetIndex}
        studySubjects(end + 1, :) = { ...
            studySelection.Example(datasetIndex), ...
            compose("sub-%02d", subjectNumber), subjectNumber}; %#ok<SAGROW>
        for runNumber = studySelection.RunNumbers{datasetIndex}
            studyRuns(end + 1, :) = { ...
                studySelection.Example(datasetIndex), ...
                compose("sub-%02d", subjectNumber), runNumber}; %#ok<SAGROW>
        end
    end
end

% Keep all seven models adjacent for each run to reuse shared preprocessing.
studyJobs = studyRuns(repelem((1:height(studyRuns))', numel(models)), :);
studyJobs.Model = repmat(models(:), height(studyRuns), 1);
[~,datasetRows] = ismember(studyJobs.Example,studySelection.Example);
studyJobs.DummyVolumes = studySelection.DummyVolumes(datasetRows);
studySummary = table(studySelection.Example, ...
    cellfun(@numel, studySelection.SubjectNumbers), ...
    cellfun(@numel, studySelection.RunNumbers), ...
    VariableNames=["Example", "Participants", "RunsPerParticipant"]);
studySummary.Runs = studySummary.Participants .* studySummary.RunsPerParticipant;
studySummary.Analyses = studySummary.Runs * numel(models);
disp(studySummary);
fprintf('Study plan: %d participants, %d runs, %d model/run analyses.\n', ...
    sum(studySummary.Participants), height(studyRuns), height(studyJobs));
fprintf('Inputs: %s\nWork: %s\nDerivatives: %s\n', ...
    dataRoot, workRoot, derivativesRoot);

%% Optional work per subject (disabled above by default)
if downloadData || executeStudy
    addpath(repoRoot);
end
if executeStudy
    physio4all_setup;
    studyResults = cell(height(studyJobs), 1);
end

% A row of studySubjects defines the unit for future job submission.
% Keep downloads and all runs/models inside this subject boundary.
for subjectIndex = 1:height(studySubjects)
    subject = studySubjects(subjectIndex, :);

    if downloadData
        physio4all_download_example_data(subject.Example, ...
            subject.SubjectNumber, dataRoot, false);
    end

    if executeStudy
        % Check every run for this subject before processing any model.
        % Use a recording-based configuration so aCompCor cannot bypass gaps.
        example = physio4all.get_example(subject.Example);
        model = physio4all.get_model(example, "model-001");
        example = physio4all.configure_model( ...
            example, model, preprocID, glmID, assessID);
        subjectRunRows = find(studyRuns.Example == subject.Example & ...
            studyRuns.Subject == subject.Subject);
        for runIndex = subjectRunRows'
            physio4all.resolve_files(example, studyRuns.Subject(runIndex), ...
                studyRuns.Run(runIndex), dataRoot);
        end

        subjectJobRows = find(studyJobs.Example == subject.Example & ...
            studyJobs.Subject == subject.Subject);
        for jobIndex = subjectJobRows'
            job = studyJobs(jobIndex, :);
            fprintf('\nStudy analysis %d/%d: %s %s run-%02d %s\n', ...
                jobIndex, height(studyJobs), job.Example, job.Subject, ...
                job.Run, job.Model);
            studyResults{jobIndex} = physio4all_run(job.Example, ...
                Subject=job.Subject, Run=job.Run, Model=job.Model, ...
                Preproc=preprocID, GLM=glmID, Assess=assessID, ...
                DataRoot=dataRoot, WorkRoot=workRoot, ...
                DerivativesRoot=derivativesRoot, ...
                QuickCheck=false, OverwriteFrom="none", ...
                DummyVolumes=job.DummyVolumes, ...
                EnableDiary=true, ComputeTsnrGains=true, Verbose=true);
        end
    end
end
% Errors stop the study rather than silently dropping failed analyses.
% Rerunning resumes compatible completed stages via OverwriteFrom="none".
if ~executeStudy
    fprintf('Processing disabled. Inspect studyJobs before enabling executeStudy.\n');
end
