# Output Files

The RNA-seq pipeline generates processed sequencing reads, alignment files, quality-control reports, individual sample expression estimates, and merged expression matrices for downstream analysis. Outputs depend on which workflow components are executed(**RSEM and featureCounts are alternative approaches**).

## 1. Read Preprocessing Outputs

| Tool | Output | Description |
|---|---|---|
| fastp | Processed R1/R2 FASTQ (`*.fastq.gz`) | Adapter-trimmed and quality-filtered paired-end reads |
| fastp | HTML and JSON reports | Read-quality, filtering, and adapter-trimming summaries |
| FastQC | `*_fastqc.html`, `*_fastqc.zip` | Individual sample sequencing quality reports |

## 2. Alignment Outputs

| Tool | Output | Description |
|---|---|---|
| STAR | Genome-aligned BAM (`*.bam`) | Reads aligned to genomic regions for QC and featureCounts |
| STAR | `Aligned.toTranscriptome.out.bam` | Transcriptome-coordinate alignments for STAR-to-RSEM quantification |
| STAR | `Log.final.out` | Alignment statistics |

## 3. Quantification Outputs

### featureCounts

featureCounts assigns genome-aligned reads or fragments to annotated genomic features, with exon-level features grouped by `gene_id`. This produces a **gene-level count table**, and also a summary of assigned and unassigned reads.

### RSEM

RSEM generates separate expression estimation files for each sample:

| File | Contents |
|---|---|
| `Sample01.genes.results` | Gene-level expected counts, TPM, FPKM, and lengths |
| `Sample01.isoforms.results` | Transcript-level expected counts, TPM, FPKM, and lengths |

RSEM reports estimated counts, which differ from the assigned counts reported by featureCounts.

## 4. Multi-Sample Expression Matrices

Individual sample quantification results are consolidated into expression matrices with genes or transcripts as rows and samples as columns.

| Matrix | Source | Use |
|---|---|---|
| Gene count matrix | featureCounts | Gene-level count-based statistical analysis |
| Expected-count matrix | RSEM | Downstream analysis using appropriate methods for estimated counts |
| TPM matrix | RSEM | Length- and depth-normalized expression summaries |
| FPKM matrix | RSEM | Alternative normalized expression summaries |
| Transcript-level matrices | RSEM (optional) | Transcript/isoform abundance comparisons |

## 5. Quality-Control Outputs

| Tool | Output | Description |
|---|---|---|
| RSeQC | Strandedness inference QC reports | Library orientation and RNA-seq alignment. |
| RNA-SeQC | RNA-seq metrics and expression outputs | Read distribution, coverage, and annotation related QC |
| Picard | Duplication metrics and duplicate-marked BAM | Potential duplicate alignment assessment |
| SAMtools | `flagstat`, `stats`, or `idxstats` | BAM alignment and reference statistics |
| MultiQC | `multiqc_report.html` and associated data directory | Aggregated visual QC report across samples and supported software |

## 6. Example Output Organization

The directory tree below illustrates a possible repository-independent results layout. It is **not yet a guarantee of the paths produced by the current scripts**.
<!-- TODO: I need to update this after a clear script path is defined  -->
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

---

[← Back to README](../README.md)
