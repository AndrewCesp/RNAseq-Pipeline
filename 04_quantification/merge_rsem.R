#!/usr/bin/env Rscript

################################################################################
# Merge per-sample RSEM gene results into cohort-level matrices using tximport
#
# Inputs:  Directory containing per-sample RSEM results, searched recursively
#          for <sample>.rsem.genes.results (layout written by rsem_quantify.sh:
#          <sample>/rsem_out/<sample>.rsem.genes.results)
# Outputs: Gene-by-sample matrices and the tximport object for DESeq2:
#          RSEM_gene_TPM_matrix.tsv
#          RSEM_gene_expected_count_matrix.tsv
#          RSEM_gene_effective_length_matrix.tsv
#          RSEM_tximport_object.rds
#
# Usage:   Rscript merge_rsem.R <RSEM_root_directory> <output_directory>
#          (normally called by merge_rsem.sh)
################################################################################

## Load tximport
suppressPackageStartupMessages(library(tximport))

## Read command-line arguments
args <- commandArgs(trailingOnly = TRUE)

if (length(args) != 2) {
    stop(
        "Usage: Rscript merge_rsem.R ",
        "<RSEM_root_directory> <output_directory>",
        call. = FALSE
    )
}

# Remove trailing slashes added by merge_rsem.sh
rsem_root <- sub("/+$", "", args[1])
out_dir   <- sub("/+$", "", args[2])

# Check that the RSEM directory exists and create the output directory
if (!dir.exists(rsem_root)) {
    stop("RSEM directory not found: ", rsem_root, call. = FALSE)
}
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

## Find all RSEM gene-level result files recursively
files <- list.files(
    rsem_root,
    pattern = "\\.rsem\\.genes\\.results$",
    recursive = TRUE,
    full.names = TRUE
)

if (length(files) == 0) {
    stop("No *.rsem.genes.results files found under: ", rsem_root, call. = FALSE)
}

# Use the RSEM output prefix as the sample name
# (the GTEx wrapper names files <sample>.rsem.genes.results)
sample_ids <- sub("\\.rsem\\.genes\\.results$", "", basename(files))

if (anyDuplicated(sample_ids)) {
    stop(
        "Duplicate sample names detected: ",
        paste(unique(sample_ids[duplicated(sample_ids)]), collapse = ", "),
        ". Check the RSEM filenames.",
        call. = FALSE
    )
}

names(files) <- sample_ids

## Check that every sample lists the same genes in the same order
# tximport takes the gene IDs from the first file and does not check the others,
# so a sample quantified with a different RSEM reference would be misaligned
reference_genes <- read.delim(files[1], check.names = FALSE)$gene_id

for (sample in sample_ids[-1]) {
    sample_genes <- read.delim(files[sample], check.names = FALSE)$gene_id
    if (!identical(sample_genes, reference_genes)) {
        stop(
            "Gene IDs in ", files[sample], " do not match ", files[1],
            " (were all samples quantified with the same RSEM reference?)",
            call. = FALSE
        )
    }
}

## Import gene-level RSEM results
# counts = expected_count, abundance = TPM, length = effective_length
txi <- tximport(
    files,
    type = "rsem",
    txIn = FALSE,
    txOut = FALSE
)

## Write the gene-by-sample matrices
write_matrix <- function(matrix, filename) {
    output <- data.frame(
        gene_id = rownames(matrix),
        matrix,
        check.names = FALSE
    )

    write.table(
        output,
        file = file.path(out_dir, filename),
        sep = "\t",
        quote = FALSE,
        row.names = FALSE
    )
}

write_matrix(txi$abundance, "RSEM_gene_TPM_matrix.tsv")
write_matrix(txi$counts,    "RSEM_gene_expected_count_matrix.tsv")
write_matrix(txi$length,    "RSEM_gene_effective_length_matrix.tsv")

# Save the tximport object for DESeqDataSetFromTximport (DESeq2)
saveRDS(txi, file.path(out_dir, "RSEM_tximport_object.rds"))

## Display a summary of the merged results
cat("Samples combined:", length(files), "\n")
cat("Genes:", nrow(txi$abundance), "\n")
cat("TPM column sums:\n")
print(colSums(txi$abundance))
