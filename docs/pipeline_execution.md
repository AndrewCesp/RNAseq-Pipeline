## Pipeline Execution

The RNA-seq pipeline consists of modular stages for processing raw sequencing reads, performing alignment, assessing sequencing quality, and quantifying gene expression. Each stage has its own script and can be executed independently, but the stages are normally run together through the workflow runner `05_workflow/run_pipeline.sh` on a Slurm cluster.

## Running the Pipeline

### 1. Configure the Run

1. Set up the Conda environment and GTEx container ([Installation & Environment Setup](installation.md)) and prepare the references ([Reference Genome & Annotation](reference_genome.md)).
2. Edit `config/pipeline.conf`: set `PROJECT_DIR`, `GTEX_IMG`, and the reference paths. Keep the file in `config/`, because the runner locates the step scripts from it. Any setting that still starts with `/path/to/` is rejected before a step starts.
3. Create the sample table at `METADATA` (`${PROJECT_DIR}/metadata/samples.tsv` by default) as described in [Input Data & Metadata](input_data.md).

### 2. Pipeline Steps

`run_pipeline.sh` runs the steps named in `--steps`. **Per-sample steps** run as a Slurm array, where array task *N* processes row *N* of the metadata table (`--array=1-N` for *N* samples). **Cohort steps** run once over all samples as a single (non-array) job. Steps always run in the order below, whatever order they are given in, and per-sample and cohort steps cannot be mixed in one submission.

| Step | Type | Script | Main input | Main output (under `RESULTS_DIR`) |
|---|---|---|---|---|
| `fastp` | Per-sample | `01_preprocessing/fastp.sh` | Raw FASTQs (`read1`, `read2`) | `fastp/<sample>_R1.fastp.fastq.gz`, `_R2.fastp.fastq.gz` |
| `fastqc` | Per-sample | `01_preprocessing/fastqc.sh` | Raw and/or fastp FASTQs | `FastQC/before/`, `FastQC/after/` |
| `star` | Per-sample | `02_alignment/star_align.sh` | fastp FASTQs | `STAR/<sample>/star_out/<sample>.Aligned.sortedByCoord.out.bam`, `<sample>.Aligned.toTranscriptome.out.bam` |
| `rseqc` | Per-sample | `03_quality_control/rseqc.sh` | Genome BAM | `RSeQC/<sample>.infer_experiment.txt` |
| `picard` | Per-sample | `03_quality_control/picard.sh` | Genome BAM | `Picard/<sample>/picard_out/<sample>.Aligned.sortedByCoord.out.md.bam` |
| `rnaseqc` | Per-sample | `03_quality_control/rnaseqc.sh` | Duplicate-marked BAM | `RNASeQC/<sample>/rnaseqc_out/` |
| `rsem` | Per-sample | `04_quantification/rsem_quantify.sh` | Transcriptome BAM | `RSEM/<sample>/rsem_out/<sample>.rsem.genes.results`, `.rsem.isoforms.results` |
| `featurecounts` | Cohort | `04_quantification/featurecounts.sh` | Genome BAMs of all samples | `featureCounts/featurecounts_raw_counts.tsv` |
| `merge_rsem` | Cohort | `04_quantification/merge_rsem.sh` (runs `merge_rsem.R`) | RSEM results of all samples | `RSEM_merged/RSEM_gene_{TPM,expected_count,effective_length}_matrix.tsv`, `RSEM_tximport_object.rds` |
| `multiqc` | Cohort | `03_quality_control/multiqc.sh` | QC reports under `RESULTS_DIR` | `MultiQC/multiqc_report.html` |

The complete list of files is in [Output Files](output_files.md).

### 3. Recommended Run Order

The `featurecounts`, `rnaseqc`, and `rsem` steps need each sample's library strandedness in the metadata table, while RSeQC infers strandedness from the STAR alignments. If the strandedness is not already known from the library preparation kit, run the per-sample steps in two passes. Submit from the repository root, with *N* set to the number of samples:

