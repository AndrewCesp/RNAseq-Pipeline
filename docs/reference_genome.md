## Reference Genome & Annotation

RNA-seq alignment and gene expression quantification require a reference genome assembly, transcript annotation, and tool-formatted reference indexes.

This workflow uses the **human GRCh38 reference genome assembly** and **GENCODEv48 gene annotations**. Reference indexes are prepared for individual alignment and quantification tools to ensure compatibility with their respective programs.

### Reference Data

Alignment and quantification require compatible genome assemblies, gene annotations, and prebuilt reference indexes.

| Input | Format | Purpose |
|---|---|---|
| Reference Genome | FASTA (`.fa` / `.fasta`) | Reference sequences for genome alignment |
| Gene Annotation | GTF (`.gtf`) | Gene and transcript coordinates and feature definitions |
| STAR Genome Index | Index directory | Splice-aware alignment using STAR |
| RSEM Reference | RSEM reference prefix and associated files | Transcript abundance estimation |

Reference genome versions and annotation releases should be consistent across the selected computational workflow. Additional reference preparation details are provided in the **Reference Genome & Annotation** section.

### Reference Compatibility

Differences in annotation releases, transcript definitions, or reference sequences can affect read assignment and expression estimates.

The reference configuration used for each workflow is specified independently to differentiate custom reference builds from those needed for the GTEx Consortium pipeline.

Software versions are documented separately for the Conda environment and GTEx container to distinguish their respective dependencies and to support reproducibility.

---

[← Back to README](../README.md)
