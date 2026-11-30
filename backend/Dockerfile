FROM node:24-slim

WORKDIR /app
ENV NODE_ENV=production

COPY package.json package-lock.json ./
RUN npm ci --omit=dev

COPY src ./src
COPY data/catalog ./data/catalog

# The database lives outside the image so it survives redeploys. Mount a
# volume here; it is a single SQLite file, so run one instance.
ENV DATABASE_PATH=/var/lib/namaste/app.db
RUN mkdir -p /var/lib/namaste && chown node:node /var/lib/namaste
VOLUME /var/lib/namaste

USER node
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=3s \
  CMD node -e "fetch('http://localhost:'+(process.env.PORT||3000)+'/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"
CMD ["node", "src/server.js"]
