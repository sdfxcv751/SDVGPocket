# Official Ubuntu 24.04 amd64 image. Compiles sources only; no secrets or artifacts.
FROM ubuntu@sha256:2cdbdced2e493da98397988c0b9d4da21e8d4e4294a9bda51ee17d2df95e246a
RUN apt-get -qq update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends autoconf python3 python-is-python3 unzip zip systemtap-sdt-dev libxtst-dev libasound2-dev libelf-dev libfontconfig1-dev libx11-dev libxext-dev libxrandr-dev libxrender-dev libxt-dev g++ pkg-config wget curl git make ca-certificates && rm -rf /var/lib/apt/lists/*
WORKDIR /output
