#!/usr/bin/env bash
set -euo pipefail

################################################################################
# fastqc.sh - Quality-control assessment of one paired-end RNA-seq sample.
#
# --mode before : run FastQC on raw paired-end FASTQ files
# --mode after  : run FastQC on fastp-processed paired-end FASTQ files
# --mode both   : run both assessments
#
# The script does not activate Conda or submit Slurm jobs. FastQC must be
# available in the active environment.
################################################################################

usage() {
    cat <<'USAGE'
Usage:
  bash scripts/quality_control/fastqc.sh \
      --sample ID --mode before|after|both --outdir DIR [--threads N] \
      [--raw-read1 FILE --raw-read2 FILE] \
      [--trimmed-read1 FILE --trimmed-read2 FILE]

Required:
  --sample ID          Sample identifier
  --mode MODE          before, after, or both
  --outdir DIR         QC output directory (creates before/ and/or after/)

Conditional inputs:
  --raw-read1 FILE     Raw R1 FASTQ.gz (required for before/both)
  --raw-read2 FILE     Raw R2 FASTQ.gz (required for before/both)
  --trimmed-read1 FILE fastp-processed R1 FASTQ.gz (required for after/both)
  --trimmed-read2 FILE fastp-processed R2 FASTQ.gz (required for after/both)

Optional:
  --threads N          FastQC worker threads (default: 2)
  -h, --help           Show this message
USAGE
}

SAMPLE=""
MODE=""
OUTDIR=""
RAW_R1=""
RAW_R2=""
TRIM_R1=""
TRIM_R2=""
THREADS=2

while (($# > 0)); do
    case "$1" in
        --sample|--mode|--outdir|--raw-read1|--raw-read2|--trimmed-read1|--trimmed-read2|--threads)
            if (($# < 2)) || [[ -z "$2" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi
            case "$1" in
                --sample) SAMPLE="$2" ;;
                --mode) MODE="$2" ;;
                --outdir) OUTDIR="$2" ;;
                --raw-read1) RAW_R1="$2" ;;
                --raw-read2) RAW_R2="$2" ;;
                --trimmed-read1) TRIM_R1="$2" ;;
                --trimmed-read2) TRIM_R2="$2" ;;
                --threads) THREADS="$2" ;;
            esac
            shift 2
            ;;
        -h|--help) usage; exit 0 ;;
        *) echo "ERROR: Unknown argument: $1" >&2; usage >&2; exit 1 ;;
    esac
done

if [[ -z "$SAMPLE" || -z "$MODE" || -z "$OUTDIR" ]]; then
    echo "ERROR: --sample, --mode and --outdir are required." >&2
    usage >&2
    exit 1
fi
if [[ ! "$SAMPLE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
    echo "ERROR: Invalid sample ID syntax: $SAMPLE" >&2
    exit 1
fi
if [[ "$MODE" != "before" && "$MODE" != "after" && "$MODE" != "both" ]]; then
    echo "ERROR: --mode must be before, after, or both." >&2
    exit 1
fi
if [[ ! "$THREADS" =~ ^[1-9][0-9]*$ ]]; then
    echo "ERROR: --threads must be a positive integer." >&2
    exit 1
fi
if ! command -v fastqc >/dev/null 2>&1; then
    echo "ERROR: fastqc not found. Activate an environment containing FastQC." >&2
    exit 1
fi

validate_pair() {
    local label="$1" r1="$2" r2="$3"
    if [[ -z "$r1" || -z "$r2" ]]; then
        echo "ERROR: Both ${label} R1 and R2 inputs are required for mode '$MODE'." >&2
        exit 1
    fi
    for fastq in "$r1" "$r2"; do
        if [[ ! -s "$fastq" ]]; then
            echo "ERROR: Missing or empty FASTQ file: $fastq" >&2
            exit 1
        fi
    done
}

# Check all requested inputs before generating any reports.
if [[ "$MODE" == "before" || "$MODE" == "both" ]]; then
    validate_pair "raw" "$RAW_R1" "$RAW_R2"
fi
if [[ "$MODE" == "after" || "$MODE" == "both" ]]; then
    validate_pair "trimmed" "$TRIM_R1" "$TRIM_R2"
fi

run_fastqc() {
    local stage="$1" r1="$2" r2="$3"
    local report_dir="${OUTDIR}/${stage}"
    mkdir -p "$report_dir"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] FastQC ${stage}: ${SAMPLE}"
    fastqc \
        --threads "$THREADS" \
        --noextract \
        --outdir "$report_dir" \
        "$r1" "$r2"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed FastQC ${stage}: ${SAMPLE}"
}

if [[ "$MODE" == "before" || "$MODE" == "both" ]]; then
    run_fastqc "before" "$RAW_R1" "$RAW_R2"
fi

if [[ "$MODE" == "after" || "$MODE" == "both" ]]; then
    run_fastqc "after" "$TRIM_R1" "$TRIM_R2"
fi
