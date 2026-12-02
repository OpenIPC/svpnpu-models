# The ATC toolchain image: Huawei's CANN toolkit from the Hi3516CV610 SDK's
# SVP_NNN_PC V5.0.2.3, which compiles for Hi3516CV610 and Hi3516CV608 and
# simulates their models on the PC. The installer is the vendor's and is not
# redistributable: scripts/sdk.sh unpacks it from $SVP_TOOLCHAIN into
# .cache/sdk, and it is copied in here only to be installed.
FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        python3 python3-pip python3-dev gcc g++ make libgl1 libglib2.0-0 \
        ca-certificates xz-utils && \
    rm -rf /var/lib/apt/lists/*
# What the toolkit's Python side imports; protobuf 3.19 as the PoC that
# proved this toolchain ran it.
# OpenCV and Pillow for render.py and calpng.py, which run here too.
RUN pip3 install --no-cache-dir numpy==1.26.4 protobuf==3.19.0 decorator sympy \
        attrs psutil scipy pyyaml pathlib2 six absl-py cffi requests \
        opencv-python-headless==4.8.1.78 pillow==10.4.0
COPY Ascend-cann-toolkit_6.10.t06spc020b023_linux.x86_64.run /tmp/cann.run
RUN USER=root /tmp/cann.run --install --quiet --install-path=/opt/ascend && \
    rm -f /tmp/cann.run
ENV CANN=/opt/ascend/ascend-toolkit/6.10.t06spc020b023/x86_64-linux
ENV DDK_PATH=$CANN \
    NPU_HOST_LIB=$CANN/acllib/lib32/stub \
    ASCEND_TOOLKIT_HOME=$CANN \
    ASCEND_OPP_PATH=$CANN/opp \
    PATH=$CANN/toolkit/bin:$CANN/atc/bin:$PATH \
    LD_LIBRARY_PATH=$CANN/toolkit/tools/sim/lib:$CANN/atc/lib64:$CANN/atc/third_party_lib \
    PYTHONPATH=$CANN/atc/python/site-packages:$CANN/toolkit/python/site-packages
