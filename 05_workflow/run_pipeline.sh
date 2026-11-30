#!/usr/bin/env bash
set -euo pipefail

################################################################################
# RNA-seq pipeline workflow runner
#
# Inputs:  Pipeline configuration file, sample metadata table, and a
#          comma-separated list of pipeline steps to run
# Outputs: Results from each requested step, written to the output
#          directories defined in the pipeline configuration file
################################################################################

usage() {
    cat <<'USAGE'
Usage: run_pipeline.sh --config FILE --steps LIST [OPTIONS]

Required:
  --config FILE          Pipeline configuration file (config/pipeline.conf)
  --steps LIST           Comma-separated list of steps to run

Per-sample steps (submit as a Slurm array; one array task = one metadata row):
  fastp, fastqc, star, rseqc, picard, rnaseqc, rsem

Cohort steps (submit as a single job; NOT an array):
  featurecounts, merge_rsem, multiqc

Steps always run in the order listed above, regardless of the order given
in --steps. Per-sample and cohort steps cannot be mixed in one submission.

Inputs (default to the values in the configuration file):
  --metadata FILE        Sample metadata table (default: METADATA). TSV with
                         sample_id, strandedness, read1, and read2 columns

Step-specific options:
  --fastqc-mode MODE     fastqc: before, after, or both (relative to fastp)
  --fc-stranded VALUE    featurecounts: 0=unstranded, 1=forward, 2=reverse, or a
                         comma-separated list with one value per sample
                         (default: translated from the metadata strandedness)
  --multiqc-input DIR    multiqc: directory to search for QC reports
                         (default: RESULTS_DIR)
  --multiqc-outdir DIR   multiqc: directory for the MultiQC report
                         (default: MULTIQC_DIR)

merge_rsem always merges RSEM_DIR into RSEM_MERGED_DIR (set in the
configuration file) using 04_quantification/merge_rsem.R.

Optional:
  --task-id N            Metadata row to run (1 = first sample); overrides
                         SLURM_ARRAY_TASK_ID for testing outside of Slurm
  -h, --help             Display usage information

Examples:
  # Per-sample steps for a 10-sample cohort (array index 1 = first sample)
  sbatch --array=1-10 05_workflow/run_pipeline.sh \
      --config config/pipeline.conf \
      --steps fastp,fastqc,star,rseqc,picard,rnaseqc,rsem \
      --fastqc-mode both

  # Cohort-level featureCounts and RSEM matrices
  sbatch 05_workflow/run_pipeline.sh \
      --config config/pipeline.conf \
      --steps featurecounts,merge_rsem

  # MultiQC report across all results (run last)
  sbatch 05_workflow/run_pipeline.sh \
      --config config/pipeline.conf \
      --steps multiqc
USAGE
}

## Define pipeline steps
# Per-sample steps in the order they are run within each array task
SAMPLE_STEPS=(fastp fastqc star rseqc picard rnaseqc rsem)

# Cohort steps in the order they are run (MultiQC last so it can collect everything)
COHORT_STEPS=(featurecounts merge_rsem multiqc)

## Set up variables
CONFIG_FILE=""
METADATA_FILE=""
STEPS_ARG=""
FASTQC_MODE=""
FC_STRANDED=""
MULTIQC_INPUT=""
MULTIQC_OUTDIR=""
TASK_ID=""

## Parse command-line arguments
# Loop through all arguments passed to the script
while (($# > 0)); do
    case "$1" in

        # Check for recognized command-line arguments
        --config|--metadata|--steps|--fastqc-mode|--fc-stranded|--multiqc-input|--multiqc-outdir|--task-id)

            # Make sure each argument has a value
            if (($# < 2)) || [[ -z "${2:-}" || "$2" == --* ]]; then
                echo "ERROR: $1 requires a value." >&2
                exit 1
            fi

            # Assign the provided values to their corresponding variables
            case "$1" in
                --config)         CONFIG_FILE="$2" ;;
                --metadata)       METADATA_FILE="$2" ;;
                --steps)          STEPS_ARG="$2" ;;
                --fastqc-mode)    FASTQC_MODE="$2" ;;
                --fc-stranded)    FC_STRANDED="$2" ;;
                --multiqc-input)  MULTIQC_INPUT="$2" ;;
                --multiqc-outdir) MULTIQC_OUTDIR="$2" ;;
                --task-id)        TASK_ID="$2" ;;
            esac

            # Remove the processed argument and its value
            shift 2 ;;

        # Display help instructions if requested
        -h|--help) usage; exit 0 ;;

        # Exit if an unknown argument is provided
        *) echo "ERROR: Unknown argument: $1" >&2; usage >&2; exit 1 ;;
    esac
