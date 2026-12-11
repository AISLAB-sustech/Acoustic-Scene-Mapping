# I-ASM (Iterative Acoustic Scene Mapping, IROS 2024) — MATLAB code run in GNU Octave 8.4.
#
# Build:   docker build --progress=plain -t osrr/aislab-sustech__acoustic-scene-mapping:demo .
#
# Default demo (headless, self-terminating): offline I-ASM on the bundled experiment data
# (arrangements I and II, MVDR and GCC-PHAT DoA tables), NRUNS runs each, OSPA errors vs the
# authors' reference values in exp_data/*/OSPA, plus the SSL front end (MBSS Locate) recomputing
# the DoA tables from a few of the bundled 6-channel recordings. Ends with "[demo] RESULT: PASS|FAIL".
#          docker run --rm --name osrr_iasm -v $PWD/out:/out osrr/aislab-sustech__acoustic-scene-mapping:demo
#          docker run --rm --name osrr_iasm -e NRUNS=3 -e PAR=12 -e SSL_FILES=all -v $PWD/out:/out osrr/aislab-sustech__acoustic-scene-mapping:demo
#
# Online I-ASM (ASM_online.m replay: SSL on each wav as it "arrives", then mapping after every new frame):
#          docker run --rm --name osrr_iasm -v $PWD/out:/out osrr/aislab-sustech__acoustic-scene-mapping:demo /asm/docker/run_online.sh II GCC-PHAT
#
# Upstream files are not modified: docker/patch_sources.sh makes Linux-path copies of the two
# entry scripts in /work at run time; MATLAB-only functions are provided by docker/shims.
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        octave octave-statistics octave-io unzip zip gnuplot-nox fonts-freefont-otf ghostscript \
    && rm -rf /var/lib/apt/lists/*

COPY . /asm
WORKDIR /asm
RUN chmod +x /asm/docker/*.sh

ENV NRUNS=1 PAR=4 SSL_FILES=3
CMD ["/asm/docker/run_demo.sh"]
