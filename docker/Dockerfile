FROM node:22-bookworm-slim

ARG CLAUDE_CODE_VERSION=latest

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
      bash \
      ca-certificates \
      curl \
      fzf \
      git \
      jq \
      util-linux \
    && rm -rf /var/lib/apt/lists/* \
    && npm install --global "@anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}"

COPY --chmod=755 claude-switcher /usr/local/bin/claude-switcher
COPY --chmod=755 claude-switcher /opt/claude-switcher/claude-switcher
COPY tests /opt/claude-switcher/tests

RUN chmod 755 /opt/claude-switcher/tests/test.sh \
    /opt/claude-switcher/tests/fake-bin/curl \
    && mkdir -p /workspace \
    && chown node:node /workspace

USER node
ENV HOME=/home/node
ENV DISABLE_AUTOUPDATER=1
WORKDIR /workspace

CMD ["bash"]
