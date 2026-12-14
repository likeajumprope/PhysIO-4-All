function indexFile = export_qc(result, outputFolder)
%EXPORT_QC Save browsable PhysIO diagnostics and final aCompCor mask overlays.
% Uses existing physiology and preprocessing outputs without refitting models.
% PNGs supplement editable original .fig files. Mask previews use native BOLD
% voxel indices, not anatomical left/right labels. QC is not an automatic pass.
arguments
    result (1,1) struct
    outputFolder (1,1) string
end
if ~isfolder(outputFolder), mkdir(outputFolder); end
indexFile = fullfile(outputFolder, 'index.html');
fid = fopen(indexFile, 'w');
assert(fid >= 0, 'Cannot write QC index.');
closeFile = onCleanup(@() fclose(fid));
fprintf(fid, '<!doctype html><meta charset="utf-8"><title>PhysIO QC</title>');
fprintf(fid, '<style>body{font:16px sans-serif;max-width:1200px;margin:auto}img{max-width:100%%}</style>');
fprintf(fid, '<h1>%s %s run-%02d %s</h1><p>Human QC pending. Inspect peak detection, timing, segmentation and mask coverage before interpreting comparisons.</p>', ...
    result.runInfo.exampleID, result.runInfo.subjectID, result.runInfo.runNumber, result.model.id);
fprintf(fid, '<p><a href="%s">Original PhysIO outputs and editable figures</a></p>', fileURL(result.physio.outputFolder));
saved = load(result.physio.physioFile, 'physio');
physio = saved.physio;
if isfield(result,'volumeSelection')
    selection = result.volumeSelection;
    fprintf(fid, '<p>Retained source volumes %d-%d; discarded %d stored volumes (nominal offset %.6f s). PhysIO synchronizes the retained acquisition before creating recording, aCompCor and motion regressors together.</p>', ...
        selection.firstSourceVolume,selection.lastSourceVolume, ...
        selection.discardedVolumes,selection.onsetOffsetSeconds);
end
if isfield(physio, 'ons_secs') && isfield(physio.ons_secs, 'cpulse') && ...
        numel(physio.ons_secs.cpulse) > 1
    peak = physio.ons_secs.cpulse(:);
    intervals = diff(peak);
    assert(all(isfinite(peak)) && all(intervals > 0), 'Invalid cardiac peak times.');
    intervalTable = table(peak(2:end), intervals, VariableNames=["PeakTimeSeconds","IntervalSeconds"]);
    writetable(intervalTable, fullfile(outputFolder, 'beat_to_beat_intervals.csv'));
    fig = figure('Visible','off', 'Color','w', 'Position',[50 50 1400 500]);
    releaseFigure = onCleanup(@() close(fig));
    plot(peak(2:end), intervals, '.-', 'MarkerSize', 5);
    xlabel('PhysIO time (s)'); ylabel('Beat-to-beat interval (s)'); grid on
    title('Detected cardiac peaks: consecutive beat intervals (inspect missed/extra peaks)');
    exportgraphics(fig, fullfile(outputFolder,'beat_to_beat_intervals.png'), Resolution=150);
    clear releaseFigure
    fprintf(fid, '<h2>Beat-to-beat intervals</h2><p>Computed from saved PhysIO ons_secs.cpulse; no additional rejection or correction. The original diagnostics below include PhysIO outlier flags and waveform/peak overlays.</p>');
    fprintf(fid, '<a href="beat_to_beat_intervals.csv">Interval values</a><br><img src="beat_to_beat_intervals.png">');
end

