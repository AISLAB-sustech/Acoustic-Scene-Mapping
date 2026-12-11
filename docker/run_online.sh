#!/bin/bash
# Replay of ASM_online.m: the first NFILES recordings of an arrangement are staged in a writable
# exp_data copy (symlinks), ASM_online.m runs SSL (MBSS Locate) on every wav, appends the DoA rows
# to online/online_azEst_<method>.xlsx (CSV text via the writematrix shim), runs I-ASM and writes
# the OSPA row; the patched loop exits once all staged files are processed.
# Usage: run_online.sh [I|II] [MVDR|GCC-PHAT]     Env: NFILES (default all), ASM_SEED (default 1)
set -e
ARR=${1:-II}; SSL=${2:-GCC-PHAT}; export OUT=${OUT:-/out}; mkdir -p "$OUT"
/asm/docker/patch_sources.sh
cd /work
rm -f exp_data; d=exp_data/arrangement_$ARR; mkdir -p "$d/audio" "$d/online"
ln -s /asm/exp_data/arrangement_$ARR/pose "$d/pose"; ln -s /asm/exp_data/arrangement_$ARR/map "$d/map"
n=0
for f in $(ls /asm/exp_data/arrangement_$ARR/audio/*.wav | sort); do
  n=$((n+1)); [ -n "$NFILES" ] && [ $n -gt "$NFILES" ] && break
  ln -s "$f" "$d/audio/"
done
NF=$(ls "$d/audio" | wc -l)
echo "[online] arrangement $ARR, $SSL, $NF recordings staged"
ASM_ARR=$ARR ASM_SSL=$SSL ASM_SEED=${ASM_SEED:-1} ASM_MAXFILES=$NF \
  octave-cli -W --eval 'warning("off","all"); ASM_online_run; print(gcf, [getenv("OUT") "/online_map.png"], "-dpng");' 2>&1 \
  | grep -v -E '^(Block|Input signal|Elaps|Src|Az\.|El\.|\s*$)' | tee "$OUT/online_${ARR}_${SSL}.log"
cp "$d/online/"* "$OUT/" 2>/dev/null || true
echo "[online] DoA table: $(wc -l < "$d/online/online_azEst_$SSL.xlsx") rows; OSPA row(s):"; cat "$d/online/online_ospa_$SSL.xlsx"
