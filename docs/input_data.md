## Input Data & Metadata

The RNA-seq pipeline requires paired-end sequencing reads, a sample metadata table, and reference genome files for read alignment and gene expression quantification. Input files should follow consistent naming to support automated sample identification and batch processing.

### Sequencing Data

The pipeline accepts paired-end RNA-seq reads in compressed FASTQ format (`.fastq.gz`). Each sample must have corresponding R1 and R2 sequencing reads. The metadata table lists the FASTQ paths for each sample; keeping the files in a `raw_fastq/` directory of the project, as below, matches the example metadata and `config/pipeline.conf`.

**Example project directory:**

```text
/path/to/Cohort01/                 # PROJECT_DIR in config/pipeline.conf
├── metadata/
│   └── samples.tsv                # METADATA (sample metadata table)
└── raw_fastq/
    ├── Sample01_R1.fastq.gz
    ├── Sample01_R2.fastq.gz
    ├── Sample02_R1.fastq.gz
    ├── Sample02_R2.fastq.gz
    ├── Sample03_R1.fastq.gz
    └── Sample03_R2.fastq.gz
```

Pipeline results are written to `${PROJECT_DIR}/results` (see [Output Files](output_files.md)).

### Sample Metadata

Sample metadata provides the information required to organize sequencing data, configure strand-specific tools, and support downstream statistical analysis. It is a tab-separated table with one row per sample. The workflow reads it from `METADATA` in `config/pipeline.conf` (`${PROJECT_DIR}/metadata/samples.tsv` by default) or from `--metadata`. A template is provided in [`metadata/metadata.example.tsv`](../metadata/metadata.example.tsv).

**Example metadata table:**

| sample_id | batch | strandedness | condition | sex | age | rin | read1 | read2 |
|---|---|---|---|---|---|---|---|---|
| Sample01 | B1 | first | control | F | 32 | 8.7 | raw_fastq/Sample01_R1.fastq.gz | raw_fastq/Sample01_R2.fastq.gz |
| Sample02 | B1 | first | treated | F | 34 | 8.6 | raw_fastq/Sample02_R1.fastq.gz | raw_fastq/Sample02_R2.fastq.gz |
| Sample03 | B1 | first | control | M | 41 | 8.9 | raw_fastq/Sample03_R1.fastq.gz | raw_fastq/Sample03_R2.fastq.gz |

**Required columns** (used by `05_workflow/run_pipeline.sh`; column order does not matter):

- **sample_id:** Unique identifier associated with each biological sample. It may contain letters, digits, `.`, `_`, and `-`, must start with a letter or digit, and names every output file.
- **strandedness:** Library orientation used to configure strand-specific quantification settings (values below). It can be left empty until it has been inferred with RSeQC, but the `featurecounts`, `rnaseqc`, and `rsem` steps need it.
- **read1**, **read2:** Paths to the R1 and R2 FASTQ files. Relative paths are resolved from `PROJECT_DIR`.

**Optional columns** (carried into downstream analysis):

- **batch:** Sequencing or library preparation batch identifier.
- **condition:** Experimental group or biological condition.
- **sex**, **age**, **rin**: Additional biological or technical covariates. Other variables relevant to the study design (tissue type, other technical factors) can be added as separate columns.

#### Strandedness values

The workflow translates the `strandedness` value of each sample into the settings of each strand-specific tool. Values are case-insensitive, and the aliases in parentheses are also accepted.

| Metadata value | Library type | featureCounts `-s` | RNA-SeQC | RSEM (GTEx wrapper) |
|---|---|---|---|---|
| `first` (`reverse`, `rf`, `fr-firststrand`) | Reverse-stranded | `2` | `--stranded rf`, stranded collapsed GTF | `--is_stranded true` |
| `second` (`forward`, `fr`, `fr-secondstrand`) | Forward-stranded | `1` | `--stranded fr`, stranded collapsed GTF | Not supported; leave `rsem` out of `--steps` |
| `non_stranded` (`unstranded`, `none`, `no`) | Unstranded | `0` | No strand option, unstranded collapsed GTF | `--is_stranded false` |

See [Quality Control](quality_control.md#library-strandedness-assessment) for how to read the strandedness from RSeQC.

---

### Reference Genome & Annotation

The RNA-seq pipeline requires a reference genome assembly, corresponding gene and transcript annotations, prebuilt indexes for alignment and expression quantification, and annotation files derived for quality control.

The workflow uses the **human GRCh38 reference genome assembly** and **GENCODE v48 gene annotations**. All reference files and indexes must be built from the same genome and annotation release.

**Required reference inputs:**

| Input | Format | Purpose |
|---|---|---|
| Reference Genome | FASTA (`.fa` / `.fasta`) | Genomic reference sequences used to build the STAR index and RSEM reference |
| Gene Annotation | GTF (`.gtf`) | Gene and transcript coordinates used for alignment and quantification |
| STAR Genome Index | Index directory | Prebuilt genome index for STAR alignment |
| RSEM Reference | Directory of `rsem_reference.*` files | Prepared transcript reference for RSEM quantification |
| Collapsed Gene Models | GTF (unstranded and stranded) | Gene models for RNA-SeQC quality control and gene quantification |
| Gene Model BED12 | BED (`.bed`) | Gene models for RSeQC strandedness inference |

Reference genomes and annotations must be obtained prior to execution, while tool-specific indexes and derived annotations can be generated from these files or reused from an existing compatible reference build.

For detailed information on reference compatibility, STAR genome index generation, RSEM reference preparation, and the RNA-SeQC and RSeQC annotation files, refer to the [Reference Genome & Annotation](reference_genome.md) documentation.

---

[← Back to README](../README.md)
