# StaG-mwc on UPPMAX Pelle: background

How to set up and run StaG on Pelle: [README.md](README.md). This file covers reproducibility,
databases, outputs, test runs, resource use, Pelle specifics and changes from upstream.

Branch `pelle` = upstream StaG-mwc `develop` (commit `10f941d`, v0.7.1-dev, Aug 2024) plus the
changes listed at the end. Upstream: <https://github.com/ctmrbio/stag-mwc>.

## Reproducibility

- The analysis clone is the record of what ran: StaG's docs (`docs/source/installation.rst`)
  intend one clone per analysis. `git describe --tags` in it gives the release and commit.
- Tools: container images pinned by version in `config/config.yaml`. Snakemake: exact packages
  with md5 in `profiles/uppmax_pelle/snakemake.explicit.txt`. Databases: versions below.
- To check a new setup against the test runs below: README.md, "Check your setup on test data".

## Steps and databases (defaults in `config/config.yaml`)

| Step | Tool (container) | Database | Location |
|---|---|---|---|
| QC / trimming | fastp 0.23.4 | none | none |
| Host removal | Bowtie2 2.5.1 + samtools 1.19.2 | Human GRCh38 (NCBI, iGenomes) | `/sw/data/igenomes/Homo_sapiens/NCBI/GRCh38/Sequence/Bowtie2Index/genome` |
| Taxonomy (k-mer, off by default) | Kraken2 2.1.3 + Bracken 2.9 | `k2_standard_20251015` (RefSeq Standard, 2025-10-15) | `/sw/data/Kraken2_data/prebuilt/k2_standard_20251015` |
| Taxonomy (markers) | MetaPhlAn 4.1.1 | `mpa_vJun23_CHOCOPhlAnSGB_202403` | `<B>/databases/metaphlan` (README step 1) |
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

**Why HUMAnN 3.9 and its 2019 databases:** HUMAnN 3.9 (2024-02-21) is the newest stable HUMAnN.
Its newest databases are ChocoPhlAn `v201901_v31` and UniRef90 `v201901b` (download URLs in
`humann/tools/humann_databases.py`), the ones under `/sw/data/BioBakery_data/3.1-20231102`
(`20231102` is the date UPPMAX installed them). HUMAnN 4 exists only as alpha releases on PyPI
(4.0.0a1, 2024-10-28; 4.0.0a2, 2025-12-01), with `v4_alpha` databases, no Bioconda/BioContainers
image (newest: `humann:3.9`) and no publication found in OpenAlex (checked 2026-12-06).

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

## Test runs

Input: two public paired-end vaginal metagenomes from PRJNA797778, SRR17635670 and SRR17635557,
downloaded with `get_test_data.sbatch`. Reference: the Snakemake 9 run below,
`/proj/hmel-2025-2-43/stag-mwc/test/stag-mwc_test_sm9` (Kraken2 on).

### Snakemake 9 vs 7 (2026-12-06)

Both runs: 57 steps, all completed, StaG report written (Snakemake 9 run: 21 Slurm jobs; the other
steps are StaG's local rules, run on the login node).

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

### Clean-shell runs of the documented commands (2026-12-07)

Each run started from a clean shell (`env -i`), ran the documented commands with only the
placeholders filled in (the first run used the earlier setup notes, the "README blocks" runs
README.md as written), and was compared with the reference. All ended with exit code 0 and a
StaG report.

| Run (commit) | Install | Profilers | Steps | Compared with the reference |
|---|---|---|---|---|
| Other user, own install (`415fe7e`) | own env, DB, containers | MetaPhlAn, HUMAnN | 28 | read counts, MetaPhlAn, 3 HUMAnN tables: byte-identical |
| Member, samplesheet (`415fe7e`) | shared | + Kraken2/Bracken | 57 | read counts, HUMAnN: byte-identical. MetaPhlAn, Kraken2, Bracken S/G: same values, columns in samplesheet order |
| Member, README blocks (`8ce8484`) | shared | MetaPhlAn, HUMAnN | 28 | read counts, HUMAnN: byte-identical. MetaPhlAn: same values, columns and rows in another order (fixed in `f93a161`) |
| Other user, README blocks (`f93a161`) | own env, DB, containers | MetaPhlAn, HUMAnN | 28 | read counts, MetaPhlAn, 3 HUMAnN tables: byte-identical; no warnings |

`install_metaphlan_db.sbatch` took 18, 32 and 36 min in three installs (`sacct`). Both fresh
installs checked were md5-identical to the shared database, file by file.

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

- `README.md`: the Pelle guide; the upstream README is kept as `README.upstream.md`.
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
- Local rules run without `shadow`. Snakemake 9 runs local jobs in threads and enters a shadow
  directory with a process-wide `chdir`, so concurrent local shadow jobs started containers in each
  other's (deleted) shadow directories ("container creation failed: can't change directory").
  `bracken_all_levels` now sends the report `est_abundance.py` always writes to `/dev/null` instead.
  Running StaG without the Slurm profile (all jobs local, several cores) can still hit this on the
  remaining shadow rules.
- `workflow/Snakefile`: `{sample}` is constrained to the known sample names. Without this, samplesheet
  input fails on Snakemake 7 and 9 alike ("Rules bracken_kreport and bracken_all_levels are ambiguous").
  Samples found in `inputdir` are sorted: they were a Python set, whose order changes between runs,
  so two runs on the same data wrote combined tables with columns and rows in different orders.
- `bbmap.smk`, `bowtie2.smk`: mapping rules are defined only when that mapper is switched on.
  Switched off (the default), the empty database names gave `bbmap//` paths and 20 Snakemake
  warnings per run.
