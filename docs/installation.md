## Installation & Environment Setup

Designed to be executed on Linux-based systems, including high-performance computing (HPC) clusters managed by Slurm.

Software dependencies are managed using Conda environments and containerized applications through Apptainer. For a comprehensive list of required bioinformatics tools, software versions, and computational environments, refer to the [Software & Dependencies](software_dependencies.md) documentation.

### Prerequisites

The following components are required depending on the steps being run:

- Conda or a compatible environment manager
- Apptainer for containerized GTEx pipeline execution
- Slurm workload manager for HPC job scheduling
- Bash 4.3 or later
- Reference genome, gene annotation, and compatible alignment/quantification indexes

### Repository Setup

Clone repository and navigate to the project directory:

```bash
git clone https://github.com/andrewcesp/RNAseq-Pipeline.git
cd RNAseq-Pipeline
```

### Software Environment Configuration

Software dependencies are managed using Conda to maintain consistent package versions across workflows. The RNA-seq environment includes tools for sequencing quality control, gene expression quantification, QC report aggregation, and downstream analysis.

**Create the Conda environment:**

```bash
conda env create -f environments/rnaseq.yml
```

The environment specification (`environments/rnaseq.yml`) outlines the required software packages, versions, and installation channels. The environment is named `rnaseq`, which matches `CONDA_ENV` in `config/pipeline.conf`; `run_pipeline.sh` activates it automatically, so `conda` must be available in the job's shell.

### GTEx Container Setup

The GTEx Consortium RNA-seq pipeline (V11) is distributed as a Docker container by the Broad Institute. For execution on Linux-based high-performance computing (HPC) systems, the Docker image can be converted into Singularity Image Format (SIF) and executed using Apptainer.

**Download and build the GTEx V11 container image:**

```bash
apptainer pull gtex_rnaseq_V11.sif docker://broadinstitute/gtex_rnaseq:V11
```

Set `GTEX_IMG` in `config/pipeline.conf` to the path of the resulting `.sif` file. Apptainer binds `$HOME` and the current working directory into the container by default; if the project directory or references live elsewhere, list those locations in `APPTAINER_BIND`.

**Source:** [GTEx Consortium RNA-seq Pipeline](https://github.com/broadinstitute/gtex-pipeline/tree/master/rnaseq)

### Reference Preparation

Prior to executing the pipeline, users must obtain the appropriate reference genome and annotation files and prepare compatible indexes for their selected alignment and quantification tools. For detailed information on reference genome assemblies, gene annotations, and index preparation, refer to the [Reference Genome & Annotation](reference_genome.md) documentation.

### Pipeline Configuration

Edit `config/pipeline.conf` to point to the project directory, container image, and reference files, then follow [Pipeline Execution](pipeline_execution.md) to run the workflow.

---

[← Back to README](../README.md)
