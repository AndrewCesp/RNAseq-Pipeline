#!/usr/bin/env bash
set -euo pipefail

################################################################################
# Gene-level RNA-seq quantification using featureCounts
#
# Inputs:  BAM manifest (sample_id, bam_path) and gene annotation GTF file
# Outputs: Gene count matrix, assignment summary, and featureCounts log
################################################################################

usage() {
    cat <<'USAGE'
Usage: featurecounts.sh --bam-list FILE --gtf FILE --outdir DIR [OPTIONS]

Required:
  --bam-list FILE    Tab-separated manifest with columns: sample_id, bam_path
  --gtf FILE         Gene annotation GTF file
  --outdir DIR       Output directory

Optional:
  --prefix NAME      Output filename prefix (default: featurecounts)
  --stranded VALUE   0=unstranded, 1=forward, 2=reverse (default: 0)
                     Also accepts comma-separated values, one per BAM
  --threads N        Number of featureCounts threads (default: 4)
  -h, --help         Display usage information

Manifest example (tab-separated):
  sample_id    bam_path
  Sample01     results/STAR/Sample01/star_out/Sample01.Aligned.sortedByCoord.out.bam
  Sample02     results/STAR/Sample02/star_out/Sample02.Aligned.sortedByCoord.out.bam

Relative BAM paths are resolved from the directory where the script is run.
USAGE
}

## Set up variables
BAM_LIST=""
GTF=""
OUTDIR=""
PREFIX="featurecounts"
STRANDED=0
THREADS=4

