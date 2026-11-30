## Software & Dependencies

The RNA-seq pipeline integrates established bioinformatics software for sequencing read preprocessing, reference genome alignment, quality assessment, gene and transcript expression quantification, and downstream statistical analysis.

Workflows are implemented using Bash, R, and Python, with software dependencies maintained through Conda environments and the GTEx Consortium RNA-seq V11 container.

### Bioinformatics Tools

The following software packages are installed within the Conda environment (`environments/rnaseq.yml`) and support the preprocessing, alignment, quantification, and analysis workflows. `run_pipeline.sh` activates this environment (`CONDA_ENV` in `config/pipeline.conf`) before running any step.

| Category | Software | Version | Purpose | Used by |
|---|---|---|---|---|
| Read Preprocessing | fastp | 1.3.6 | Adapter trimming, quality filtering, and read preprocessing | `fastp.sh` |
| Sequencing Quality Control | FastQC | 0.12.1 | Assessment of raw and processed sequencing read quality | `fastqc.sh` |
| Reference Alignment | STAR | 2.7.11b | Splice-aware RNA-seq alignment | Interactive use; the pipeline uses the container's STAR |
| Alternative Alignment | HISAT2 | TBD | Splice-aware genome alignment | Not used by the current scripts |
| Transcript Alignment | Bowtie2 | 2.5.5 | Read alignment for RSEM's built-in aligner | Not used by the current scripts (RSEM quantifies STAR's transcriptome BAM) |
| Gene Quantification | featureCounts (Subread) | 2.1.1 | Gene-level read counting | `featurecounts.sh` |
| Gene & Transcript Quantification | RSEM | 1.3.3 | Probabilistic gene- and transcript-level expression estimation | Interactive use; the pipeline uses the container's RSEM |
| RNA-seq Quality Control | RSeQC | 5.0.4 | Library strandedness and RNA-seq quality assessment | `rseqc.sh` |
| Alignment Processing | SAMtools | 1.23.1 | Alignment processing, sorting, and indexing | Interactive use; the pipeline uses the container's SAMtools |
| QC Report Aggregation | MultiQC | 1.35 | Consolidation of sequencing and alignment quality reports | `multiqc.sh` |
| Downstream Analysis | R | 4.5.3 | Merging RSEM results, statistical analysis, normalization, and visualization | `merge_rsem.R` |
| Expression Matrix Generation | tximport (Bioconductor) | 1.38.2 | Import and aggregation of RSEM gene-level estimates | `merge_rsem.R` |

### GTEx Consortium RNA-seq V11 Container

The GTEx Consortium RNA-seq V11 container provides a standardized environment for reference alignment, expression quantification, and RNA-seq quality assessment. The container is executed using Apptainer on a Linux-based HPC system.

| Category | Software | Version | Purpose | Used by |
|---|---|---|---|---|
| Reference Alignment | STAR | 2.7.11b | Splice-aware RNA-seq alignment | `star_align.sh` |
| Gene & Transcript Quantification | RSEM | 1.3.3 | Probabilistic gene- and transcript-level expression estimation | `rsem_quantify.sh` |
| Alignment Processing | SAMtools | 1.19.2 | Alignment processing, sorting, and indexing | `star_align.sh`, `picard.sh` |
| RNA-seq Quality Control | RNA-SeQC | 2.4.3 | RNA-seq alignment quality assessment and gene expression estimation | `rnaseqc.sh` |
| Alignment Quality Control | Picard | 2.27.1 | Duplicate marking and alignment quality metrics | `picard.sh` |

**Container Image:** `gtex_rnaseq_V11.sif`
**Container Runtime:** Apptainer v1.5.3

### Reference Preparation Utilities

These tools are used once, when preparing the reference files described in [Reference Genome & Annotation](reference_genome.md).

| Software | Version | Purpose |
|---|---|---|
| GTEx `collapse_annotation.py` (Python 3 with numpy and pandas) | GTEx pipeline, `gene_model/` | Collapsed gene models for RNA-SeQC |
| UCSC `gtfToGenePred` and `genePredToBed` | TBD | Conversion of the GTF to BED12 for RSeQC |

### Computational Environment

The pipeline is designed for Linux-based high-performance computing (HPC) environments, incorporating containerized software execution, Conda-managed environments, and Slurm workload scheduling.

| Category | Software | Version | Purpose |
|---|---|---|---|
| Container Runtime | Apptainer | 1.5.3 | Execution of containerized bioinformatics workflows |
| Environment Management | Conda | 26.3.2 | Management of software dependencies and computational environments |
| Workload Management | Slurm | TBD | Job scheduling and computational resource allocation |
| Workflow Automation | Bash | TBD (4.3 or later required) | Pipeline execution, scripting, and file management |
| Programming Language | Python | 3.11.15 | Data processing and computational scripting |
| Statistical Computing | R | 4.5.3 | Statistical analysis and data visualization |

---

[← Back to README](../README.md)
