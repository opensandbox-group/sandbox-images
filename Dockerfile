# syntax=docker/dockerfile:1
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.


ARG BASE_IMAGE=opensandbox/code-interpreter-base:latest
FROM ${BASE_IMAGE}

LABEL org.opencontainers.image.source="https://github.com/opensandbox-group/sandbox-images" \
      org.opencontainers.image.url="https://github.com/opensandbox-group/sandbox-images" \
      org.opencontainers.image.documentation="https://github.com/opensandbox-group/sandbox-images#readme" \
      org.opencontainers.image.vendor="OpenSandbox" \
      org.opencontainers.image.licenses="Apache-2.0" \
      org.opencontainers.image.title="OpenSandbox Code Interpreter" \
      org.opencontainers.image.description="Multi-language Code Interpreter sandbox environment with Jupyter kernels for OpenSandbox."

ARG TARGETARCH
# Optional Ubuntu mirror host for restricted build networks (e.g.
# mirrors.aliyun.com); empty keeps existing APT sources untouched.
ARG APT_MIRROR=
ARG CLONE3_WORKAROUND_VERSION=1.0.0
ARG CLONE3_WORKAROUND_DOWNLOAD_BASE=https://github.com/AkihiroSuda/clone3-workaround/releases/download
# From the signed SHA256SUMS of v1.0.0.
ARG CLONE3_WORKAROUND_SHA256_AMD64=c2c45ca59ac8033b9e52cd59896e0d2acec82468efbf5a0f668deedb862795d5
ARG IJAVA_VERSION=1.3.0
ARG IJAVA_DOWNLOAD_BASE=https://github.com/SpencerPark/IJava/releases/download
ARG IJAVA_SHA256=484cc62579cb77510b0f0c78283f043794396d8ae9d76a8f2ab5d7368ec246b2

# Prebuilt binary from https://github.com/AkihiroSuda/clone3-workaround/releases/tag/v1.0.0 (amd64 only).
# The binary is linked against libseccomp (runtime package libseccomp2 on Ubuntu).
RUN set -euxo pipefail; \
    if [ -n "${APT_MIRROR}" ]; then \
        sources=(); \
        for source in /etc/apt/sources.list /etc/apt/sources.list.d/*.sources; do \
            if [ -f "${source}" ]; then sources+=("${source}"); fi; \
        done; \
        if [ "${#sources[@]}" -eq 0 ]; then \
            echo "APT_MIRROR requires a supported APT source file" >&2; exit 1; \
        fi; \
        sed -i "s|://archive\.ubuntu\.com/|://${APT_MIRROR}/|g; s|://security\.ubuntu\.com/|://${APT_MIRROR}/|g; s|://ports\.ubuntu\.com/|://${APT_MIRROR}/|g" "${sources[@]}"; \
    fi; \
    ARCH_TAG="${TARGETARCH:-$(dpkg --print-architecture)}"; \
    if [ "${ARCH_TAG}" = "amd64" ]; then \
        apt-get update; \
        apt-get install -y --no-install-recommends libseccomp2; \
        rm -rf /var/lib/apt/lists/*; \
        curl -fsSL --retry 3 -o /tmp/clone3-workaround \
            "${CLONE3_WORKAROUND_DOWNLOAD_BASE}/v${CLONE3_WORKAROUND_VERSION}/clone3-workaround.x86_64"; \
        echo "${CLONE3_WORKAROUND_SHA256_AMD64}  /tmp/clone3-workaround" | sha256sum -c -; \
        install -m 0755 /tmp/clone3-workaround /usr/local/bin/clone3-workaround; \
        rm -f /tmp/clone3-workaround; \
    else \
        echo "Skipping clone3-workaround: upstream provides amd64/x86_64 binary only (TARGETARCH=${ARCH_TAG})"; \
    fi

# Install Python kernels
RUN set -euo pipefail \
    && echo "Setting up ipykernel for Python 3.10, 3.11, 3.12, 3.13, 3.14" \
    && versions=("3.10" "3.11" "3.12" "3.13" "3.14") \
    && for version in "${versions[@]}"; do \
        echo "Setting up ipykernel for Python $version" \
        && . /opt/code-interpreter/code-interpreter-env.sh python $version \
        && python3 --version \
        && python3 -m pip install ipykernel jupyter bash_kernel --break-system-packages; \
    done \
    && echo "Setting up ipykernel complete"

# Install Java kernel
RUN set -euo pipefail \
    && echo "Setting up IJava kernel" \
    && curl -fsSL --retry 3 "${IJAVA_DOWNLOAD_BASE}/v${IJAVA_VERSION}/ijava-${IJAVA_VERSION}.zip" -o /tmp/ijava.zip \
    && echo "${IJAVA_SHA256}  /tmp/ijava.zip" | sha256sum -c - \
    && mkdir -p /opt/ijava \
    && unzip -o /tmp/ijava.zip -d /opt/ijava \
    && rm -f /tmp/ijava.zip \
    && echo "Setting up IJava kernel done"

# Install tslab for Node.js versions
RUN set -euo pipefail \
    && echo "Setting up tslab kernel" \
    && versions=("18" "20" "22") \
    && for version in "${versions[@]}"; do \
        echo "Setting up tslab for Node $version" \
        && . /opt/code-interpreter/code-interpreter-env.sh node $version \
        && node --version \
        && npm --version \
        && npm install -g tslab; \
    done \
    && echo "Setting up tslab kernel done"

# Install Go tooling for gonb
RUN set -euo pipefail \
    && echo "Setting up gonb" \
    && versions=("1.25" "1.24" "1.23") \
    && for version in "${versions[@]}"; do \
        echo "Setting up gonb for Go $version" \
        && . /opt/code-interpreter/code-interpreter-env.sh go $version \
        && go version \
        && go install github.com/janpfeifer/gonb@latest \
        && go install golang.org/x/tools/cmd/goimports@latest \
        && go install golang.org/x/tools/gopls@latest; \
    done \
    && echo "Setting up gonb done"

ENV JUPYTER_HOST=http://127.0.0.1:44771 \
    JUPYTER_PORT=44771 \
    PYTHON_VERSION=3.14 \
    NODE_VERSION=22 \
    GO_VERSION=1.25 \
    JAVA_VERSION=21

COPY scripts/code-interpreter.sh /opt/code-interpreter/code-interpreter.sh
COPY scripts/jupyter_notebook_config.py /opt/code-interpreter/
RUN chmod +x /opt/code-interpreter/code-interpreter.sh

WORKDIR /workspace
ENTRYPOINT ["/opt/code-interpreter/code-interpreter.sh"]
