[![Open in MATLAB Online](https://www.mathworks.com/images/responsive/global/open-in-matlab-online.svg)](https://matlab.mathworks.com/open/github/v1?repo=likeajumprope/physio-4-all)

# PhysIO-4-All

Repository demonstrating the application of the PhysIO toolbox to a wide range of public fMRI datasets, with an emphasis on OpenNeuro.

## Dependencies

This repository depends on upstream copies of:

- [SPM](https://github.com/spm/spm)
- [PhysIO](https://github.com/ComputationalPsychiatry/PhysIO)

Both dependencies are included as pinned Git submodules under `external/`:

```text
external/
  spm/
  PhysIO/
```

Note: `physio4all_setup.m` adds the pinned SPM and PhysIO copies under `external/` to the MATLAB path and puts PhysIO as a link/copy to `external/spm/toolbox/PhysIO` to work with the SPM Batch Editor.

The pipeline uses Image Processing Toolbox to read BOLD headers with
`niftiinfo`. PhysIO's small-ROI PCA fallback also uses Statistics and
Machine Learning Toolbox.

## Installation

### Simple Installation

Clone the repository and run the setup script:

```bash
git clone https://github.com/likeajumprope/PhysIO-4-All.git
cd PhysIO-4-All
```

Then start MATLAB in the repository root and run:

```matlab
physio4all_setup
```

This does

1. Download/Initialize the SPM and PhysIO dependencies (Git submodules) to `external/`.
2. Link `PhysIO` to `external/spm/toolbox/PhysIO` for usage of PhysIO in the SPM Batch Editor.
3. Adds the right folders to the Matlab path.

## Example Data

Example datasets use a stable canonical ID of the form
`<source>_<accession>_<mnemonic>`. Public callers also accept the shorter
mnemonic. The currently registered examples are:

| Mnemonic | Canonical ID | Data location |
|---|---|---|
| `brainstemfmri` | `openneuro_ds004808_brainhack23` | `data/openneuro/ds004808` |
| `fastfmri` | `openneuro_ds004645_fastfmri` | `data/openneuro/ds004645` |

Run `physio4all_download_example_data("info")` to list registry metadata.

`brainstemfmri` identifies the Mazancieux et al. (2023) brainstem local-global
task dataset, with default participant `sub-46`. The legacy alias
`brainhack23` and canonical storage ID remain valid, so existing derivatives
can be reused. Its physiological recordings come from the accompanying OSF
project. Missing OSF recordings produce a download warning.

The command examples use `fastfmri`, which downloads 7T resting-state fMRI and BIDS physiology from
the pinned OpenNeuro `ds004645` version 1.0.0 snapshot:

```matlab
physio4all_download_example_data("fastfmri")
physio4all_download_example_data("fastfmri", [1 2])
```

This defaults to `sub-01`, accepts subject numbers 1 through 15, and stores
the subset under `data/openneuro/ds004645`. NIfTI images are decompressed for
SPM; the BIDS physiology files remain compressed.

## Run the Study

[`physio4all_run_study.m`](physio4all_run_study.m) is the master script to run
the model-comparison study. It selects participants with complete physiological
recordings in every configured run: 20 brainstem fMRI participants and 14 Fast fMRI
participants, totaling 108 runs and 756 analyses across models 001–007.

Run the script with its default settings to inspect `studySubjects`,
`studyRuns`, and `studyJobs` without downloading or processing data. Review
the input, work, and derivative roots in its settings section, then enable
`downloadData` and/or `executeStudy` as needed. The configured roots are under
`C:\Users\kasperla\TEMP\physio4all`, outside OneDrive.

Each subject is the unit of work: download their inputs, validate all their
runs, then process every run with all seven models. This subject boundary is
intended for future submission as separate jobs. The script uses the current
`Preproc`, `GLM`, and `Assess` presets and resumes compatible completed stages
with `OverwriteFrom="none"`.

### Two-run OHBM analysis

[`physio4all_run_ohbm_abstract.m`](physio4all_run_ohbm_abstract.m) runs the full
brainstem fMRI sub-46/run-01 and Fast fMRI sub-01/run-01 acquisitions with models
001 (RETROICOR + HRV + RVT), 002 (fixed aCompCor), and 007 (both). All include
six motion regressors and use `preproc-001`/`glm-001`, without task regressors.
It downloads missing inputs and resumes compatible completed stages.
If the brainstem dataset's optional T1w image is absent from the public dataset, the
downloader warns and preprocessing uses the documented mean-BOLD segmentation
fallback. This anatomy source is recorded in preprocessing outputs.

```matlab
physio4all_run_ohbm_abstract(PlanOnly=true) % inspect without processing
physio4all_run_ohbm_abstract               % execute all six analyses
physio4all_run_ohbm_abstract(Examples="fastfmri", ...
    OutputRoot="C:\Users\kasperla\TEMP\physio4all\ohbm_abstract\fastfmri")
```

`Examples` selects either registered mnemonic or both. Each selected dataset
keeps its three models together. Use distinct `OutputRoot` folders when
processing different datasets concurrently; the pipeline's subject locks
prevent overlapping jobs for the same participant.

The default input/work/derivative roots are under
`C:\Users\kasperla\TEMP\physio4all`; all can be overridden with name-value
arguments. `OutputRoot` defaults to `ohbm_abstract` under that root. Its
`index.html` links QC, assessment reports and progress; `status.csv` records
job failures as well as completion. `figure2_inputs.csv` lists the four F maps
per run and their degrees of freedom: model 001 **All Phys** (`assess-002`),
model 002 **Noise Rois**, and model 007 **Recordings**/**Noise Rois**
(`assess-001`). The combined-model tests measure each block conditional on
the other block and motion. F statistics do not measure variance explained.

QC is exported before fitting: beat-to-beat intervals and their CSV, final
WM/CSF masks overlaid on mean BOLD (linked sagittal/coronal/axial views and
a native-slice montage), and PNG previews of the saved PhysIO
figures. Original `.fig` files, NIfTI masks and PCA loading maps remain in
the model's physiology folder. The report links the exact mean image and final
mask files; orthogonal overlays are also saved as editable MATLAB figures.
PhysIO verbosity level 2 shows ROI diagnostics interactively, while this export
preserves the anatomical overlay in the report. QC still requires human review. The runner
checks shared BOLD inputs, motion/recording regressors and aCompCor component
spaces across the three models. Assessment previews use p<0.001 uncorrected;
tSNR gains use raw data as their reference.

For background execution on Windows, use a separate R2026b process (replace
the repository path). Keep the configured portable Java 17 runtime available:

```powershell
$env:MATLAB_JAVA = 'C:\Users\kasperla\TEMP\physio4all\runtimes\jdk-17.0.21.1+2-jre'
Start-Process 'C:\Program Files\MATLAB\R2026b\bin\matlab.exe' -WindowStyle Hidden -ArgumentList '-wait -batch "addpath(''C:/path/to/PhysIO-4-All''); physio4all_run_ohbm_abstract" -logfile "C:\Users\kasperla\TEMP\physio4all\ohbm_background.log"'
```

### tSNR gains over motion and other physiological regressors

GLM recipes `glm-001` (80% masking) and `glm-002` (20% masking) set
`runtime.maxMemoryBytes = 2^32` (4 GiB) and `runtime.residualsInMemory = true`.
These temporarily set SPM's `stats.maxmem` and `stats.resmem` during fitting;
the previous session defaults are restored afterward. `maxmem` controls fitting
chunk size, not total MATLAB RAM. `resmem` keeps standardized residual images
for smoothness estimation in RAM rather than temporary disk files. These
execution preferences do not invalidate compatible existing fits.

The OHBM runner accepts `GLM="glm-002", Assess="assess-003"`; use a separate
`OutputRoot` for the new study report. Changing the masking threshold requires
new fitting and assessment, while preprocessing and regressors can be reused.

`assess-003` uses PhysIO's contrast-adjusted tSNR calculation with named,
model-dependent correction sets. It reuses the existing fit and computes
each required tSNR state once. With M=motion, R=available recording regressors
(RETROICOR/HRV/RVT), and A=aCompCor, it exports:

| Model type | tSNR numerator / denominator correction sets |
| --- | --- |
| Recordings (001, 004–006) | (M+R) / M |
| aCompCor (002–003) | (M+A) / M |
| Combined (007) | (M+R) / M; (M+A) / M; (M+R+A) / M; (M+R+A) / (M+R); (M+R+A) / (M+A) |

```matlab
results = physio4all_run("fastfmri", Subject="sub-01", Run=1, ...
    Model="model-007", Assess="assess-003", Stages="assess_physio", ...
    DataRoot="C:\Users\kasperla\TEMP\physio4all\data", ...
    WorkRoot="C:\Users\kasperla\TEMP\physio4all\work", ...
    DerivativesRoot="C:\Users\kasperla\TEMP\physio4all\derivatives");
```

Compatible preprocessing, regressor generation and GLM estimation are reused.
The new assessment folder contains the usual F reports, each corrected tSNR
map, ratio maps, percent-gain maps (`100*(ratio-1)`), and CSV/JSON descriptions
of numerator/denominator sets and column indices. It preserves the existing
`assess-001`/`assess-002` outputs and their raw-reference definitions.
All states within a fit share its SPM filtering, whitening and analysis mask;
reduced-model covariance is not re-estimated. These are descriptive tSNR gains,
not model-complexity-corrected performance scores. The column selection and
pair list depend on model type, while the computation belongs to assessment.

## Run an Example

To discard initial stored volumes consistently throughout the pipeline:

```matlab
results = physio4all_run("fastfmri", Subject="sub-01", Run=1, ...
    DummyVolumes=62, QuickCheck=true, QuickCheckVolumes=100, ...
    DataRoot="C:\Users\kasperla\TEMP\physio4all\data", ...
    WorkRoot="C:\Users\kasperla\TEMP\physio4all\work", ...
    DerivativesRoot="C:\Users\kasperla\TEMP\physio4all\derivatives");
```

This processes source volumes 63–162 (one-based). At TR=0.227 s,
62 volumes correspond to 14.074 s. `QuickCheckVolumes` counts retained volumes,
capped at the available remainder. Set `QuickCheck=false` to process all
remaining volumes, or `Stages="preprocess"` for a realignment-only comparison.
`DummyVolumes` counts volumes present in the raw NIfTI, not preparation scans
already omitted by the scanner. Outputs have a distinct `_dummy-0062` run
suffix. The default zero preserves existing outputs; `QuickCheckDummyVolumes`
remains a compatibility alias when `QuickCheck=true` (the counts are not added).

PhysIO creates recording, motion and aCompCor regressors together for the retained
images; no regressor rows are cropped or concatenated afterward. For fastfmri
(BIDS without scan triggers), `DummyVolumes*TR` is added to
`log_files.relative_start_acquisition`, on top of the physiological JSON's
`StartTime` alignment. Nominal timing with `align_scan='first'` starts at that
new origin. For Siemens Tics, `Nprep` selects the retained recorded scan events
while preserving their clock alignment; BIDS with triggers uses `Ndummies`.
`Nscans` always counts retained images, matching the motion file and aCompCor
input. The source volume range and nominal offset are recorded in the pipeline
results, and PhysIO saves its effective timing parameters. Original recording
files are retained for preprocessing and QC. Task events, if introduced later,
must also be referenced to the retained acquisition start.

The OHBM runner accepts `Examples="fastfmri", DummyVolumes=62`; use a separate
`OutputRoot` to preserve its previous summary tables. The study script exposes a
per-dataset `studySelection.DummyVolumes` column. Defaults remain zero. The
paper's 14-second exclusion was for spectral analysis; the optimal realignment
exclusion still requires full-run QC.

```matlab
physio4all_setup
results = physio4all_run("fastfmri", ...
    Subject="sub-01", Run=1, Model="model-001");
```

The model family keeps motion regression, 3 mm GLM smoothing, and SPM GLM
settings consistent while varying the physiological regressors:

| Model | Physiological regressors |
| --- | --- |
| `model-001` | RETROICOR + HRV + RVT (default) |
| `model-002` | aCompCor (CONN-style): four PCs + mean from each of WM and CSF |
| `model-003` | aCompCor (fMRIPrep Style): PCs exceeding 50% variance + mean from each tissue |
| `model-004` | RETROICOR |
| `model-005` | RETROICOR + RVT |
| `model-006` | RETROICOR + HRV |
| `model-007` | RETROICOR + HRV + RVT + CONN-style aCompCor (same tissue regressors as model-002) |

All models retain six motion regressors. Motion censoring is off by default;
set `model.physio.movementCensoringEnabled = true` in a configuration to enable
its configured outlier-regressor method and threshold. Give the variant its own
model ID to keep both sets of results.

For example, select `Model="model-002"` or `Model="model-003"` in the call
above. Both aCompCor variants run entirely in PhysIO and use unsmoothed,
realigned BOLD for PCA. Preprocessing uses a single uncompressed `*_T1w.nii`
in the subject's `anat/` directory when available and registers it to mean BOLD.
Otherwise SPM segments the unsmoothed realignment mean directly. Its WM/CSF
maps are already on the functional grid. Both paths work without recordings.
Review those masks before interpreting results, especially for partial
brain coverage. See [model settings and references](models/README.md) for
the CONN/fMRIPrep connections and the differences from those pipelines.

Use `Model="model-007"` to combine the full recording model with CONN-style
aCompCor. It requires physiological recordings and tissue masks, with motion
included once. Its default F-maps test `Recordings` conditional on aCompCor
and `Noise Rois` conditional on recordings. See the
[nested comparison details](models/README.md#combined-recordings-and-acompcor).

The four MATLAB config files can be selected independently. Specifying only
`Model` uses the default preprocessing, GLM, and assessment presets.

| Option | Default preset | Settings |
| --- | --- | --- |
| `Preproc` | [preproc-001](preproc/physio4all_preproc_001.m) | Realignment, smoothing, anatomical source |
| `Model` | Dataset default | PhysIO regressors and suggested contrasts |
| `GLM` | [glm-001](glm/physio4all_glm_001.m) | High-pass filter, serial correlations, mask threshold |
| `Assess` | [assess-001](assess/physio4all_assess_001.m) | Contrast selection, tSNR reference and gain maps |

For example, `Preproc="preproc-001", Model="model-003", GLM="glm-001", Assess="assess-001"`
puts the fit in `glm/preproc-001_model-003_glm-001/`. Changing only
`Assess` reuses that fit. To keep two variants of a stage, copy its config
file to the next free number and update its declared ID.

For a fresh run that keeps disposable preprocessing files on a local scratch
disk while retaining durable outputs under the repository's `derivatives/`
folder, use:

```matlab
physio4all_setup
results = physio4all_run("fastfmri", ...
    Subject="sub-01", ...
    Run=1, ...
    Model="model-001", ...
    WorkRoot=fullfile(tempdir, "physio4all", "work"), ...
    OverwriteFrom="compute_physio", ...
    EnableDiary=true, ...
    ComputeTsnrGains=true, ...
    Verbose=true);
```

`WorkRoot` can point to any writable scratch location. `OverwriteFrom`
specifies the first stage to force and includes its downstream stages up to
the endpoint selected by `Stages`:

| `OverwriteFrom` | Forced stages (with default `Stages`) |
| --- | --- |
| `"none"` (default) | None; resume compatible completed work and create missing stages |
| `"all"` or `"preprocess"` | All four stages |
| `"compute_physio"` | PhysIO, GLM, assessment |
| `"fit_glm"` | GLM, assessment |
| `"assess_physio"` | Assessment |

The boundary is inclusive. `Stages` chooses the endpoint; `OverwriteFrom`
chooses which of the required stages to recompute. For example,
`Stages="fit_glm", OverwriteFrom="compute_physio"` reuses preprocessing and
recomputes PhysIO plus the GLM, without running assessment. A boundary beyond
the requested endpoint is rejected. A scalar boundary avoids retaining a
downstream fit after explicitly regenerating its regressors. Downstream stages check upstream file signatures on resume.

With `OverwriteFrom="none"`, the pipeline resumes complete stages and fills in
missing outputs. Diaries append on each run. Assessment can add contrasts to `SPM.mat`.

Unless `Stages` is specified, the pipeline runs preprocessing, PhysIO
computation, GLM estimation, and assessment.

### Quick checks and shared preprocessing

Use `QuickCheck=true` with any dataset/model to run the first 100 volumes
(or all volumes if the run is shorter). `QuickCheckVolumes=150` changes
the limit. The default `QuickCheck=false` processes the full run.

```matlab
results = physio4all_run("fastfmri", Model="model-002", QuickCheck=true, ...
    WorkRoot=fullfile(tempdir, "physio4all", "work"), ...
    DerivativesRoot=fullfile(pwd, "derivatives"));
```

Quick-check outputs use a separate `run-01_quickcheck-0100/` namespace,
including their logs, images, regressors, GLMs, and assessments. Realignment
and smoothing only process the excerpt. T1 segmentation still processes
the full anatomical image. PhysIO's timing settings identify the retained
acquisition window and generate all regressor blocks for it directly.
These short runs check execution; their statistics
and estimated PCA components are not a substitute for full-run analysis.

`OverwriteFrom="none"` is the default. Models with identical BOLD inputs,
volume counts, and preprocessing settings reuse the same images, regardless
of model ID. Each named stage records its settings and input signatures in
`provenance.json`. Changed upstream inputs trigger a rebuild. Editing the
settings behind an existing ID reports the changed fields. Choose a new ID
to keep both versions or use `OverwriteFrom` to replace the old result.
BOLD input signatures use dataset-relative paths, file sizes, and modification
times. Preserve timestamps when copying data. SPM fits and segmentation files
can contain absolute paths and need to be checked when moving derivatives.
Schedule one job per subject at a time to share segmentation safely. If a
process is killed, remove its `.physio4all-running` directory after it exits.

For every model with a subject T1w, `Stages="preprocess"` also returns
`results.preprocess.anatomy.tissueFiles` (native WM, CSF),
`results.preprocess.anatomy.transformFile` (T1w to mean BOLD), and
`results.preprocess.anatomy.alignedT1` (bias-corrected T1 sampled on the
mean-BOLD grid for checking the registration).
The subject's `anat/` derivative holds the segmentation shared across runs
and excerpts. Each run caches its own alignment under `preproc/preproc-001/coreg/`.
Changing a threshold or erosion setting only rebuilds the masks and dependent
model outputs. Changing the PC count can reuse the masks as well.
`OverwriteFrom="preprocess"` explicitly rebuilds the anatomy for a
run. Without a T1w, segmentation is specific to the mean BOLD used,
including the run and quick-check volume selection. Inspect EPI-derived
tissue masks carefully where contrast is weak, distorted, or coverage is partial.

### First-level glass-brain coordinates

Preprocessing reads `Affine` from SPM's segmentation output (`*_seg8.mat`).
It maps source-image millimetres to tissue-template millimetres. For T1w
segmentation the pipeline first maps BOLD coordinates back to T1w; for
mean-EPI segmentation those frames already coincide. From this affine it
keeps the closest proper rotation and sets the translation so the affine's
estimated MNI origin stays at zero. The matrix is available as
`results.preprocess.anatomy.boldToDisplay`.

SPM uses this rigid frame for the fitted first-level maps, peak coordinates,
and glass-brain display. `anatomy.displayMean` is the matching report background.
When a T1w is available, `anatomy.displayT1` is a full-resolution bias-corrected
structural underlay in the same display frame. Select this file in SPM Results
under **overlays > sections**. It is exported automatically as
`coreg/<key>_display_T1w.nii`, with both NIfTI sform and qform updated and no
voxel interpolation. The transform is
`boldToDisplay * sourceToBold * originalT1Affine`. The original T1w and
`anatomy.alignedT1` remain in their original/native-BOLD frames respectively;
the latter is for registration QC, not overlaying the reoriented GLM maps.
Without a T1w, `anatomy.displayT1` is empty; use `anatomy.displayMean`.

Resuming with `Stages="preprocess"` and `OverwriteFrom="none"` creates missing
display exports while reusing completed preprocessing, segmentation and
registration. Use the same dataset, subject, run, preprocessing ID, roots and
`DummyVolumes` selection as the original analysis. No GLM refit is required.

Each voxel keeps its acquired size and position relative to its neighbours.
Peak locations are approximate. A short slab can fit inside the template
outline at several different positions. In the ds004645 sub-01 quick check,
the T1w and EPI-only estimates placed the slab centre about 47 mm apart.
Inspect the tissue masks and registration before anatomical interpretation.
Use the normalized maps and a shared coverage mask for voxelwise group analysis.

### Standard-space first-level maps

Set `NormalizeMaps=true` on a pipeline run that includes assessment to
export 3-D result maps to the MNI grid of the pinned SPM tissue template.
The default is false. The export uses the deformation from the selected
segmentation source (T1w or mean EPI). It can be enabled
on a completed analysis with `OverwriteFrom="none"`.

```matlab
results = physio4all_run("fastfmri", Subject="sub-01", Model="model-001", ...
    NormalizeMaps=true, WorkRoot=fullfile(tempdir, "physio4all", "work"), ...
    DerivativesRoot=fullfile(pwd, "derivatives"));
maps = results.assessment.standardSpace;
```

SPM writes the subject deformation from its saved segmentation parameters.
The export composes this deformation with the run's rigid registration and
samples each map once, with trilinear interpolation and no modulation or
additional smoothing. The GLM analysis mask uses nearest neighbour.
The 4-D BOLD series stays in its acquisition frame. First-level maps retain
the native voxel grid with the rigid display orientation.
The exported files are under the run's `standard_space/<preproc>_<model>_<glm>_<assess>/` folder.

* `maps.effectFiles` and `maps.effectNames` identify signed, unthresholded
  T-contrast estimates (`con_*.nii`). For an ordinary second-level model,
  select the same scientific contrast and scaling for each participant.
* `maps.statisticFiles` contains normalized T/F statistics for display.
  The supplied nuisance models generate omnibus F contrasts, so their
  signed-effect list can be empty. Individual aCompCor PC coefficients
  also lack a consistent sign and component identity across participants.
* `maps.tsnrFiles` contains the requested tSNR and gain summaries. A paired
  between-model comparison of the same tSNR metric measures a denoising
  difference. Interpret in-sample gains in light of model degrees of freedom.
* `maps.maskFile` identifies analyzed voxels. Check each registration and
  define common coverage before group inference, particularly for the
  partial-coverage fast-fMRI acquisition.

See [SPM group analysis](https://www.fil.ion.ucl.ac.uk/spm/docs/wikibooks/Group_Analysis/)
and [a published native-space first-level example](https://doi.org/10.1212/WNL.0000000000200667).

Pipeline output is also appended incrementally to a predictable diary:

```text
derivatives/<example>/<subject>/<run>/logs/<model>/
    <subject>_<run>_<model>_pipeline.log
```

Follow a running pipeline from PowerShell with:

```powershell
Get-Content .\derivatives\<example>\<subject>\<run>\logs\<model>\*.log -Wait
```

Set `EnableDiary=false` to disable logging, or pass `LogFile="path/to/log"`
to choose a different location.

## Pipeline Description (`physio4all_run`)

```mermaid
flowchart TD
    config["Resolve example + stage configs<br/>Input paths, acquisition metadata, and processing settings"]

    subgraph inputs["Input data"]
        bold["fMRI BOLD images<br/>NIfTI time series"]
        recordings["Cardiac and respiratory recordings<br/>For recording-based models"]
        anatomy["Subject T1w, when available"]
        timing["Scan timing and acquisition metadata<br/>Triggers / BIDS timing, TR, volume and slice counts"]
    end

    config -.-> inputs
    bold --> preprocess["1. preprocess<br/>Realign and optionally smooth BOLD<br/>Segment T1w or unsmoothed run mean"]
    preprocess -->|Processed BOLD| glm["3. fit_glm<br/>Fit nuisance-only SPM GLM"]
    preprocess -->|Motion and unsmoothed BOLD| physio["2. compute_physio<br/>Model-specific physiological regressors<br/>Recordings or anatomical noise-ROI PCA, plus movement"]
    recordings --> physio
    anatomy -->|Segment and register to mean BOLD| preprocess
    preprocess -->|Tissue maps and transform for aCompCor| physio
    timing --> physio
    timing -->|TR| glm
    physio -->|multiple_regressors.txt| glm
    physio -->|physio.mat| assess["4. assess_physio<br/>Create PhysIO contrasts<br/>Assess statistical maps and optional tSNR gains"]
    glm -->|Estimated SPM model| assess
    preprocess -->|Mean BOLD for overlays| assess
    assess --> reports["Assessment outputs<br/>PDF / PNG statistical maps<br/>NIfTI tSNR and gain maps when enabled"]
    assess -->|NormalizeMaps=true| standard["3-D maps and analysis mask in MNI space"]
```

Solid arrows show data flow; the dotted arrow shows input resolution. The
dataset definition supplies acquisition metadata to the four configured stages.

`physio4all_run` loads the dataset definition from `examples/`, applies the
selected stage configurations, resolves the input files and output roots,
starts the diary, and coordinates four stages:

| Stage | Main function | Broad purpose | Durable output |
|---|---|---|---|
| `preprocess` | `physio4all.preprocess`, `physio4all.preprocess_anatomy` | Realign BOLD, optionally smooth it, and segment the T1w or unsmoothed mean EPI. | Functional images, motion parameters, tissue maps, rigid display transform and report background. |
| `compute_physio` | `physio4all.compute_physio` | Build regressors from recordings or from unsmoothed BOLD in WM/CSF masks, plus the configured motion terms. | `physio.mat`, `multiple_regressors.txt`, and model-specific diagnostics. |
| `fit_glm` | `physio4all.fit_glm` | Specify and estimate a nuisance-only SPM first-level model using the processed BOLD data and PhysIO regressors. | `SPM.mat`, beta images, residual variance, resels per voxel, and analysis mask. |
| `assess_physio` | `physio4all.assess_physio` | Create PhysIO contrasts and export visual statistical-map and tSNR comparisons. | PDF/PNG statistical maps, NIfTI tSNR maps, and assessment checkpoints. |

The default `Stages` value runs all four stages. A request for a later stage
also resolves its upstream products. With `OverwriteFrom="none"`, compatible
completed stages are reused. A stage-valued `OverwriteFrom` forces that stage
and the downstream required stages. The returned `results` struct records the resolved
configuration, roots, and outputs from every stage that ran or was reused.

On resume, preprocessing checks its input/settings signature and images.
PhysIO requires its MAT file and a finite regressor matrix with one row per
processed volume. The GLM checks the fitted model in `SPM.mat` and its image
files. Assessment checks the files listed in each report and tSNR checkpoint.

The pipeline keeps downloaded data unchanged:

```text
data/          downloaded inputs
work/          disposable preprocessing files
derivatives/   PhysIO, GLM, statistical maps, and assessment reports
```

Reusable implementation functions live in the `physio4all` namespace under
`src/+physio4all`. The setup function adds `src`, which is the namespace
parent, and does not add the `+physio4all` folder itself.

## Repository Structure

The `examples/` folder contains **code and documentation describing each
example**, not the downloaded example data. An example definition specifies
how to find the dataset files, which acquisition metadata and PhysIO settings
to use, and which pipeline options are appropriate for that dataset.

When adding an example, register its ID and mnemonic in
[`physio4all_example_registry.m`](physio4all_example_registry.m), then add
its `physio4all_example_<id>.m` configuration and a short README under
`examples/<id>/`. The downloader calls `physio4all_download_example_data_<id>.m`
with the destination `<DataRoot>/<source>/<accession>` (lowercase source).
Reuse an existing model when only the dataset changes.

```text
PhysIO-4-All/
|-- examples/                       Dataset-specific configurations and documentation
|   |-- openneuro_ds004808_brainhack23/
|   |   |-- physio4all_example_openneuro_ds004808_brainhack23.m
|   |   `-- README.md
|   `-- openneuro_ds004645_fastfmri/
|       |-- physio4all_example_openneuro_ds004645_fastfmri.m
|       `-- README.md
|-- preproc/                        BOLD preprocessing and anatomical source presets
|-- glm/                            First-level GLM presets
|-- assess/                         Assessment presets
|-- models/                         PhysIO regressor presets
|   |-- physio4all_model_001.m … physio4all_model_006.m
|   `-- README.md                   Model catalog and pipeline summaries
|-- src/
|   `-- +physio4all/                Reusable pipeline namespace
|-- tests/                          MATLAB unit tests
|-- data/                           Downloaded input datasets (Git-ignored)
|-- work/                           Disposable processing copies/intermediates (Git-ignored)
|-- derivatives/                    Durable pipeline outputs (Git-ignored)
|-- physio4all_run.m                Public pipeline entry point
|-- physio4all_setup.m              Path and dependency setup
`-- physio4all_download_example_data.m
```

This separation keeps dataset-specific decisions small and reviewable while
sharing the preprocessing, PhysIO computation, GLM, and assessment
implementation across all examples. Downloaded inputs remain unchanged under
`data/`; SPM can modify copies under `work/`; and outputs intended for review
or reuse are written under `derivatives/`.

### Derivative output layout

The layout below shows `model-003` with the default stage presets under
`DerivativesRoot`. Quick checks append
`_quickcheck-<NNNN>` to the run folder.

```text
derivatives/
`-- <example-id>/
    `-- <subject-id>/
        |-- anat/seg-T1w/                      Shared native T1w segmentation
        `-- run-<NN>/
            |-- preproc/preproc-001/
            |   |-- r<bold>.nii, mean<bold>.nii, rp_<bold>.txt
            |   |-- sr<bold>.nii                When smoothing is enabled
            |   |-- coreg/                      Run alignment and display mean
            |   |-- noise_rois/<mask-settings>/           Shared extraction masks for tissue PCA
            |   |-- seg-meanBOLD/                When using the run mean as anatomy
            |   `-- preprocessing_checkpoint.json
            |-- physio/preproc-001_model-003/    Regressors and diagnostics
            |-- glm/preproc-001_model-003_glm-001/
            |-- assessment/preproc-001_model-003_glm-001_assess-001/
            |   |-- statistical_maps/           PDF and PNG overlays
            |   |-- tsnr_maps/                  Raw, model, and ratio images
            |   `-- *_checkpoint.json
            |-- standard_space/preproc-001_model-003_glm-001_assess-001/   Optional MNI maps and normalization.mat
            `-- logs/<model>/*_pipeline.log
```

Each dataset selects a default model. To keep two configurations available
by name for comparisons, give each its own ID in the [model catalog](models/README.md).


### Manual Installation

If you prefer to initialize dependencies yourself, clone the repository together with its submodules:

```bash
git clone --recurse-submodules https://github.com/likeajumprope/PhysIO-4-All.git
cd PhysIO-4-All
```

If you already cloned the repository without submodules, fetch them with:

```bash
git submodule update --init --recursive
```

Then start MATLAB in the repository root and run:

```matlab
physio4all_setup
```

The setup script adds the required SPM and PhysIO folders to the MATLAB path and validates that both submodules are present and in the right location.

## Notes

- GitHub ZIP downloads do not include submodule contents.
- Please use `git clone --recurse-submodules` for a complete installation.
- Dependency versions are pinned by submodule commit for reproducibility.
