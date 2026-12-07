# The Pit's dedicated server (docs/WEB.md). Build from the repo root:
#   docker build -f deploy/Dockerfile -t pit-server .
FROM debian:bookworm-slim
ARG GODOT_VERSION=4.7.2
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip libfontconfig1 \
 && curl -fsSL -o /tmp/godot.zip https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip \
 && unzip /tmp/godot.zip -d /opt && mv /opt/Godot_v${GODOT_VERSION}-stable_linux.x86_64 /usr/local/bin/godot \
 && rm /tmp/godot.zip && apt-get purge -y curl unzip && apt-get autoremove -y && rm -rf /var/lib/apt/lists/*
RUN useradd -m pit
USER pit
WORKDIR /home/pit/game
COPY --chown=pit game/ ./
# Build the import cache once, so the server starts fast.
RUN godot --headless --path . --import || true
# The world is saved in user:// : keep it on a volume.
VOLUME /home/pit/.local/share/godot/app_userdata
EXPOSE 9003
CMD ["godot", "--headless", "--path", ".", "res://app/server.tscn", "--", "--port=9003", "--world=pit"]
