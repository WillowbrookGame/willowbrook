FROM node:24-bookworm-slim
WORKDIR /app
COPY LICENSE LICENSING.md ./

# Only the authored server tree and the external game data resources it reads.
COPY --chown=node:node game/network/browser/ game/network/browser/
COPY --chown=node:node tools/mainland_m2/ tools/mainland_m2/
COPY --chown=node:node tools/mainland_m3a/ tools/mainland_m3a/
COPY --chown=node:node tools/island_i1/ tools/island_i1/
COPY --chown=node:node game/scavenger/spots.json game/scavenger/spots.json
COPY --chown=node:node game/vehicles/side_driveways.json game/vehicles/side_driveways.json
COPY --chown=node:node game/park/mow_rules.json game/park/mow_rules.json
COPY --chown=node:node game/bank/coin_rounds.json game/bank/coin_rounds.json
COPY --chown=node:node game/starlight/chart.json game/starlight/chart.json
COPY --chown=node:node game/balloon_climb/star_decks.json game/balloon_climb/star_rules.json game/balloon_climb/
COPY --chown=node:node deploy/*.mjs deploy/
RUN mkdir -p /var/lib/willowbrook-family-desk-container /web && \
    chown node:node /var/lib/willowbrook-family-desk-container && \
    chmod 0700 /var/lib/willowbrook-family-desk-container

USER node
STOPSIGNAL SIGINT
ENTRYPOINT ["node", "/app/deploy/start-container.mjs"]
