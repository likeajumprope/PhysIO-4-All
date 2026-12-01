# Nuisance models

Each model specifies PhysIO regressors and suggests contrast names for
assessment. The `Preproc`, `GLM`, and `Assess` presets configure the
other stages. Acquisition details and file discovery live under `examples/`.

Select a model with `physio4all_run(..., Model="model-002")`. All seven models
use the same six motion parameters with motion censoring disabled, 3 mm
GLM smoothing, 128 s SPM high-pass filter, and AR(1) serial correlations.
There is no global-signal regression. These are nuisance-only assessment
GLMs; they do not include a task design or implement connectivity analysis.

| ID | RETROICOR | HRV | RVT | Anatomical PCA |
| --- | --- | --- | --- | --- |
| model-001 | yes | yes | yes | no |
| model-002 | no | no | no | 4 PCs + mean, separately in WM and CSF |
| model-003 | no | no | no | >50% variance PCs + mean, separately in WM and CSF |
| model-004 | yes | no | no | no |
| model-005 | yes | no | yes | no |
| model-006 | yes | yes | no | no |
| model-007 | yes | yes | yes | 4 PCs + mean, separately in WM and CSF |

The RETROICOR models use cardiac order 3, respiratory order 4, and interaction
order 1. HRV and RVT use zero response-function delay. RVT uses the Hilbert method.

## Optional motion censoring

`model.physio.movementCensoringEnabled = false` in model-001 is inherited by
all seven models. This maps to PhysIO's `censoring_method='none'` and retains
the six motion regressors. Set it to `true` in a model configuration to use
`movementCensoringMethod` and `movementCensoringThreshold` (currently
`"MAXVAL"` and `[3 Inf]`).

CONN includes outlier/scrubbing regressors in its default denoising pipeline.
fMRIPrep produces motion-outlier columns for optional downstream use; it
does not apply denoising itself. These choices are separate from aCompCor's
component selection. Our switch is off to simplify model comparisons.
Even without censoring, physiological component counts and design rank can
still change residual degrees of freedom. For identical input motion and
thresholds, censoring would add the same outlier columns to each model.

To compare censoring on and off, give each variant its own model ID and
select the same preprocessing preset for both.

## aCompCor settings in PhysIO

The two variants use PhysIO's `model.noise_rois`. Preprocessing and regressor
extraction use the images in this order.

1. **Segment the subject T1w or the run's unsmoothed mean EPI.** SPM writes the bias-corrected image and native
   WM and CSF probability maps (`c2` and `c3`). Runs and quick checks share
   T1w maps under `anat/seg-T1w/`. Mean-EPI maps live in `seg-meanBOLD/` under
   the preprocessing folder for that run and volume selection.
2. **Align anatomy to the run.** BOLD realignment corrects motion within the
   functional series. Preprocessing therefore also estimates one rigid
   transform from the bias-corrected T1w to this run's mean BOLD. It saves the
   transform separately so each run can use the same native tissue maps.
   The mean-EPI fallback already has the correct alignment.
3. **Make extraction masks.** During `compute_physio`, threshold each posterior
   at >0.5 and erode once on the source grid. T1w masks also need the saved
   transform and nearest-neighbour reslicing. EPI erosion uses EPI-sized voxels.
   The masks must match the unsmoothed BOLD grid and retain enough voxels.
   Changing the threshold or erosion selects new masks.
4. **Extract regressors with PhysIO.** PhysIO can register each supplied ROI
   separately and threshold and erode after reslicing to the functional grid.
   One BOLD voxel can cover several anatomical voxels. To preserve the native
   erosion and the shared anatomical transform, pass the prepared binary masks
   with `thresholds=0.5`, `n_voxel_crop=0`, and `force_coregister='No'`.
   PhysIO extracts means and PCs from **unsmoothed realigned** BOLD. The GLM
   uses smoothed BOLD. Inspect mask overlays, especially for partial coverage.

For model-002, `n_components=[4 4]` requests four PCs per tissue. PhysIO adds
the mean automatically, yielding ten anatomical regressors. For model-003,
`n_components=[0.5 0.5]` requests enough PCs to strictly exceed 50% cumulative
variance in each tissue, followed by the additional means. Thus its regressor
count varies across subjects/runs. These fractions refer to PhysIO's
mean-centered PCA variance, not the variance of the final voxelwise GLM.

PhysIO removes voxelwise means and linear trends before PCA and centers the
data across voxels. It does not implement CONN's projection against all other
confounds before PCA, or fMRIPrep's pre-PCA high-pass filtering. The downstream
SPM high-pass filter is retained consistently across this model family.
PhysIO's small-ROI PCA fallback can require Statistics and Machine Learning
Toolbox when the number of ROI voxels does not exceed the number of volumes.

## Relationship to CONN, fMRIPrep, and the cited comparison

