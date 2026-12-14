function config = physio4all_glm_001()
%PHYSIO4ALL_GLM_001 Fit a nuisance-only SPM GLM.
config.id = "glm-001";
config.highPassFilter = 128;
config.serialCorrelations = "AR(1)";
config.maskThreshold = 0.8;
config.runtime.maxMemoryBytes = 2^32; % 4 GiB fitting chunks, not total RAM.
config.runtime.residualsInMemory = true;
end
