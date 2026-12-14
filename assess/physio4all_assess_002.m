function config = physio4all_assess_002()
%PHYSIO4ALL_ASSESS_002 Export the omnibus physiological block and raw tSNR gains.
% With model-001, All Phys jointly tests RETROICOR, HRV and RVT given motion.
% In a combined model All Phys also includes aCompCor; use Recordings there.
config.id = "assess-002";
config.tsnrReferenceContrast = 0;
config.tsnrContrastNames = "All Phys";
config.computeTsnrGains = true;
end
