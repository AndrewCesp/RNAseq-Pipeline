# Output Files

The RNA-seq pipeline generates processed sequencing reads, alignment files, quality-control reports, individual sample expression estimates, and merged expression matrices for downstream analysis. Outputs depend on which steps are run (**RSEM and featureCounts are alternative quantification approaches**).

All paths below are relative to `RESULTS_DIR` (`${PROJECT_DIR}/results` by default), and `<sample>` is the `sample_id` from the metadata table. Directory names come from `config/pipeline.conf` (`FASTP_DIR`, `STAR_DIR`, and so on).

## Read Preprocessing Outputs

| Tool | Output | Description |
|---|---|---|
| fastp | `fastp/<sample>_R1.fastp.fastq.gz`, `fastp/<sample>_R2.fastp.fastq.gz` | Adapter-trimmed and quality-filtered paired-end reads (input to STAR) |
| fastp | `fastp/report/<sample>_fastp.html`, `fastp/report/<sample>_fastp.json` | Read-quality, filtering, and adapter-trimming summaries |
| FastQC | `FastQC/before/<sample>_R1_fastqc.html` / `.zip` (and R2) | Quality reports for the raw reads |
| FastQC | `FastQC/after/<sample>_R1.fastp_fastqc.html` / `.zip` (and R2) | Quality reports for the fastp-processed reads |

## Alignment Outputs

STAR outputs are written to `STAR/<sample>/star_out/`:

| Output | Description |
|---|---|
| `<sample>.Aligned.sortedByCoord.out.bam` (+ `.bai`) | Coordinate-sorted genome alignments, used by RSeQC, Picard, and featureCounts |
| `<sample>.Aligned.toTranscriptome.out.bam` | Transcriptome-coordinate alignments, used by RSEM |
| `<sample>.Log.final.out` | Alignment statistics (read by MultiQC) |
| `<sample>.ReadsPerGene.out.tab.gz`, `<sample>.SJ.out.tab.gz`, `<sample>._STARpass1/` | Additional outputs of the GTEx STAR wrapper: STAR gene counts, splice junctions, and the first-pass directory |

## Quality-Control Outputs

| Tool | Output | Description |
|---|---|---|
| RSeQC | `RSeQC/<sample>.infer_experiment.txt` | Library strandedness inference |
| Picard | `Picard/<sample>/picard_out/<sample>.Aligned.sortedByCoord.out.md.bam` (+ `.bai`) | Duplicate-marked genome BAM, used by RNA-SeQC |
| Picard | `Picard/<sample>/picard_out/<sample>.marked_dup_metrics.txt` | Duplication metrics |
| RNA-SeQC | `RNASeQC/<sample>/rnaseqc_out/<sample>.metrics.tsv` | Read distribution (exonic, intronic, intergenic, rRNA), 3' bias, and other RNA-seq metrics |
| RNA-SeQC | `RNASeQC/<sample>/rnaseqc_out/<sample>.gene_reads.gct.gz`, `.gene_tpm.gct.gz`, `.exon_reads.gct.gz` | GTEx-style gene read counts, gene TPM, and exon read counts |
| MultiQC | `MultiQC/multiqc_report.html` and `MultiQC/multiqc_report_data/` | Aggregated QC report across samples and tools (fastp, FastQC, STAR, RSeQC, Picard, RNA-SeQC, featureCounts, RSEM) |

## Quantification Outputs

### featureCounts

featureCounts assigns genome-aligned fragments to annotated genes, with exon-level features grouped by `gene_id`. It counts all samples in one run, so its count table is already the **cohort gene count matrix**. Outputs are written to `featureCounts/`:

| Output | Description |
|---|---|
| `featurecounts_raw_counts.tsv` | Gene count matrix: `Geneid`, `Chr`, `Start`, `End`, `Strand`, `Length`, `gene_name`, `gene_type`, then one column per sample |
| `featurecounts_raw_counts.tsv.summary` | Assigned and unassigned fragments per sample (read by MultiQC) |
| `featurecounts_raw_counts.log` | featureCounts log |
| `featurecounts_bam_manifest.tsv` | `sample_id` to STAR BAM table built from the metadata |
| `bam_links/<sample>.bam` | Links to the STAR BAMs, named by sample ID |

