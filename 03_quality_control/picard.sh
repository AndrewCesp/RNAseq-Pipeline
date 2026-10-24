#!/usr/bin/env bash
set -euo pipefail

################################################################################
# Duplicate marking using Picard MarkDuplicates (GTEx V11)
#
# Inputs:  Coordinate-sorted genome BAM and GTEx V11 Apptainer image
# Outputs: Duplicate-marked BAM, BAM index, and duplication metrics
################################################################################

usage() {
    cat <<'USAGE'
Usage: picard.sh --sample ID --bam FILE --image FILE --outdir DIR [OPTIONS]

Required:
  --sample ID       Sample identifier
  --bam FILE        Coordinate-sorted genome BAM from STAR
  --image FILE      GTEx V11 Apptainer image (.sif)
  --outdir DIR      Base output directory

Optional:
  --memory GB       Java heap memory in GB (default: 3)
  --bind PATH       Optional Apptainer bind specification
  -h, --help        Display usage information
USAGE
}

### Set up variables
SAMPLE=""
BAM=""
IMG=""
OUTDIR=""
MEMORY=3
BIND=""

## Parse command-line arguments
# Loop through all arguments passed to the script
while [[ $# -gt 0 ]]; do
    case "$1" in

        # Check for recognized command-line arguments
        --sample|--bam|--image|--outdir|--memory|--bind)

            # Make sure each argument has a value
            if [[ $# -lt 2 || -z "${2:-}" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi

            # Assign the provided values to their corresponding variables
            case "$1" in
                --sample) SAMPLE="$2" ;;
                --bam)    BAM="$2" ;;
                --image)  IMG="$2" ;;
                --outdir) OUTDIR="$2" ;;
                --memory) MEMORY="$2" ;;
                --bind)   BIND="$2" ;;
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
    if [[ -z "$SAMPLE" || -z "$BAM" || -z "$IMG" || -z "$OUTDIR" ]]; then
        echo "ERROR: Missing required arguments." >&2
        usage >&2
        exit 1
    fi

    # Check that the sample ID contains only allowed characters
    if [[ ! "$SAMPLE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        echo "ERROR: Invalid sample ID: $SAMPLE" >&2
        exit 1
    fi

    # Make sure the memory allocation is a positive integer in GB
    if [[ ! "$MEMORY" =~ ^[1-9][0-9]*$ ]]; then
        echo "ERROR: --memory must be a positive integer (GB)." >&2
        exit 1
    fi

    # Check that the input BAM file is not empty, and has a .bam extension
    if [[ ! -s "$BAM" || "$BAM" != *.bam ]]; then
        echo "ERROR: Missing, empty, or invalid BAM file: $BAM" >&2
        exit 1
    fi

    # Check that the container image exists
    if [[ ! -f "$IMG" ]]; then
        echo "ERROR: Singularity image not found: $IMG" >&2
        exit 1
    fi

    # Check that Apptainer and realpath are available in the current environment
    for program in apptainer realpath; do
        if ! command -v "$program" >/dev/null 2>&1; then
            echo "ERROR: Required command not found: $program" >&2
            exit 1
        fi
    done
}

## Run Picard MarkDuplicates
# Create a function to identify and mark duplicate reads in the aligned BAM file
run_picard() {

    # Initialize variables for input files and output paths
    local bam_abs image_abs sample_dir bam_name md_bam md_bai md_metrics path

    # Convert BAM and container image paths to absolute paths
    bam_abs=$(realpath "$BAM")
    image_abs=$(realpath "$IMG")

    # Set and create the sample-specific Picard output directory
    sample_dir="${OUTDIR%/}/${SAMPLE}/picard_out"
    mkdir -p "$sample_dir"
    sample_dir=$(cd "$sample_dir" && pwd -P)

    # Check that paths contain only characters supported by the GTEx wrapper
    for path in "$bam_abs" "$sample_dir"; do
        if [[ ! "$path" =~ ^[A-Za-z0-9_./+-]+$ ]]; then
            echo "ERROR: GTEx wrapper requires paths without spaces or shell metacharacters: $path" >&2
            exit 1
        fi
    done

    # Extract the input BAM filename
    bam_name=$(basename "$bam_abs")

    # Define output paths for duplicate-marked files
    md_bam="${sample_dir}/${bam_name%.bam}.md.bam"
    md_bai="${md_bam}.bai"
    md_metrics="${sample_dir}/${SAMPLE}.marked_dup_metrics.txt"

    # Prevent overwriting existing Picard output files
    if [[ -e "$md_bam" || -e "$md_metrics" ]]; then
        echo "ERROR: Picard outputs already exist for $SAMPLE" >&2
        exit 1
    fi

    # Initialize the Apptainer command
    local -a apptainer_cmd=(apptainer exec)

    # Add optional bind mounts if provided
    if [[ -n "$BIND" ]]; then
        apptainer_cmd+=(--bind "$BIND")
    fi

    # Display the start time and sample ID
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting Picard MarkDuplicates: $SAMPLE"

    # Run Picard MarkDuplicates using the GTEx container wrapper
    "${apptainer_cmd[@]}" "$image_abs" python3 -u /src/run_MarkDuplicates.py \
        "$bam_abs" \
        "$SAMPLE" \
        --output_dir "$sample_dir" \
        --memory "$MEMORY"

    # Check that the duplicate-marked BAM and duplication metrics were generated
    if [[ ! -s "$md_bam" || ! -s "$md_metrics" ]]; then
        echo "ERROR: Expected Picard outputs are missing or empty in $sample_dir" >&2
        exit 1
    fi

    # Generate an index for the duplicate-marked BAM using samtools
    "${apptainer_cmd[@]}" "$image_abs" samtools index "$md_bam"

    # Check that the BAM index was generated and is not empty
    if [[ ! -s "$md_bai" ]]; then
        echo "ERROR: BAM index missing or empty: $md_bai" >&2
        exit 1
    fi

    # Display the completion time and sample ID
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed Picard MarkDuplicates: $SAMPLE"

    # Display the output paths for the duplicate-marked BAM and duplication metrics
    echo "Duplicate-marked BAM: $md_bam"
    echo "Duplication metrics: $md_metrics"
}

## Execute Picard pipeline
# Validate all arguments and input files before starting duplicate marking
validate_inputs

# Run Picard MarkDuplicates after successful validation
run_picard
