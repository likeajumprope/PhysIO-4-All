function files = assess_tsnr_pairs(spmFile, physioFile, pairs, folder, prefix)
%ASSESS_TSNR_PAIRS Compute named tSNR ratios using PhysIO's existing framework.
% All correction states use one fitted SPM model's mask, filtering and
% whitening. The constant is not selected for removal. These gains do not adjust
% for the number of regressors or re-estimate a reduced model's covariance.
arguments
    spmFile (1,1) string
    physioFile (1,1) string
    pairs table
    folder (1,1) string
    prefix (1,1) string
end
if ~isfolder(folder), mkdir(folder); end
saved = load(spmFile, 'SPM'); SPM = saved.SPM;
saved = load(physioFile, 'physio'); model = saved.physio.model;
[~, cardiac, respiration, interaction, hrv, rvt, rois, motion] = ...
    tapas_physio_check_get_regressor_columns(SPM, model);
recordings = [cardiac,respiration,interaction,hrv,rvt];
assert(~isempty(motion), 'Motion-relative tSNR needs movement regressors.');
columns.Motion = motion;
columns.MotionRecordings = [motion,recordings];
columns.MotionACompCor = [motion,rois];
columns.Full = [motion,recordings,rois];
states = unique([pairs.Denominator;pairs.Numerator], 'stable');
files = strings(0,1);
stateFiles = struct;
stateColumns = struct;
for state = reshape(states,1,[])
    stateFile = fullfile(folder, prefix + "_desc-tsnr" + state + "_map.nii");
    stateFiles.(state) = stateFile;
    stateColumns.(state) = columns.(state);
    if ~isfile(stateFile)
        % iX0 defines the REMOVED columns. This is exactly the inverse F
        % contrast that tapas_physio_compute_tsnr_spm normally constructs.
        % Naming it explicitly avoids ambiguity in doInvert for references.
        saved = load(spmFile, 'SPM'); SPM = saved.SPM;
        name = "All but: P4A " + state;
        index = find(strcmp({SPM.xCon.name}, name),1);
        if isempty(index)
            SPM.xCon(end+1) = spm_FcUtil('Set', char(name), 'F', ...
                'iX0', columns.(state), SPM.xX.xKXs);
            index = numel(SPM.xCon);
            SPM = spm_contrasts(SPM,index);
        else
            assert(isequal(sort(SPM.xCon(index).iX0(:)),sort(columns.(state)(:))), ...
                'Existing tSNR contrast selects different columns.');
        end
        fprintf('Computing tSNR after removing %s using existing fit.\n',state);
        [~, source] = tapas_physio_compute_tsnr_spm(SPM,index,[],false,true);
        movefile(source,stateFile,'f');
    end
    files(end+1,1) = stateFile; %#ok<AGROW>
end
summary = pairs;
summary.NumeratorFile = strings(height(pairs),1);
summary.DenominatorFile = strings(height(pairs),1);
summary.RatioFile = strings(height(pairs),1);
summary.PercentGainFile = strings(height(pairs),1);
summary.MedianPercentGain = nan(height(pairs),1);
for k=1:height(pairs)
    numerator = stateFiles.(pairs.Numerator(k));
    denominator = stateFiles.(pairs.Denominator(k));
    header = spm_vol(char(numerator));
    top = spm_read_vols(header);
    bottom = spm_read_vols(spm_vol(char(denominator)));
    valid = isfinite(top) & isfinite(bottom) & bottom > 0;
    ratio = nan(size(top)); ratio(valid) = top(valid)./bottom(valid);
    gain = 100*(ratio-1);
    ratioFile = fullfile(folder,prefix+"_desc-tsnrRatio"+pairs.Label(k)+"_map.nii");
    gainFile = fullfile(folder,prefix+"_desc-tsnrPercentGain"+pairs.Label(k)+"_map.nii");
    header.fname = char(ratioFile); header.dt = [spm_type('float32') 0];
    header.pinfo = [1;0;0]; spm_write_vol(header,ratio);
    header.fname = char(gainFile); spm_write_vol(header,gain);
    summary.NumeratorFile(k) = numerator;
    summary.DenominatorFile(k) = denominator;
    summary.RatioFile(k) = ratioFile;
    summary.PercentGainFile(k) = gainFile;
    summary.MedianPercentGain(k) = median(gain(valid),'omitmissing');
    files = [files;ratioFile;gainFile]; %#ok<AGROW>
end
summaryFile = fullfile(folder,prefix+"_desc-tsnrComparisons.csv");
writetable(summary,summaryFile);
metadata.method = "tapas_physio_compute_tsnr_spm with named inverse contrasts";
metadata.spmFile = spmFile;
metadata.correctionColumns = stateColumns;
metadata.definition = "ratio=tSNR(numerator correction)/tSNR(denominator correction); percent gain=100*(ratio-1)";
metadata.preprocessing = "All states use this fitted SPM model's K, W and analysis mask; constant not selected for removal";
metadata.interpretation = "Descriptive gains; no model-complexity correction; no re-estimation of reduced-model covariance";
metadata.comparisons = table2struct(summary);
metadataFile = fullfile(folder,prefix+"_desc-tsnrComparisons.json");
spm_jsonwrite(char(metadataFile),metadata,struct('indent','  '));
files = [files;summaryFile;metadataFile];
end