The first line of the count matrix is a featureCounts comment (starting with `#`), and each sample column is headed by its `bam_links/<sample>.bam` path; remove the directory and `.bam` to recover the sample ID.

### RSEM

RSEM generates separate expression estimation files for each sample in `RSEM/<sample>/rsem_out/`:

| File | Contents |
|---|---|
| `Sample01.rsem.genes.results` | Gene-level expected counts, TPM, FPKM, and lengths |
| `Sample01.rsem.isoforms.results` | Transcript-level expected counts, TPM, FPKM, isoform percentages, and lengths |
| `Sample01.rsem.stat/` | Model and read-count statistics (the `.cnt` file is read by MultiQC) |

RSEM reports estimated counts, which differ from the assigned counts reported by featureCounts.

## Multi-Sample Expression Matrices

Individual sample quantification results are consolidated into expression matrices with genes or transcripts as rows and samples as columns. The `merge_rsem` step (`04_quantification/merge_rsem.R`) imports the per-sample RSEM gene results with tximport and writes the gene-level matrices and the tximport object to `RSEM_merged/`.

| Matrix | Source | Use |
|---|---|---|
| `featureCounts/featurecounts_raw_counts.tsv` | featureCounts | Gene-level count-based statistical analysis |
| `RSEM_merged/RSEM_gene_expected_count_matrix.tsv` | RSEM | Downstream analysis using appropriate methods for estimated counts, with the effective lengths as an offset |
| `RSEM_merged/RSEM_gene_TPM_matrix.tsv` | RSEM | Length- and depth-normalized expression summaries |
| `RSEM_merged/RSEM_gene_effective_length_matrix.tsv` | RSEM | Effective gene lengths, used by DESeq2 as the offset for the expected counts |
| `RSEM_merged/RSEM_tximport_object.rds` | tximport | Counts, TPM, and effective lengths in one R object for `DESeqDataSetFromTximport` (DESeq2) |

The RSEM matrices begin with a `gene_id` column followed by one column per sample. Transcript-level (`isoforms.results`) files and RNA-SeQC's per-sample `.gct.gz` files are not merged by the pipeline.

## Output Directory Layout

The layout below is produced by the current scripts with the default `config/pipeline.conf` (one sample shown):

```text
results/                                        # RESULTS_DIR
├── fastp/
│   ├── Sample01_R1.fastp.fastq.gz
│   ├── Sample01_R2.fastp.fastq.gz
│   └── report/
│       ├── Sample01_fastp.html
│       └── Sample01_fastp.json
├── FastQC/
│   ├── before/                                 # raw reads
│   │   └── Sample01_R1_fastqc.html / .zip, Sample01_R2_fastqc.html / .zip
│   └── after/                                  # fastp-processed reads
│       └── Sample01_R1.fastp_fastqc.html / .zip, Sample01_R2.fastp_fastqc.html / .zip
├── STAR/
│   └── Sample01/star_out/
│       ├── Sample01.Aligned.sortedByCoord.out.bam (+ .bai)
│       ├── Sample01.Aligned.toTranscriptome.out.bam
│       └── Sample01.Log.final.out
├── RSeQC/
│   └── Sample01.infer_experiment.txt
├── Picard/
│   └── Sample01/picard_out/
│       ├── Sample01.Aligned.sortedByCoord.out.md.bam (+ .bai)
│       └── Sample01.marked_dup_metrics.txt
├── RNASeQC/
│   └── Sample01/rnaseqc_out/
│       ├── Sample01.metrics.tsv
│       └── Sample01.gene_reads.gct.gz, Sample01.gene_tpm.gct.gz, Sample01.exon_reads.gct.gz
├── RSEM/
│   └── Sample01/rsem_out/
│       ├── Sample01.rsem.genes.results
│       ├── Sample01.rsem.isoforms.results
│       └── Sample01.rsem.stat/
├── RSEM_merged/
│   ├── RSEM_gene_{TPM,expected_count,effective_length}_matrix.tsv
│   └── RSEM_tximport_object.rds
├── featureCounts/
│   ├── featurecounts_raw_counts.tsv (+ .summary, .log)
│   ├── featurecounts_bam_manifest.tsv
│   └── bam_links/
└── MultiQC/
    ├── multiqc_report.html
    └── multiqc_report_data/
```

---

[← Back to README](../README.md)
