#!/usr/bin/env bash
set -euo pipefail

################################################################################
# Paired-end RNA-seq preprocessing using fastp
#
# Inputs:  Paired-end FASTQ files (R1 and R2)
# Outputs: Trimmed FASTQs and per-sample HTML/JSON reports
################################################################################

# Input arguments
SAMPLE=""
READ1=""
READ2=""
OUTDIR=""
THREADS=4

# Parse command-line arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --sample) SAMPLE="$2"; shift 2 ;;
        --read1) READ1="$2"; shift 2 ;;
        --read2) READ2="$2"; shift 2 ;;
        --outdir) OUTDIR="$2"; shift 2 ;;
        --threads) THREADS="$2"; shift 2 ;;
        *) echo "Unknown argument: $1" >&2; exit 1 ;;
    esac
done

# Validate required arguments
if [[ -z "$SAMPLE" || -z "$READ1" || -z "$READ2" || -z "$OUTDIR" ]]; then
    echo "ERROR: Missing required arguments." >&2
    exit 1
fi

# Verify input FASTQ files
for FASTQ in "$READ1" "$READ2"; do
    if [[ ! -s "$FASTQ" ]]; then
        echo "ERROR: Missing or empty FASTQ: $FASTQ" >&2
        exit 1
    fi
done

# Output directories
REPORT_DIR="${OUTDIR}/report"
mkdir -p "$OUTDIR" "$REPORT_DIR"

# Output filenames
OUT_R1="${OUTDIR}/${SAMPLE}_R1.fastp.fastq.gz"
OUT_R2="${OUTDIR}/${SAMPLE}_R2.fastp.fastq.gz"

HTML_REPORT="${REPORT_DIR}/${SAMPLE}_fastp.html"
JSON_REPORT="${REPORT_DIR}/${SAMPLE}_fastp.json"

################################################################################
# Run fastp
################################################################################

echo "Starting fastp preprocessing: $SAMPLE"

fastp \
    --in1 "$READ1" \
    --in2 "$READ2" \
    --out1 "$OUT_R1" \
    --out2 "$OUT_R2" \
    --html "$HTML_REPORT" \
    --json "$JSON_REPORT" \
    --thread "$THREADS" \
    --detect_adapter_for_pe

echo "Completed fastp preprocessing: $SAMPLE"
