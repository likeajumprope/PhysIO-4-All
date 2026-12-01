function model = physio4all_model_007()
%PHYSIO4ALL_MODEL_007 Full recording model plus CONN-style anatomical CompCor.
%   Keep the tissue masks and four PCs plus mean per tissue from model-002,
%   and the RETROICOR, HRV, RVT, and movement settings from model-001.

model = physio4all_model_002();
recordings = physio4all_model_001();
model.id = "model-007";
model.name = "RETROICOR + HRV + RVT + aCompCor (CONN Toolbox Style)";
model.description = "Full recording-based physiology and CONN-style " + ...
    "anatomical noise-ROI PCA, with six shared movement regressors.";
model.physio.method = "recordings+acompcor";
model.physio.includeRetroicor = recordings.physio.includeRetroicor;
model.physio.includeRvt = recordings.physio.includeRvt;
model.physio.includeHrv = recordings.physio.includeHrv;
model.defaultContrasts = ["Recordings", "Noise Rois"];

end
