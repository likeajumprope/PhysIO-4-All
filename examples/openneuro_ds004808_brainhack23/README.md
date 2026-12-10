# Brainstem fMRI / OpenNeuro ds004808

This example applies lightweight SPM preprocessing and PhysIO modeling to
brainstem fMRI data from OpenNeuro dataset `ds004808`, using the Siemens
physiological recordings from the accompanying OSF project. The dataset is
*Brainstem fMRI signaling of surprise across different types of deviant
stimuli* (Mazancieux et al., 2023).

Its preferred identifier is `brainstemfmri`; `brainhack23` remains a legacy
alias. Both resolve to `openneuro_ds004808_brainhack23`, preserving existing
output folders. The default selection is `sub-46`, run 1. See the
[main README](../../README.md#run-an-example) for command syntax; those
examples use `fastfmri`.

## Tested subject/run combinations

The following combinations have completed the full `model-001` pipeline,
including preprocessing, PhysIO regressor computation, GLM estimation,
statistical-map export, and tSNR assessment:

| Subject | Run | Status |
|---|---:|---|
| `sub-46` | 1 | Tested successfully |
| `sub-46` | 2 | Tested successfully |
| `sub-44` | 1 | Tested successfully |

The dataset configuration permits runs 1 through 4, and the upstream OSF
project currently provides matching `Info`, `PULS`, and `RESP` recordings for
all four runs of `sub-44` and `sub-46`. Combinations not listed in the table
are available candidates but have not yet been validated end to end in this
repository.

Raw downloaded data remain under `data/`. Disposable preprocessing files are
written under `work/`, and durable PhysIO, GLM, and assessment outputs are
written under `derivatives/`.
