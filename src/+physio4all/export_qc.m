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
    fprintf(fid, '<h2>Final aCompCor masks</h2><p>WM cyan; CSF orange. These are the final noiseROI masks used by PhysIO, overlaid on the unsmoothed mean BOLD image.</p>');
    fprintf(fid, '<h3>Orthogonal anatomical views</h3><p>Linked sagittal, coronal and axial planes in the NIfTI world frame, with physical aspect ratios. Crosshairs mark the mask centroid. These coordinates are not necessarily MNI coordinates.</p><img src="acompcor_masks_orthogonal.png">');
    fprintf(fid, '<p><a href="acompcor_masks_orthogonal.fig">Editable overlay figure</a> | <a href="%s">Mean BOLD underlay</a></p>',fileURL(result.preprocess.meanBoldFile));
    fprintf(fid, '<h3>Coverage across native slices</h3><p>Native BOLD slice indices.</p><img src="acompcor_masks.png">');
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
colors = [0 1 1; 1 .5 0];
exportOrthogonalPreview(background,masks,reference,colors,counts,folder);
fig = figure('Visible','off','Color','w','Position',[50 50 1500 1000]);
releaseFigure = onCleanup(@() close(fig));
tiledlayout(3,4,'TileSpacing','compact','Padding','compact');
slices = unique(round(linspace(1,size(background,3),12)));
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

function exportOrthogonalPreview(background,masks,reference,colors,counts,folder)
% Resample for display only; never change the analysis masks or image headers.
[i,j,k] = ind2sub(reference.dim,find(any(masks,4)));
centre = reference.mat * [mean(i);mean(j);mean(k);1];
[i,j,k] = ndgrid([1 reference.dim(1)],[1 reference.dim(2)],[1 reference.dim(3)]);
corners = reference.mat * [i(:)';j(:)';k(:)';ones(1,numel(i))];
spacing = min(sqrt(sum(reference.mat(1:3,1:3).^2,1)));
coordinates = cell(3,1);
for dimension=1:3
    limits = [min(corners(dimension,:)),max(corners(dimension,:))];
    coordinates{dimension} = linspace(limits(1),limits(2), ...
        max(2,ceil(diff(limits)/spacing)+1));
end
% Sagittal: y/z; coronal: x/z; axial: x/y. Positive world z/y is up.
planes = [2 3 1;1 3 2;1 2 3];
names = ["Sagittal","Coronal","Axial"];
axisNames = ["x","y","z"];
fig = figure('Visible','off','Color','w','Position',[50 50 1500 650]);
releaseFigure = onCleanup(@() close(fig));
layout = tiledlayout(fig,1,3,'TileSpacing','compact','Padding','compact');
for view=1:3
    horizontal = planes(view,1); vertical = planes(view,2); fixed = planes(view,3);
    [u,v] = meshgrid(coordinates{horizontal},coordinates{vertical});
    world = repmat(centre,1,numel(u));
    world(horizontal,:) = u(:)'; world(vertical,:) = v(:)';
    voxel = reference.mat \ world;
    gray = reshape(interpn(background,voxel(1,:),voxel(2,:),voxel(3,:), ...
        'linear',0),size(u));
    rgb = repmat(gray,1,1,3);
    for tissue=1:2
        selected = reshape(interpn(double(masks(:,:,:,tissue)), ...
            voxel(1,:),voxel(2,:),voxel(3,:),'nearest',0),size(u)) > .5;
        for channel=1:3
            colorPlane = rgb(:,:,channel);
            colorPlane(selected) = .35*colorPlane(selected)+.65*colors(tissue,channel);
            rgb(:,:,channel) = colorPlane;
        end
    end
    ax = nexttile(layout);
    image(ax,coordinates{horizontal},coordinates{vertical},rgb);
    axis(ax,'image'); set(ax,'YDir','normal','Color','k');
    if horizontal==1, set(ax,'XDir','reverse'); end % Radiological convention.
    xline(ax,centre(horizontal),':w'); yline(ax,centre(vertical),':w');
    xlabel(ax,axisNames(horizontal)+" (mm)"); ylabel(ax,axisNames(vertical)+" (mm)");
    title(ax,sprintf('%s: %s = %.1f mm',names(view),axisNames(fixed),centre(fixed)));
end
title(layout,sprintf('Final aCompCor masks on mean BOLD | WM cyan (%d voxels), CSF orange (%d voxels)',counts));
subtitle(layout,'NIfTI world coordinates; crosshair at mask centroid; radiological x-axis');
exportgraphics(fig,fullfile(folder,'acompcor_masks_orthogonal.png'),Resolution=150);
savefig(fig,fullfile(folder,'acompcor_masks_orthogonal.fig'));
end

function url = fileURL(filename)
url = "file:///" + replace(replace(replace(string(filename), "\", "/"), "%", "%25"), " ", "%20");
end

function text = escapeHTML(text)
text = replace(replace(replace(text,"&","&amp;"),"<","&lt;"),">","&gt;");
end
