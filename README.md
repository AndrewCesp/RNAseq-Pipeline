# RNAseq-Pipeline
A reusable, and well-documented bioinformatic workflow for processing and analyzing bulk RNA-seq data.

## Pipeline Overview
This RNA-seq pipeline aims to provide a reproducible workflow for processing and analyzing bulk RNA-seq data by integrating established bioinformatics tools and RSEM-based gene expression quantification following the GTEx Consortium's RNA-seq pipeline.      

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

## Documentation

| Section | Description |
|---|---|
| [Software & Dependencies](docs/software_dependencies.md) | Bioinformatics tools, software versions, and computational environments |
| [Installation & Environment Setup](docs/installation.md) | Conda and Apptainer configuration |
| [Reference Genome & Annotation](docs/reference_genome.md) | GRCh38, GENCODE, and reference index preparation |
| [Input Data & Metadata](docs/input_data.md) | FASTQ input requirements and sample metadata |
| [Pipeline Execution](docs/pipeline_execution.md) | Execution of individual computational stages |
| [Quality Control](docs/quality_control.md) | Sequencing, alignment, and expression-level QC |
| [Output Files & Data Products](docs/output_files.md) | Alignment files, quantification outputs, and expression matrices |

## Acknowledgments & References

## License

