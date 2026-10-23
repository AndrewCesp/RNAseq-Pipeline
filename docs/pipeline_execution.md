## Pipeline Execution

The RNA-seq pipeline consists of modular computational stages for processing raw sequencing reads, perform alignment, assessing sequencing quality, and quantifying gene expression. Individual stages can be executed independently or integrated into a complete workflow, depending on the experimental design and quantification strategy.

### 1. Read Preprocessing

Raw paired-end FASTQ files are processed using **fastp** to remove sequencing adapters, filter low-quality reads, and generate quality assessment reports. The resulting processed FASTQ files serve as input for downstream alignment and quantification.

### 2. Library Preparation & Strandedness

Library preparation protocols influence the orientation of sequencing reads relative to the original RNA transcripts. Correctly identifying library strandedness is essential for accurate gene expression quantification.

The pipeline supports unstranded, forward-stranded, and reverse-stranded library configurations. Library orientation can be evaluated using RSeQC `infer_experiment.py` and incorporated into the configuration of quantification tools that require strand specific parameters.

### 3. Reference Genome Alignment

Processed sequencing reads are aligned to a reference genome using the splice-aware aligner STAR. Alignment is performed using a prebuilt genome index and compatible gene annotations, following alignment parameters adapted from the GTEx Consortium RNA-seq pipeline.

STAR produces genome-aligned BAM files for gene-level quantification and quality assessment. Transcriptome-aligned BAM files are also generated for RSEM-based expression estimation.

Alternative alignment workflows using HISAT2 are also supported.

### 4. Alignment & RNA-seq Quality Control

Sequencing and alignment quality is evaluated using established RNA-seq quality assessment tools.

- **FastQC:** Evaluates sequencing read quality.
- **SAMtools:** Provides alignment statistics and BAM file processing.
- **RSeQC:** Evaluates library strandedness and RNA-seq-specific alignment characteristics.
- **RNA-SeQC:** Generates RNA-seq quality metrics and gene-level expression estimates.
- **Picard:** Performs duplicate marking and alignment quality assessment.
- **MultiQC:** Aggregates supported quality-control reports into a consolidated summary.

### 5. Gene & Transcript Expression Quantification

Gene expression is quantified using alternative computational approaches depending on the selected workflow.

**featureCounts**

Gene-level read counting is performed using featureCounts, which assigns genome-aligned sequencing reads or fragments to annotated genes. Counting parameters are configured according to the library preparation protocol and experimental design.

**RSEM**

RSEM uses probabilistic modeling to estimate gene- and transcript-level expression abundance. Quantification can be performed using STAR-generated transcriptome alignments.

RSEM generates per-sample gene- and transcript-level expression estimates, including expected counts, TPM, and FPKM.

### 6. Expression Matrix Generation

Individual sample quantification outputs are consolidated into multi-sample expression matrices, with genes or transcripts represented as rows and biological samples as columns.

Depending on the selected quantification strategy, the workflow generates gene count matrices or RSEM-derived expression matrices containing expected counts, TPM, and FPKM estimates.

### 7. Downstream Analysis

Quantified gene expression data are processed using R- and python-based statistical workflows for downstream transcriptomic analysis.

Analytical procedures include:

- Gene expression filtering and normalization.
- Principal component analysis (PCA).
- Evaluation of sample variation and potential outliers.
- Differential gene expression analysis.
- Visualization of expression patterns and statistical results.

Sample metadata, including experimental condition, sequencing batch, and relevant biological covariates, are incorporated into statistical models as appropriate for the study design.
