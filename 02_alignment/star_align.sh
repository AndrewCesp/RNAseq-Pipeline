
#!/usr/bin/env bash
set -euo pipefail

################################################################################
# Paired-end RNA-seq alignment using STAR (GTEx Consortium V11)
#
# Inputs:  Preprocessed paired-end FASTQ files (R1 and R2), STAR genome index,
#          and GTEx V11 Apptainer container image
# Outputs: Genome- and transcriptome-aligned BAM files, alignment statistics,
#          and splice junction reports
################################################################################

usage() {
    cat <<'USAGE'
Usage: star_align.sh --sample ID --read1 FILE --read2 FILE --index DIR --image FILE --outdir DIR [OPTIONS]

Required:
  --sample ID       Sample identifier
  --read1 FILE      Paired-end R1 FASTQ.gz
  --read2 FILE      Paired-end R2 FASTQ.gz
  --index DIR       Prebuilt STAR genome index
  --image FILE      GTEx V11 Apptainer .sif image
  --outdir DIR      Parent alignment output directory

Optional:
  --threads N       Number of threads (default: 4)
  --bind PATH       Additional Apptainer bind mount
  -h, --help        Display usage information
USAGE
}

## Set up variables
SAMPLE=""
READ1=""
READ2=""
STAR_INDEX=""
IMG=""
OUTDIR=""
THREADS=4
BIND=""

