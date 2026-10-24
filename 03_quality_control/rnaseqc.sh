#!/usr/bin/env bash
set -euo pipefail

################################################################################
# RNA-seq quality control and gene quantification using RNA-SeQC 2 (GTEx V11)
#
# Inputs:  Duplicate-marked BAM, collapsed gene GTF, and GTEx V11 image
# Outputs: Per-sample RNA-SeQC metrics and gene/exon count and TPM reports
################################################################################

usage() {
    cat <<'USAGE'
Usage: rnaseqc.sh --sample ID --bam FILE --gtf FILE --image FILE --outdir DIR --stranded TYPE [OPTIONS]

Required:
  --sample ID       Sample identifier
  --bam FILE        Duplicate-marked coordinate-sorted BAM from Picard
  --gtf FILE        Collapsed gene annotation GTF
  --image FILE      GTEx V11 Apptainer image (.sif)
  --outdir DIR      Base output directory
  --stranded TYPE   Library type: first, second, or non_stranded

Optional:
  --bind PATH       Optional Apptainer bind specification
  -h, --help        Display usage information
USAGE
}

SAMPLE=""
BAM=""
GTF=""
IMG=""
OUTDIR=""
STRANDED=""
BIND=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --sample|--bam|--gtf|--image|--outdir|--stranded|--bind)
            if [[ $# -lt 2 || -z "${2:-}" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi
            case "$1" in
                --sample)   SAMPLE="$2" ;;
                --bam)      BAM="$2" ;;
                --gtf)      GTF="$2" ;;
                --image)    IMG="$2" ;;
                --outdir)   OUTDIR="$2" ;;
                --stranded) STRANDED="$2" ;;
                --bind)     BIND="$2" ;;
            esac
            shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "ERROR: Unknown argument: $1" >&2; usage >&2; exit 1 ;;
    esac
done

validate_inputs() {
    if [[ -z "$SAMPLE" || -z "$BAM" || -z "$GTF" || -z "$IMG" || -z "$OUTDIR" || -z "$STRANDED" ]]; then
        echo "ERROR: Missing required arguments." >&2
        usage >&2
        exit 1
    fi
    if [[ ! "$SAMPLE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        echo "ERROR: Invalid sample ID: $SAMPLE" >&2
        exit 1
    fi
    case "$STRANDED" in
        first|second|non_stranded) ;;
        *) echo "ERROR: --stranded must be first, second, or non_stranded." >&2; exit 1 ;;
    esac
    for file in "$BAM" "$GTF"; do
        if [[ ! -s "$file" ]]; then
            echo "ERROR: Missing or empty input file: $file" >&2
            exit 1
        fi
    done
    if [[ ! -f "$IMG" ]]; then
        echo "ERROR: Apptainer image not found: $IMG" >&2
        exit 1
    fi
    for program in apptainer realpath; do
        if ! command -v "$program" >/dev/null 2>&1; then
            echo "ERROR: Required command not found: $program" >&2
            exit 1
        fi
    done
}

run_rnaseqc() {
    local bam_abs gtf_abs image_abs sample_dir path
    bam_abs=$(realpath "$BAM")
    gtf_abs=$(realpath "$GTF")
    image_abs=$(realpath "$IMG")
    sample_dir="${OUTDIR%/}/${SAMPLE}/rnaseqc_out"
    
    mkdir -p "$sample_dir"
    sample_dir=$(cd "$sample_dir" && pwd -P)

    # The GTEx wrapper requires shell-safe paths.
    for path in "$bam_abs" "$gtf_abs" "$sample_dir"; do
        if [[ ! "$path" =~ ^[A-Za-z0-9_./+-]+$ ]]; then
            echo "ERROR: GTEx wrapper requires paths without spaces or shell metacharacters: $path" >&2
            exit 1
        fi
    done

    local -a stranded_args=()
    case "$STRANDED" in
        first)       stranded_args=(--stranded rf) ;;
        second)      stranded_args=(--stranded fr) ;;
        non_stranded) stranded_args=() ;;
    esac

    if [[ -e "${sample_dir}/${SAMPLE}.gene_tpm.gct.gz" ]]; then
        echo "ERROR: RNA-SeQC results already exist for $SAMPLE." >&2
        exit 1
    fi

    local -a apptainer_cmd=(apptainer exec)
    if [[ -n "$BIND" ]]; then
        apptainer_cmd+=(--bind "$BIND")
    fi

    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting RNA-SeQC: $SAMPLE ($STRANDED)"

    # The GTEx wrapper gzips result files to its working directory.
    (
        cd "$sample_dir"
        "${apptainer_cmd[@]}" "$image_abs" python3 /src/run_rnaseqc.py \
            "$gtf_abs" \
            "$bam_abs" \
            "$SAMPLE" \
            --output_dir "$sample_dir" \
            "${stranded_args[@]}"
    )

    for path in \
        "${sample_dir}/${SAMPLE}.gene_tpm.gct.gz" \
        "${sample_dir}/${SAMPLE}.gene_reads.gct.gz" \
        "${sample_dir}/${SAMPLE}.exon_reads.gct.gz"; do
        if [[ ! -s "$path" ]]; then
            echo "ERROR: RNA-SeQC output missing or empty: $path" >&2
            exit 1
        fi
    done

    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed RNA-SeQC: $SAMPLE"
    echo "RNA-SeQC output directory: $sample_dir"
}

validate_inputs
run_rnaseqc
