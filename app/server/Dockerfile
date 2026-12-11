FROM node:22-alpine

WORKDIR /app

COPY package*.json ./

RUN npm ci --omit=dev

COPY --chown=node:node . .

USER node

EXPOSE 5003

# Healthy once the API answers /api/health, so Compose can hold dependants
# (Nginx) until the server is actually listening.
HEALTHCHECK --interval=5s --timeout=3s --start-period=10s --retries=5 \
  CMD wget -qO /dev/null "http://localhost:${PORT:-5003}/api/health" || exit 1

# node directly, not npm: npm as PID 1 does not reliably pass on SIGTERM.
CMD ["node", "index.js"]