```bash
# Pass 1: preprocessing, alignment, and strandedness inference
sbatch --array=1-N 05_workflow/run_pipeline.sh \
    --config config/pipeline.conf \
    --steps fastp,fastqc,star,rseqc \
    --fastqc-mode both

# Optional: check pass 1 across the whole cohort with MultiQC, e.g. the RSeQC
# strandedness of every sample, alignment rates, and read quality
sbatch 05_workflow/run_pipeline.sh \
    --config config/pipeline.conf \
    --steps multiqc

# Fill in the strandedness column of the metadata table from the RSeQC results
# (see Quality Control), then:

# Pass 2: duplicate marking, RNA-SeQC, and RSEM
sbatch --array=1-N 05_workflow/run_pipeline.sh \
    --config config/pipeline.conf \
    --steps picard,rnaseqc,rsem

# Cohort matrices, once every array task has finished
sbatch 05_workflow/run_pipeline.sh \
    --config config/pipeline.conf \
    --steps featurecounts,merge_rsem

# MultiQC last, so that it collects every report
sbatch 05_workflow/run_pipeline.sh \
    --config config/pipeline.conf \
    --steps multiqc
```

MultiQC can be run at any point to check the steps that have finished so far. Each run replaces the previous report (`MultiQC/multiqc_report.html`) with one covering every report currently under `RESULTS_DIR`.

When the strandedness is already known, all per-sample steps can run in one array, and Slurm dependencies can start each submission when the previous one has finished successfully:

```bash
jid=$(sbatch --parsable --array=1-N 05_workflow/run_pipeline.sh \
    --config config/pipeline.conf \
    --steps fastp,fastqc,star,rseqc,picard,rnaseqc,rsem \
    --fastqc-mode both)

jid=$(sbatch --parsable --dependency=afterok:${jid} 05_workflow/run_pipeline.sh \
    --config config/pipeline.conf \
    --steps featurecounts,merge_rsem)

sbatch --dependency=afterok:${jid} 05_workflow/run_pipeline.sh \
    --config config/pipeline.conf \
    --steps multiqc
```

To test one sample outside Slurm, give the metadata row with `--task-id`:

```bash
bash 05_workflow/run_pipeline.sh --config config/pipeline.conf --steps fastp,fastqc --fastqc-mode both --task-id 1
```

### 4. Options and Defaults

| Option | Step | Default |
|---|---|---|
| `--metadata FILE` | All | `METADATA` in the configuration file |
| `--fastqc-mode before`, `after`, or `both` | `fastqc` | Required when `fastqc` is requested |
| `--fc-stranded 0`, `1`, `2`, or one value per sample | `featurecounts` | Translated from the metadata `strandedness` column; a warning is printed if an explicit value disagrees with it |
| `--multiqc-input DIR`, `--multiqc-outdir DIR` | `multiqc` | `RESULTS_DIR`, `MULTIQC_DIR` |
| `--task-id N` | Per-sample steps | `SLURM_ARRAY_TASK_ID` |

Run `bash 05_workflow/run_pipeline.sh --help` for the full usage.

### 5. Behavior to Be Aware Of

- All settings and inputs for the requested steps are checked before the first step starts, so a missing file stops the job immediately rather than hours into the run.
- STAR, Picard, RNA-SeQC, RSEM, and featureCounts refuse to overwrite existing results. To re-run a step for a sample, remove that sample's output directory first (for example `STAR/<sample>/`). fastp, FastQC, and MultiQC overwrite their outputs.
- `star` always aligns the fastp reads. If `fastp` is not part of the run and the fastp reads for a sample are missing, the job stops before any step starts.
- The GTEx RSEM wrapper supports reverse-stranded (`first`) and unstranded libraries only. For forward-stranded (`second`) libraries, leave `rsem` (and `merge_rsem`) out of `--steps` and quantify with featureCounts and RNA-SeQC.
- `merge_rsem` always merges `RSEM_DIR` into `RSEM_MERGED_DIR` from the configuration file, and stops if any sample in the metadata has no RSEM results in `RSEM_DIR`.
- Apptainer containers only see host paths that are bound into them. `$HOME` and the working directory are bound by default; set `APPTAINER_BIND` in the configuration file (for example `"/scratch,/project"`) when the project or references are elsewhere.
- Slurm writes job logs (`slurm-<job>_<task>.out`) to the submission directory; they are ignored by git.

