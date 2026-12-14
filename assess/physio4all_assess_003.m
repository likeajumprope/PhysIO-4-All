function config = physio4all_assess_003()
%PHYSIO4ALL_ASSESS_003 Model-aware gains over motion and conditional baselines.
% Uses existing PhysIO/SPM contrast-adjusted tSNR without re-estimating GLMs.
% Recording models: recordings + motion versus motion.
% Tissue models: aCompCor + motion versus motion.
% Combined models additionally compare the full correction with motion,
% motion + recordings, and motion + aCompCor. Recordings includes whichever
% RETROICOR/HRV/RVT regressors are present, not RETROICOR alone by definition.
config.id = "assess-003";
config.tsnrReferenceContrast = 0; % Legacy field; named pairs are used below.
config.tsnrContrastNames = strings(0,1);
config.tsnrComparisonMode = "motion-and-conditional";
config.computeTsnrGains = true;
end
