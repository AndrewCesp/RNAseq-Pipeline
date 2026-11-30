#!/usr/bin/env bash
set -euo pipefail

################################################################################
# Aggregate RNA-seq quality control reports using MultiQC
#
# Inputs:  Directory containing RNA-seq pipeline reports and MultiQC YAML config
# Outputs: MultiQC HTML report and parsed QC data directory (<report>_data)
################################################################################

## Display usage information
usage() {
    cat <<'USAGE'
Usage: multiqc.sh --input-dir DIR --outdir DIR [OPTIONS]

Required:
  --input-dir DIR    Directory containing RNA-seq pipeline results
  --outdir DIR       Directory for the MultiQC report

Optional:
  --filename FILE    Report filename (default: multiqc_report.html)
  --config FILE      YAML configuration (default: ../config/multiqc_config.yaml)
  -h, --help         Display usage information

Note: Existing MultiQC results in --outdir are overwritten (--force).
USAGE
}

## Set up variables
# Resolve the directory containing the script for the default configuration path
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)

INPUT_DIR=""
OUTDIR=""
FILENAME="multiqc_report.html"
CONFIG="${SCRIPT_DIR}/../config/multiqc_config.yaml"

## Parse command-line arguments
# Loop through all arguments passed to the script
while (($# > 0)); do
    case "$1" in

        # Check for recognized command-line arguments
        --input-dir|--outdir|--filename|--config)

            # Make sure each argument has a value
            if (($# < 2)) || [[ -z "${2:-}" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi

            # Assign the provided values to their corresponding variables
            case "$1" in
                --input-dir) INPUT_DIR="$2" ;;
                --outdir) OUTDIR="$2" ;;
                --filename) FILENAME="$2" ;;
                --config) CONFIG="$2" ;;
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
    if [[ -z "$INPUT_DIR" || -z "$OUTDIR" ]]; then
        echo "ERROR: --input-dir and --outdir are required." >&2
        usage >&2
        exit 1
    fi

    # Check that the input directory exists
    if [[ ! -d "$INPUT_DIR" ]]; then
        echo "ERROR: Input directory not found: $INPUT_DIR" >&2
        exit 1
    fi

    # Check that the MultiQC configuration file exists and is not empty
    if [[ ! -s "$CONFIG" ]]; then
        echo "ERROR: MultiQC configuration not found or empty: $CONFIG" >&2
        exit 1
    fi

    # Check that the report filename has an HTML extension and contains no directory path
    if [[ "$FILENAME" == */* || "$FILENAME" != *.html ]]; then
        echo "ERROR: --filename must be an HTML filename without a directory." >&2
        exit 1
    fi

    # Check that MultiQC is available in the current environment
    if ! command -v multiqc >/dev/null 2>&1; then
        echo "ERROR: MultiQC is not installed in the active environment." >&2
        exit 1
    fi
}

## Run MultiQC analysis
run_multiqc() {

    # Create the MultiQC output directory
    mkdir -p "$OUTDIR"

    # Display the start time
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting MultiQC"

    # Run MultiQC to aggregate quality control reports using the YAML configuration
    # Overwrite existing reports using the --force parameter
    multiqc "$INPUT_DIR" \
        --outdir "$OUTDIR" \
        --filename "$FILENAME" \
        --config "$CONFIG" \
        --force

    # MultiQC names the parsed data directory after --filename
    # (multiqc_report.html -> multiqc_report_data); multiqc_data is the name
    # used when no filename is given
    local data_dir="${OUTDIR%/}/${FILENAME%.html}_data"
    [[ -d "$data_dir" ]] || data_dir="${OUTDIR%/}/multiqc_data"

    # Check that the MultiQC HTML report and parsed data directory were generated
    if [[ ! -s "$OUTDIR/$FILENAME" || ! -d "$data_dir" ]]; then
        echo "ERROR: Expected MultiQC outputs are missing in $OUTDIR" >&2
        exit 1
    fi

    # Display the completion time
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed MultiQC"

    # Display the output paths for the HTML report and parsed data
    echo "Report: $OUTDIR/$FILENAME"
    echo "Data:   $data_dir"
}

## Execute MultiQC pipeline
validate_inputs
run_multiqc
