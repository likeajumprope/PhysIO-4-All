function config = physio4all_glm_002()
%PHYSIO4ALL_GLM_002 Fit nuisance GLM with a 20% SPM masking threshold.
% Otherwise matches glm-001. Requires new GLM estimation and assessment;
% compatible preprocessing and physiological regressors can be reused.
config.id = "glm-002";
config.highPassFilter = 128;
config.serialCorrelations = "AR(1)";
config.maskThreshold = 0.2;
config.runtime.maxMemoryBytes = 2^32; % 4 GiB fitting chunks, not total RAM.
config.runtime.residualsInMemory = true;
end
