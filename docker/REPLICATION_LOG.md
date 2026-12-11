---
venue: IROS
year: 2024
repo: AISLAB-sustech__Acoustic-Scene-Mapping
url: https://github.com/AISLAB-sustech/Acoustic-Scene-Mapping
commit: 6622db0
paper: "I-ASM: Iterative Acoustic Scene Mapping for Enhanced Robot Auditory Perception in Complex Indoor Environments"
languages: MATLAB
ros: none
upstream_docker: none
replication_files: Dockerfile, .dockerignore, docker/patch_sources.sh, docker/run_demo.sh, docker/run_online.sh, docker/ssl_check.m, docker/shims/{wrapToPi,readmatrix,writematrix,gobjects,interp1q,trackOSPAMetric}.m
base_image: ubuntu:24.04
gpu_required: "no"
data: "bundled (exp_data: 2 source arrangements, 71+40 six-channel 48 kHz recordings, poses, maps, DoA tables, authors' 50-run OSPA tables; ~300 MB)"
demo: ASM_offline.m (I-ASM particle filter / DBSCAN / implicit association) on both arrangements x {MVDR, GCC-PHAT} DoA tables, OSPA vs the authors' 50-run means; MBSS Locate SSL recomputing DoAs from 3 recordings per arrangement; optional ASM_online.m replay from raw audio
run_command: docker build --progress=plain -t osrr/aislab-sustech__acoustic-scene-mapping:demo . && docker run --rm --name osrr_iasm -v $PWD/out:/out osrr/aislab-sustech__acoustic-scene-mapping:demo
result: success
result_detail: "OSPA (1 run, seed 1) I/MVDR 0.207 m (paper 0.249), I/GCC-PHAT 0.332 (0.338), II/MVDR 0.161 (0.157), II/GCC-PHAT 0.255 (0.225); 10/12/10/9 sources detected of 10; SSL: GCC-PHAT DoAs identical to bundled tables, MVDR 43/48 within 2 deg; online replay (10 frames, from raw audio) 4 sources, loc 0.103 m"
fixes: Octave 8.4 + octave-statistics/io (+unzip for xlsx); Windows paths patched in run-time copies; arrangement == "I" -> strcmp (Octave char compare made arrangement II use arrangement I ground truth); trackOSPAMetric shim (OSPA + bundled munkres) incl. Octave's positional parsing of Name=value args; shims wrapToPi, readmatrix, writematrix, gobjects, interp1q; scatter 'b^' colour+marker split, "str"+num2str concat, InitialMagnification dropped; online endless loop bounded by ASM_MAXFILES
image_size: 1.2 GB
build_minutes: 3
work_minutes: 150
date: "2026-12-05"
---

## Summary

I-ASM is pure MATLAB (R2023-era syntax: `Name=value` arguments, string objects) plus the bundled
third-party MBSS Locate toolbox, with all experiment data in the repository. It was replicated in
GNU Octave 8.4 (Ubuntu 24.04) without editing any upstream file: `docker/patch_sources.sh` makes
Linux-path copies of the entry scripts/functions at run time, and `docker/shims/` provides the
MATLAB-toolbox functions (`trackOSPAMetric` from the Sensor Fusion & Tracking Toolbox, `wrapToPi`
from the Mapping Toolbox, `readmatrix`/`writematrix`, `gobjects`, `interp1q`). The default demo runs
the paper's offline evaluation (`ASM_offline.m`) for both source arrangements and both SSL methods
and reproduces the authors' OSPA errors within run-to-run noise (paper numbers are 50-run means
stored in `exp_data/*/OSPA/*_CA_WS.xlsx`); the SSL front end reproduces the bundled GCC-PHAT DoA
tables exactly. The online script (`ASM_online.m`) also runs end-to-end from raw audio.

## Repository

