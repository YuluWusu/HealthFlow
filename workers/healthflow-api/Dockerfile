# Minimal container for testing, typechecking, and deploying healthflow-api
# without installing Node.js or Cloudflare CLI on the host machine.
FROM node:22-alpine

WORKDIR /app

# Install the official Cloudflare CLI (cf) globally inside the container only.
RUN npm install --global cf@latest && npm cache clean --force

COPY package.json tsconfig.json ./
RUN npm install --no-audit --no-fund && npm cache clean --force

COPY cloudflare.config.ts ./
COPY src ./src
COPY test ./test

CMD ["npm", "run", "check"]
