# Analyzing Neural Responses to Shot Changes in Video Stimuli

Analysis code for EEG data collected during naturalistic film viewing. This pipeline processes 64-channel BioSemi data and analyzes neural responses to character appearances.

## Requirements

- EEGLAB (tested with v2021.0+)
- FieldTrip toolbox
- Download required dataset and use the correct filepaths

## Project Structure

```
├── final_code/           # Preprocessing scripts 
├── analysis/             # ERP and TFR analysis
├── preprocessed/         # Output from preprocessing
```

## Quick Start

### 1. Preprocessing (per subject)

Run the full preprocessing pipeline:

```matlab
cd final_code
c1_preprocessing('sub-01')  % Process one subject
```

Or batch process all subjects:

```matlab
c1_allsubs  % Runs all 22 subjects
```

**Pipeline steps:**
1. Gradient artifact removal
2. QRS detection + pulse artifact correction
3. Downsample to 250 Hz
4. Remove non-EEG channels
5. Bandpass filter (0.1-40 Hz)
6. Bad channel detection + artifact rejection
7. Average re-reference
8. ICA + ICLabel artifact removal

### 2. Event Extraction & Epoching

Extract character appearance events:

```matlab
cd analysis
c2_analysis_group  % Creates epochs for all subjects
```

Creates epochs for:
- PURE_PERSON: Single character reappearances
- CONTROL_NONSHOT: Non-shot-change control events
- Individual character conditions (BOY, DOG, MOM)

### 3. Group Analysis

**ERP Analysis:**
```matlab
c3_erp_analysis_group  % Cluster-based permutation test
```

**Time-Frequency Analysis:**
```matlab
c4_tfr_group_analysis  % Wavelet decomposition, 2-50 Hz
```

Results saved to `analysis/epochs/group_results/` and `analysis/epochs/tfr_results/`

## Key Files

**Preprocessing:**
- `c1_preprocessing.m` - Main preprocessing wrapper
- `step1_*.m` through `step8_*.m` - Individual processing steps
- `auto_ic_removal.m` - Automated IC rejection

**Analysis:**
- `c2_analysis_group.m` - Epoch creation
- `c3_erp_analysis_group.m` - ERP analysis with trial balancing
- `c4_tfr_group_analysis.m` - Time-frequency analysis

**Event Markers:**
- `the_boy.csv`, `the_dog.csv`, `the_mom.csv` - Character timings
- `shot_changes.txt` - Shot boundary markers


## Output

**Preprocessed data:**
- `preprocessed/all_subjects_step9/sub-*_step9_cleaned_final.set`

**Epochs:**
- `analysis/epochs/sub-*/ep_*.set`

**Group results:**
- `analysis/epochs/group_results/` - ERP figures and stats
- `analysis/epochs/tfr_results/` - TFR plots and summaries
