#!/bin/bash
#SBATCH -p pelle
#SBATCH -c 8
#SBATCH -t 02:00:00
#SBATCH -J stag_testdata
# Test input for StaG-mwc on Pelle: two public paired-end vaginal metagenomes (PRJNA797778).
# Usage: export SBATCH_ACCOUNT=<project>; sbatch get_test_data.sbatch <output dir>
# --split-3 (default) writes only complete pairs to _1/_2; singletons go to <run>.fastq and are dropped.
set -e
mkdir -p "${1:?usage: sbatch get_test_data.sbatch <output dir>}"
OUT=$(cd "$1" && pwd)
module load SRA-Toolkit/3.2.1-gompi-2024a
cd "$TMPDIR"
for r in SRR17635670 SRR17635557; do
  fasterq-dump --split-3 -e 8 "$r"
  n1=$(( $(wc -l < ${r}_1.fastq) / 4 )); n2=$(( $(wc -l < ${r}_2.fastq) / 4 ))
  echo "$r R1=$n1 R2=$n2"
  [ "$n1" -eq "$n2" ] || { echo "pair count mismatch for $r" >&2; exit 1; }
  for m in 1 2; do gzip -c ${r}_${m}.fastq > $OUT/${r}_${m}.fastq.gz & done; wait
  rm -f ${r}*.fastq
done
ls -la $OUT
