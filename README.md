# RNAseq-Pipeline
A reusable, and well-documented bioinformatic workflow for processing and analyzing bulk RNA-seq data.

## Overview
A reproducible workflow for processing and analyzing bulk RNA-seq data, integrating established bioinformatics tools and RSEM-based gene expression quantification following the GTEx Consortium's RNA-seq pipeline.      

## Pipeline Features

Read Preprocessing: Adapter trimming, quality filtering, and preprocessing of paired-end FASTQ sequencing reads using fastp.

GTEx Consortium Pipeline Integration: Implementation of the GTEx RNA-seq V11 container image through Singularity/Apptainer, providing a standardized computational environment for RNA-seq alignment, quantification, and quality control.

Sequence Alignment: Reference genome alignment using STAR and HISAT2, with Bowtie2-supported alignment for RSEM-based transcript quantification.

Gene and Transcript Quantification: Gene-level read counting using featureCounts and estimation of gene- and transcript-level expression using RSEM, including raw counts, expected counts, and TPM.

Quality Control: Assessment of sequencing quality, mapping statistics, library strandedness, and RNA-seq-specific metrics using FastQC, RSeQC, samtools, RNA-SeQC, and MultiQC.

Expression Matrix Generation: Consolidation of individual sample quantification outputs into gene expression matrices for downstream computational analysis using DEseq2.

Downstream Analysis: Gene expression filtering, normalization, and differential expression analysis using R and Bioconductor packages.

Reproducible Computing: Containerized software environments, Conda-based software environments, and Bash/Slurm workflows designed to be executed on a Linux-based high-performance computing (HPC) systems.

## Workflow Overview
This RNA-seq pipeline is organized to beginning with paired-end FASTQ sequencing data which then progresses through read preprocessing, reference genome alignment, quality assessment, and gene expression quantification. The workflow incorporates the GTEx Consortium RNA-seq pipeline (V11), executed using Apptainer, alongside other additional bioinformatics tools for alternative gene quantification strategies for downstream analysis.

```mermaid 
flowchart TD
    A["Paired-End FASTQ Files"]
    B["Sample / Batch Metadata"]
    C["Reference Genome + Annotation<br/>(FASTA / GTF)"]

    D["Read Preprocessing<br/>fastp"]
    E["Read Quality Control<br/>FastQC"]

    subgraph GTEX["GTEx RNA-seq V11 Environment"]
        direction TB
        F["STAR<br/>Splice-Aware Alignment"]
        G["Genome-Aligned BAM"]
        H["Transcriptome-Aligned BAM"]
        I["Picard<br/>MarkDuplicates"]
        J["RNA-SeQC<br/>Alignment QC + Gene Expression"]
        K["RSEM<br/>Gene + Transcript Quantification"]

        F --> G
        F --> H
        G --> I
        I --> J
        H --> K
    end

    L["RSeQC<br/>Strandedness + RNA-seq QC"]
    M["featureCounts<br/>Gene-Level Quantification"]
    N["Gene Count Matrix"]
    O["RSEM Expression Matrices<br/>Expected Counts / TPM"]
    P["MultiQC<br/>QC Report Aggregation"]
    Q["Downstream Analysis<br/>Filtering / Normalization / PCA / DE"]

    A --> D
    B --> D
    C --> F
    D --> E
    D --> F

    G --> L
    G --> M
    M --> N
    K --> O

    E --> P
    I --> P
    J --> P
    L --> P

    N --> Q
    O --> Q
    B --> Q

    %% Node color definitions
    classDef input fill:#DCEBFA,stroke:#326CA8,stroke-width:2px,color:#163B66
    classDef process fill:#DDF3E4,stroke:#318455,stroke-width:2px,color:#185232
    classDef output fill:#FFF0CF,stroke:#C28A28,stroke-width:2px,color:#62420D
    classDef qc fill:#EDE1FA,stroke:#8657B5,stroke-width:2px,color:#482474
    classDef multiqc fill:#FADCCF,stroke:#CC704B,stroke-width:2px,color:#77381E
    classDef downstream fill:#D8F3F3,stroke:#268C90,stroke-width:3px,color:#15565A

    %% Apply colors
    class A,B,C input
    class D,F,I,K,M process
    class G,H,N,O output
    class E,J,L qc
    class P multiqc
    class Q downstream

    %% GTEx container styling
    style GTEX fill:#D6EAF8,stroke:#2471A3,stroke-width:3px,color:#154360

    %% Consistent solid arrows
    linkStyle default stroke:#64748B,stroke-width:2px
```
### Workflow Description
Input and Preprocessing: Paired-end FASTQ files are processed using fastp for adapter trimming and quality filtering. Sample metadata and reference genome annotations provide the information required for subsequent analyses.

Alignment: STAR performs splice-aware alignment against the reference genome, generating genomic and transcriptomic alignment files for downstream applications.

Quality Assessment: FastQC, RSeQC, RNA-SeQC, and Picard provide sequencing and alignment quality metrics, with MultiQC aggregating supported reports into a consolidated quality-control summary.

Expression Quantification: featureCounts performs gene-level read counting from genomic alignments, while RSEM estimates gene- and transcript-level expression from transcriptomic alignments.

Expression Matrix Generation: Individual sample quantification outputs are consolidated into a multiple sample expression matrices containing gene counts, expected counts, or TPM estimates.

Downstream Analysis: Expression matrices undergo filtering, normalization, and differential gene expression analysis.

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

Software versions are documented separately for the Conda environment and GTEx container to distinguish their respective dependencies and support computational reproducibility.
