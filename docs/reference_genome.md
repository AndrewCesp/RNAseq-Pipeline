## Reference Genome & Annotation

RNA-seq alignment and gene expression quantification require a reference genome assembly, transcript annotation, and tool-formatted reference indexes.

This workflow uses the **human GRCh38 reference genome assembly (primary assembly)** and **GENCODE v48 gene annotations**. Reference indexes and derived annotation files are prepared for individual alignment, quantification, and quality-control tools, all from the same FASTA and GTF.

### Reference Data

Alignment and quantification require compatible genome assemblies, gene annotations, and prebuilt reference indexes. Each file is set in `config/pipeline.conf`.

| Input | Format | Config variable | Used by |
|---|---|---|---|
| Reference Genome | FASTA (`GRCh38.primary_assembly.genome.fa`) | — | Building the STAR index and RSEM reference |
| Gene Annotation | GTF (`gencode.v48.primary_assembly.annotation.gtf`) | `GTF` | featureCounts; source of every file below |
| STAR Genome Index | Index directory | `STAR_INDEX` | STAR alignment |
| RSEM Reference | Directory of `rsem_reference.*` files | `RSEM_REF_DIR` | RSEM quantification |
| Collapsed Gene Model (unstranded) | GTF (`gencode.v48.primary_assembly.genes.gtf`) | `RNASEQC_GTF_UNSTRANDED` | RNA-SeQC, `non_stranded` libraries |
| Collapsed Gene Model (stranded) | GTF (`gencode.v48.primary_assembly.genes.stranded.gtf`) | `RNASEQC_GTF_STRANDED` | RNA-SeQC, `first` and `second` libraries |
| Gene Model BED12 | BED (`gencode.v48.primary_assembly.annotation.bed`) | `RSEQC_BED` | RSeQC `infer_experiment.py` |

GENCODE distributes the FASTA and GTF compressed (`.gz`); decompress them before building the references.

## Reference Index Preparation

Index preparation can be performed through the GTEx V11 Apptainer container, which provides the same STAR and RSEM versions used by the pipeline.

### 1. Reference Configuration

Define the reference files, output directories, and parameters prior to index generation.

```bash
# Container image
IMG="gtex_rnaseq_V11.sif"

# Reference files (decompressed GENCODE downloads)
REF_DIR="references"
FASTA="${REF_DIR}/GRCh38.primary_assembly.genome.fa"
GTF="${REF_DIR}/gencode.v48.primary_assembly.annotation.gtf"

# Reference index parameters
THREADS=15
READ_LENGTH=150
SJDB_OVERHANG=$((READ_LENGTH - 1))

# Reference index outputs
STAR_INDEX="${REF_DIR}/STAR_index"
RSEM_REF_DIR="${REF_DIR}/rsem_reference"

# Create output directories
mkdir -p "${STAR_INDEX}" "${RSEM_REF_DIR}"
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

The generated STAR index (`STAR_INDEX`) is used for reference genome alignment.

### 3. RSEM Reference Preparation

RSEM requires a transcript reference derived from the genome assembly and the same gene annotation used for the STAR index, so that the transcripts in STAR's transcriptome BAM match the RSEM reference. The GTEx RSEM wrapper (`run_RSEM.py`) requires the reference files to use the prefix `rsem_reference` inside the reference directory.

```bash
apptainer exec \
    "${IMG}" \
    rsem-prepare-reference \
        --num-threads "${THREADS}" \
        --gtf "${GTF}" \
        "${FASTA}" \
        "${RSEM_REF_DIR}/rsem_reference"
```

This writes the `rsem_reference.*` files (including `rsem_reference.grp`, which the pipeline checks for) to `${RSEM_REF_DIR}`. Set `RSEM_REF_DIR` in `config/pipeline.conf` to this directory.

### 4. RNA-SeQC Collapsed Gene Models

RNA-SeQC quantifies genes against a collapsed gene model, in which the isoforms of each gene are merged into a single transcript and regions shared by overlapping genes are removed. The model is built with `collapse_annotation.py` from the `gene_model` directory of the [GTEx pipeline repository](https://github.com/broadinstitute/gtex-pipeline/tree/master/gene_model), which runs with Python 3, numpy, and pandas.

Two versions are used. The default collapse is for unstranded libraries; the `--stranded` collapse only removes overlaps between genes on the same strand and is used for stranded (`first` or `second`) libraries.

```bash
# Unstranded libraries (RNASEQC_GTF_UNSTRANDED)
python3 collapse_annotation.py \
    "${GTF}" \
    "${REF_DIR}/gencode.v48.primary_assembly.genes.gtf"

# Stranded libraries (RNASEQC_GTF_STRANDED)
python3 collapse_annotation.py --stranded \
    "${GTF}" \
    "${REF_DIR}/gencode.v48.primary_assembly.genes.stranded.gtf"
```

### 5. RSeQC BED12 Annotation

RSeQC reads gene models in BED12 format. The GTF can be converted with the UCSC utilities `gtfToGenePred` and `genePredToBed` (Bioconda packages `ucsc-gtftogenepred` and `ucsc-genepredtobed`):

```bash
gtfToGenePred \
    "${GTF}" \
    "${REF_DIR}/gencode.v48.primary_assembly.annotation.genePred"

genePredToBed \
    "${REF_DIR}/gencode.v48.primary_assembly.annotation.genePred" \
    "${REF_DIR}/gencode.v48.primary_assembly.annotation.bed"
```

Set `RSEQC_BED` in `config/pipeline.conf` to the resulting `.bed` file.

### Reference Compatibility

Differences in annotation releases, transcript definitions, or reference sequences can affect read assignment and expression estimates. The STAR index, RSEM reference, featureCounts GTF, collapsed gene models, and BED12 file should all be generated from the same FASTA and GTF.

The reference configuration used for each workflow is specified independently to differentiate custom reference builds from those needed for the GTEx Consortium pipeline.

Software versions are documented separately for the Conda environment and GTEx container to distinguish their respective dependencies and to support reproducibility.

---

[← Back to README](../README.md)
