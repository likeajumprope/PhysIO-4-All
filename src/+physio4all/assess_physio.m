function outputs = assess_physio(runInfo, preprocessOutputs, ...
        physioOutputs, glmOutputs, example, assessmentFolder, options)
%ASSESS_PHYSIO Create PhysIO statistical reports and tSNR-gain maps.

arguments
    runInfo (1,1) struct
    preprocessOutputs (1,1) struct
    physioOutputs (1,1) struct
    glmOutputs (1,1) struct
    example (1,1) struct
    assessmentFolder {mustBeTextScalar}
    options.ComputeTsnrGains (1,1) logical = true
    options.Overwrite (1,1) logical = false
end

assessmentFolder = string(assessmentFolder);
if options.Overwrite && isfolder(assessmentFolder)
    rmdir(assessmentFolder, "s");
end
if ~isfolder(assessmentFolder)
    mkdir(assessmentFolder);
end

modelLabel = example.modelID;
filePrefix = sprintf("%s_run-%02d_%s", ...
    runInfo.subjectID, runInfo.runNumber, modelLabel);
statMapFolder = fullfile(assessmentFolder, "statistical_maps");
tsnrFolder = fullfile(assessmentFolder, "tsnr_maps");
reportCheckpointFile = fullfile(assessmentFolder, ...
    filePrefix + "_desc-statisticalMaps_checkpoint.json");
tsnrCheckpointFile = fullfile(assessmentFolder, ...
    filePrefix + "_desc-tsnr_checkpoint.json");

structuralFile = preprocessOutputs.anatomy.displayMean;

reportFiles = completedFiles(reportCheckpointFile);
if isempty(reportFiles)
    reportFiles = exportStatisticalMaps( ...
        glmOutputs.spmFile, physioOutputs.physioFile, structuralFile, ...
        example.assessment.tsnrContrastNames, statMapFolder, filePrefix);
    checkpoint.completedAt = datetime("now");
    checkpoint.modelLabel = string(modelLabel);
    checkpoint.stage = "statistical_maps";
    checkpoint.files = reportFiles;
    spm_jsonwrite(char(reportCheckpointFile), checkpoint, ...
        struct('indent', '  '));
end

tsnrFiles = completedFiles(tsnrCheckpointFile);
usesNamedPairs = isfield(example.assessment, 'tsnrComparisonMode') && ...
    example.assessment.tsnrComparisonMode == "motion-and-conditional";
if options.ComputeTsnrGains && isempty(tsnrFiles) && usesNamedPairs
    tsnrFiles = physio4all.assess_tsnr_pairs(glmOutputs.spmFile, ...
        physioOutputs.physioFile, example.assessment.tsnrComparisons, ...
        tsnrFolder, filePrefix);
    checkpoint = struct;
    checkpoint.completedAt = datetime("now");
    checkpoint.modelLabel = string(modelLabel);
    checkpoint.stage = "tsnr";
    checkpoint.method = "PhysIO contrast-adjusted tSNR, fixed fitted SPM filtering/whitening";
    checkpoint.comparisons = table2struct(example.assessment.tsnrComparisons);
    checkpoint.files = tsnrFiles;
    spm_jsonwrite(char(tsnrCheckpointFile), checkpoint, struct('indent','  '));
elseif options.ComputeTsnrGains && isempty(tsnrFiles)
    if ~isfolder(tsnrFolder)
        mkdir(tsnrFolder);
    end
    previousFolder = pwd;
    restoreFolder = onCleanup(@() cd(previousFolder));
    cd(assessmentFolder);
    referenceContrast = example.assessment.tsnrReferenceContrast;
    referenceTsnrFile = fullfile(fileparts(glmOutputs.spmFile), ...
        sprintf("tSNR_con%04d.nii", referenceContrast));
    [~, sourceTsnrFiles, ~, sourceRatioFiles] = ...
        tapas_physio_compute_tsnr_gains( ...
        char(physioOutputs.physioFile), ...
        char(glmOutputs.spmFile), ...
        referenceContrast, ...
        cellstr(example.assessment.tsnrContrastNames));
    tsnrFiles = promoteTsnrMaps( ...
        sourceTsnrFiles, sourceRatioFiles, referenceTsnrFile, ...
        example.assessment.tsnrContrastNames, tsnrFolder, filePrefix);
    checkpoint.completedAt = datetime("now");
    checkpoint.modelLabel = string(modelLabel);
    checkpoint.stage = "tsnr";
    checkpoint.referenceContrast = ...
        example.assessment.tsnrReferenceContrast;
    checkpoint.contrastNames = example.assessment.tsnrContrastNames;
    checkpoint.files = tsnrFiles;
    spm_jsonwrite(char(tsnrCheckpointFile), checkpoint, ...
        struct('indent', '  '));
end

