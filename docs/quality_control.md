# Quality Control (QC)

QC is performed at multiple stages of the RNA-seq workflow to assess sequencing read quality, alignment rate, and library strandedness. These assessments may helps identify library preparation flaws, and potential sample outliers that may influence gene expression quantification and other potential downstream analysis.

## Sequencing Read Quality

The quality of raw and processed paired-end FASTQ files are evaluated using **FastQC** and **fastp**.

Key quality metrics include:

- **Per-base sequence quality:** Distribution of Phred quality scores across sequencing reads.
- **Adapter contamination:** Presence of residual sequencing adapter sequences.
- **Read length distribution:** Distribution of sequencing read lengths before and after preprocessing.
- **GC content:** Distribution of guanine/cytosine composition across sequencing reads.
- **Read filtering statistics:** Number and proportion of reads retained following adapter trimming and quality filtering.

Quality-control reports generated during preprocessing are reviewed to evaluate read quality and the effectiveness of filtering procedures.

## Alignment Quality

Following reference genome alignment, mapping statistics are evaluated using STAR, SAMtools, Picard, and RNA-SeQC. STAR alignment summary files (`Log.final.out`) provides a mapping summary, while SAMtools and Picard can provide alignment metrics and duplicate summaries.

| QC Metric | Description |
|---|---|
| Total Input Reads | Number of reads processed during alignment |
| Uniquely Mapped Reads | Reads aligned to a single genomic location |
| Multimapped Reads | Reads aligned to multiple genomic locations |
| Unmapped Reads | Reads that could not be aligned to the reference genome |
| Mapping Rate | Proportion of reads successfully aligned to the reference genome |
| Mismatch Rate | Frequency of mismatches between aligned reads and the reference |
| Duplicate Reads | Reads or fragments identified as potential sequencing or PCR duplicates |

## Library Strandedness Assessment

Library strandedness is evaluated using **RSeQC** `infer_experiment.py` to confirm the orientation of aligned reads relative to annotated gene models.

The analysis considers among:

- **Unstranded libraries:** Reads are not set to a determined transcriptional orientation.
- **Forward-stranded libraries:** Read orientation follows a forward-stranded library.
- **Reverse-stranded libraries:** Read orientation follows a reverse-stranded library.

## RNA-seq-Specific Quality Assessment

Additional RNA-seq-specific quality metrics can be evaluated using **RSeQC**, **RNA-SeQC**, and **Picard**.

These assessments include:

- Gene body coverage.
- Distribution of reads across exonic, intronic, and intergenic regions.
- Duplicate read metrics.
- RNA-seq alignment and expression quality.

## MultiQC Report Aggregation

**MultiQC** is used to aggregate supported quality-control reports generated throughout the pipeline into a consolidated summary.

The consolidated MultiQC report provides a visual comparison of quality-control metrics across biological samples.

## Sample-Level Quality Assessment

Following gene expression quantification, exploratory data analyses are performed to evaluate sample relationships and identify potential outliers.

These assessments may include:

- Principal component analysis (PCA) of normalized expression data.
- Sample-to-sample expression correlations.
- Evaluation of sequencing batch effects.

Samples showing abnormal quality metrics or expression patterns are reviewed before inclusion in downstream statistical analyses. Sample exclusion decisions should be supported by documented technical or biological evidence rather than individual metrics alone.

---

[← Back to README](../README.md)
