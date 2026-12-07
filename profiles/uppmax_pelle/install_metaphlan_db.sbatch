#!/bin/bash
#SBATCH -p pelle
#SBATCH -c 4
#SBATCH -t 06:00:00
#SBATCH -J mpa_vJun23_install
# MetaPhlAn DB for StaG-mwc on Pelle: mpa_vJun23_CHOCOPhlAnSGB_202403 (MetaPhlAn 4.1.1 / HUMAnN 3.9), ~33 GB.
# Usage: export SBATCH_ACCOUNT=<project>; sbatch install_metaphlan_db.sbatch /proj/<project>/stag-mwc/databases/metaphlan
# Not `metaphlan --install`: its download stalls on Pelle, and the Pelle MetaPhlAn module has no
# bowtie2 on PATH, so it discards the prebuilt indexes. Fetch, md5-check and unpack by hand.
set -euo pipefail
mkdir -p "${1:?usage: sbatch install_metaphlan_db.sbatch <target dir>}"
D=$(cd "$1" && pwd)
U=https://cmprod1.cibio.unitn.it/biobakery4/metaphlan_databases
IDX=mpa_vJun23_CHOCOPhlAnSGB_202403
IMG=docker://quay.io/biocontainers/metaphlan:4.1.1--pyhdfd78af_0
cd "$D"
for f in bowtie2_indexes/${IDX}_bt2.tar bowtie2_indexes/${IDX}_bt2.md5 ${IDX}.tar ${IDX}.md5; do
  for i in $(seq 1 50); do wget -q -c --timeout=60 --tries=3 $U/$f && break; echo "retry $f $i"; done
done
for t in ${IDX}_bt2 ${IDX}; do
  [ "$(md5sum $t.tar | cut -d' ' -f1)" = "$(cut -d' ' -f1 $t.md5)" ] || { echo "md5 mismatch $t.tar"; exit 1; }
  tar -xf $t.tar && rm $t.tar $t.md5
done
for b in ${IDX}_*.fna.bz2; do [ -e "$b" ] && bunzip2 -f "$b"; done
echo "$IDX" > mpa_latest
apptainer exec -B /proj,/gorilla $IMG bowtie2-inspect -n "$D/$IDX" | wc -l | sed 's/^/indexed sequences: /'
ls -la "$D"
