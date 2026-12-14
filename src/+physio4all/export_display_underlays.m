function anatomy = export_display_underlays(anatomy, preprocessing, overwrite)
%EXPORT_DISPLAY_UNDERLAYS Copy mean EPI and T1w into the GLM display frame.
%   anatomy = physio4all.export_display_underlays(anatomy, preprocessing)
%   returns displayMean and displayT1 paths under preprocessing.outputFolder.
%   displayT1 is empty for mean-EPI segmentation without a T1w. The T1w copy
%   keeps the bias-corrected source's full resolution and field of view.
%
%   Only copied NIfTI headers change; voxel values are not resampled. For T1w,
%   newAffine = boldToDisplay * sourceToBold * originalT1Affine. Both sform
%   and qform describe this aligned frame, which is not MNI normalization.
%   The native alignedT1 remains on the BOLD grid for preprocessing QC.
%   Missing exports are created on resume; changed T1 inputs or transforms
%   receive a new cache key. overwrite=true refreshes existing copies.
arguments
    anatomy (1,1) struct
    preprocessing (1,1) struct
    overwrite (1,1) logical = false
end

displayFolder = fullfile(preprocessing.outputFolder, "coreg");
if ~isfolder(displayFolder)
    mkdir(displayFolder);
end
% Retain the established mean filename and default statistical background.
displayKey = physio4all.cache_key(anatomy.boldToDisplay);
anatomy.displayMean = fullfile(displayFolder, displayKey + "_mean.nii");
writeDisplayCopy(preprocessing.meanBoldFile, anatomy.displayMean, ...
    anatomy.boldToDisplay, overwrite);

anatomy.displayT1 = "";
if anatomy.sourceType == "T1w"
    signature.source = physio4all.input_signature(anatomy.biasCorrectedFile);
    signature.sourceToDisplay = anatomy.boldToDisplay * anatomy.sourceToBold;
    t1Key = physio4all.cache_key(signature);
    anatomy.displayT1 = fullfile(displayFolder, t1Key + "_display_T1w.nii");
    writeDisplayCopy(anatomy.biasCorrectedFile, anatomy.displayT1, ...
        signature.sourceToDisplay, overwrite);
end
end

function writeDisplayCopy(source, destination, sourceToDisplay, overwrite)
if isfile(destination) && ~overwrite
    return
end
sourceHeader = spm_vol(char(source));
pending = string(tempname(fileparts(destination))) + ".nii";
cleanup = onCleanup(@() removePending(pending));
copyfile(source, pending);
image = nifti(char(pending));
image.mat = sourceToDisplay * sourceHeader.mat;
image.mat0 = image.mat;
image.mat_intent = 'Aligned';
image.mat0_intent = 'Aligned';
create(image);
movefile(pending, destination, 'f');
end

function removePending(filename)
if isfile(filename)
    delete(filename);
end
end