roiFolder = fullfile(result.physio.outputFolder, 'noise_rois');
if isfolder(roiFolder)
    maskFiles = strings(2,1);
    tissues = ["wm","csf"];
    for tissue = 1:2
        files = dir(fullfile(roiFolder, 'noiseROI_*_' + tissues(tissue) + '.nii'));
        assert(isscalar(files), 'Expected one final PhysIO mask per tissue.');
        maskFiles(tissue) = fullfile(files.folder, files.name);
    end
    exportMaskPreview(result.preprocess.meanBoldFile, maskFiles, outputFolder);
    fprintf(fid, '<h2>Final aCompCor masks</h2><p>WM cyan; CSF orange; native BOLD slice indices. These are the final noiseROI masks used by PhysIO, overlaid on the unsmoothed mean BOLD image.</p><img src="acompcor_masks.png">');
    fprintf(fid, '<p><a href="mask_inventory.csv">Mask files and voxel counts</a> | <a href="%s">NIfTI masks and PCA loading maps</a></p>', fileURL(roiFolder));
end

figFiles = dir(fullfile(result.physio.outputFolder, 'physio_*.fig'));
assert(~isempty(figFiles), 'No saved PhysIO figures found.');
for k = 1:numel(figFiles)
    source = fullfile(figFiles(k).folder, figFiles(k).name);
    fig = openfig(source, 'invisible');
    releaseFigure = onCleanup(@() close(fig));
    titleText = string(get(fig, 'Name'));
    [~, basename] = fileparts(figFiles(k).name);
    pngName = string(basename) + '.png';
    exportgraphics(fig, fullfile(outputFolder,pngName), Resolution=120);
    fprintf(fid, '<h2>%s</h2><a href="%s">Editable MATLAB figure</a><br><img loading="lazy" src="%s">', ...
        escapeHTML(titleText), fileURL(source), pngName);
    clear releaseFigure
end
end

function exportMaskPreview(meanFile, maskFiles, folder)
reference = spm_vol(char(meanFile));
background = spm_read_vols(reference);
masks = false([size(background),2]);
counts = zeros(2,1);
for tissue = 1:2
    header = spm_vol(char(maskFiles(tissue)));
    assert(isequal(header.dim, reference.dim) && ...
        max(abs(header.mat-reference.mat), [], 'all') < 1e-5, 'QC mask geometry differs from mean BOLD.');
    masks(:,:,:,tissue) = spm_read_vols(header) > 0.5;
    counts(tissue) = nnz(masks(:,:,:,tissue));
end
writetable(table(["WM";"CSF"],maskFiles,counts, VariableNames=["Tissue","FinalMask","Voxels"]), ...
    fullfile(folder,'mask_inventory.csv'));
intensities = sort(background(isfinite(background) & background > 0));
assert(~isempty(intensities), 'Mean BOLD has no positive finite intensities.');
high = intensities(max(1,round(.99*numel(intensities))));
background = max(0,min(1,background/high));
background(~isfinite(background)) = 0;
fig = figure('Visible','off','Color','w','Position',[50 50 1500 1000]);
releaseFigure = onCleanup(@() close(fig));
tiledlayout(3,4,'TileSpacing','compact','Padding','compact');
slices = unique(round(linspace(1,size(background,3),12)));
colors = [0 1 1; 1 .5 0];
for z = slices
    rgb = repmat(rot90(background(:,:,z)),1,1,3);
    for tissue = 1:2
        mask = rot90(masks(:,:,z,tissue));
        for channel = 1:3
            plane = rgb(:,:,channel);
            plane(mask) = .35*plane(mask) + .65*colors(tissue,channel);
            rgb(:,:,channel) = plane;
        end
    end
    nexttile; image(rgb); axis image off; title(sprintf('Native slice %d',z));
end
sgtitle(sprintf('Final aCompCor masks: WM (cyan, %d voxels); CSF (orange, %d voxels)', counts));
exportgraphics(fig,fullfile(folder,'acompcor_masks.png'),Resolution=150);
end

function url = fileURL(filename)
url = "file:///" + replace(replace(replace(string(filename), "\", "/"), "%", "%25"), " ", "%20");
end

function text = escapeHTML(text)
text = replace(replace(replace(text,"&","&amp;"),"<","&lt;"),">","&gt;");
end
