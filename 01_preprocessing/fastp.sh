#!/usr/bin/env bash
set -euo pipefail

################################################################################
# Paired-end RNA-seq preprocessing using fastp
#
# Inputs:  Paired-end FASTQ files (R1 and R2)
# Outputs: Trimmed FASTQs (<sample>_R1/R2.fastp.fastq.gz) and per-sample
#          HTML/JSON reports (report/<sample>_fastp.html/.json)
################################################################################

usage() {
    cat <<EOF
Usage: fastp.sh --sample ID --read1 FILE --read2 FILE --outdir DIR [OPTIONS]

Required arguments:
    --sample ID       Sample identifier
    --read1 FILE      Raw R1 FASTQ.gz file
    --read2 FILE      Raw R2 FASTQ.gz file
    --outdir DIR      Output directory for processed FASTQs and reports

Optional arguments:
    --threads N       Number of CPU threads (default: 4)
    -h, --help        Display usage information

Example:
    bash fastp.sh \
        --sample Sample01 \
        --read1 raw_fastq/Sample01_R1.fastq.gz \
        --read2 raw_fastq/Sample01_R2.fastq.gz \
        --outdir results/fastp \
        --threads 4
EOF
}

## Set up variables
SAMPLE=""
READ1=""
READ2=""
OUTDIR=""
THREADS=4
##

## Parse command-line arguments
# Loop through all arguments passed to the script
while (($# > 0)); do
    case "$1" in

        # Check for recognized command-line arguments
        --sample|--read1|--read2|--outdir|--threads)

            # Make sure each argument has a value
            if (($# < 2)) || [[ -z "${2:-}" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi

            # Assign the provided values to their corresponding variables
            case "$1" in
                --sample)  SAMPLE="$2" ;;
                --read1)   READ1="$2" ;;
                --read2)   READ2="$2" ;;
                --outdir)  OUTDIR="$2" ;;
                --threads) THREADS="$2" ;;
            esac

            # Remove the processed argument and its value
            shift 2 ;;

        # Display help instructions if requested
        -h|--help) usage;
            exit 0 ;;

        # Exit if an unknown argument is provided
        *)
            echo "ERROR: Unknown argument: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

validate_inputs() {
    # Verify required arguments
    if [[ -z "$SAMPLE" || -z "$READ1" || -z "$READ2" || -z "$OUTDIR" ]]; then
        echo "ERROR: Missing required arguments." >&2
        usage >&2
        exit 1
    fi

    # Validate sample identifier
    if [[ ! "$SAMPLE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        echo "ERROR: Invalid sample ID: $SAMPLE" >&2
        exit 1
    fi

    # Validate thread count
    if [[ ! "$THREADS" =~ ^[1-9][0-9]*$ ]]; then
        echo "ERROR: --threads must be a positive integer." >&2
        exit 1
    fi

    # Verify fastp is installed
    if ! command -v fastp >/dev/null 2>&1; then
        echo "ERROR: fastp not found in current environment." >&2
        exit 1
    fi

    # Verify paired-end FASTQ inputs
    for fastq in "$READ1" "$READ2"; do
        if [[ ! -s "$fastq" ]]; then
            echo "ERROR: Missing or empty FASTQ file: $fastq" >&2
            exit 1
        fi
    done

    # Ensure R1 and R2 are different files
    if [[ "$READ1" -ef "$READ2" ]]; then
        echo "ERROR: R1 and R2 cannot be the same file." >&2
        exit 1
    fi
}

run_fastp() {
    # Output directories
    local report_dir="${OUTDIR}/report"
    mkdir -p "$OUTDIR" "$report_dir"

    # Processed FASTQ filenames
    local out_r1="${OUTDIR}/${SAMPLE}_R1.fastp.fastq.gz"
    local out_r2="${OUTDIR}/${SAMPLE}_R2.fastp.fastq.gz"

    # Quality control reports
    local html_report="${report_dir}/${SAMPLE}_fastp.html"
    local json_report="${report_dir}/${SAMPLE}_fastp.json"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting fastp: ${SAMPLE}"

    fastp \
        --in1 "$READ1" \
        --in2 "$READ2" \
        --out1 "$out_r1" \
        --out2 "$out_r2" \
        --html "$html_report" \
        --json "$json_report" \
        --thread "$THREADS" \
        --detect_adapter_for_pe

    # Check that the processed FASTQs and reports were generated
    for result in "$out_r1" "$out_r2" "$html_report" "$json_report"; do
        if [[ ! -s "$result" ]]; then
            echo "ERROR: Missing or empty fastp output: $result" >&2
            exit 1
        fi
    done

    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed fastp: ${SAMPLE}"
}
validate_inputs
run_fastp
