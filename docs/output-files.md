# Output Files & Data Products

The RNA-seq pipeline generates processed sequencing reads, alignment files, quality-control reports, per-sample expression estimates, and merged expression matrices for downstream analysis. Outputs depend on which workflow components are executed; **RSEM and featureCounts are alternative quantification approaches**, not mandatory sequential steps.

## 1. Read Preprocessing Outputs

| Tool | Typical output | Description |
|---|---|---|
| fastp | Processed R1/R2 FASTQ (`*.fastq.gz`) | Adapter-trimmed and quality-filtered paired-end reads |
| fastp | HTML and JSON reports | Read-quality, filtering, and adapter-trimming summaries |
| FastQC | `*_fastqc.html`, `*_fastqc.zip` | Per-sample sequencing quality reports |

Generated FASTQ and QC filenames depend on the arguments supplied to each tool.

## 2. Alignment Outputs

| Tool | Typical output | Description |
|---|---|---|
| STAR | Genome-aligned BAM (`*.bam`) | Reads aligned to genomic coordinates for QC and featureCounts |
| STAR | `Aligned.toTranscriptome.out.bam` | Transcriptome-coordinate alignments for STAR-to-RSEM quantification, when enabled |
| STAR | `Log.final.out` | Alignment statistics, including unique mapping and multimapping rates |
| SAMtools | Sorted/indexed BAM and `.bai` files, when generated | Files supporting efficient alignment inspection and downstream processing |

STAR output depends on settings such as `--outSAMtype` and `--quantMode TranscriptomeSAM`. A transcriptome BAM is **not** required for the alternative RSEM workflow that aligns reads using Bowtie2.

## 3. Quantification Outputs

### featureCounts

featureCounts assigns genome-aligned reads or fragments to annotated genomic features. With exon-level features grouped by `gene_id`, it produces a **gene-level count table**, typically accompanied by a summary of assigned and unassigned reads/fragments.

### RSEM

RSEM generates separate expression-estimation files for each sample:

| File | Contents |
|---|---|
| `Sample01.genes.results` | Gene-level expected counts, TPM, FPKM, and associated lengths |
| `Sample01.isoforms.results` | Transcript-level expected counts, TPM, FPKM, and associated lengths |

RSEM reports **estimated (potentially fractional) counts**, which differ conceptually from the assigned counts reported by featureCounts.

## 4. Multi-Sample Expression Matrices

Per-sample quantification results are consolidated into expression matrices with **genes or transcripts as rows** and **samples as columns**.

| Matrix | Source | Typical use |
|---|---|---|
| Gene count matrix | featureCounts | Gene-level count-based statistical analysis |
| Expected-count matrix | RSEM | Downstream analysis using appropriate methods for estimated counts |
| TPM matrix | RSEM | Length- and depth-normalized expression summaries |
| FPKM matrix | RSEM | Alternative normalized expression summaries |
| Transcript-level matrices | RSEM (optional) | Transcript/isoform abundance comparisons |

**Illustrative matrix layout:**

| gene_id | Sample01 | Sample02 | Sample03 |
|---|---:|---:|---:|
| Gene_A | 125.3 | 118.7 | 142.0 |
| Gene_B | 42.1 | 35.6 | 50.2 |

Values above are synthetic. Counts, expected counts, TPM, and FPKM should be stored in **separate, clearly labeled matrices**. TPM/FPKM values should not be treated as raw counts for count-based differential expression methods.

## 5. Quality-Control Outputs

| Tool | Typical output | Description |
|---|---|---|
| RSeQC | Strandedness inference and other selected QC reports | Library orientation and RNA-seq alignment characteristics |
| RNA-SeQC | RNA-seq metrics and, where requested, expression outputs | Read distribution, coverage, and annotation-related QC |
| Picard | Duplication metrics and/or duplicate-marked BAM, when run | Potential duplicate alignment assessment |
| SAMtools | `flagstat`, `stats`, or `idxstats` reports, when run | BAM alignment and reference-level statistics |
| MultiQC | `multiqc_report.html` and associated data directory | Aggregated visual QC report across samples and supported tools |

The available QC files depend on which analyses are enabled in the pipeline scripts.

## 6. Downstream Analysis Outputs

When downstream statistical analysis is performed, additional outputs may include filtered or normalized expression objects, PCA plots, sample-correlation visualizations, differential expression results, and summary figures. These are **analysis-specific outputs**; they should be documented alongside the relevant R scripts rather than assumed to be generated in every run.

## 7. Example Output Organization

The directory tree below illustrates a possible repository-independent results layout. It is **not yet a guarantee of the paths produced by the current scripts**.

```text
results/
├── preprocessing/
├── fastqc/
├── alignment/
│   └── star/
├── quantification/
│   ├── featurecounts/
│   └── rsem/
├── matrices/
├── qc/
│   ├── rseqc/
│   ├── rnaseqc/
│   ├── picard/
│   └── multiqc/
└── downstream/
```

Large sequencing reads, BAM files, and other generated data products should generally remain outside the Git repository. The public repository should contain scripts, configuration templates, documentation, and only approved small example outputs.

[← Back to README](../README.md)
