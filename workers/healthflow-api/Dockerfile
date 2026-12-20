# Minimal container for testing, typechecking, and deploying healthflow-api
# without installing Node.js or Cloudflare CLI on the host machine.
FROM node:22-slim

WORKDIR /app

# Install CA certificates (required by workerd TLS / cf dev / cf workers types)
# and the official Cloudflare CLI (cf) globally inside the container only.
RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates \
  && rm -rf /var/lib/apt/lists/* \
  && npm install --global cf@^1.2.0 \
  && npm cache clean --force

COPY package.json tsconfig.json ./
RUN npm install --no-audit --no-fund && npm cache clean --force

COPY cloudflare.config.ts ./
COPY src ./src
COPY test ./test
COPY scripts ./scripts

CMD ["npm", "run", "check"]