[CONN's current denoising documentation](https://web.conn-toolbox.org/fmri-methods/denoising-pipeline)
describes a tissue mean plus four PCs from each of eroded WM/CSF masks
(posterior >50%). It also uses motion derivatives, scrubbing, session/task
terms, and temporal filtering; its PCA is conditioned on other confounds.
Model-002 adopts the tissue/component-count choice, while retaining the
common PhysIO-4-All motion and GLM settings. It is a CONN-inspired PhysIO
model, not an exact reproduction of the CONN denoising pipeline.

[fMRIPrep's current output documentation](https://fmriprep.org/en/stable/outputs.html#confounds)
describes separate WM, CSF, and combined-mask decompositions, by default
retaining components explaining the top 50% of variance. Users choose a
subset of decompositions for denoising. Model-003 adopts the variance rule
for separate WM and CSF, without importing fMRIPrep outputs or adding a
combined-mask decomposition. PhysIO's extra means, masks, detrending, and
PCA implementation remain different. It should be described as a
fMRIPrep-inspired selection rule, not as fMRIPrep-equivalent confounds.

The **February 22, 2023 version** of
[Krentz et al., doi:10.1101/2023.02.22.529506](https://doi.org/10.1101/2023.02.22.529506)
(section 2.3.2; [accessible full text](https://www.researchgate.net/publication/368828287_A_Comparison_of_fMRI_Data-Derived_and_Physiological_Data-Derived_Methods_for_Physiological_Noise_Correction))
selected the first **five PCA components total** from the fMRIPrep confounds
file, described as derived from WM and CSF masks. The passage does not
identify the exact mask provenance of each selected column. It does not
specify five components per tissue or variance-based selection. The authors
compared aCompCor, ICA-AROMA, RETROICOR, and combinations; RETROICOR had 18
regressors. Their comparison used shuffled additional regressors to balance
degrees of freedom and 6 mm smoothing in the tSNR analysis. Neither model-002
nor model-003 is a replication of that complete protocol. Later preprint
revisions exist; these method details are explicitly tied to the 2023 text.

## Combined recordings and aCompCor

`model-007` combines the full recording-based model (`model-001`) with the
CONN-style aCompCor model (`model-002`). It uses the same tissue masks,
unsmoothed BOLD, and four PCs plus mean per tissue as model-002. The six
motion regressors are included once. With the default orders and delays,
the model has 36 nuisance columns: 18 RETROICOR, one HRV, one RVT, ten
tissue regressors, and six motion regressors (before checking design rank).
Physiological recordings are required; the model does not fall back to
aCompCor when logs are missing.

The default assessment exports two conditional F-tests from the combined GLM:

* `Recordings`: RETROICOR + HRV + RVT jointly, conditional on aCompCor and
  motion. This tests the added recording block relative to model-002.
* `Noise Rois`: all ten tissue regressors, conditional on recordings and
  motion. This tests the added aCompCor block relative to model-001.

PhysIO's `All Phys` contrast includes both recordings and noise ROIs; it is
not the recording-only test. The accompanying tSNR maps retain PhysIO's
contrast-specific reconstruction and raw reference convention; they are not
refitted reduced-versus-full model comparisons. Interpret the conditional
F-tests using the full model's covariance estimate and residual degrees of
freedom, with identical inputs and preprocessing. Quick checks synchronize
recordings to the full acquisition before selecting the first N rows, then
extract tissue and motion regressors from the same N-volume excerpt.

## Running and comparing

```matlab
physio4all_setup
results = physio4all_run("fastfmri", Subject="sub-01", Run=1, ...
    Model="model-002");
results = physio4all_run("fastfmri", Subject="sub-01", Run=1, ...
    Model="model-003");
```

Use `Stages="compute_physio"` to stop after preprocessing and regressors.
`QuickCheck=true` limits any model/dataset to the first 100 volumes;
`QuickCheckVolumes` changes the limit. Quick-check outputs use their own
run namespace. See the [pipeline README](../README.md#quick-checks-and-shared-preprocessing)
for an invocation with explicit work and derivative roots.

Models using the same preprocessing preset share realignment, smoothing,
segmentation, and compatible extraction masks. Each downstream folder
includes the IDs of the stages it depends on. SPM shortens its directory
caption to 30 characters. Exported reports also show all three fit IDs in
the title. Each stage’s provenance records the
settings and upstream inputs used. `OverwriteFrom="none"` resumes compatible
work. Select a stage with `OverwriteFrom` to replace it and subsequent
requested stages. For a persistent new configuration, copy a model to the next unused ID,
update its `model.id` and settings, and add it to the catalog above.

Before a scientific comparison, inspect masks, motion censoring, regressor
rank and residual degrees of freedom. A higher in-sample tSNR alone does not
establish better physiological specificity, especially when model-003 uses
a different number of components. Use the same runs and preprocessing for
all models and account for differing model complexity in the comparison.
