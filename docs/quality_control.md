# Quality Control (QC)

QC is performed at multiple stages of the RNA-seq workflow to assess sequencing read quality, alignment rate, duplication, and library strandedness. These assessments help identify library preparation flaws and potential sample outliers that may influence gene expression quantification and downstream analysis.

## Sequencing Read Quality

The quality of raw and processed paired-end FASTQ files is evaluated using **FastQC** and **fastp**. FastQC runs before and/or after preprocessing (`--fastqc-mode before`, `after`, or `both`), and the two stages are reported separately in MultiQC.

Key quality metrics include:

- **Per-base sequence quality:** Distribution of Phred quality scores across sequencing reads.
- **Adapter contamination:** Presence of residual sequencing adapter sequences.
- **Read length distribution:** Distribution of sequencing read lengths before and after preprocessing.
- **GC content:** Distribution of guanine/cytosine composition across sequencing reads.
- **Read filtering statistics:** Number and proportion of reads retained following adapter trimming and quality filtering.

Quality-control reports generated during preprocessing are reviewed to evaluate read quality and the effectiveness of filtering procedures.

## Alignment Quality

Following reference genome alignment, mapping statistics are evaluated using the STAR alignment summary (`<sample>.Log.final.out`), Picard MarkDuplicates duplication metrics, and RNA-SeQC metrics.

| QC Metric | Description | Source |
|---|---|---|
| Total Input Reads | Number of reads processed during alignment | STAR |
| Uniquely Mapped Reads | Reads aligned to a single genomic location | STAR |
| Multimapped Reads | Reads aligned to multiple genomic locations | STAR |
| Unmapped Reads | Reads that could not be aligned to the reference genome | STAR |
| Mapping Rate | Proportion of reads successfully aligned to the reference genome | STAR, RNA-SeQC |
| Mismatch Rate | Frequency of mismatches between aligned reads and the reference | STAR |
| Duplicate Reads | Reads or fragments identified as potential sequencing or PCR duplicates | Picard, RNA-SeQC |

## Library Strandedness Assessment

Library strandedness is evaluated using **RSeQC** `infer_experiment.py`, which compares the orientation of aligned reads with annotated gene models (`RSeQC/<sample>.infer_experiment.txt`). For paired-end data, the two reported fractions map to the metadata `strandedness` values as follows:

| `infer_experiment.py` result | Library type | Metadata value |
|---|---|---|
| Most reads explained by `"1+-,1-+,2++,2--"` | Reverse-stranded: read 1 maps to the opposite strand of the gene | `first` |
| Most reads explained by `"1++,1--,2+-,2-+"` | Forward-stranded: read 1 maps to the same strand as the gene | `second` |
| Both fractions close to 0.5 | Unstranded: reads are not tied to a transcriptional orientation | `non_stranded` |

For example, fractions of 0.95 for `"1+-,1-+,2++,2--"` and 0.04 for `"1++,1--,2+-,2-+"` indicate a reverse-stranded library. Intermediate values (for example 0.7 and 0.3) are unusual and worth investigating before choosing a setting.

**Source:** [RSeQC documentation: infer_experiment.py](https://rseqc.sourceforge.net/#infer-experiment-py)

## RNA-seq-Specific Quality Assessment

Additional RNA-seq-specific quality metrics are evaluated using **RNA-SeQC** (`<sample>.metrics.tsv`) and **Picard**.

These assessments include:

- Distribution of reads across exonic, intronic, and intergenic regions, and the rRNA rate (RNA-SeQC).
- 3' coverage bias across gene bodies (RNA-SeQC).
- Duplicate read metrics (Picard, RNA-SeQC).
- Number of detected genes and other expression-level quality metrics (RNA-SeQC).

The pipeline runs only `infer_experiment.py` from RSeQC. Other RSeQC modules (for example `geneBody_coverage.py` and `read_distribution.py`) can be run on the STAR BAMs with the same BED12 annotation if needed.

## MultiQC Report Aggregation

**MultiQC** aggregates the fastp, FastQC (before and after trimming), STAR, RSeQC, Picard, RNA-SeQC, featureCounts, and RSEM reports found under `RESULTS_DIR` into a consolidated summary, using the settings in `config/multiqc_config.yaml`. The report is written to `MultiQC/multiqc_report.html`; run the `multiqc` step last so that every report is collected.

The consolidated MultiQC report provides a visual comparison of quality-control metrics across biological samples.

## Sample-Level Quality Assessment

Following gene expression quantification, exploratory data analyses are performed to evaluate sample relationships and identify potential outliers. These analyses are part of the planned downstream analysis and are not yet scripted in this repository.

These assessments may include:

- Principal component analysis (PCA) of normalized expression data.
- Sample-to-sample expression correlations.
- Evaluation of sequencing batch effects.

Samples showing abnormal quality metrics or expression patterns are reviewed before inclusion in downstream statistical analyses. Sample exclusion decisions should be supported by documented technical or biological evidence rather than individual metrics alone.

---

[← Back to README](../README.md)