## Parse command-line arguments
# Loop through all arguments passed to the script
while [[ $# -gt 0 ]]; do
    case "$1" in

        # Check for recognized command-line arguments
        --sample|--read1|--read2|--index|--image|--outdir|--threads|--bind)

            # Make sure each argument has a value
            if [[ $# -lt 2 || -z "${2:-}" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi

            # Assign the provided values to their corresponding variables
            case "$1" in
                --sample)  SAMPLE="$2" ;;
                --read1)   READ1="$2" ;;
                --read2)   READ2="$2" ;;
                --index)   STAR_INDEX="$2" ;;
                --image)   IMG="$2" ;;
                --outdir)  OUTDIR="$2" ;;
                --threads) THREADS="$2" ;;
                --bind)    BIND="$2" ;;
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
    if [[ -z "$SAMPLE" || -z "$READ1" || -z "$READ2" || -z "$STAR_INDEX" || -z "$IMG" || -z "$OUTDIR" ]]; then
        echo "ERROR: Missing required arguments." >&2
        usage >&2
        exit 1
    fi

    # Check that the sample ID contains only permitted characters
    if [[ ! "$SAMPLE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        echo "ERROR: Invalid sample ID: $SAMPLE" >&2
        exit 1
    fi

    # Make sure the number of threads is a positive integer
    if [[ ! "$THREADS" =~ ^[1-9][0-9]*$ ]]; then
        echo "ERROR: --threads must be a positive integer." >&2
        exit 1
    fi

    # Check that Apptainer is available in the current environment
    if ! command -v apptainer >/dev/null 2>&1; then
        echo "ERROR: Apptainer not found in PATH." >&2
        exit 1
    fi

    # Check that both paired-end FASTQ files exist and are not empty
    for fastq in "$READ1" "$READ2"; do
        if [[ ! -s "$fastq" ]]; then
            echo "ERROR: Missing or empty FASTQ: $fastq" >&2
            exit 1
        fi
    done

    # Make sure R1 and R2 do not reference the same file
    if [[ "$READ1" -ef "$READ2" ]]; then
        echo "ERROR: R1 and R2 cannot refer to the same file." >&2
        exit 1
    fi

    # Check that the STAR genome index directory contains genomeParameters.txt
    if [[ ! -f "${STAR_INDEX%/}/genomeParameters.txt" ]]; then
        echo "ERROR: Invalid STAR index directory: $STAR_INDEX" >&2
        exit 1
    fi

    # Check that the Apptainer container image exists and is not empty
    if [[ ! -s "$IMG" ]]; then
        echo "ERROR: Container image not found or empty: $IMG" >&2
        exit 1
    fi

    # Verify that input and output paths contain only supported characters
    for path in "$READ1" "$READ2" "$STAR_INDEX" "$OUTDIR"; do
        if [[ ! "$path" =~ ^[A-Za-z0-9_./+-]+$ ]]; then
            echo "ERROR: Unsupported path characters: $path" >&2
            exit 1
        fi
    done
}

## Run STAR alignment
# Create a function to align paired-end FASTQ reads using the GTEx STAR wrapper
run_star() {

    # Set sample output directories
    local sample_dir="${OUTDIR%/}/${SAMPLE}"
    local star_out="${sample_dir}/star_out"

    # Check that the sample output path is not an existing file
    if [[ -e "$sample_dir" && ! -d "$sample_dir" ]]; then
        echo "ERROR: Output path is not a directory: $sample_dir" >&2
        exit 1
    fi

    # Prevent overwriting results in an existing sample directory
    if [[ -d "$sample_dir" && -n "$(ls -A "$sample_dir")" ]]; then
        echo "ERROR: Output directory is not empty: $sample_dir" >&2
        exit 1
    fi

    # Create the STAR output directory
    mkdir -p "$star_out"

    # Initialize the Apptainer command
    local -a apptainer_cmd=(apptainer exec)

    # Add optional bind mounts if provided
    if [[ -n "$BIND" ]]; then
        apptainer_cmd+=(--bind "$BIND")
    fi

    # Display the alignment start time and sample ID
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting STAR: ${SAMPLE}"

    # Run STAR using the GTEx container wrapper with alignment and quantification parameters
    "${apptainer_cmd[@]}" "$IMG" /src/run_STAR.py \
        "$STAR_INDEX" "$READ1" "$READ2" "$SAMPLE" \
        --output_dir "$star_out" \
        --outFilterMultimapNmax 20 \
        --alignSJoverhangMin 8 \
        --alignSJDBoverhangMin 1 \
        --outFilterMismatchNmax 999 \
        --outFilterMismatchNoverLmax 0.1 \
        --alignIntronMin 20 \
        --alignIntronMax 1000000 \
        --alignMatesGapMax 1000000 \
        --outFilterType BySJout \
        --outFilterScoreMinOverLread 0.33 \
        --outFilterMatchNminOverLread 0.33 \
        --limitSjdbInsertNsj 1200000 \
        --outSAMstrandField intronMotif \
        --outFilterIntronMotifs None \
        --alignSoftClipAtReferenceEnds Yes \
        --quantMode TranscriptomeSAM GeneCounts \
        --outSAMattrRGline "ID:${SAMPLE}" "SM:${SAMPLE}" \
        --outSAMattributes NH HI AS nM NM ch \
        --chimSegmentMin 15 \
        --chimJunctionOverhangMin 15 \
        --chimOutType Junctions WithinBAM SoftClip \
        --chimMainSegmentMultNmax 1 \
        --threads "$THREADS"

    # Check that the expected STAR alignment and log files were generated
    for result in \
        "${star_out}/${SAMPLE}.Aligned.sortedByCoord.out.bam" \
        "${star_out}/${SAMPLE}.Aligned.sortedByCoord.out.bam.bai" \
        "${star_out}/${SAMPLE}.Aligned.toTranscriptome.out.bam" \
        "${star_out}/${SAMPLE}.Log.final.out"; do

        # Exit if any required output file is missing or empty
        if [[ ! -s "$result" ]]; then
            echo "ERROR: Missing or empty STAR output: $result" >&2
            exit 1
        fi
    done

    # Display the alignment completion time and sample ID
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Completed STAR: ${SAMPLE}"
}

## Execute STAR pipeline
# Validate all arguments and input files before starting alignment
validate_inputs

# Run STAR alignment after successful validation
run_star
