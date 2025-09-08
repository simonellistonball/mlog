# Optimized Development Container for mLog
FROM mcr.microsoft.com/devcontainers/typescript-node:22-bookworm

RUN apt-get update && apt-get install -y \
    git \
    curl \
    wget \
    vim \
    sudo \
    build-essential \
    python3 \
    python3-pip \
    postgresql-client \
    redis-tools \
    htop \
    net-tools \
    iputils-ping \
    dnsutils \
    jq \
    tree \
    bat \
    ripgrep \
    fd-find \
    exa \
    httpie \
    zsh \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN npm install -g \
    tsx \
    ts-node \
    nodemon \
    npm-check-updates \
    concurrently \
    wait-on \
    cross-env \
    dotenv-cli \
    @commitlint/cli \
    @commitlint/config-conventional \
    husky \
    lint-staged \
    prettier \
    eslint \
    typescript \
    @types/node


# Add Clause AI CLI
RUN npm install -g @anthropic-ai/claude-code

# Change default shell to zsh for node user
RUN chsh -s /bin/zsh node

# Set up workspace directory
RUN mkdir -p /workspace && chown -R node:node /workspace

# Pre-create volume mount points with correct permissions
RUN mkdir -p /workspace/node_modules \
    /workspace/backend/node_modules \
    /workspace/pwa/node_modules \
    /workspace/shared/node_modules \
    /workspace/tasks/node_modules \
    && chown -R node:node /workspace

# Switch to node user
USER node

# Configure zsh with oh-my-zsh plugins
RUN sed -i 's/plugins=(.*)/plugins=(git npm postgres)/' ~/.zshrc

# Set up shell configurations for both bash and zsh
RUN echo 'export PATH=$PATH:/workspace/node_modules/.bin' >> ~/.bashrc \
    && echo 'export PATH=$PATH:/workspace/backend/node_modules/.bin' >> ~/.bashrc \
    && echo 'export PATH=$PATH:/workspace/pwa/node_modules/.bin' >> ~/.bashrc \
    && echo 'export PATH=$PATH:/workspace/shared/node_modules/.bin' >> ~/.bashrc \
    && echo 'export PATH=$PATH:/workspace/node_modules/.bin' >> ~/.zshrc \
    && echo 'export PATH=$PATH:/workspace/backend/node_modules/.bin' >> ~/.zshrc \
    && echo 'export PATH=$PATH:/workspace/pwa/node_modules/.bin' >> ~/.zshrc \
    && echo 'export PATH=$PATH:/workspace/shared/node_modules/.bin' >> ~/.zshrc

# Configure git to handle workspace as safe directory
RUN git config --global --add safe.directory /workspace

# Set working directory
WORKDIR /workspace

# Keep container running
CMD ["sleep", "infinity"]