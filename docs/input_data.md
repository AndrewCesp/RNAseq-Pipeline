## Input Data & Metadata

The RNA-seq pipeline requires paired-end sequencing reads, sample-level metadata, and reference genome files for read alignment and gene expression quantification. Input files should follow consistent naming formatting to support automated sample identification, and batch processing.

### Sequencing Data

The pipeline accepts paired-end RNA-seq reads in compressed FASTQ format (`.fastq.gz`). Each sample must contain corresponding R1 and R2 sequencing reads.

**Example FASTQ input directory:**

```text
data/
└── fastq/
    ├── Sample01_R1.fastq.gz
    ├── Sample01_R2.fastq.gz
    ├── Sample02_R1.fastq.gz
    ├── Sample02_R2.fastq.gz
    ├── Sample03_R1.fastq.gz
    └── Sample03_R2.fastq.gz
```

### Sample Metadata

Sample metadata provides the experimental and technical information required to organize sequencing data, configure alignment, and support downstream statistical analysis.

**Example metadata table:**

| sample_id | batch | strandedness | condition | covariate |
|---|---|---|---|---|
| Sample01 | Batch1 | unstranded | Control | GroupA |
| Sample02 | Batch1 | reverse | Disease | GroupB |
| Sample03 | Batch2 | forward | Control | GroupA |

**Metadata fields:**

- **sample_id:** Unique identifier associated with each biological sample.
- **batch:** Sequencing or library preparation batch identifier.
- **strandedness:** Library orientation used to configure strand-specific quantification settings.
- **condition:** Experimental group or biological condition.
- **covariate:** Additional biological or technical variable, such as sex, age, tissue type, or other factors relevant to downstream statistical analysis.

Additional covariates can be represented as separate columns depending on the experimental design.

---

### Reference Genome & Annotation

The RNA-seq pipeline requires a reference genome assembly, corresponding gene and transcript annotations, and prebuilt indexes for alignment and expression quantification.

The workflow uses the **human GRCh38 reference genome assembly** and **GENCODE v48 gene annotations**. Users must ensure that all reference files and indexes are compatible with the selected alignment and quantification tools.

**Required reference inputs:**

| Input | Format | Purpose |
|---|---|---|
| Reference Genome | FASTA (`.fa` / `.fasta`) | Genomic reference sequences used for read alignment |
| Gene Annotation | GTF (`.gtf`) | Gene and transcript coordinates used for alignment and quantification |
| STAR Genome Index | Index directory | Prebuilt genome index for STAR alignment |
| RSEM Reference | Reference prefix and associated files | Prepared transcript reference for RSEM quantification |

Reference genomes and annotations must be obtained prior to execution, while tool-specific indexes can be generated from these files or reused from an existing compatible reference build.

For detailed information on reference compatibility, STAR genome index generation, and RSEM reference preparation, refer to the [Reference Genome & Annotation](reference-genome.md) documentation.

[← Back to README](../README.md)
