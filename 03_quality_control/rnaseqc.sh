#!/usr/bin/env bash
set -euo pipefail

################################################################################
# RNA-seq quality control and gene quantification using RNA-SeQC 2 (GTEx V11)
#
# Inputs:  Duplicate-marked BAM, collapsed gene GTF, and GTEx V11 image
# Outputs: Per-sample RNA-SeQC metrics (.metrics.tsv) and gene/exon count and
#          TPM reports (.gct.gz)
################################################################################

usage() {
    cat <<'USAGE'
Usage: rnaseqc.sh --sample ID --bam FILE --gtf FILE --image FILE --outdir DIR --stranded TYPE [OPTIONS]

Required:
  --sample ID       Sample identifier
  --bam FILE        Duplicate-marked coordinate-sorted BAM from Picard
  --gtf FILE        Collapsed gene annotation GTF (GTEx collapse_annotation.py;
                    use the --stranded collapse for first/second libraries)
  --image FILE      GTEx V11 Apptainer image (.sif)
  --outdir DIR      Base output directory
  --stranded TYPE   Library type: first, second, or non_stranded

Optional:
  --bind PATH       Optional Apptainer bind specification
  -h, --help        Display usage information
USAGE
}

## Set up variables
SAMPLE=""
BAM=""
GTF=""
IMG=""
OUTDIR=""
STRANDED=""
BIND=""

## Parse command-line arguments
# Loop through all arguments passed to the script
while (($# > 0)); do
    case "$1" in

        # Check for recognized command-line arguments
        --sample|--bam|--gtf|--image|--outdir|--stranded|--bind)

            # Make sure each argument has a value
            if (($# < 2)) || [[ -z "${2:-}" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi

            # Assign the provided values to their corresponding variables
            case "$1" in
                --sample)   SAMPLE="$2" ;;
                --bam)      BAM="$2" ;;
                --gtf)      GTF="$2" ;;
                --image)    IMG="$2" ;;
                --outdir)   OUTDIR="$2" ;;
                --stranded) STRANDED="$2" ;;
                --bind)     BIND="$2" ;;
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
    if [[ -z "$SAMPLE" || -z "$BAM" || -z "$GTF" || -z "$IMG" || -z "$OUTDIR" || -z "$STRANDED" ]]; then
        echo "ERROR: Missing required arguments." >&2
        usage >&2
        exit 1
    fi

    # Check that the sample ID contains only permitted characters
    if [[ ! "$SAMPLE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        echo "ERROR: Invalid sample ID: $SAMPLE" >&2
        exit 1
    fi

    # Check that the library strandedness is first, second, or non_stranded
    case "$STRANDED" in
        first|second|non_stranded) ;;
        *) echo "ERROR: --stranded must be first, second, or non_stranded." >&2; exit 1 ;;
    esac

    # Check that the BAM and GTF files exist and are not empty
    for file in "$BAM" "$GTF"; do
        if [[ ! -s "$file" ]]; then
            echo "ERROR: Missing or empty input file: $file" >&2
            exit 1
        fi
    done

    # Check that the Apptainer container image exists
    if [[ ! -f "$IMG" ]]; then
        echo "ERROR: Apptainer image not found: $IMG" >&2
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

## Run RNA-SeQC analysis
# Create a function to calculate RNA-seq quality metrics and gene expression counts
run_rnaseqc() {

    # Initialize variables for input files and output paths
    local bam_abs gtf_abs image_abs sample_dir path

    # Convert BAM, GTF, and container image paths to absolute paths
    bam_abs=$(realpath "$BAM")
    gtf_abs=$(realpath "$GTF")
    image_abs=$(realpath "$IMG")

    # Set and create the sample-specific RNA-SeQC output directory
    sample_dir="${OUTDIR%/}/${SAMPLE}/rnaseqc_out"

    mkdir -p "$sample_dir"
    sample_dir=$(cd "$sample_dir" && pwd -P)

    # Check that paths contain only characters supported by the GTEx wrapper
    for path in "$bam_abs" "$gtf_abs" "$sample_dir"; do
        if [[ ! "$path" =~ ^[A-Za-z0-9_./+-]+$ ]]; then
            echo "ERROR: GTEx wrapper requires paths without spaces or shell metacharacters: $path" >&2
            exit 1
        fi
    done

    # Build the RNA-SeQC wrapper arguments (GTF, BAM, sample prefix, output directory)
    local -a rnaseqc_args=("$gtf_abs" "$bam_abs" "$SAMPLE" --output_dir "$sample_dir")

    # Add the strandedness parameter based on the library preparation (none for non_stranded)
    case "$STRANDED" in
        first)  rnaseqc_args+=(--stranded rf) ;;
        second) rnaseqc_args+=(--stranded fr) ;;
    esac

    # Prevent overwriting existing RNA-SeQC gene TPM results
    if [[ -e "${sample_dir}/${SAMPLE}.gene_tpm.gct.gz" ]]; then
        echo "ERROR: RNA-SeQC results already exist for $SAMPLE." >&2
        exit 1
    fi

    # Initialize the Apptainer command
    local -a apptainer_cmd=(apptainer exec)

    # Add optional bind mounts if provided
    if [[ -n "$BIND" ]]; then
        apptainer_cmd+=(--bind "$BIND")
    fi

    # Display the start time, sample ID, and library strandedness
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting RNA-SeQC: $SAMPLE ($STRANDED)"

    # Run RNA-SeQC using the GTEx container wrapper from the output directory
    (
        cd "$sample_dir"
        "${apptainer_cmd[@]}" "$image_abs" python3 /src/run_rnaseqc.py "${rnaseqc_args[@]}"
    )

    # Check that the QC metrics (read by MultiQC) and the gene TPM, gene read,
    # and exon read files were generated
    for path in \
        "${sample_dir}/${SAMPLE}.metrics.tsv" \
        "${sample_dir}/${SAMPLE}.gene_tpm.gct.gz" \
        "${sample_dir}/${SAMPLE}.gene_reads.gct.gz" \
        "${sample_dir}/${SAMPLE}.exon_reads.gct.gz"; do

        # Exit if any required output file is missing or empty
        if [[ ! -s "$path" ]]; then
            echo "ERROR: RNA-SeQC output missing or empty: $path" >&2
            exit 1
        fi
    done

    # Display the completion time and sample ID
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed RNA-SeQC: $SAMPLE"

    # Display the RNA-SeQC output directory
    echo "RNA-SeQC output directory: $sample_dir"
}

## Execute RNA-SeQC pipeline
# Validate all arguments and input files before starting analysis
validate_inputs

# Run RNA-SeQC after successful validation
run_rnaseqc