outputs.outputFolder = assessmentFolder;
outputs.modelLabel = string(modelLabel);
outputs.statisticalMapFolder = string(statMapFolder);
outputs.statisticalMapFiles = reportFiles;
outputs.tsnrFolder = string(tsnrFolder);
outputs.tsnrFiles = tsnrFiles;
outputs.reportCheckpointFile = string(reportCheckpointFile);
outputs.tsnrCheckpointFile = string(tsnrCheckpointFile);

end

function files = completedFiles(checkpointFile)
files = strings(0,1);
if isfile(checkpointFile)
    checkpoint = spm_jsonread(char(checkpointFile));
    recordedFiles = string(checkpoint.files);
    if all(isfile(recordedFiles))
        files = recordedFiles(:);
    end
end
end

function reportFiles = exportStatisticalMaps( ...
        spmFile, physioFile, structuralFile, contrastNames, ...
        outputFolder, filePrefix)
if ~isfolder(outputFolder)
    mkdir(outputFolder);
end
% PhysIO appends pages to an existing PDF and SPM numbers existing PNGs.
% Render in an empty folder so repairing a missing file is repeatable.
renderFolder = string(tempname(outputFolder));
mkdir(renderFolder);
removeRenderFolder = onCleanup(@() rmdir(renderFolder, 's'));

spmData = load(spmFile, "SPM");
physioData = load(physioFile, "physio");
spmData.SPM = physio4all.create_assessment_contrasts( ...
    spmData.SPM, physioData.physio.model);

previousPrintFormat = spm_get_defaults('ui.print');
restorePrintFormat = onCleanup( ...
    @() spm_get_defaults('ui.print', previousPrintFormat));
spm_get_defaults('ui.print', 'pdf');

% SPM shortens the directory caption to 30 characters. Include the full
% fit ID in the title of each exported report as well.
[~, fitID] = fileparts(fileparts(spmFile));
nContrasts = numel(contrastNames);
reportFiles = strings(2 * nContrasts, 1);
for contrastIndex = 1:nContrasts
    contrastName = contrastNames(contrastIndex);
    spmContrastIndex = tapas_physio_check_get_xcon_index( ...
        spmData.SPM, char(contrastName));
    if spmContrastIndex == 0
        error("physio4all:MissingAssessmentContrast", ...
            "PhysIO did not create assessment contrast '%s'.", ...
            contrastName);
    end
    filenameLabel = makeFilenameLabel(contrastName);
    reportName = sprintf("%s_desc-%s_statmap", filePrefix, filenameLabel);
    % Keep the temporary export paths short on Windows. Apply the public
    % filenames after rendering, when the extra folder level is gone.
    renderName = "c" + contrastIndex;
    pdfFile = fullfile(renderFolder, renderName + ".pdf");
    pngFile = fullfile(renderFolder, renderName + ".png");

    tapas_physio_overlay_contrasts( ...
        'idxContrasts', spmContrastIndex, ...
        'titleGraphicsWindow', char(replace(fitID, "_", " ")), ...
        'fileReport', char(pdfFile), ...
        'fileSpm', char(spmFile), ...
        'fileStructural', char(structuralFile));
    pngFile = string(spm_print( ...
        char(pngFile), 'Graphics', 'png'));
    [~, pngName, pngExt] = fileparts(pngFile);
    reportFiles(2 * contrastIndex - 1) = moveMap(pdfFile, ...
        fullfile(outputFolder, reportName + ".pdf"));
    reportFiles(2 * contrastIndex) = moveMap(pngFile, ...
        fullfile(outputFolder, reportName + extractAfter(pngName, renderName) + pngExt));
end
end

function outputFiles = promoteTsnrMaps( ...
        sourceTsnrFiles, sourceRatioFiles, referenceFile, ...
        contrastNames, outputFolder, filePrefix)
nContrasts = numel(contrastNames);
outputFiles = strings(2 * nContrasts + 1, 1);
outputFiles(1) = moveMap(referenceFile, fullfile(outputFolder, ...
    filePrefix + "_desc-tsnrRaw_map.nii"));
for contrastIndex = 1:nContrasts
    filenameLabel = makeFilenameLabel(contrastNames(contrastIndex));
    outputFiles(2 * contrastIndex) = moveMap( ...
        sourceTsnrFiles{contrastIndex}, fullfile(outputFolder, sprintf( ...
        "%s_desc-tsnr%s_map.nii", filePrefix, filenameLabel)));
    outputFiles(2 * contrastIndex + 1) = moveMap( ...
        sourceRatioFiles{contrastIndex}, fullfile(outputFolder, sprintf( ...
        "%s_desc-tsnrRatio%sVsRaw_map.nii", ...
        filePrefix, filenameLabel)));
end
end

function destinationFile = moveMap(sourceFile, destinationFile)
sourceFile = string(sourceFile);
destinationFile = string(destinationFile);
if sourceFile ~= destinationFile
    movefile(sourceFile, destinationFile, 'f');
end
end

function label = makeFilenameLabel(value)
label = regexprep(string(value), "[^A-Za-z0-9]", "");
end
