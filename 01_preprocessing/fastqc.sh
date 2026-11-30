#!/usr/bin/env bash
set -euo pipefail

################################################################################
# Paired-end RNA-seq quality control using FastQC
#
# Inputs:  Raw and/or fastp-processed paired-end FASTQ files (R1 and R2)
# Outputs: FastQC HTML reports and compressed QC results for each read
#          (*_fastqc.html/.zip), organized into before/ and/or after/
#          directories (MultiQC reports the two stages separately)
################################################################################

usage() {
    cat <<'USAGE'
Usage: fastqc.sh --sample ID --mode MODE --outdir DIR [OPTIONS]

Required:
  --sample ID          Sample identifier
  --mode MODE          QC stage: before, after, or both
  --outdir DIR         Parent QC output directory

Conditional inputs:
  --raw-read1 FILE     Raw R1 FASTQ.gz (required for before/both)
  --raw-read2 FILE     Raw R2 FASTQ.gz (required for before/both)
  --trimmed-read1 FILE fastp-processed R1 FASTQ.gz (required for after/both)
  --trimmed-read2 FILE fastp-processed R2 FASTQ.gz (required for after/both)

Optional:
  --threads N          Number of threads (default: 2)
  -h, --help           Display usage information
USAGE
}

## Set up variables
SAMPLE=""
MODE=""
OUTDIR=""
RAW_R1=""
RAW_R2=""
TRIM_R1=""
TRIM_R2=""
THREADS=2

## Parse command-line arguments
# Loop through all arguments passed to the script
while (($# > 0)); do
    case "$1" in

        # Check for recognized command-line arguments
        --sample|--mode|--outdir|--raw-read1|--raw-read2|--trimmed-read1|--trimmed-read2|--threads)

            # Make sure each argument has a value
            if (($# < 2)) || [[ -z "${2:-}" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi

            # Assign the provided values to their corresponding variables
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

            # Remove the processed argument and its value
            shift 2
            ;;

        # Display help instructions if requested
        -h|--help) usage; exit 0 ;;

        # Exit if an unknown argument is provided
        *) echo "ERROR: Unknown argument: $1" >&2; usage >&2; exit 1 ;;
    esac
done

## Validate command-line arguments
# Make sure all required arguments are provided
if [[ -z "$SAMPLE" || -z "$MODE" || -z "$OUTDIR" ]]; then
    echo "ERROR: --sample, --mode and --outdir are required." >&2
    usage >&2
    exit 1
fi

# Check that the sample ID contains only permitted characters
if [[ ! "$SAMPLE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
    echo "ERROR: Invalid sample ID syntax: $SAMPLE" >&2
    exit 1
fi

# Check that the selected mode is before, after, or both
if [[ "$MODE" != "before" && "$MODE" != "after" && "$MODE" != "both" ]]; then
    echo "ERROR: --mode must be before, after, or both." >&2
    exit 1
fi

# Make sure the number of threads is a positive integer
if [[ ! "$THREADS" =~ ^[1-9][0-9]*$ ]]; then
    echo "ERROR: --threads must be a positive integer." >&2
    exit 1
fi

# Check that FastQC is available in the current environment
if ! command -v fastqc >/dev/null 2>&1; then
    echo "ERROR: fastqc not found. Activate an environment containing FastQC." >&2
    exit 1
fi

## Validate paired-end FASTQ files
# Create a function to check that both R1 and R2 files exist and are not empty
validate_pair() {
    local label="$1" r1="$2" r2="$3"

    # Make sure both paired-end FASTQ files are provided
    if [[ -z "$r1" || -z "$r2" ]]; then
        echo "ERROR: Both ${label} R1 and R2 inputs are required for mode '$MODE'." >&2
        exit 1
    fi

    # Check that each FASTQ file exists and is not empty
    for fastq in "$r1" "$r2"; do
        if [[ ! -s "$fastq" ]]; then
            echo "ERROR: Missing or empty FASTQ file: $fastq" >&2
            exit 1
        fi
    done
}

# Check all requested inputs before generating any reports
if [[ "$MODE" == "before" || "$MODE" == "both" ]]; then
    validate_pair "raw" "$RAW_R1" "$RAW_R2"
fi

if [[ "$MODE" == "after" || "$MODE" == "both" ]]; then
    validate_pair "trimmed" "$TRIM_R1" "$TRIM_R2"
fi

## Run FastQC analysis
# Create a function to run FastQC on paired-end FASTQ files
run_fastqc() {
    local stage="$1" r1="$2" r2="$3"
    local report_dir="${OUTDIR}/${stage}"

    # Create the output directory for the selected analysis stage
    mkdir -p "$report_dir"

    # Display the start time, analysis stage, and sample ID
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] FastQC ${stage}: ${SAMPLE}"

    # Run FastQC on R1 and R2 without extracting the output archives
    fastqc \
        --threads "$THREADS" \
        --noextract \
        --outdir "$report_dir" \
        "$r1" "$r2"

    # Check that a report and archive were generated for each read
    # (FastQC names them after the input, e.g. Sample01_R1.fastq.gz -> Sample01_R1_fastqc.zip)
    local fastq name
    for fastq in "$r1" "$r2"; do
        name=$(basename "$fastq")
        name=${name%.gz}; name=${name%.bz2}; name=${name%.fastq}; name=${name%.fq}
        if [[ ! -s "${report_dir}/${name}_fastqc.html" || ! -s "${report_dir}/${name}_fastqc.zip" ]]; then
            echo "ERROR: FastQC outputs missing for $fastq in $report_dir" >&2
            exit 1
        fi
    done

    # Display the completion time, analysis stage, and sample ID
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed FastQC ${stage}: ${SAMPLE}"
}

## Execute FastQC based on selected mode
# Run FastQC on raw FASTQ files before trimming
if [[ "$MODE" == "before" || "$MODE" == "both" ]]; then
    run_fastqc "before" "$RAW_R1" "$RAW_R2"
fi

# Run FastQC on trimmed FASTQ files after trimming
if [[ "$MODE" == "after" || "$MODE" == "both" ]]; then
    run_fastqc "after" "$TRIM_R1" "$TRIM_R2"
fi
