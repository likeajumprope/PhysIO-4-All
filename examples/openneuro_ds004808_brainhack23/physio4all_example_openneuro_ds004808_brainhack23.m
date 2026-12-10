function example = physio4all_example_openneuro_ds004808_brainhack23()
%PHYSIO4ALL_EXAMPLE_OPENNEURO_DS004808_BRAINHACK23 Configure brainstem fMRI.

example.id = "openneuro_ds004808_brainhack23";
example.name = "Brainstem fMRI local-global task";
example.description = [ ...
    "OpenNeuro ds004808 imaging with Siemens physiological recordings " ...
    "from the accompanying OSF project"];
example.source = "OpenNeuro";
example.accession = "ds004808";
example.snapshot = "1.0.0";
example.shortName = "Brainstem fMRI";
example.authors = "Mazancieux et al. (2023)";
example.purpose = "Brainstem fMRI with Siemens physiology";
example.aliases = ["brainstemfmri", "brainhack23"];
example.dataRelativePath = fullfile("openneuro", "ds004808");
example.defaultSubject = "sub-46";
example.defaultModel = "model-001";
example.availableRuns = 1:4;

example.files.bold = ...
    "%s_task-NAconf_run-%02d_bold.nii";
example.files.boldJson = ...
    "%s_task-NAconf_run-%02d_bold.json";
example.files.cardiac = "Physio_.*_sess%d_PULS[.]log";
example.files.respiration = "Physio_.*_sess%d_RESP[.]log";
example.files.scanTiming = "Physio_.*_sess%d_Info[.]log";

example.physio.vendor = "Siemens_Tics";
example.physio.alignScan = "last";
% HACK for now because of a bug in tapas_physio_get_onsets_from_locs.
% This should be nSlicesTotal/multibandFactor.
example.physio.nSlices = 28;
example.physio.cardiacModality = "PPU";
end
