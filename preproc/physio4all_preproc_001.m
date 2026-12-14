function config = physio4all_preproc_001()
%PHYSIO4ALL_PREPROC_001 Realign to the run mean and smooth the GLM input.
config.id = "preproc-001";
config.realignQuality = 0.9;
config.realignSeparation = 4;
config.realignFwhm = 5;
config.registerToMean = true;
config.interpolation = 4;
config.smoothingFwhm = [3 3 3];
config.anatomySource = "preferT1w";  % Or "meanBOLD" to always segment the run mean.
end
