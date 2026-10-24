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

SAMPLE=""
BAM=""
IMG=""
OUTDIR=""
MEMORY=3
BIND=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --sample|--bam|--image|--outdir|--memory|--bind)
            if [[ $# -lt 2 || -z "${2:-}" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi
            case "$1" in
                --sample) SAMPLE="$2" ;;
                --bam)    BAM="$2" ;;
                --image)  IMG="$2" ;;
                --outdir) OUTDIR="$2" ;;
                --memory) MEMORY="$2" ;;
                --bind)   BIND="$2" ;;
            esac
            shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "ERROR: Unknown argument: $1" >&2; usage >&2; exit 1 ;;
    esac
done

validate_inputs() {
    if [[ -z "$SAMPLE" || -z "$BAM" || -z "$IMG" || -z "$OUTDIR" ]]; then
        echo "ERROR: Missing required arguments." >&2
        usage >&2
        exit 1
    fi
    if [[ ! "$SAMPLE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        echo "ERROR: Invalid sample ID: $SAMPLE" >&2
        exit 1
    fi
    if [[ ! "$MEMORY" =~ ^[1-9][0-9]*$ ]]; then
        echo "ERROR: --memory must be a positive integer (GB)." >&2
        exit 1
    fi
    if [[ ! -s "$BAM" || "$BAM" != *.bam ]]; then
        echo "ERROR: Missing, empty, or invalid BAM file: $BAM" >&2
        exit 1
    fi
    if [[ ! -f "$IMG" ]]; then
        echo "ERROR: Singularity image not found: $IMG" >&2
        exit 1
    fi
    for program in apptainer realpath; do
        if ! command -v "$program" >/dev/null 2>&1; then
            echo "ERROR: Required command not found: $program" >&2
            exit 1
        fi
    done
}

run_picard() {
    local bam_abs image_abs sample_dir bam_name md_bam md_bai md_metrics path
    bam_abs=$(realpath "$BAM")
    image_abs=$(realpath "$IMG")
    sample_dir="${OUTDIR%/}/${SAMPLE}/picard_out"
    mkdir -p "$sample_dir"
    sample_dir=$(cd "$sample_dir" && pwd -P)

    # The GTEx wrapper requires shell-safe paths.
    for path in "$bam_abs" "$sample_dir"; do
        if [[ ! "$path" =~ ^[A-Za-z0-9_./+-]+$ ]]; then
            echo "ERROR: GTEx wrapper requires paths without spaces or shell metacharacters: $path" >&2
            exit 1
        fi
    done

    bam_name=$(basename "$bam_abs")
    md_bam="${sample_dir}/${bam_name%.bam}.md.bam"
    md_bai="${md_bam}.bai"
    md_metrics="${sample_dir}/${SAMPLE}.marked_dup_metrics.txt"

    if [[ -e "$md_bam" || -e "$md_metrics" ]]; then
        echo "ERROR: Picard outputs already exist for $SAMPLE" >&2
        exit 1
    fi

    local -a apptainer_cmd=(apptainer exec)
    if [[ -n "$BIND" ]]; then
        apptainer_cmd+=(--bind "$BIND")
    fi

    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting Picard MarkDuplicates: $SAMPLE"

    "${apptainer_cmd[@]}" "$image_abs" python3 -u /src/run_MarkDuplicates.py \
        "$bam_abs" \
        "$SAMPLE" \
        --output_dir "$sample_dir" \
        --memory "$MEMORY"

    if [[ ! -s "$md_bam" || ! -s "$md_metrics" ]]; then
        echo "ERROR: Expected Picard outputs are missing or empty in $sample_dir" >&2
        exit 1
    fi

    "${apptainer_cmd[@]}" "$image_abs" samtools index "$md_bam"

    if [[ ! -s "$md_bai" ]]; then
        echo "ERROR: BAM index missing or empty: $md_bai" >&2
        exit 1
    fi

    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed Picard MarkDuplicates: $SAMPLE"
    echo "Duplicate-marked BAM: $md_bam"
    echo "Duplication metrics: $md_metrics"
}

validate_inputs
run_picard

