#!/bin/sh

# the meshtastic protobuf schema files are GPLv3 licensed and can not be bundled in this MIT licensed
# project, so fetch them into src/external/protobufs (where mqtt.js looks by default) if missing.
# Pinned to the same meshtastic/protobufs commit as the production compose (docker/.env.example),
# set PROTOBUFS_REVISION to a full commit sha to use a different one.
PROTOBUFS_REVISION="${PROTOBUFS_REVISION:-95c5f8c1c4223bb27faa81417b90560037f8ad31}"

if [ ! -f "src/external/protobufs/meshtastic/mqtt.proto" ]; then
    case "$PROTOBUFS_REVISION" in
        *[!0-9a-f]*|'') echo "Invalid PROTOBUFS_REVISION, expected a full commit sha" >&2; exit 1 ;;
    esac

    echo "Fetching Meshtastic protobufs ${PROTOBUFS_REVISION}"
    mkdir -p src/external/protobufs
    wget -q -O /tmp/meshtastic-protobufs.tar.gz \
        "https://github.com/meshtastic/protobufs/archive/${PROTOBUFS_REVISION}.tar.gz"
    tar -xzf /tmp/meshtastic-protobufs.tar.gz -C src/external/protobufs --strip-components=1
    rm /tmp/meshtastic-protobufs.tar.gz
fi

echo "Running migrations"
npx prisma migrate dev

# purge nodes unheard for 7 days by default (same cutoff the map uses for neighbour lines), unless
# MQTT_OPTS already sets its own value - mqtt.js rejects the same option being passed twice
case "$MQTT_OPTS" in
    *--purge-nodes-unheard-for-seconds*) ;;
    *) MQTT_OPTS="--purge-nodes-unheard-for-seconds 604800 ${MQTT_OPTS}" ;;
esac

echo "Starting mqtt listener"
exec node src/mqtt.js ${MQTT_OPTS}