## Parse command-line arguments
# Loop through all arguments passed to the script
while (($# > 0)); do
    case "$1" in

        # Check for recognized command-line arguments
        --bam-list|--gtf|--outdir|--prefix|--stranded|--threads)

            # Make sure each argument has a value
            if (($# < 2)) || [[ -z "${2:-}" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi

            # Assign the provided values to their corresponding variables
            case "$1" in
                --bam-list) BAM_LIST="$2" ;;
                --gtf)      GTF="$2" ;;
                --outdir)   OUTDIR="$2" ;;
                --prefix)   PREFIX="$2" ;;
                --stranded) STRANDED="$2" ;;
                --threads)  THREADS="$2" ;;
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
    if [[ -z "$BAM_LIST" || -z "$GTF" || -z "$OUTDIR" ]]; then
        echo "ERROR: Missing required arguments." >&2
        usage >&2
        exit 1
    fi

    # Check that the BAM manifest and GTF annotation files exist and are not empty
    for file in "$BAM_LIST" "$GTF"; do
        if [[ ! -s "$file" ]]; then
            echo "ERROR: Missing or empty input file: $file" >&2
            exit 1
        fi
    done

    # Make sure the number of threads is a positive integer
    if [[ ! "$THREADS" =~ ^[1-9][0-9]*$ ]]; then
        echo "ERROR: --threads must be a positive integer." >&2
        exit 1
    fi

    # Check that strandedness values are 0, 1, 2, or a comma-separated combination
    if [[ ! "$STRANDED" =~ ^[012](,[012])*$ ]]; then
        echo "ERROR: --stranded must be 0, 1, 2, or a comma-separated list of these values." >&2
        exit 1
    fi

    # Check that the output prefix contains only permitted characters
    if [[ ! "$PREFIX" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        echo "ERROR: Invalid output prefix: $PREFIX" >&2
        exit 1
    fi

    # Check that featureCounts is available in the current environment
    if ! command -v featureCounts >/dev/null 2>&1; then
        echo "ERROR: featureCounts not found in the current environment." >&2
        exit 1
    fi
}

## Collect BAM files from sample manifest
# Create a function to read the BAM manifest and prepare sample-specific BAM links
collect_bams() {

    # Define the directory for BAM file links
    local bam_link_dir="${OUTDIR%/}/bam_links"

    # Initialize variables for sample information and file paths
    local line sample_id bam_path bam_abs link header

    # Create an associative array to track sample IDs and prevent duplicates
    local -A seen_samples=()

    # Initialize an array to store BAM file paths
    BAMS=()

    # Create the BAM links directory and convert it to an absolute path
    mkdir -p "$bam_link_dir"
    bam_link_dir=$(cd "$bam_link_dir" && pwd -P)

    # Read the first line of the BAM manifest as the header
    IFS= read -r header < "$BAM_LIST"

    # Remove any carriage return characters from the header
    header=${header%$'\r'}

    # Check that the manifest contains the required sample_id and bam_path columns
    if [[ "$header" != $'sample_id\tbam_path' ]]; then
        echo "ERROR: BAM manifest must begin with: sample_id<TAB>bam_path" >&2
        exit 1
    fi

    # Loop through each sample entry in the BAM manifest
    while IFS= read -r line || [[ -n "$line" ]]; do

        # Remove carriage return characters from the current line
        line=${line%$'\r'}

        # Skip empty lines in the manifest
        [[ -z "$line" ]] && continue

        # Check that sample ID and BAM path are separated by a tab
        if [[ "$line" != *$'\t'* ]]; then
            echo "ERROR: Expected sample_id and bam_path separated by a tab: $line" >&2
            exit 1
        fi

        # Extract the sample ID and BAM file path from the manifest
        sample_id=${line%%$'\t'*}
        bam_path=${line#*$'\t'}

        # Check that the sample ID and BAM path are valid
        if [[ ! "$sample_id" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ || -z "$bam_path" || "$bam_path" == *$'\t'* ]]; then
            echo "ERROR: Invalid manifest entry: $line" >&2
            exit 1
        fi

        # Check for duplicate sample IDs in the manifest
        if [[ -v 'seen_samples[$sample_id]' ]]; then
            echo "ERROR: Duplicate sample ID in manifest: $sample_id" >&2
            exit 1
        fi

        # Record the sample ID to prevent duplicate entries
        seen_samples[$sample_id]=1

        # Check that the sample BAM file exists and is not empty
        if [[ ! -s "$bam_path" ]]; then
            echo "ERROR: BAM file missing or empty for $sample_id: $bam_path" >&2
            exit 1
        fi

        # Convert the BAM file path to an absolute path
        bam_abs=$(realpath "$bam_path")

        # Define the sample-specific symbolic link path
        link="${bam_link_dir}/${sample_id}.bam"

        # Prevent replacing existing files that are not symbolic links
        if [[ -e "$link" && ! -L "$link" ]]; then
            echo "ERROR: Refusing to replace a non-symlink file: $link" >&2
            exit 1
        fi

        # Create or update the symbolic link to the original BAM file
        ln -sfn -- "$bam_abs" "$link"

        # Add the sample BAM link to the array of input files
        BAMS+=("$link")

    # Read all manifest entries after the header
    done < <(tail -n +2 "$BAM_LIST")

    # Make sure at least one BAM file was collected
    if (( ${#BAMS[@]} == 0 )); then
        echo "ERROR: No BAM files listed in manifest." >&2
        exit 1
    fi

    # Check that the number of strandedness values matches the number of BAM files
    if [[ "$STRANDED" == *,* ]]; then

        # Split the comma-separated strandedness values into an array
        local -a stranded_values
        IFS=',' read -r -a stranded_values <<< "$STRANDED"

        # Make sure each BAM file has a corresponding strandedness value
        if (( ${#stranded_values[@]} != ${#BAMS[@]} )); then
            echo "ERROR: --stranded list must have one value per BAM (${#BAMS[@]} files)." >&2
            exit 1
        fi
    fi

    # Display the total number of BAM files collected
    echo "BAMs collected: ${#BAMS[@]}"
}

## Run featureCounts gene quantification
# Create a function to quantify gene expression from aligned BAM files
run_featurecounts() {

    # Define output paths for the raw count matrix and log file
    local counts_out="${OUTDIR%/}/${PREFIX}_raw_counts.tsv"
    local counts_log="${OUTDIR%/}/${PREFIX}_raw_counts.log"

    # Prevent overwriting existing featureCounts output files
    if [[ -e "$counts_out" || -e "${counts_out}.summary" ]]; then
        echo "ERROR: featureCounts outputs already exist: $counts_out" >&2
        exit 1
    fi

    # Display the start time and number of samples being processed
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting featureCounts (${#BAMS[@]} samples)"

    # Run featureCounts to quantify exon-overlapping paired-end reads by gene
    # Apply strandedness, multimapping, overlap, and fragment length parameters
    if ! featureCounts \
        -T "$THREADS" \
        -p \
        --countReadPairs \
        -B \
        -C \
        -s "$STRANDED" \
        -t exon \
        -g gene_id \
        --extraAttributes gene_name,gene_type \
        --primary \
        -O \
        -M \
        --largestOverlap \
        --minOverlap 10 \
        -P \
        -d 10 \
        -D 10000 \
        -a "$GTF" \
        -o "$counts_out" \
        "${BAMS[@]}" \
        > "$counts_log" 2>&1; then

        # Exit if featureCounts fails and display the log file location
        echo "ERROR: featureCounts failed. See log: $counts_log" >&2
        exit 1
    fi

    # Check that the count matrix and assignment summary were generated
    if [[ ! -s "$counts_out" || ! -s "${counts_out}.summary" ]]; then
        echo "ERROR: Missing or empty featureCounts outputs in $OUTDIR" >&2
        exit 1
    fi

    # Display the completion time
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed featureCounts"

    # Display output paths for the count matrix, assignment summary, and log
    echo "Count matrix: $counts_out"
    echo "Assignment summary: ${counts_out}.summary"
    echo "Log: $counts_log"
}

## Execute featureCounts pipeline
# Validate all arguments and input files before starting analysis
validate_inputs

# Collect BAM files and create sample-specific symbolic links
collect_bams

# Run featureCounts on all collected BAM files
run_featurecounts
