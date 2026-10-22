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

```mermaid
flowchart TD
    A[Paired-end FASTQ files] --> B[Read preprocessing<br/>fastp]
    B --> C[Initial QC<br/>FastQC / MultiQC]

    C --> D1[Genome alignment<br/>STAR]
    C --> D2[Genome alignment<br/>HISAT2]
    C --> D3[GTEx RNA-seq workflow<br/>Singularity container]

    D1 --> E1[Gene quantification<br/>featureCounts]
    D2 --> E1
    D3 --> E2[RSEM quantification<br/>gene and transcript expression]

    D1 --> F[Alignment and RNA-seq QC<br/>samtools / RSeQC / RNA-SeQC]
    D2 --> F
    D3 --> F

    E1 --> G[Expression matrices<br/>counts]
    E2 --> G2[Expression matrices<br/>counts / expected counts / TPM]

    G --> H[Downstream analysis<br/>filtering / normalization / DE analysis / PCA]
    G2 --> H
