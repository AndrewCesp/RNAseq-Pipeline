## Software & Dependencies

The RNA-seq pipeline integrates established bioinformatics software for sequencing read preprocessing, reference genome alignment, quality assessment, gene and transcript expression quantification, and downstream statistical analysis.

Workflows are implemented using Bash, R, and Python, with software dependencies maintained through Conda environments and the GTEx Consortium RNA-seq V11 container.

### Bioinformatics Tools

The following software packages are installed within the Conda environment and support the preprocessing, alignment, quantification, and analysis workflows.

| Category | Software | Version | Purpose |
|---|---|---|---|
| Read Preprocessing | fastp | 1.3.6 | Adapter trimming, quality filtering, and read preprocessing |
| Sequencing Quality Control | FastQC | 0.12.1 | Assessment of raw and processed sequencing read quality |
| Reference Alignment | STAR | 2.7.11b | Splice-aware RNA-seq alignment |
| Alternative Alignment | HISAT2 | TBD | Splice-aware genome alignment |
| Transcript Alignment | Bowtie2 | 2.5.5 | Alignment for RSEM-based transcript quantification |
| Gene Quantification | featureCounts (Subread) | 2.1.1 | Gene-level read counting |
| Gene & Transcript Quantification | RSEM | 1.3.3 | Probabilistic gene- and transcript-level expression estimation |
| RNA-seq Quality Control | RSeQC | 5.0.4 | Library strandedness and RNA-seq quality assessment |
| Alignment Processing | SAMtools | 1.23.1 | Alignment processing, sorting, and indexing |
| QC Report Aggregation | MultiQC | 1.35 | Consolidation of sequencing and alignment quality reports |
| Downstream Analysis | R | 4.5.3 | Statistical analysis, normalization, and visualization |
| Expression Matrix Generation | tximport (Bioconductor) | 1.38.2 | Import and aggregation of transcript abundance estimates |

### GTEx Consortium RNA-seq V11 Container

The GTEx Consortium RNA-seq V11 container provides a standardized computational environment for reference alignment, expression quantification, and RNA-seq quality assessment. The container is executed using Apptainer on a Linux-based HPC system.

| Category | Software | Version | Purpose |
|---|---|---|---|
| Reference Alignment | STAR | 2.7.11b | Splice-aware RNA-seq alignment |
| Gene & Transcript Quantification | RSEM | 1.3.1 | Probabilistic gene- and transcript-level expression estimation |
| Alignment Processing | SAMtools | 1.19.2 | Alignment processing, sorting, and indexing |
| RNA-seq Quality Control | RNA-SeQC | 2.4.3 | RNA-seq alignment quality assessment and gene expression estimation |
| Alignment Quality Control | Picard | 2.27.1 | Duplicate marking and alignment quality metrics |

**Container Image:** `gtex_rnaseq_V11.sif`  
**Container Runtime:** Apptainer v1.5.3

### Computational Environment

The pipeline is designed for Linux-based high-performance computing (HPC) environments, incorporating containerized software execution, Conda-managed environments, and Slurm workload scheduling.

| Component | Software | Version | Purpose |
|---|---|---|---|
| Container Runtime | Apptainer | 1.5.3 | Execution of containerized bioinformatics workflows |
| Environment Management | Conda | 26.3.2 | Management of software dependencies and computational environments |
| Workload Management | Slurm | TBD | Job scheduling and computational resource allocation |
| Workflow Automation | Bash | TBD | Pipeline execution, scripting, and file management |
| Programming Language | Python | 3.11.15 | Data processing and computational scripting |
| Statistical Computing | R | 4.5.3 | Statistical analysis and data visualization |

---

[← Back to README](../README.md)
