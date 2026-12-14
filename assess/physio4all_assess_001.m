function config = physio4all_assess_001()
%PHYSIO4ALL_ASSESS_001 Export statistical reports and gains relative to raw tSNR.
config.id = "assess-001";
config.tsnrReferenceContrast = 0;
config.tsnrContrastNames = strings(0,1);  % Empty selects the model's default contrasts.
config.computeTsnrGains = true;
end
