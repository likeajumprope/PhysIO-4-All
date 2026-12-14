function results = physio4all_run(exampleID, options)
%PHYSIO4ALL_RUN Run a PhysIO-4-All example pipeline.
%
%   results = physio4all_run("fastfmri")
%   results = physio4all_run("fastfmri", ...
%       Subject="sub-01", Run=1)
%   results = physio4all_run("fastfmri", Model="model-002", QuickCheck=true)
%   Select Preproc="preproc-001", GLM="glm-001", and Assess="assess-001"
%   independently of Model. DummyVolumes discards initial stored volumes
%   before preprocessing and configures the retained timing inside PhysIO.
%   QuickCheck retains up to QuickCheckVolumes (default 100) AFTER discarding
%   dummy volumes, in a separate output folder. QuickCheckDummyVolumes is a
%   compatibility alias for DummyVolumes when QuickCheck=true.
%   OverwriteFrom="none" reuses compatible outputs. Select a stage to force it
%   and subsequent stages
%   within the requested pipeline; "all" is an alias for "preprocess".
%   NormalizeMaps=true exports 3-D assessment maps on the SPM MNI grid.
%
% See also physio4all.run, physio4all_download_example_data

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

optionCells = namedargs2cell(options);
results = physio4all.run(string(exampleID), optionCells{:});

end