- `ASM_offline.m`, `ASM_online.m` — entry scripts (hard-coded arrangement/method, Windows paths, interactive figures; online is an endless file-watching loop).
- `functions/` — particle filter, DBSCAN, implicit association, merging, OSPA wrapper, SSL wrapper, munkres.
- `mbss_locate/v2.0` — Multichannel BSS Locate (INRIA) used for DoA estimation.
- `exp_data/arrangement_{I,II}` — audio, poses, map, DoA tables (MVDR, GCC-PHAT), authors' OSPA results (50 runs: CA = I-ASM, WS = weighted-sum baseline, WDP = without distance penalty).

## Steps

1. Base `ubuntu:24.04` + `octave` (8.4), `octave-statistics` (`pdist2`, `randsample`), `octave-io` (`xlsread`). First `readmatrix` shim call failed: `sh: unzip: not found ... xlsopen: file ... couldn't be unpacked` -> added `unzip zip`.
2. Paths: `addpath("functions\")`, `baseDir = ".\exp_data\"`, `addpath("mbss_locate\v2.0\...")` -> `sed` into `/work` copies; `ASM_offline_run.m` takes arrangement/method/seed from env, seeds `rand`/`randn`, saves the final figure to PNG and prints an `[asm] RESULT` line.
3. MBSS: `'interp1q' undefined` -> shim via `interp1(...,'linear')`. Afterwards `SSL.m` ran (MVDR ~35 s, GCC-PHAT ~7 s per recording).
4. First full offline run (II/MVDR) gave `OSPA 0.948 m, loc 0.948, card 0` although the cluster centres were visibly on sources. Debugging showed the ground truth printed was arrangement I's: in `loadExperimentData.m` `if arrangement == "I"` is a MATLAB string comparison, but in Octave `'II' == "I"` is the element-wise `[1 1]` -> true. Patched to `strcmp` in the copies (also in `ASM_online.m`).
5. Plotting: `__go_patch__: invalid value for color property "markeredgecolor" (value = b^)` -> split `'b^'`/`'rp'` into colour + marker; dropped `'InitialMagnification'`; default figure visibility off (gnuplot otherwise drew ASCII art to stdout); plotting wrapped in try/catch so it cannot abort a run.
6. `trackOSPAMetric` shim: OSPA (Schuhmacher et al.) with cutoff c, order p, `posabserr` distance, Hungarian assignment via the repo's `munkres.m`; returns total, localization and cardinality components (for p = 1 they sum). Found later that Octave 8 *parses* `trackOSPAMetric(Metric="OSPA", ..., CutoffDistance=c, ...)` as assignment expressions and passes only the values; the shim now accepts that positional form. (Offline uses c = 1, p = 1 = the shim defaults, so offline numbers were unaffected; the online script passes c = 1/resolution = 20 and needed the fix.)
7. Online: endless `while true` loop bounded by `ASM_MAXFILES`; staged a writable `exp_data` (symlinks) since the script writes `online/online_azEst_*.xlsx`; `writematrix` shim writes CSV text and `readmatrix` detects non-zip files and uses `dlmread`; `title("k = "+num2str(k))` (MATLAB string concat) -> `["k = " num2str(k)]`.
8. Runtime: the per-particle loop (~4200 particles, up to 2K filtering steps per round, 9-12 rounds) takes ~20-22 min per offline run in Octave; the 4 configurations run in parallel (`PAR=4`), so the default demo takes ~27 min incl. the SSL check.
9. Rebuilt with the final shims and re-ran the default demo and the online replay: offline results bit-identical to the first run (fixed seeds), `[demo] RESULT: PASS` again.

## Result

Default `docker run` (NRUNS=1, seed 1, 4 runs in parallel):

