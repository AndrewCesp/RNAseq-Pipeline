
#!/usr/bin/env bash
set -euo pipefail

################################################################################
# Library strandedness assessment using RSeQC infer_experiment.py
#
# Inputs:  Genome-aligned BAM file and gene annotation BED12 file
# Outputs: Per-sample library strandedness inference report (.txt)
################################################################################

usage() {
    cat <<'USAGE'
Usage: rseqc.sh --sample ID --bam FILE --bed FILE --outdir DIR

Required:
  --sample ID       Sample identifier
  --bam FILE        Genome-aligned BAM file
  --bed FILE        Gene annotation BED12 file
  --outdir DIR      Output directory for RSeQC reports

Optional:
  -h, --help        Display usage information
USAGE
}

## Set up variables
SAMPLE=""
BAM=""
BED=""
OUTDIR=""

## Parse command-line arguments
# Loop through all arguments passed to the script
while [[ $# -gt 0 ]]; do
    case "$1" in

        # Check for recognized command-line arguments
        --sample|--bam|--bed|--outdir)

            # Make sure each argument has a value
            if [[ $# -lt 2 || -z "${2:-}" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi

            # Assign the provided values to their corresponding variables
            case "$1" in
                --sample) SAMPLE="$2" ;;
                --bam)    BAM="$2" ;;
                --bed)    BED="$2" ;;
                --outdir) OUTDIR="$2" ;;
            esac

            # Remove the processed argument and its value
            shift 2 ;;

        # Display help instructions if requested
        -h|--help) usage; exit 0 ;;

        # Exit if an unknown argument is provided
        *) echo "ERROR: Unknown argument: $1" >&2; usage >&2; exit 1 ;;
    esac
done

## Validate command-line arguments and input files
# Create a function to check required arguments and input files
validate_inputs() {

    # Make sure all required arguments are provided
    if [[ -z "$SAMPLE" || -z "$BAM" || -z "$BED" || -z "$OUTDIR" ]]; then
        echo "ERROR: Missing required arguments." >&2
        usage >&2
        exit 1
    fi

    # Check that the sample ID contains only allowed characters
    if [[ ! "$SAMPLE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        echo "ERROR: Invalid sample ID: $SAMPLE" >&2
        exit 1
    fi

    # Check that RSeQC infer_experiment.py is available in the current environment
    if ! command -v infer_experiment.py >/dev/null 2>&1; then
        echo "ERROR: infer_experiment.py not found in current environment." >&2
        exit 1
    fi

    # Check that the BAM and BED files exist and are not empty
    for file in "$BAM" "$BED"; do
        if [[ ! -s "$file" ]]; then
            echo "ERROR: Missing or empty input file: $file" >&2
            exit 1
        fi
    done
}

## Run RSeQC strandedness analysis
# Create a function to infer RNA-seq library strandedness from aligned reads
run_rseqc() {

    # Define the sample-specific RSeQC output file name
    local infer_out="${OUTDIR%/}/${SAMPLE}.infer_experiment.txt"

    # Create the output directory
    mkdir -p "$OUTDIR"

    # Display the start time and sample ID
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting RSeQC: ${SAMPLE}"

    # Run RSeQC infer_experiment.py using the BAM file and reference BED annotation
    infer_experiment.py \
        -r "$BED" \
        -i "$BAM" \
        > "$infer_out"

    # Check that the RSeQC strandedness report was generated and is not empty
    if [[ ! -s "$infer_out" ]]; then
        echo "ERROR: Empty RSeQC report: $infer_out" >&2
        exit 1
    fi

    # Display the completion time and sample ID
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed RSeQC: ${SAMPLE}"
}

## Execute RSeQC pipeline
# Validate all arguments and input files before starting analysis
validate_inputs

# Run RSeQC strandedness analysis after successful validation
run_rseqc