## Pipeline Stages

### 1. Read Preprocessing

Raw paired-end FASTQ files are processed using **fastp** to remove sequencing adapters, filter low-quality reads, and generate quality assessment reports. The resulting processed FASTQ files serve as input for alignment. **FastQC** evaluates the reads before and/or after preprocessing.

### 2. Reference Genome Alignment

Processed sequencing reads are aligned to a reference genome using the splice-aware aligner STAR. Alignment is performed using a prebuilt genome index and compatible gene annotations, following the alignment parameters of the GTEx Consortium RNA-seq pipeline.

STAR produces genome-aligned BAM files for gene-level quantification and quality assessment. Transcriptome-aligned BAM files are also generated for RSEM-based expression estimation.

### 3. Library Preparation & Strandedness

Library preparation protocols influence the orientation of sequencing reads relative to the original RNA transcripts. Correctly identifying library strandedness is critical for accurate gene expression quantification.

The pipeline supports unstranded, forward-stranded, and reverse-stranded library configurations. Library orientation is evaluated with RSeQC `infer_experiment.py` on the STAR genome alignments and recorded in the `strandedness` column of the metadata table. The workflow translates it into the strand-specific parameters of featureCounts, RNA-SeQC, and RSEM (see [Input Data & Metadata](input_data.md#strandedness-values)).

### 4. Alignment & RNA-seq Quality Control

Sequencing and alignment quality is evaluated using the RNA-seq quality assessment tools described below.

- **FastQC** and **fastp:** Evaluate sequencing read quality before and after preprocessing.
- **STAR:** Reports alignment statistics (`Log.final.out`).
- **RSeQC:** Evaluates library strandedness.
- **Picard:** Performs duplicate marking and reports duplication metrics.
- **RNA-SeQC:** Generates RNA-seq quality metrics and gene-level expression estimates.
- **MultiQC:** Aggregates the reports above into a consolidated summary.

SAMtools (inside the GTEx container) sorts and indexes the BAM files.

### 5. Gene & Transcript Expression Quantification

Gene expression is quantified using alternative computational approaches depending on the selected workflow.

**featureCounts**

Gene-level read counting is performed using featureCounts, which assigns genome-aligned fragments to annotated genes. Strand-specific counting is configured from the library strandedness in the metadata.

**RSEM**

RSEM uses probabilistic modeling to estimate gene- and transcript-level expression abundance from STAR's transcriptome alignments. RSEM generates individual sample gene- and transcript-level expression estimates, including expected counts, TPM, and FPKM.

RNA-SeQC additionally reports GTEx-style gene read counts and TPM for each sample.

### 6. Expression Matrix Generation

Individual sample quantification outputs are consolidated into multi-sample expression matrices, with genes or transcripts represented as rows and samples as columns.

featureCounts counts all samples in one run, so its count table is already a gene count matrix. The `merge_rsem` step imports the per-sample RSEM gene results with tximport and writes gene-level matrices of expected counts, TPM, and effective lengths, along with the tximport object for DESeq2.

### 7. Downstream Analysis

Downstream analysis scripts are planned but not yet included in this repository. Quantified gene expression data will be processed using R- and Python-based statistical workflows for downstream transcriptomic analysis.

Analytical procedures include:

- Gene expression filtering and normalization.
- Principal component analysis (PCA).
- Evaluation of sample variation and potential outliers.
- Differential gene expression analysis.
- Visualization of expression patterns and statistical results.

Sample metadata, including experimental condition, sequencing batch, and relevant biological covariates, are incorporated into statistical models as appropriate for the study design.

---

[← Back to README](../README.md)