```
[demo] ---- offline OSPA summary (cutoff c=1 m, p=1), mean over runs ----
[demo] config        runs     OSPA      loc     card   detected ref_OSPA
[demo] I/MVDR           1    0.207    0.207    0.000       10.0    0.249
[demo] I/GCC-PHAT       1    0.332    0.165    0.167       12.0    0.338
[demo] II/MVDR          1    0.161    0.161    0.000       10.0    0.157
[demo] II/GCC-PHAT      1    0.255    0.155    0.100        9.0    0.225
[demo] SSL front end (MBSS Locate) on 3 recording(s)/arrangement vs bundled DoA tables
[ssl] arr=I  GCC-PHAT sub01.wav   computed=[-79  122    1   87] table=[-79  122    1   87] matched 4/4
[ssl] arr=II MVDR     sub01.wav   computed=[-32  37  10  25] table=[-33  33  24   1] matched 2/4
...
[ssl] SUMMARY recordings=12 DoAs=48 within_2deg=43 (89.6%) identical_rows=6
[demo] RESULT: PASS
```

Reference (`ref_OSPA`) = authors' mean over 50 runs (row 平均值 of `ospa_*_CA_WS.xlsx`); their
per-run OSPA values spread over roughly +-0.1 m, so all four single runs are within the authors'
distribution. The weighted-sum baseline (`ospa_ws`) is worse than I-ASM in every configuration
(0.50/0.49/0.44/0.35 m vs 0.21/0.33/0.16/0.25 m), as in the paper. Per-run logs also list the 9-12
estimated source positions; the final maps (`out/map_<arr>_<ssl>.png`) show estimates on all 10
loudspeakers for II/MVDR.

All six GCC-PHAT DoA rows recomputed from audio are identical to the bundled tables; MVDR rows match
on the dominant peaks but weaker 3rd/4th peaks sometimes differ (Octave vs MATLAB numerics in the
covariance inversion of MVDR, or a slightly different MBSS setting when the tables were produced).

Online replay (`run_online.sh II GCC-PHAT`, NFILES=10): SSL on 10 recordings -> DoA table, I-ASM
over K = 10 frames: 4 sources mapped after 10 of 40 stops (the robot has only seen
the first part of the corridor), OSPA localization component 0.103 m; OSPA row written to
`online/online_ospa_GCC-PHAT.xlsx` = `10, 12.103, 0.103, 12` (cardinality term = 20 m cutoff x 6
missing / 10, see notes). Mapping took 519 s in Octave.

## How to reproduce

```bash
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/AISLAB-sustech__Acoustic-Scene-Mapping.git
cd AISLAB-sustech__Acoustic-Scene-Mapping
docker build --progress=plain -t osrr/aislab-sustech__acoustic-scene-mapping:demo .
docker run --rm --name osrr_iasm -v $PWD/out:/out osrr/aislab-sustech__acoustic-scene-mapping:demo          # ~27 min
docker run --rm --name osrr_iasm -e NRUNS=3 -e PAR=12 -e SSL_FILES=all -v $PWD/out:/out osrr/aislab-sustech__acoustic-scene-mapping:demo
docker run --rm --name osrr_iasm -e NFILES=10 -v $PWD/out:/out osrr/aislab-sustech__acoustic-scene-mapping:demo /asm/docker/run_online.sh II GCC-PHAT
```

## Limitations / notes

- Only 1 run per configuration by default (Octave is ~20 min per run); the paper averages 50 runs. Seeds are fixed (`ASM_SEED`), so runs are reproducible but not identical to MATLAB's random streams.
- The OSPA metric is a re-implementation of MATLAB's `trackOSPAMetric` (LabelingError = 0, posabserr); verified on hand-made cases, not against MATLAB itself.
- The upstream `arrangement == "I"` check is correct in MATLAB; the Octave pitfall would silently give ~0.95 m OSPA for arrangement II if not patched.
- `ASM_online.m` processes every wav already present before mapping once; the replay therefore stages all NFILES recordings up front (no incremental feeder). Its OSPA uses `c = 1/resolution` = 20 m cutoff (upstream choice; offline uses 1 m), so its cardinality term is not comparable to the offline numbers.
- The WDP ablation (no distance penalty) needs editing a commented line in `particleFiltering.m`; not run.
- No GPU; CPU only.
