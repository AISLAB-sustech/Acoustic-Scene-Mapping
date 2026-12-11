#!/bin/bash
# Headless I-ASM demo (see Dockerfile header). Writes logs/figures to /out if mounted.
# Env: NRUNS (offline runs per configuration, different seeds), PAR (parallel octave processes),
#      SSL_FILES (recordings per arrangement for the SSL check, "all" or N, 0 to skip),
#      CONFIGS (default "I:MVDR I:GCC-PHAT II:MVDR II:GCC-PHAT")
set -o pipefail
NRUNS=${NRUNS:-1}; PAR=${PAR:-4}; SSL_FILES=${SSL_FILES:-3}
CONFIGS=${CONFIGS:-"I:MVDR I:GCC-PHAT II:MVDR II:GCC-PHAT"}
OUT=${OUT:-/out}; mkdir -p "$OUT"
/asm/docker/patch_sources.sh
cd /work

echo "[demo] Offline I-ASM (ASM_offline.m) on bundled data: configs=[$CONFIGS] runs/config=$NRUNS"
jobs_file=$(mktemp)
for c in $CONFIGS; do for s in $(seq 1 "$NRUNS"); do echo "${c%%:*} ${c##*:} $s"; done; done > "$jobs_file"
run_one() {
  local arr=$1 ssl=$2 seed=$3 fig=""
  [ "$seed" = 1 ] && fig="$OUT/map_${arr}_${ssl}.png"
  ASM_ARR=$arr ASM_SSL=$ssl ASM_SEED=$seed ASM_FIG=$fig \
    octave-cli -W --eval 'warning("off","all"); ASM_offline_run' > "$OUT/offline_${arr}_${ssl}_seed${seed}.log" 2>&1
  grep -E '^\[asm\] RESULT' "$OUT/offline_${arr}_${ssl}_seed${seed}.log" || echo "[asm] FAILED arr=$arr ssl=$ssl seed=$seed"
}
export -f run_one; export OUT
xargs -P "$PAR" -L 1 bash -c 'run_one "$@"' _ < "$jobs_file" | tee "$OUT/offline_results.txt"

# Reference: mean over 50 runs reported by the authors, row "平均值" of exp_data/*/OSPA/ospa_*_CA_WS.xlsx
declare -A REF=( [I:MVDR]=0.249 [I:GCC-PHAT]=0.338 [II:MVDR]=0.157 [II:GCC-PHAT]=0.225 )
fail=0
echo "[demo] ---- offline OSPA summary (cutoff c=1 m, p=1), mean over runs ----"
printf '[demo] %-12s %5s %8s %8s %8s %10s %8s\n' config runs OSPA loc card detected ref_OSPA
for c in $CONFIGS; do
  arr=${c%%:*}; ssl=${c##*:}
  line=$(grep -E "arr=$arr ssl=$ssl " "$OUT/offline_results.txt" | sed -E 's/.*detected=([0-9]+).*ospa=([0-9.]+) loc=([0-9.]+) card=([0-9.]+).*/\1 \2 \3 \4/' |
         awk '{n++; d+=$1; o+=$2; l+=$3; k+=$4} END {if(n) printf "%d %.3f %.3f %.3f %.1f", n, o/n, l/n, k/n, d/n; else print "0"}')
  read -r n o l k d <<< "$line"
  printf '[demo] %-12s %5s %8s %8s %8s %10s %8s\n' "$arr/$ssl" "$n" "$o" "$l" "$k" "$d" "${REF[$c]}"
  if [ "$n" != "$NRUNS" ]; then fail=1; continue; fi
  # PASS criterion: mean OSPA within 0.15 m of the authors' mean (OSPA is in [0,1] m here)
  awk -v o="$o" -v r="${REF[$c]}" 'BEGIN{exit !(o <= r + 0.15)}' || fail=1
done

if [ "$SSL_FILES" != 0 ]; then
  echo "[demo] SSL front end (MBSS Locate) on $SSL_FILES recording(s)/arrangement vs bundled DoA tables"
  SSL_FILES=$SSL_FILES SSL_METHODS=${SSL_METHODS:-MVDR,GCC-PHAT} octave-cli -W /asm/docker/ssl_check.m 2>&1 | grep '^\[ssl\]' | tee "$OUT/ssl_check.txt"
  pct=$(sed -nE 's/.*within_[0-9]+deg=[0-9]+ \(([0-9.]+)%\).*/\1/p' "$OUT/ssl_check.txt")
  awk -v p="${pct:-0}" 'BEGIN{exit !(p >= 80)}' || fail=1
fi

if [ $fail = 0 ]; then echo "[demo] RESULT: PASS"; else echo "[demo] RESULT: FAIL"; fi
exit $fail
