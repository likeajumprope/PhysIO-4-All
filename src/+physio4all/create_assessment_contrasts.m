function SPM = create_assessment_contrasts(SPM, model)
%CREATE_ASSESSMENT_CONTRASTS Add PhysIO contrasts and a recording-only F-test.
%   In a combined model, Recordings tests RETROICOR, HRV, and RVT jointly
%   conditional on noise ROIs and motion. All Phys also includes noise ROIs.

SPM = tapas_physio_create_missing_physio_contrasts( ...
    SPM, model, tapas_physio_get_contrast_names_default());
[~, cardiac, respiratory, interaction, hrv, rvt, rois] = ...
    tapas_physio_check_get_regressor_columns(SPM, model);
recordings = [cardiac, respiratory, interaction, hrv, rvt];
if isempty(recordings) || isempty(rois) || ...
        tapas_physio_check_get_xcon_index(SPM, 'Recordings') > 0
    return
end

weights = eye(size(SPM.xX.X, 2));
batch{1}.spm.stats.con.spmmat = {fullfile(SPM.swd, 'SPM.mat')};
batch{1}.spm.stats.con.consess{1}.fcon.name = 'Recordings';
batch{1}.spm.stats.con.consess{1}.fcon.weights = weights(recordings, :);
batch{1}.spm.stats.con.consess{1}.fcon.sessrep = 'none';
batch{1}.spm.stats.con.delete = 0;
spm_jobman('run', batch);
saved = load(fullfile(SPM.swd, 'SPM.mat'), 'SPM');
SPM = saved.SPM;
end
