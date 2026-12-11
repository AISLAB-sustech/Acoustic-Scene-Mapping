#!/bin/bash
# Build a Linux-runnable working copy of the upstream MATLAB code in $WORK (default /work).
# Upstream files under /asm are never modified; only the copies are patched:
#   * Windows paths ("functions\", ".\exp_data\", "mbss_locate\v2.0\...") -> POSIX paths
#   * ASM_offline.m: arrangement / SSL method taken from env (ASM_ARR, ASM_SSL), seeded RNG,
#     final figure written to $OUT instead of an interactive window
#   * ASM_online.m: the endless "wait for new wav files" loop exits once all bundled wavs are processed
set -e
SRC=${SRC:-/asm}
WORK=${WORK:-/work}
mkdir -p "$WORK"
rm -rf "$WORK/functions" "$WORK/mbss_locate"
cp -r "$SRC/functions" "$SRC/mbss_locate" "$WORK/"
ln -sfn "$SRC/exp_data" "$WORK/exp_data"

# loadExperimentData.m: baseDir ".\exp_data\" -> "exp_data"; arrangement == "I" is a string
# comparison in MATLAB but an element-wise char comparison in Octave ('II' == "I" -> [1 1] -> true,
# i.e. arrangement II would be scored against arrangement I's ground truth) -> strcmp
sed -i -e 's#"\.\\exp_data\\"#"exp_data"#' -e 's#arrangement == "\(I*\)"#strcmp(arrangement, "\1")#' \
    "$WORK/functions/loadExperimentData.m"
# Octave scatter() does not accept a combined colour+marker spec ('b^', 'rp') -> split it
COMMON_SED=(-e "s#, *'b^', *'filled'#, 'b', '^', 'filled'#g" -e "s#, *'c^', *'filled'#, 'c', '^', 'filled'#g"
            -e "s#, *'rp', *'filled'#, 'r', 'p', 'filled'#g" -e 's#arrangement == "\(I*\)"#strcmp(arrangement, "\1")#'
            -e "s#, *'InitialMagnification', *[0-9]*##"
            -e 's#title("k = "+num2str(\([^)]*\)));#title(["k = " num2str(\1)]);#')  # MATLAB string "+" concat

# ASM_offline.m
sed -e 's#addpath("functions\\")#addpath("functions"); addpath("/asm/docker/shims"); pkg load statistics; pkg load io; rand("seed",0); s__=str2double(getenv("ASM_SEED")); rand("state",s__); randn("state",s__);#' \
    -e "s#loadExperimentData('II', 'MVDR')#loadExperimentData(getenv('ASM_ARR'), getenv('ASM_SSL'))#" \
    -e 's#^clc$#set(0, "defaultfigurevisible", "off");#' \
    -e 's#^close all$##' "${COMMON_SED[@]}" \
    -e 's#^%% Visualize ASM results#try % plotting (Octave graphics differences must not abort the run)#' \
    "$SRC/ASM_offline.m" > "$WORK/ASM_offline_run.m"
cat >> "$WORK/ASM_offline_run.m" <<'EOM'

%% --- appended by docker/patch_sources.sh: machine-readable result + figure ---
catch err__
  disp(['[asm] plotting skipped: ' err__.message]);
end
fprintf('[asm] RESULT arr=%s ssl=%s seed=%s detected=%d rounds=%d ospa=%.4f loc=%.4f card=%.4f ospa_ws=%.4f loc_ws=%.4f card_ws=%.4f time=%.1f\n', ...
    getenv('ASM_ARR'), getenv('ASM_SSL'), getenv('ASM_SEED'), I, roundCount, mapping_result, elapsedTime);
for i__ = 1:I
  fprintf('[asm]   source %2d estimate (m): x=%6.2f y=%6.2f\n', i__, detectedSourceFilters{i__}.State*resolution + origin(1:2));
end
if ~isempty(getenv('ASM_FIG'))
  print(gcf, getenv('ASM_FIG'), '-dpng', '-r100');
end
EOM

# ASM_online.m
sed -e 's#addpath("functions\\")#addpath("functions"); addpath("/asm/docker/shims"); pkg load statistics; pkg load io; s__=str2double(getenv("ASM_SEED")); rand("state",s__); randn("state",s__);#' \
    -e 's#addpath("mbss_locate\\v2.0\\localization_tools")#addpath("mbss_locate/v2.0/localization_tools")#' \
    -e 's#addpath("mbss_locate\\v2.0\\localization_tools\\pair_angular_meths");#addpath("mbss_locate/v2.0/localization_tools/pair_angular_meths");#' \
    -e 's#baseDir = "\.\\exp_data\\";#baseDir = "exp_data";#' \
    -e 's#^arrangement = "II";.*#arrangement = getenv("ASM_ARR");#' \
    -e 's#^SSLmethod = "GCC-PHAT";.*#SSLmethod = getenv("ASM_SSL");#' \
    -e 's#^clc$#set(0, "defaultfigurevisible", "off");#' \
    -e 's#^close all$##' "${COMMON_SED[@]}" \
    -e 's#^\(\s*\)disp(.waiting for the audio files ....)#\1if fileCounter >= str2double(getenv("ASM_MAXFILES")), break; end\n\1disp("waiting for the audio files ...")#' \
    "$SRC/ASM_online.m" > "$WORK/ASM_online_run.m"
