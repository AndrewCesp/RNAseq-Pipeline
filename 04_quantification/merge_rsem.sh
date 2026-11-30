#!/usr/bin/env bash
set -euo pipefail

################################################################################
# Merge per-sample RSEM results into cohort-level expression matrices
#
# Inputs:  Per-sample RSEM results directory and R merging script
# Outputs: Merged RSEM expression matrices (defined by the R script; the
#          default merge_rsem.R uses tximport to write gene-level TPM,
#          expected count, and effective length matrices and a tximport .rds)
################################################################################

## Display usage information
usage() {
    cat <<'USAGE'
Usage: merge_rsem.sh --input-dir DIR --outdir DIR [OPTIONS]

Required:
  --input-dir DIR    Directory containing per-sample RSEM results
  --outdir DIR       Output directory for merged expression matrices

Optional:
  --script FILE      R script that merges RSEM results (default: merge_rsem.R
                     next to this script). It is run as:
                     Rscript FILE <input-dir>/ <outdir>/
  -h, --help         Display usage information
USAGE
}

## Set up variables
# Resolve the directory containing this script for the default R script path
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)

INPUT_DIR=""
OUTDIR=""
SCRIPT="${SCRIPT_DIR}/merge_rsem.R"

## Parse command-line arguments
# Loop through all arguments passed to the script
while (($# > 0)); do
    case "$1" in

        # Check for recognized command-line arguments
        --input-dir|--outdir|--script)

            # Make sure each argument has a value
            if (($# < 2)) || [[ -z "${2:-}" || "${2:-}" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi

            # Assign provided values to their corresponding variables
            case "$1" in
                --input-dir) INPUT_DIR="$2" ;;
                --outdir)    OUTDIR="$2" ;;
                --script)    SCRIPT="$2" ;;
            esac

            # Remove the processed argument and its value
            shift 2 ;;

        # Display help instructions
        -h|--help) usage; exit 0 ;;

        # Exit if an unknown argument is provided
        *) echo "ERROR: Unknown argument: $1" >&2; usage >&2; exit 1 ;;
    esac
done

## Validate command-line arguments and input files
validate_inputs() {

    # Make sure all required arguments are provided
    if [[ -z "$INPUT_DIR" || -z "$OUTDIR" || -z "$SCRIPT" ]]; then
        echo "ERROR: Missing required arguments." >&2
        usage >&2
        exit 1
    fi

    # Check that Rscript is available in the current environment
    if ! command -v Rscript >/dev/null 2>&1; then
        echo "ERROR: Rscript not found in PATH." >&2
        exit 1
    fi

    # Check that the RSEM input directory exists
    if [[ ! -d "$INPUT_DIR" ]]; then
        echo "ERROR: RSEM input directory not found: $INPUT_DIR" >&2
        exit 1
    fi

    # Check that the RSEM merging script exists and is not empty
    if [[ ! -s "$SCRIPT" ]]; then
        echo "ERROR: RSEM merging script missing or empty: $SCRIPT" >&2
        exit 1
    fi
}

## Merge RSEM results
run_merge_rsem() {

    # Initialize variables for input and output paths
    local input_abs output_abs script_abs

    # Convert the RSEM input directory and merging script to absolute paths
    input_abs=$(realpath "$INPUT_DIR")
    script_abs=$(realpath "$SCRIPT")

    # Create the output directory and convert it to an absolute path
    mkdir -p "$OUTDIR"
    output_abs=$(cd "$OUTDIR" && pwd -P)

    # Display the start time
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting RSEM results merge"

    # Run the R merging script
    Rscript "$script_abs" "${input_abs%/}/" "${output_abs%/}/"

    # Display the completion time, and directory containing the merged RSEM file
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed RSEM results merge"
    echo "Merged results directory: $output_abs"
}

validate_inputs

run_merge_rsem
