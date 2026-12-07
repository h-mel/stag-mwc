# StaG-mwc on UPPMAX Pelle

The h-mel lab's fork of [StaG-mwc](https://github.com/ctmrbio/stag-mwc), set up for the UPPMAX
Pelle cluster: Snakemake 9, a Pelle Slurm profile and Pelle database paths. Every tool runs from a
pinned container. Use branch `pelle`; tested releases are tagged `pelle-v*`. Background
(databases, test runs, resource use, changes from upstream): [PELLE.md](PELLE.md).

**Default steps:** fastp → Bowtie2 human removal (GRCh38) → MetaPhlAn 4.1.1 (taxonomy) → HUMAnN 3.9
(function, built on each sample's MetaPhlAn profile) → MultiQC and StaG report. Kraken2 + Bracken
is an optional second taxonomic profiler: set `taxonomic_profile: kraken2: True`.

## 1. Tools and databases

**Members of hmel-2025-2-43: nothing to install.** Everything is ready in
`/proj/hmel-2025-2-43/stag-mwc`; go to step 2.

| What | Folder in `/proj/hmel-2025-2-43/stag-mwc` |
|---|---|
| Snakemake 9.27.2 + Slurm plugin | `envs/snakemake-9.27.2` |
| MetaPhlAn database (vJun23) | `databases/metaphlan` |
| Container images for the default and Kraken2 steps (others download here on first use) | `containers` |

**Other Pelle users: set up once** in your own project. This builds the same folder layout, so
step 2 is identical for everyone. 20 to 40 minutes, mostly the MetaPhlAn download (26 GB, 33 GB
installed).

```bash
export SBATCH_ACCOUNT=<your compute project>
B=/proj/<your-project>/stag-mwc
git clone -b pelle https://github.com/h-mel/stag-mwc $B/stag-mwc

# Snakemake 9.27.2 + Slurm plugin, the exact package set that was tested (~1 min)
module load Miniforge3/25.3.0-3
CONDA_PKGS_DIRS=$B/conda_pkgs conda create -y -p $B/envs/snakemake-9.27.2 \
    --file $B/stag-mwc/profiles/uppmax_pelle/snakemake.explicit.txt

# MetaPhlAn database: a Slurm job (20 to 40 min); its log is slurm-<jobid>.out in this folder
sbatch $B/stag-mwc/profiles/uppmax_pelle/install_metaphlan_db.sbatch $B/databases/metaphlan
mkdir -p $B/containers      # images are downloaded here on your first run (~4 GB)
```

The Bowtie2 human, HUMAnN and Kraken2 databases are already on Pelle for everyone (`/sw/data`,
maintained by UPPMAX).

## 2. Run an analysis

```bash
tmux new -s stag       # keeps the run going after you log out; run everything below inside it

B=/proj/hmel-2025-2-43/stag-mwc      # members; other users: B=/proj/<your-project>/stag-mwc
export SBATCH_ACCOUNT=<your compute project>
export PATH=$B/envs/snakemake-9.27.2/bin:$PATH

# One clone per analysis: it records exactly what ran
git clone -b pelle https://github.com/h-mel/stag-mwc /proj/<your-project>/<analysis>
cd /proj/<your-project>/<analysis>
sed -i "s#bt2_db_dir: \"\"#bt2_db_dir: \"$B/databases/metaphlan\"#" config/config.yaml
```

Now edit `config/config.yaml`: set `inputdir` to your reads folder and `input_fn_pattern` to match
the file names (for example `"{sample}_{readpair}.fastq.gz"`, where `{readpair}` is 1 or 2), or
give a `samplesheet` instead (tab-separated: `sample_id`, `fastq_1`, `fastq_2`). Turn steps on or
off under "Pipeline steps included".

```bash
snakemake --profile profiles/uppmax_pelle --apptainer-prefix $B/containers --dryrun   # check the plan
snakemake --profile profiles/uppmax_pelle --apptainer-prefix $B/containers            # submits Slurm jobs
# Detach with Ctrl-b d; reattach later on the SAME login node with: tmux attach -t stag
```

- Rerunning the same command resumes where it stopped.
- Results: `output_dir/` (see [PELLE.md](PELLE.md#outputs-output_dir)); report:
  `StaG_report-<date>.zip`.
- Tool logs: `output_dir/logs/`. Slurm logs of failed jobs: `.snakemake/slurm_logs/` (logs of jobs
  that succeed are deleted). In `squeue`, StaG's jobs are named after the run's ID, not the step.
- With `--until`, the StaG report step fails ("marked for report but does not exist") while the run
  itself completes; full runs write the report.

## 3. Optional: check your setup on test data

Two public vaginal metagenomes (~12 min to download, 1 GB):

```bash
sbatch profiles/uppmax_pelle/get_test_data.sbatch /proj/<your-project>/stag-testdata
```

Set `inputdir: "/proj/<your-project>/stag-testdata"` and
`input_fn_pattern: "{sample}_{readpair}.fastq.gz"`, run as in step 2, and compare
`output_dir/preprocessing_read_counts.txt` and `output_dir/metaphlan/all_samples.metaphlan.txt`
with the [test runs](PELLE.md#test-runs).

---

*The upstream StaG-mwc README follows. It describes StaG in general; on Pelle, follow the steps
above.*

# StaG Metagenomic Workflow Collaboration (mwc)

[![DOI](https://zenodo.org/badge/125840716.svg)](https://zenodo.org/badge/latestdoi/125840716)
[![Snakemake](https://img.shields.io/badge/snakemake-≥9.27-brightgreen.svg)](https://snakemake.bitbucket.io)

![StaG mwc logo](docs/source/img/stag_head_text.png "StaG mwc")

The StaG Metagenomic Workflow Collaboration (mwc) project focuses on providing
a metagenomics analysis workflow suitable for microbiome research and general
metagenomics analyses. 

Please visit https://stag-mwc.readthedocs.io for the full documentation.


## Usage

### Step 0: Install conda and Snakemake
[Conda](https://conda.io/docs/) and
[Snakemake](https://snakemake.readthedocs.io) are required to be able to use
StaG-mwc. Most people would probably want to install
[Miniconda](https://conda.io/miniconda.html) and install Snakemake into their
base environment. When running StaG with the `--use-conda` or
`--use-singularity` flags, all dependencies are managed automatically. If
using conda it will automatically install the required versions of all tools
required to run StaG-mwc. There is no need to combine the conda and singularity
flags: the Singularity images used by the workflow already contain all required
dependencies.

### Step 1: Clone workflow
To use StaG-mwc, you need a local copy of the workflow repository. Start by
making a clone of the repository: 

    git clone git@github.com:ctmrbio/stag-mwc

If you use StaG-mwc in a publication, please credit the authors by citing
either the URL of this repository or the project's DOI. Also, don't forget to
cite the publications of the other tools used in your workflow.

### Step 2: Configure workflow
Configure the workflow according to your needs by editing the file
`config/config.yaml`. The most common changes include setting the paths to
input and output folders, and configuring what steps of the workflow should be
included when running the workflow. 

### Step 3: Execute workflow
Test your configuration by performing a dry-run via

    snakemake --use-conda -n

Execute the workflow locally via

    snakemake --use-conda --cores N

This will run the workflow locally using `N` cores. It is also possible to run
it in a cluster environment by using one of the available profiles, or creating
your own, e.g. to run on CTMR's Gandalf cluster:

    snakemake --profile profiles/ctmr_gandalf

Make sure you specify the Slurm account and partition in
`profiles/ctmr_gandalf/config.yaml`. Refer to the official [Snakemake
documentation](https://snakemake.readthedocs.io) for further details on how to
run Snakemake workflows on other types of cluster resources.

Note that in all examples above, `--use-conda` can be replaced with
`--use-singularity` to run in Singularity containers instead of using a locally
installed conda. Read more about it under the Running section in the docs.


## Testing
A very basic continuous integration test is currently in place. It merely
validates the syntax by trying to let Snakemake build the dependency graph if
all outputs are activated. Suggestions for how to improve the automated
testing of StaG-mwc are very welcome!


## Contributing
Refer to the contributing guidelines in `CONTRIBUTING.md` for instructions on
how to contribute to StaG-mwc.

If you intend to modify or further develop this workflow, you are welcome to
fork this reposity. Please consider sharing potential improvements via a pull
request.


## Citing
If you find StaG-mwc useful in your research, please cite the Zenodo DOI:
https://zenodo.org/badge/latestdoi/125840716

# Logo attribution
<a href="https://www.freepik.com/free-photos-vectors/animal">Animal vector created by Patrickss - Freepik.com</a>
