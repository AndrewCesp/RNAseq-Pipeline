#!/usr/bin/env bash
set -euo pipefail

################################################################################
# Gene and transcript quantification using GTEx V11 RSEM
#
# Inputs:  STAR transcriptome-aligned BAM, RSEM reference, GTEx container image
# Outputs: Per-sample gene/isoform quantification files and RSEM statistics
################################################################################

## Display usage information
usage() {
    cat <<'USAGE'
Usage: rsem_quantify.sh --sample ID --bam FILE --reference DIR --image FILE --outdir DIR [OPTIONS]

Required:
  --sample ID        Sample identifier
  --bam FILE         STAR transcriptome-aligned BAM file
  --reference DIR    RSEM reference directory (with rsem_reference prefix)
  --image FILE       GTEx V11 Apptainer image (.sif)
  --outdir DIR       Base output directory

Optional:
  --threads INT      Number of threads (default: 4)
  --stranded BOOL    true: reverse-stranded; false: unstranded (default: true)
  --bind PATH        Optional Apptainer bind mount (HOST:CONTAINER)
  -h, --help         Display usage information
USAGE
}

## Set up variables
SAMPLE=""
BAM=""
REFERENCE=""
IMG=""
OUTDIR=""
THREADS=4
STRANDED="true"
BIND=""

## Parse command-line arguments
# Loop through all arguments passed to the script
while (($# > 0)); do
    case "$1" in

        # Check for recognized command-line arguments
        --sample|--bam|--reference|--image|--outdir|--threads|--stranded|--bind)

            # Make sure each argument has a value
            if (($# < 2)) || [[ -z "${2:-}" || "${2:-}" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi

            # Assign the provided values to their corresponding variables
            case "$1" in
                --sample)    SAMPLE="$2" ;;
                --bam)       BAM="$2" ;;
                --reference) REFERENCE="$2" ;;
                --image)     IMG="$2" ;;
                --outdir)    OUTDIR="$2" ;;
                --threads)   THREADS="$2" ;;
                --stranded)  STRANDED="$2" ;;
                --bind)      BIND="$2" ;;
            esac

            # Remove the last argument and its value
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
    if [[ -z "$SAMPLE" || -z "$BAM" || -z "$REFERENCE" || -z "$IMG" || -z "$OUTDIR" ]]; then
        echo "ERROR: Missing required arguments." >&2
        usage >&2
        exit 1
    fi

    # Check that the sample ID contains only expected characters
    if [[ ! "$SAMPLE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        echo "ERROR: Invalid sample ID: $SAMPLE" >&2
        exit 1
    fi

    # Make sure the number of threads is a positive integer
    if [[ ! "$THREADS" =~ ^[1-9][0-9]*$ ]]; then
        echo "ERROR: --threads must be a positive integer." >&2
        exit 1
    fi

    # Check that strandedness is set to true or false
    if [[ "$STRANDED" != "true" && "$STRANDED" != "false" ]]; then
        echo "ERROR: --stranded must be true or false." >&2
        exit 1
    fi

    # Check that Apptainer and realpath are available in the current environment
    for program in apptainer realpath; do
        if ! command -v "$program" >/dev/null 2>&1; then
            echo "ERROR: Required command not found: $program" >&2
            exit 1
        fi
    done

    # Check that the BAM, container image, RSEM reference directory, and that the BAM file is not empty
    if [[ ! -s "$BAM" || ! -f "$IMG" || ! -d "$REFERENCE" ]]; then
        echo "ERROR: BAM, container image, or RSEM reference is missing." >&2
        exit 1
    fi
    # Check that the RSEM reference contains the required reference prefix files
    if [[ ! -s "$REFERENCE/rsem_reference.grp" ]]; then
        echo "ERROR: RSEM reference prefix not found: $REFERENCE/rsem_reference" >&2
        exit 1
    fi
}

## Run RSEM quantification
run_rsem() {

    # Initialize variables for input files and output paths
    local bam_abs image_abs reference_abs sample_dir results_dir genes_results isoforms_results path

    # Convert BAM, container image, and RSEM reference paths to absolute paths
    bam_abs=$(realpath "$BAM")
    image_abs=$(realpath "$IMG")
    reference_abs=$(realpath "$REFERENCE")

    # Create the sample output directory
    sample_dir="${OUTDIR%/}/${SAMPLE}"
    mkdir -p "$sample_dir"
    sample_dir=$(cd "$sample_dir" && pwd -P)

    # Define output paths for RSEM gene and isoform quantification results
    results_dir="${sample_dir}/rsem_out"
    genes_results="${results_dir}/${SAMPLE}.rsem.genes.results"
    isoforms_results="${results_dir}/${SAMPLE}.rsem.isoforms.results"

    # Check that paths contain only characters supported by the GTEx wrapper
    for path in "$bam_abs" "$reference_abs" "$results_dir"; do
        if [[ ! "$path" =~ ^[A-Za-z0-9_./+-]+$ ]]; then
            echo "ERROR: GTEx wrapper requires shell-safe paths: $path" >&2
            exit 1
        fi
    done

    # Prevent overwriting existing RSEM gene or isoform quantification results
    if [[ -e "$genes_results" || -e "$isoforms_results" ]]; then
        echo "ERROR: RSEM results already exist for $SAMPLE" >&2
        exit 1
    fi

    # Create the RSEM results directory
    mkdir -p "$results_dir"

    # Initialize the Apptainer command
    local -a apptainer_cmd=(apptainer exec)

    # Add optional bind mounts if provided
    if [[ -n "$BIND" ]]; then
        apptainer_cmd+=(--bind "$BIND")
    fi

    # Display the start time and sample ID
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting RSEM: $SAMPLE"

    # Run RSEM using the GTEx container wrapper on the transcriptome-aligned BAM
    # Estimate fragment length distribution and read start position distribution
    # Apply library strandedness and thread parameters
    (
        cd "$sample_dir"
        "${apptainer_cmd[@]}" "$image_abs" python3 /src/run_RSEM.py \
            --max_frag_len 1000 \
            --estimate_rspd true \
            --is_stranded "$STRANDED" \
            --threads "$THREADS" \
            --output_dir rsem_out \
            "$reference_abs" \
            "$bam_abs" \
            "$SAMPLE"
    )

    # Check that the expected gene and isoform quantification files were generated
    if [[ ! -s "$genes_results" || ! -s "$isoforms_results" ]]; then
        echo "ERROR: Expected RSEM quantification files are missing or empty in $results_dir" >&2
        exit 1
    fi

    # Display the completion time and sample ID
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed RSEM: $SAMPLE"
}

## Execute RSEM pipeline
# Validate all arguments and input files before starting quantification
validate_inputs

# Run RSEM quantification after successful validation
run_rsem
