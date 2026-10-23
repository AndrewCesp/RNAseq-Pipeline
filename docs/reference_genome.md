## Reference Genome & Annotation

RNA-seq alignment and gene expression quantification require a reference genome assembly, transcript annotation, and tool-formatted reference indexes.

This workflow uses the **human GRCh38 reference genome assembly** and **GENCODEv48 gene annotations**. Reference indexes are prepared for individual alignment and quantification tools.

### Reference Data

Alignment and quantification require compatible genome assemblies, gene annotations, and prebuilt reference indexes.

| Input | Format | Purpose |
|---|---|---|
| Reference Genome | FASTA (`.fa` / `.fasta`) | Reference sequences for genome alignment |
| Gene Annotation | GTF (`.gtf`) | Gene and transcript coordinates and feature definitions |
| STAR Genome Index | Index directory | Splice-aware alignment using STAR |
| RSEM Reference | RSEM reference prefix and associated files | Transcript abundance estimation |

## Reference Index Preparation

Index preparation can be performed through the GTEx V11 Apptainer container.

### 1. Reference Configuration

Define the reference files, output directories, and parameters prior to index generation.

```bash
# Container image
IMG="gtex_rnaseq_V11.sif"

# Reference files
REF_DIR="references"
FASTA="${REF_DIR}/genome.fa"
GTF="${REF_DIR}/annotation.gtf"

# Reference index parameters
THREADS=15
READ_LENGTH=150
SJDB_OVERHANG=$((READ_LENGTH - 1))

# Reference index outputs
STAR_INDEX="${REF_DIR}/STAR_index"
RSEM_REF_PREFIX="${REF_DIR}/RSEM/reference"

# Create output directories
mkdir -p "${STAR_INDEX}"
mkdir -p "${RSEM_REF_PREFIX}"
```

### 2. STAR Genome Index Generation

STAR requires a genome index containing reference sequences and annotated splice junction data for splice-aware RNA-seq alignment.

```bash
apptainer exec \
    "${IMG}" \
    STAR \
        --runMode genomeGenerate \
        --genomeDir "${STAR_INDEX}" \
        --genomeFastaFiles "${FASTA}" \
        --sjdbGTFfile "${GTF}" \
        --sjdbOverhang "${SJDB_OVERHANG}" \
        --runThreadN "${THREADS}"
```

The generated STAR index is used for reference genome alignment.

### 3. RSEM Reference Preparation

RSEM requires a transcript reference derived from the genome assembly and corresponding gene annotation.

```bash
apptainer exec \
    "${IMG}" \
    rsem-prepare-reference \
        --num-threads "${THREADS}" \
        --gtf "${GTF}" \
        "${FASTA}" \
        "${RSEM_REF_PREFIX}"
```

### Reference Compatibility

Differences in annotation releases, transcript definitions, or reference sequences can affect read assignment and expression estimates.

The reference configuration used for each workflow is specified independently to differentiate custom reference builds from those needed for the GTEx Consortium pipeline.

Software versions are documented separately for the Conda environment and GTEx container to distinguish their respective dependencies and to support reproducibility.

---

[← Back to README](../README.md)