done

## Helper functions
# Print a timestamped message in the same format as the step scripts
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

# Print an error message and stop the workflow
die() {
    echo "ERROR: $*" >&2
    exit 1
}

# Check whether a step was requested in --steps
step_requested() {
    [[ -v "REQUESTED[$1]" ]]
}

# Check whether a value is one of the remaining arguments
in_list() {
    local value="$1" item
    shift
    for item in "$@"; do
        [[ "$item" == "$value" ]] && return 0
    done
    return 1
}

# Make sure configuration variables are set and no longer hold placeholder paths
require_config() {
    local var
    for var in "$@"; do
        if [[ -z "${!var:-}" ]]; then
            die "$var is not set in the configuration file: $CONFIG_FILE"
        fi
        if [[ "${!var}" == /path/to/* ]]; then
            die "$var still holds the placeholder path '${!var}' in: $CONFIG_FILE"
        fi
    done
}

# Make sure an input exists when the step that creates it is not part of this run
require_upstream() {
    local file="$1" producer="$2" consumer="$3"
    if ! step_requested "$producer" && [[ ! -s "$file" ]]; then
        die "$consumer needs $file, which does not exist and $producer is not in --steps."
    fi
}

# Translate metadata strandedness into first, second, or non_stranded
normalize_strandedness() {
    case "${1,,}" in
        first|reverse|rf|fr-firststrand)   echo "first" ;;
        second|forward|fr|fr-secondstrand) echo "second" ;;
        non_stranded|unstranded|none|no)   echo "non_stranded" ;;
        *) return 1 ;;
    esac
}

# Translate normalized strandedness into the featureCounts -s value
featurecounts_strand() {
    case "$1" in
        first)        echo 2 ;;
        second)       echo 1 ;;
        non_stranded) echo 0 ;;
    esac
}

# Convert a metadata path to an absolute path (relative paths start at PROJECT_DIR)
resolve_path() {
    local path="$1"
    if [[ "$path" == /* ]]; then
        echo "$path"
    else
        echo "${PROJECT_DIR%/}/${path}"
    fi
}

## Validate command-line arguments
validate_arguments() {

    # Make sure the required arguments are provided
    if [[ -z "$CONFIG_FILE" || -z "$STEPS_ARG" ]]; then
        echo "ERROR: --config and --steps are required." >&2
        usage >&2
        exit 1
    fi

    # Check that the configuration file exists and is not empty
    [[ -s "$CONFIG_FILE" ]] || die "Configuration file missing or empty: $CONFIG_FILE"

    # Make sure the task ID override is a positive integer
    if [[ -n "$TASK_ID" && ! "$TASK_ID" =~ ^[1-9][0-9]*$ ]]; then
        die "--task-id must be a positive integer."
    fi
}

## Load the pipeline configuration
load_config() {

    # Windows line endings would add hidden characters to every path in the config
    if grep -qU $'\r' "$CONFIG_FILE"; then
        die "Configuration file has Windows (CRLF) line endings. Run: dos2unix $CONFIG_FILE"
    fi

    # Load the configuration variables into the current shell
    # shellcheck source=/dev/null
    source "$CONFIG_FILE"
}

## Locate the pipeline step scripts
# Slurm runs a copy of this script from its spool directory, so the repository
# is located through REPO_DIR, which the config sets from its own location
resolve_pipeline_dir() {
    PIPELINE_DIR="${REPO_DIR:-}"

    # Make sure the step scripts are present in the repository
    if [[ ! -f "${PIPELINE_DIR}/01_preprocessing/fastp.sh" ]]; then
        die "Pipeline scripts not found in REPO_DIR='${PIPELINE_DIR}'. Keep the config in the repository's config/ directory."
    fi
}

## Parse and validate the requested steps
parse_steps() {
    local -a raw_steps
    local step

    # Track requested steps in an associative array
    declare -gA REQUESTED=()

    # Split the comma-separated step list
    IFS=',' read -r -a raw_steps <<< "$STEPS_ARG"

    # Check each step name and record it
    for step in "${raw_steps[@]}"; do

        # Remove surrounding spaces and use lowercase step names
        step="${step//[[:space:]]/}"
        step="${step,,}"
        [[ -z "$step" ]] && continue

        # Exit if the step is not part of the pipeline
        if ! in_list "$step" "${SAMPLE_STEPS[@]}" "${COHORT_STEPS[@]}"; then
            die "Unknown step '$step'. Valid steps: ${SAMPLE_STEPS[*]} ${COHORT_STEPS[*]}"
        fi

        # Exit if the step was listed more than once
        if step_requested "$step"; then
            die "Step '$step' is listed more than once in --steps."
        fi

        REQUESTED[$step]=1
    done

    # Make sure at least one step was provided
    ((${#REQUESTED[@]} > 0)) || die "--steps does not contain any steps."

    # Determine whether this is a per-sample (array) run or a cohort run
    local has_sample=false has_cohort=false
    for step in "${SAMPLE_STEPS[@]}"; do step_requested "$step" && has_sample=true; done
    for step in "${COHORT_STEPS[@]}"; do step_requested "$step" && has_cohort=true; done

    # Per-sample and cohort steps need different job types, so they cannot be mixed
    if [[ "$has_sample" == true && "$has_cohort" == true ]]; then
        die "Per-sample steps (${SAMPLE_STEPS[*]}) and cohort steps (${COHORT_STEPS[*]}) must be submitted separately."
    fi

    if [[ "$has_sample" == true ]]; then
        RUN_MODE="sample"
    else
        RUN_MODE="cohort"
    fi
}

## Validate step-specific options
validate_step_options() {

    # FastQC needs to know which reads to check relative to fastp
    if step_requested fastqc; then
        case "$FASTQC_MODE" in
            before|after|both) ;;
            "") die "fastqc requires --fastqc-mode (before, after, or both)." ;;
            *)  die "--fastqc-mode must be before, after, or both." ;;
        esac
    fi

    # featureCounts strandedness defaults to the metadata (translated later);
    # an explicit --fc-stranded must be 0, 1, 2, or one value per sample
    if step_requested featurecounts && [[ -n "$FC_STRANDED" ]]; then
        if [[ ! "$FC_STRANDED" =~ ^[012](,[012])*$ ]]; then
            die "--fc-stranded must be 0, 1, 2, or a comma-separated list with one value per sample."
        fi
    fi

    # MultiQC searches RESULTS_DIR and writes to MULTIQC_DIR unless overridden
    if step_requested multiqc; then
        MULTIQC_INPUT="${MULTIQC_INPUT:-${RESULTS_DIR:-}}"
        MULTIQC_OUTDIR="${MULTIQC_OUTDIR:-${MULTIQC_DIR:-}}"
        [[ -n "$MULTIQC_INPUT" && -n "$MULTIQC_OUTDIR" ]] || die "multiqc needs --multiqc-input and --multiqc-outdir, or RESULTS_DIR and MULTIQC_DIR in: $CONFIG_FILE"
        [[ -d "$MULTIQC_INPUT" ]] || die "MultiQC input directory not found: $MULTIQC_INPUT"
    fi

    # Warn about step options that will not be used in this run
    [[ -n "$FASTQC_MODE" ]] && ! step_requested fastqc && echo "WARNING: --fastqc-mode ignored (fastqc not in --steps)." >&2
    [[ -n "$FC_STRANDED" ]] && ! step_requested featurecounts && echo "WARNING: --fc-stranded ignored (featurecounts not in --steps)." >&2
    [[ -n "$MULTIQC_INPUT$MULTIQC_OUTDIR" ]] && ! step_requested multiqc && echo "WARNING: MultiQC options ignored (multiqc not in --steps)." >&2

    return 0
}

## Load the sample metadata table
load_metadata() {
    local header line i
    local -a columns fields
    local id_col=-1 strand_col=-1 r1_col=-1 r2_col=-1
    local -A seen_samples=()

    # Use the metadata table from the configuration file unless --metadata was given
    METADATA_FILE="${METADATA_FILE:-${METADATA:-}}"
    [[ -n "$METADATA_FILE" ]] || die "No metadata table: pass --metadata or set METADATA in: $CONFIG_FILE"
    if [[ "$METADATA_FILE" == /path/to/* ]]; then
        die "METADATA still holds the placeholder path '$METADATA_FILE'. Set PROJECT_DIR/METADATA in $CONFIG_FILE or pass --metadata."
    fi
    [[ -s "$METADATA_FILE" ]] || die "Metadata file missing or empty: $METADATA_FILE"

    # Arrays holding one entry per sample, in metadata order
    SAMPLE_IDS=()
    SAMPLE_STRANDS=()
    SAMPLE_R1=()
    SAMPLE_R2=()

    # Read the header line and remove any Windows carriage return
    IFS= read -r header < "$METADATA_FILE"
    header=${header%$'\r'}

    # Split on tabs (converted to \x1f so empty columns are kept in place)
    IFS=$'\x1f' read -r -a columns <<< "${header//$'\t'/$'\x1f'}"

    # Find the position of each required column
    for i in "${!columns[@]}"; do
        case "${columns[$i]}" in
            sample_id)    id_col=$i ;;
            strandedness) strand_col=$i ;;
            read1)        r1_col=$i ;;
            read2)        r2_col=$i ;;
        esac
    done

    # Make sure all required columns are present
    if ((id_col < 0 || strand_col < 0 || r1_col < 0 || r2_col < 0)); then
        die "Metadata must contain tab-separated columns: sample_id, strandedness, read1, read2"
    fi

    # Read each sample row after the header
    while IFS= read -r line || [[ -n "$line" ]]; do

        # Remove carriage returns and skip blank lines
        line=${line%$'\r'}
        [[ -z "${line//[[:space:]]/}" ]] && continue

        # Split the row into columns
        IFS=$'\x1f' read -r -a fields <<< "${line//$'\t'/$'\x1f'}"

        # Check that the sample ID is valid and not duplicated
        local sample_id="${fields[$id_col]:-}"
        if [[ ! "$sample_id" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
            die "Invalid or missing sample_id in metadata row: $line"
        fi
        if [[ -v "seen_samples[$sample_id]" ]]; then
            die "Duplicate sample_id in metadata: $sample_id"
        fi
        seen_samples[$sample_id]=1

        # Make sure both FASTQ paths are provided
        if [[ -z "${fields[$r1_col]:-}" || -z "${fields[$r2_col]:-}" ]]; then
            die "Missing read1 or read2 for sample $sample_id in metadata."
        fi

        # Store the sample information
        SAMPLE_IDS+=("$sample_id")
        SAMPLE_STRANDS+=("${fields[$strand_col]:-}")
        SAMPLE_R1+=("$(resolve_path "${fields[$r1_col]}")")
        SAMPLE_R2+=("$(resolve_path "${fields[$r2_col]}")")

    done < <(tail -n +2 "$METADATA_FILE")

    # Make sure the metadata contains at least one sample
    ((${#SAMPLE_IDS[@]} > 0)) || die "No samples found in metadata: $METADATA_FILE"
}

## Activate the conda environment used by fastp, FastQC, RSeQC, featureCounts, MultiQC, and R
activate_conda() {

    # Skip activation if no environment is configured
    [[ -n "${CONDA_ENV:-}" ]] || return 0

    # Continue without activation if conda is not available (step scripts check their tools)
    if ! command -v conda >/dev/null 2>&1; then
        echo "WARNING: conda not found; continuing without activating '$CONDA_ENV'." >&2
        return 0
    fi

    # Conda activation scripts reference unset variables, so pause the -u check
    set +u
    # shellcheck source=/dev/null
    source "$(conda info --base)/etc/profile.d/conda.sh"
    conda activate "$CONDA_ENV"
    set -u
}

## Build the optional Apptainer bind arguments shared by the container steps
BIND_ARGS=()
set_bind_args() {
    if [[ -n "${APPTAINER_BIND:-}" ]]; then
        BIND_ARGS=(--bind "$APPTAINER_BIND")
    fi
}

################################################################################
# Per-sample steps
################################################################################

## Select the sample for this array task
select_sample() {
    local n_samples=${#SAMPLE_IDS[@]} index

    # Use the --task-id override if given, otherwise the Slurm array index
    TASK_ID="${TASK_ID:-${SLURM_ARRAY_TASK_ID:-}}"
    if [[ -z "$TASK_ID" ]]; then
        die "Per-sample steps must be submitted as a Slurm array (e.g. sbatch --array=1-${n_samples}) or given --task-id."
    fi

    # Make sure the array index matches a metadata row (index 1 = first sample)
    if [[ ! "$TASK_ID" =~ ^[0-9]+$ ]] || ((TASK_ID < 1 || TASK_ID > n_samples)); then
        die "Array index $TASK_ID is outside the metadata range 1-${n_samples}. Submit with --array=1-${n_samples}."
    fi

    # Load the information for the selected sample
    index=$((TASK_ID - 1))
    SAMPLE="${SAMPLE_IDS[$index]}"
    SAMPLE_STRAND_RAW="${SAMPLE_STRANDS[$index]}"
    RAW_R1="${SAMPLE_R1[$index]}"
    RAW_R2="${SAMPLE_R2[$index]}"
}

## Define the expected file paths for the selected sample
set_sample_paths() {

    # fastp-processed reads
    TRIM_R1="${FASTP_DIR%/}/${SAMPLE}_R1.fastp.fastq.gz"
    TRIM_R2="${FASTP_DIR%/}/${SAMPLE}_R2.fastp.fastq.gz"

    # STAR genome- and transcriptome-aligned BAMs
    GENOME_BAM="${STAR_DIR%/}/${SAMPLE}/star_out/${SAMPLE}.Aligned.sortedByCoord.out.bam"
    TX_BAM="${STAR_DIR%/}/${SAMPLE}/star_out/${SAMPLE}.Aligned.toTranscriptome.out.bam"

    # Picard duplicate-marked BAM
    MD_BAM="${PICARD_DIR%/}/${SAMPLE}/picard_out/${SAMPLE}.Aligned.sortedByCoord.out.md.bam"
}

## Validate configuration and inputs for the requested per-sample steps
# Everything is checked before the first step starts so an array task does not
# fail hours into the run because of a missing setting
validate_sample_inputs() {

    # fastp needs the raw reads and an output directory
    if step_requested fastp; then
        require_config FASTP_DIR FASTP_THREADS
        [[ -s "$RAW_R1" && -s "$RAW_R2" ]] || die "Raw FASTQs missing for $SAMPLE: $RAW_R1 / $RAW_R2"
    fi

    # FastQC needs raw reads (before/both) and/or fastp reads (after/both)
    if step_requested fastqc; then
        require_config FASTQC_DIR FASTQC_THREADS
        if [[ "$FASTQC_MODE" == "before" || "$FASTQC_MODE" == "both" ]]; then
            [[ -s "$RAW_R1" && -s "$RAW_R2" ]] || die "Raw FASTQs missing for $SAMPLE: $RAW_R1 / $RAW_R2"
        fi
        if [[ "$FASTQC_MODE" == "after" || "$FASTQC_MODE" == "both" ]]; then
            require_config FASTP_DIR
            require_upstream "$TRIM_R1" fastp "fastqc --fastqc-mode $FASTQC_MODE"
            require_upstream "$TRIM_R2" fastp "fastqc --fastqc-mode $FASTQC_MODE"
        fi
    fi

    # STAR needs the index, container, and the fastp-processed reads
    if step_requested star; then
        require_config STAR_DIR STAR_INDEX GTEX_IMG STAR_THREADS FASTP_DIR
        require_upstream "$TRIM_R1" fastp star
        require_upstream "$TRIM_R2" fastp star
    fi

    # RSeQC needs the genome BAM and the BED12 annotation
    if step_requested rseqc; then
        require_config RSEQC_DIR RSEQC_BED STAR_DIR
        require_upstream "$GENOME_BAM" star rseqc
    fi

    # Picard needs the genome BAM and the container
    if step_requested picard; then
        require_config PICARD_DIR GTEX_IMG PICARD_MEMORY_GB STAR_DIR
        require_upstream "$GENOME_BAM" star picard
    fi

    # RNA-SeQC needs the duplicate-marked BAM, strandedness, and a collapsed GTF
    if step_requested rnaseqc; then
        require_config RNASEQC_DIR GTEX_IMG PICARD_DIR
        require_upstream "$MD_BAM" picard rnaseqc
    fi

    # RSEM needs the transcriptome BAM, reference, and strandedness
    if step_requested rsem; then
        require_config RSEM_DIR RSEM_REF_DIR GTEX_IMG RSEM_THREADS STAR_DIR
        require_upstream "$TX_BAM" star rsem
    fi

    # Translate the metadata strandedness for RNA-SeQC and RSEM
    if step_requested rnaseqc || step_requested rsem; then
        if ! SAMPLE_STRAND=$(normalize_strandedness "$SAMPLE_STRAND_RAW"); then
            die "Unrecognized strandedness '$SAMPLE_STRAND_RAW' for $SAMPLE (use first, second, or non_stranded)."
        fi
    fi

    # Pick the RNA-SeQC collapsed GTF that matches the library type: stranded
    # libraries (first or second) use the gene model collapsed with --stranded,
    # which only removes overlaps between genes on the same strand
    if step_requested rnaseqc; then
        case "$SAMPLE_STRAND" in
            first|second) require_config RNASEQC_GTF_STRANDED;   RNASEQC_GTF="$RNASEQC_GTF_STRANDED" ;;
            non_stranded) require_config RNASEQC_GTF_UNSTRANDED; RNASEQC_GTF="$RNASEQC_GTF_UNSTRANDED" ;;
        esac
    fi

    # The GTEx RSEM wrapper only supports reverse-stranded (true) or unstranded (false)
    if step_requested rsem; then
        case "$SAMPLE_STRAND" in
            first)        RSEM_STRANDED="true" ;;
            non_stranded) RSEM_STRANDED="false" ;;
            second) die "RSEM wrapper supports only reverse-stranded (first) or unstranded libraries; $SAMPLE is 'second'." ;;
        esac
    fi
}

## Run fastp read preprocessing
run_fastp() {
    bash "${PIPELINE_DIR}/01_preprocessing/fastp.sh" \
        --sample "$SAMPLE" \
        --read1 "$RAW_R1" \
        --read2 "$RAW_R2" \
        --outdir "$FASTP_DIR" \
        --threads "$FASTP_THREADS"
}

## Run FastQC on raw and/or fastp-processed reads
run_fastqc() {
    local -a fastqc_args=(
        --sample "$SAMPLE"
        --mode "$FASTQC_MODE"
        --outdir "$FASTQC_DIR"
        --threads "$FASTQC_THREADS"
    )

    # Add the raw reads for the "before" report
    if [[ "$FASTQC_MODE" == "before" || "$FASTQC_MODE" == "both" ]]; then
        fastqc_args+=(--raw-read1 "$RAW_R1" --raw-read2 "$RAW_R2")
    fi

    # Add the fastp-processed reads for the "after" report
    if [[ "$FASTQC_MODE" == "after" || "$FASTQC_MODE" == "both" ]]; then
        fastqc_args+=(--trimmed-read1 "$TRIM_R1" --trimmed-read2 "$TRIM_R2")
    fi

    bash "${PIPELINE_DIR}/01_preprocessing/fastqc.sh" "${fastqc_args[@]}"
}

## Run STAR alignment on the fastp-processed reads
run_star() {
    bash "${PIPELINE_DIR}/02_alignment/star_align.sh" \
        --sample "$SAMPLE" \
        --read1 "$TRIM_R1" \
        --read2 "$TRIM_R2" \
        --index "$STAR_INDEX" \
        --image "$GTEX_IMG" \
        --outdir "$STAR_DIR" \
        --threads "$STAR_THREADS" \
        ${BIND_ARGS[@]+"${BIND_ARGS[@]}"}
}

## Run RSeQC strandedness inference
run_rseqc() {
    bash "${PIPELINE_DIR}/03_quality_control/rseqc.sh" \
        --sample "$SAMPLE" \
        --bam "$GENOME_BAM" \
        --bed "$RSEQC_BED" \
        --outdir "$RSEQC_DIR"
}

## Run Picard MarkDuplicates
run_picard() {
    bash "${PIPELINE_DIR}/03_quality_control/picard.sh" \
        --sample "$SAMPLE" \
        --bam "$GENOME_BAM" \
        --image "$GTEX_IMG" \
        --outdir "$PICARD_DIR" \
        --memory "$PICARD_MEMORY_GB" \
        ${BIND_ARGS[@]+"${BIND_ARGS[@]}"}
}

## Run RNA-SeQC
run_rnaseqc() {
    bash "${PIPELINE_DIR}/03_quality_control/rnaseqc.sh" \
        --sample "$SAMPLE" \
        --bam "$MD_BAM" \
        --gtf "$RNASEQC_GTF" \
        --image "$GTEX_IMG" \
        --outdir "$RNASEQC_DIR" \
        --stranded "$SAMPLE_STRAND" \
        ${BIND_ARGS[@]+"${BIND_ARGS[@]}"}
}

## Run RSEM quantification
run_rsem() {
    bash "${PIPELINE_DIR}/04_quantification/rsem_quantify.sh" \
        --sample "$SAMPLE" \
        --bam "$TX_BAM" \
        --reference "$RSEM_REF_DIR" \
        --image "$GTEX_IMG" \
        --outdir "$RSEM_DIR" \
        --threads "$RSEM_THREADS" \
        --stranded "$RSEM_STRANDED" \
        ${BIND_ARGS[@]+"${BIND_ARGS[@]}"}
}

################################################################################
# Cohort steps
################################################################################

## Validate configuration for the requested cohort steps
validate_cohort_inputs() {

    # Cohort steps would run once per array task if submitted as an array
    if [[ -n "${SLURM_ARRAY_TASK_ID:-}" ]]; then
        die "Cohort steps (${COHORT_STEPS[*]}) must be submitted as a single job, not a Slurm array."
    fi

    # featureCounts needs the GTF, output directory, and STAR BAMs for every sample
    if step_requested featurecounts; then
        require_config GTF FEATURECOUNTS_DIR FEATURECOUNTS_THREADS STAR_DIR
        set_featurecounts_strandedness
    fi

    # RSEM merging reads RSEM_DIR and writes to RSEM_MERGED_DIR, and every
    # metadata sample needs RSEM results before the matrices are merged
    if step_requested merge_rsem; then
        require_config RSEM_DIR RSEM_MERGED_DIR
        local id missing=()
        for id in "${SAMPLE_IDS[@]}"; do
            [[ -s "${RSEM_DIR%/}/${id}/rsem_out/${id}.rsem.genes.results" && \
               -s "${RSEM_DIR%/}/${id}/rsem_out/${id}.rsem.isoforms.results" ]] || missing+=("$id")
        done
        if ((${#missing[@]} > 0)); then
            die "RSEM results missing in $RSEM_DIR for: ${missing[*]} (run the rsem step for these samples first)."
        fi
    fi

    # MultiQC uses the YAML configuration from the config file when it is set
    if step_requested multiqc && [[ -n "${MULTIQC_CONFIG:-}" && ! -s "$MULTIQC_CONFIG" ]]; then
        die "MULTIQC_CONFIG file missing or empty: $MULTIQC_CONFIG"
    fi

    return 0
}

## Set the featureCounts strandedness from the metadata unless --fc-stranded was given
set_featurecounts_strandedness() {
    local i strand value derived="" all_same=true
    local -a values=()

    # Translate each sample's strandedness (empty if any sample is unrecognized)
    for i in "${!SAMPLE_IDS[@]}"; do
        if strand=$(normalize_strandedness "${SAMPLE_STRANDS[$i]}"); then
            values+=("$(featurecounts_strand "$strand")")
        else
            values=()
            break
        fi
    done

    # Use one value when every sample matches, otherwise one value per sample
    if ((${#values[@]} > 0)); then
        for value in "${values[@]}"; do
            [[ "$value" == "${values[0]}" ]] || all_same=false
        done
        if [[ "$all_same" == true ]]; then
            derived="${values[0]}"
        else
            derived=$(IFS=','; echo "${values[*]}")
        fi
    fi

    if [[ -z "$FC_STRANDED" ]]; then
        [[ -n "$derived" ]] || die "featurecounts needs a recognized strandedness (first, second, or non_stranded) for every sample in $METADATA_FILE, or --fc-stranded."
        FC_STRANDED="$derived"
        echo "featureCounts strandedness from metadata: -s $FC_STRANDED"
    else
        # An explicit value must give one entry per sample when it is a list
        if [[ "$FC_STRANDED" == *,* ]]; then
            local -a given
            IFS=',' read -r -a given <<< "$FC_STRANDED"
            ((${#given[@]} == ${#SAMPLE_IDS[@]})) || die "--fc-stranded lists ${#given[@]} values but the metadata has ${#SAMPLE_IDS[@]} samples."
        fi
        if [[ -n "$derived" && "$FC_STRANDED" != "$derived" ]]; then
            echo "WARNING: --fc-stranded $FC_STRANDED differs from the metadata strandedness (-s $derived)." >&2
        fi
    fi
}

## Run featureCounts across all samples
run_featurecounts() {
    local manifest="${FEATURECOUNTS_DIR%/}/featurecounts_bam_manifest.tsv"
    local i

    # Build the sample_id/bam_path manifest from the metadata and STAR output layout
    mkdir -p "$FEATURECOUNTS_DIR"
    {
        printf 'sample_id\tbam_path\n'
        for i in "${!SAMPLE_IDS[@]}"; do
            printf '%s\t%s\n' "${SAMPLE_IDS[$i]}" \
                "${STAR_DIR%/}/${SAMPLE_IDS[$i]}/star_out/${SAMPLE_IDS[$i]}.Aligned.sortedByCoord.out.bam"
        done
    } > "$manifest"
    echo "featureCounts BAM manifest: $manifest"

    bash "${PIPELINE_DIR}/04_quantification/featurecounts.sh" \
        --bam-list "$manifest" \
        --gtf "$GTF" \
        --outdir "$FEATURECOUNTS_DIR" \
        --stranded "$FC_STRANDED" \
        --threads "$FEATURECOUNTS_THREADS"
}

## Merge per-sample RSEM results into cohort matrices
# merge_rsem.sh runs the merge_rsem.R next to it by default
run_merge_rsem() {
    bash "${PIPELINE_DIR}/04_quantification/merge_rsem.sh" \
        --input-dir "$RSEM_DIR" \
        --outdir "$RSEM_MERGED_DIR"
}

## Run MultiQC report aggregation
run_multiqc() {
    local -a multiqc_args=(--input-dir "$MULTIQC_INPUT" --outdir "$MULTIQC_OUTDIR")

    # Use the report filename and YAML configuration from the config file when set
    [[ -n "${MULTIQC_FILENAME:-}" ]] && multiqc_args+=(--filename "$MULTIQC_FILENAME")
    [[ -n "${MULTIQC_CONFIG:-}" ]] && multiqc_args+=(--config "$MULTIQC_CONFIG")

    bash "${PIPELINE_DIR}/03_quality_control/multiqc.sh" "${multiqc_args[@]}"
}

################################################################################
# Execute workflow
################################################################################

## Run the requested steps in pipeline order
run_steps() {
    local step
    for step in "$@"; do
        step_requested "$step" || continue
        log "===== Step: ${step} ====="
        "run_${step}"
    done
}

# Validate arguments and load the configuration and metadata
validate_arguments
load_config
resolve_pipeline_dir
parse_steps
validate_step_options
load_metadata
set_bind_args

if [[ "$RUN_MODE" == "sample" ]]; then

    # Select this array task's sample and validate all inputs before starting
    select_sample
    set_sample_paths
    validate_sample_inputs
    activate_conda

    # Display the run summary
    log "Starting per-sample workflow"
    echo "Sample:     $SAMPLE (array index ${TASK_ID} of ${#SAMPLE_IDS[@]})"
    echo "Steps:      $(for s in "${SAMPLE_STEPS[@]}"; do step_requested "$s" && printf '%s ' "$s"; done)"
    echo "Pipeline:   $PIPELINE_DIR"

    # Run the requested per-sample steps in order
    run_steps "${SAMPLE_STEPS[@]}"

    log "Completed per-sample workflow: $SAMPLE"
else

    # Validate cohort inputs before starting
    validate_cohort_inputs
    activate_conda

    # Display the run summary
    log "Starting cohort workflow (${#SAMPLE_IDS[@]} samples)"
    echo "Steps:      $(for s in "${COHORT_STEPS[@]}"; do step_requested "$s" && printf '%s ' "$s"; done)"
    echo "Pipeline:   $PIPELINE_DIR"

    # Run the requested cohort steps in order
    run_steps "${COHORT_STEPS[@]}"

    log "Completed cohort workflow"
fi
