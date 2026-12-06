# StaG-mwc on UPPMAX Pelle

Repository: <https://github.com/h-mel/stag-mwc>, branch `pelle` (a fork of
[ctmrbio/stag-mwc](https://github.com/ctmrbio/stag-mwc)). Branch `pelle` = upstream `develop`
(commit `10f941d`, v0.7.1-dev, Aug 2024)
plus a Pelle Slurm profile and Pelle database paths. Every tool runs from a pinned
container. Any Pelle user can run it; members of `hmel-2025-2-43` skip the one-time setup.

## What you need, and where it is

| Component | Members of hmel-2025-2-43 | Other Pelle users |
|---|---|---|
| Workflow code | `git clone -b pelle https://github.com/h-mel/stag-mwc` | same |
| Bowtie2 GRCh38, Kraken2, HUMAnN databases | `/sw/data` (UPPMAX-maintained) | same |
| Snakemake 9.27.2 + Slurm plugin | `/proj/hmel-2025-2-43/stag-mwc/envs/snakemake-9.27.2` | build from `profiles/uppmax_pelle/snakemake.explicit.txt` |
| MetaPhlAn database | `/proj/hmel-2025-2-43/stag-mwc/databases/metaphlan` | install with `profiles/uppmax_pelle/install_metaphlan_db.sbatch` (~33 GB) |
| Container cache | `/proj/hmel-2025-2-43/stag-mwc/containers` | a folder in your project (filled on first run, ~4 GB) |

## One-time setup (other Pelle users only)

```bash
export SBATCH_ACCOUNT=<your compute project>
S=/proj/<your-project>/stag                       # one folder for your StaG setup
git clone -b pelle https://github.com/h-mel/stag-mwc $S/stag-mwc

# Snakemake 9.27.2 + Slurm plugin, exact package set of the tested env (~1 min)
module load Miniforge3/25.3.0-3
CONDA_PKGS_DIRS=$S/conda_pkgs conda create -y -p $S/snakemake \
    --file $S/stag-mwc/profiles/uppmax_pelle/snakemake.explicit.txt

# MetaPhlAn database (Slurm job, up to 6 h)
sbatch $S/stag-mwc/profiles/uppmax_pelle/install_metaphlan_db.sbatch $S/metaphlan_db
mkdir -p $S/containers
```

## Run an analysis

```bash
# 1. One clone per analysis, inside your own project
git clone -b pelle https://github.com/h-mel/stag-mwc /proj/<your-project>/<analysis>
cd /proj/<your-project>/<analysis>

# 2. Edit config/config.yaml
#      inputdir, input_fn_pattern (e.g. "{sample}_{readpair}.fastq.gz", {readpair} = 1/2),
#        or samplesheet (TSV with sample_id, fastq_1, fastq_2)
#      metaphlan: bt2_db_dir   members: /proj/hmel-2025-2-43/stag-mwc/databases/metaphlan
#                              others:  /proj/<your-project>/stag/metaphlan_db
#    Turn steps on/off under "Pipeline steps included".

# 3. Start tmux first, so the settings below live inside it
tmux new -s stag
export SBATCH_ACCOUNT=<your compute project>
export PATH=/proj/hmel-2025-2-43/stag-mwc/envs/snakemake-9.27.2/bin:$PATH  # others: /proj/<your-project>/stag/snakemake/bin
C=/proj/hmel-2025-2-43/stag-mwc/containers                                  # others: /proj/<your-project>/stag/containers

# 4. Dry-run, then run; Snakemake submits each step as a Slurm job
snakemake --profile profiles/uppmax_pelle --apptainer-prefix $C --dryrun
snakemake --profile profiles/uppmax_pelle --apptainer-prefix $C
# detach: Ctrl-b d ; reattach later on the SAME login node: tmux attach -t stag
```

Rerunning the same command resumes where it stopped. Tool logs: `output_dir/logs/`; Slurm logs
of failed jobs: `.snakemake/slurm_logs/` (the Slurm plugin deletes logs of successful jobs).
In `squeue`, StaG's jobs are named after the run's ID, not the step.
Without `--apptainer-prefix`, Snakemake puts the images (all 10, ~4.4 GB) in `$APPTAINER_CACHEDIR`
if that is set, otherwise in `.snakemake/singularity` inside the analysis clone (downloaded again
for every analysis). With `--until`, the StaG report step fails ("marked for report but does not
exist") while the run itself completes; full runs write the report.

## Reproducibility

- The analysis clone is the record of what ran: StaG's docs (`docs/source/installation.rst`)
  intend one clone per analysis. `git describe --tags` in it gives the release and commit.
- Tools: container images pinned by version in `config/config.yaml`. Snakemake: exact packages
  with md5 in `profiles/uppmax_pelle/snakemake.explicit.txt`. Databases: versions below.
- To check a new setup against the test run below:
  `sbatch profiles/uppmax_pelle/get_test_data.sbatch <dir>`, set `inputdir: <dir>`, run, and
  compare `output_dir/preprocessing_read_counts.txt` and `output_dir/metaphlan/all_samples.metaphlan.txt`.

## Steps and databases (defaults in `config/config.yaml`)

| Step | Tool (container) | Database | Location |
|---|---|---|---|
| QC / trimming | fastp 0.23.4 | none | none |
| Host removal | Bowtie2 2.5.1 + samtools 1.19.2 | Human GRCh38 (NCBI, iGenomes) | `/sw/data/igenomes/Homo_sapiens/NCBI/GRCh38/Sequence/Bowtie2Index/genome` |
| Taxonomy (k-mer, off by default) | Kraken2 2.1.3 + Bracken 2.9 | `k2_standard_20251015` (RefSeq Standard, 2025-10-15) | `/sw/data/Kraken2_data/prebuilt/k2_standard_20251015` |
| Taxonomy (markers) | MetaPhlAn 4.1.1 | `mpa_vJun23_CHOCOPhlAnSGB_202403` | `bt2_db_dir` (see above) |
| Function | HUMAnN 3.9 | ChocoPhlAn v201901_v31, UniRef90 v201901b | `/sw/data/BioBakery_data/3.1-20231102/rackham/{chocophlan,uniref}` |
| Report | MultiQC 1.21, Krona 2.8.1 | none | none |

**Taxonomic profiler: MetaPhlAn.** HUMAnN is given each sample's MetaPhlAn profile
(`--taxonomic-profile` in `workflow/rules/functional_profiling/humann.smk`), so taxa and functions
come from the same profile. Kraken2 + Bracken is an independent second profiler, off by default
(also the largest job: 160 GB, 20 cores); turn it on with `taxonomic_profile: kraken2: True`.

**Why MetaPhlAn is not the newest DB (vJan26 / MetaPhlAn 4.3):** HUMAnN 3.9 is the newest
stable HUMAnN (4.0 exists only as alpha on PyPI). HUMAnN 3.9 accepts only vJun23 MetaPhlAn
profiles (`metaphlan_v4_db_version="vJun23"` in `humann/config.py`). Moving to vJan26
means moving to HUMAnN 4, which needs changes to StaG's HUMAnN rules.

**Snakemake version:** 9.27.2 (newest release, 2026-11-15) with `snakemake-executor-plugin-slurm`
2.8.0. Upstream StaG targets Snakemake 7; the changes needed for 9 are listed at the end. Pelle's
`snakemake/8.27.0` module (Slurm plugin 0.12.0, no storage plugins) is older and untested with this
branch; `min_version("9.27")` refuses it.

## Outputs (`output_dir/`)

| Folder | Key files |
|---|---|
| `fastp/`, `host_removal/` | trimmed, human-depleted reads; `preprocessing_read_counts.txt` |
| `kraken2/` | `all_samples.kraken2.mpa_style.txt`, `all_samples.{S,G}.bracken.txt`, Krona HTML |
| `metaphlan/` | `all_samples.metaphlan.txt`, per-level tables, heatmap, Krona HTML |
| `humann/` | `all_samples.humann_{genefamilies,pathabundance,pathcoverage}.txt` (CPM) |
| `multiqc/` | `multiqc_report.html` |

## Test runs (2026-12-06)

Input: two public paired-end vaginal metagenomes from PRJNA797778, SRR17635670 and SRR17635557,
downloaded with `get_test_data.sbatch`. Both runs: 57 steps, all completed, StaG report written
(Snakemake 9 run: 21 Slurm jobs; the other steps are StaG's local rules, run on the login node).

- Snakemake 9.27.2 (this profile): `/proj/hmel-2025-2-43/stag-mwc/test/stag-mwc_test_sm9`
- Snakemake 7.32.4 (earlier profile): `/proj/hmel-2025-2-43/stag-mwc/test/stag-mwc_test`

The two runs produced byte-identical `preprocessing_read_counts.txt`, MetaPhlAn, Kraken2 and Bracken
(S, G) tables and HUMAnN gene-family, pathway-abundance and pathway-coverage tables.

| Sample | Read pairs in | After fastp | After host removal | MetaPhlAn top species (vJun23) |
|---|---|---|---|---|
| SRR17635670 | 2,861,614 | 2,861,519 | 2,782,510 | *L. iners* 50.7 %, *G. vaginalis* 45.6 % |
| SRR17635557 | 2,542,156 | 2,541,884 | 2,464,283 | *F. vaginae* 65.1 %, *G. vaginalis* 32.2 % |

For these two samples, the earlier StagNF run (hg19 host index, MetaPhlAn vOct22) gave the same input
counts and the same top species within 1.4 percentage points.

Measured per sample in the Snakemake 9 run (`sacct`); requests are the profile's:

| Step | Cores | Requested | MaxRSS | Wall time |
|---|---|---|---|---|
| fastp | 8 | 32 GB | 3.6 to 3.8 GB | 2 min |
| Bowtie2 host removal | 16 | 64 GB | 7.0 to 7.5 GB | <1 min |
| Kraken2 (95 GB `hash.k2d`) | 20 | 160 GB | all of it | 2 to 3 min |
| MetaPhlAn | 16 | 64 GB | 37 GB | 4.3 to 5.3 min |
| HUMAnN | 32 | 256 GB | 20 to 56 GB | 13 to 15.5 min |

These timings are for ~2.5 to 2.9 M read pairs. Deeper samples take longer: raise `runtime`
(minutes) in the profile. Kraken2's MaxRSS equalled its request in both runs (125 GB in the
Snakemake 7 run, 160 GB here), and the 125 GB run completed too; the 160 GB request is not shown to
be needed (likely cached database pages counted in MaxRSS; not verified).

## Pelle specifics (already in the profile)

- Compute project comes from `SBATCH_ACCOUNT` (the profile passes it as `slurm_account`).
  Unset, Snakemake stops before submitting: "The given account $SBATCH_ACCOUNT appears to be
  invalid", followed by your valid projects.
- Apptainer binds: `-B /proj,/sw,/gorilla,/data,/scratch`. `/proj/<proj>` and `/sw/data`
  are symlinks into `/gorilla` (`/sw/data -> /data -> /gorilla/dataset`); without these
  binds the databases are invisible inside containers.
- Node-local scratch `/scratch` is used as `tmpdir` (HUMAnN temp files).
- Pelle nodes: 96 cores, ~772 GB RAM, so ~8 GB per core.
- Bracken uses `database150mers.kmer_distrib`; change it under `kraken2: bracken:` if your
  reads are much shorter or longer than 150 bp.

## Not enabled

Kaiju (no Kaiju database under `/sw/data`, no Kaiju module), KrakenUniq, StrainPhlAn, BBMap/Bowtie2 mappers, sketch_compare,
bbcountunique. All exist in StaG and can be turned on in `config/config.yaml` once a
database path is set.

## Changes vs upstream `develop`

- `profiles/uppmax_pelle/`: new Snakemake 9 profile (Slurm executor plugin, Apptainer); no project
  paths or account in it. Also holds the Snakemake lock file, `install_metaphlan_db.sbatch` and
  `get_test_data.sbatch`.
- `config/config.yaml`: `/sw/data` DB paths; host removal = Bowtie2; MetaPhlAn and HUMAnN on (Kraken2 available, off);
  MetaPhlAn image 4.1.0 -> 4.1.1; fixed `quai.io` typo in the Kaiju image.
- `metaphlan.smk`: `--nproc {threads}` instead of a hard-coded 10.
- Snakemake 9 port: `workflow/scripts/common.py` reads remote samplesheet paths (`s3://`, `https://`)
  through Snakemake storage plugins instead of the removed `snakemake.remote` (HTTPS tested, S3
  not); `min_version("9.27")`; three BBMap rule docstrings are plain strings, because Snakemake's
  parser rejects f-string docstrings under Python >= 3.12; four `sed` patterns write `\w`, `\.`
  and `\+` as `\\w`, `\\.` and `\\+` (same command string; Python >= 3.12 warns about the unescaped
  form and a future Python will reject it).
- `workflow/Snakefile`: `{sample}` is constrained to the known sample names. Without this, samplesheet
  input fails on Snakemake 7 and 9 alike ("Rules bracken_kreport and bracken_all_levels are ambiguous").
