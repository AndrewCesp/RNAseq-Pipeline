## Input Data & Metadata

The RNA-seq pipeline requires paired-end sequencing reads, sample-level metadata, and reference genome files for read alignment and gene expression quantification. Input files should follow consistent naming conventions to support automated sample identification, batch processing, and downstream analysis.

### Sequencing Data

The pipeline accepts paired-end RNA-seq reads in compressed FASTQ format (`.fastq.gz`). Each biological sample must contain corresponding R1 and R2 sequencing reads.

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

Sample metadata provide the experimental and technical information required to organize sequencing data, configure alignment and quantification parameters, and support downstream statistical analysis.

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

## Reference Genome & Annotation

RNA-seq alignment and gene expression quantification require a reference genome assembly, gene and transcript annotations, and tool-specific reference indexes.

The custom workflows use the human GRCh38 reference genome assembly and GENCODE v48 gene annotations. Reference indexes are prepared for individual alignment and quantification tools to ensure compatibility with their respective requirements.

### Reference Data

| Input | Format | Purpose |
|---|---|---|
| Reference Genome | FASTA (`.fa` / `.fasta`) | Reference sequences for genome alignment |
| Gene Annotation | GTF (`.gtf`) | Gene and transcript coordinates and feature definitions |
| STAR Genome Index | Index directory | Splice-aware alignment using STAR |
| RSEM Reference | RSEM reference prefix and associated files | Gene- and transcript-level expression estimation |

### Reference Compatibility

Reference genome assemblies, gene annotations, and quantification indexes must remain compatible throughout the analysis. Differences in annotation releases, transcript definitions, or reference sequences can affect read alignment, feature assignment, and expression estimates.

Reference configurations are documented independently for custom alignment and quantification workflows and GTEx Consortium-based workflows to distinguish differences in genome assemblies, annotation releases, and index preparation methods.

---

[← Back to README](../README.md)
