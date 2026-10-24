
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

SAMPLE=""
BAM=""
BED=""
OUTDIR=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --sample|--bam|--bed|--outdir)
            if [[ $# -lt 2 || -z "${2:-}" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi
            case "$1" in
                --sample) SAMPLE="$2" ;;
                --bam)    BAM="$2" ;;
                --bed)    BED="$2" ;;
                --outdir) OUTDIR="$2" ;;
            esac
            shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "ERROR: Unknown argument: $1" >&2; usage >&2; exit 1 ;;
    esac
done

validate_inputs() {
    if [[ -z "$SAMPLE" || -z "$BAM" || -z "$BED" || -z "$OUTDIR" ]]; then
        echo "ERROR: Missing required arguments." >&2
        usage >&2
        exit 1
    fi
    if [[ ! "$SAMPLE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        echo "ERROR: Invalid sample ID: $SAMPLE" >&2
        exit 1
    fi
    if ! command -v infer_experiment.py >/dev/null 2>&1; then
        echo "ERROR: infer_experiment.py not found in current environment." >&2
        exit 1
    fi
    for file in "$BAM" "$BED"; do
        if [[ ! -s "$file" ]]; then
            echo "ERROR: Missing or empty input file: $file" >&2
            exit 1
        fi
    done
}

run_rseqc() {
    local infer_out="${OUTDIR%/}/${SAMPLE}.infer_experiment.txt"
    mkdir -p "$OUTDIR"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting RSeQC: ${SAMPLE}"
    infer_experiment.py \
        -r "$BED" \
        -i "$BAM" \
        > "$infer_out"
        
    if [[ ! -s "$infer_out" ]]; then
        echo "ERROR: Empty RSeQC report: $infer_out" >&2
        exit 1
    fi
    
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed RSeQC: ${SAMPLE}"
}

validate_inputs
run_rseqc

