#!/usr/bin/env bash
set -euo pipefail

: "${WINDROSE_APPID:=4129620}"
: "${WINDROSE_BRANCH:=public}"
: "${SERVER_NAME:=Windrose Dedicated Server}"
: "${SERVER_PASSWORD:=}"
: "${INVITE_CODE:=}"
: "${MAX_PLAYERS:=4}"
: "${UPDATE_ON_START:=1}"
: "${VALIDATE:=0}"
: "${STEAM_USER:=}"
: "${STEAM_PASSWORD:=}"
: "${WINE_HEADLESS:=1}"
: "${P2P_PROXY_ADDRESS:=127.0.0.1}"
: "${USER_SELECTED_REGION:=}"
: "${USE_DIRECT_CONNECTION:=0}"
: "${DIRECT_CONNECTION_PORT:=7777}"
: "${DIRECT_CONNECTION_PROXY_ADDRESS:=0.0.0.0}"
: "${BACKUP_INTERVAL:=0}"
: "${BACKUP_KEEP:=7}"
: "${BACKUP_DIR:=$SERVER_DIR/backups}"
: "${AUTO_LOAD_BACKUP:=1}"

STEAMCMD="$STEAMCMD_DIR/steamcmd.sh"

log() { printf '[entry] %s\n' "$*"; }

run_steamcmd() {
    local login_args=("+login" "anonymous")
    if [[ -n "$STEAM_USER" && -n "$STEAM_PASSWORD" ]]; then
        log "Using Steam credentials for login ($STEAM_USER)"
        login_args=("+login" "$STEAM_USER" "$STEAM_PASSWORD")
    fi

    local validate_flag=""
    [[ "$VALIDATE" == "1" ]] && validate_flag="validate"

    local app_update_args=("+app_update" "$WINDROSE_APPID")
    if [[ "$WINDROSE_BRANCH" != "public" ]]; then
        log "Using Steam branch: $WINDROSE_BRANCH"
        app_update_args+=("-beta" "$WINDROSE_BRANCH")
    fi
    [[ -n "$validate_flag" ]] && app_update_args+=("$validate_flag")

    log "Updating Windrose dedicated server (app $WINDROSE_APPID, branch $WINDROSE_BRANCH)..."
    "$STEAMCMD" \
        +@sSteamCmdForcePlatformType windows \
        +force_install_dir "$SERVER_DIR" \
        "${login_args[@]}" \
        "${app_update_args[@]}" \
        +quit
}

if [[ "$UPDATE_ON_START" == "1" ]]; then
    run_steamcmd
fi

SERVER_JSON="$SERVER_DIR/R5/ServerDescription.json"
STRAY_JSON="$SERVER_DIR/ServerDescription.json"
[[ -f "$STRAY_JSON" ]] && rm -f "$STRAY_JSON"

is_password_protected=false
[[ -n "$SERVER_PASSWORD" ]] && is_password_protected=true

use_direct=false
[[ "$USE_DIRECT_CONNECTION" == "1" ]] && use_direct=true

auto_load_backup=true
[[ "$AUTO_LOAD_BACKUP" == "0" ]] && auto_load_backup=false

if [[ ! -f "$SERVER_JSON" ]]; then
    log "Generating R5/ServerDescription.json"
    mkdir -p "$(dirname "$SERVER_JSON")"
    cat > "$SERVER_JSON" <<EOF
{
    "Version": 1,
    "ServerDescription_Persistent": {
        "PersistentServerId": "",
        "InviteCode": "${INVITE_CODE}",
        "IsPasswordProtected": ${is_password_protected},
        "Password": "${SERVER_PASSWORD}",
        "ServerName": "${SERVER_NAME}",
        "WorldIslandId": "",
        "MaxPlayerCount": ${MAX_PLAYERS},
        "P2pProxyAddress": "${P2P_PROXY_ADDRESS}",
        "UserSelectedRegion": "${USER_SELECTED_REGION}",
        "UseDirectConnection": ${use_direct},
        "DirectConnectionServerAddress": "",
        "DirectConnectionServerPort": ${DIRECT_CONNECTION_PORT},
        "DirectConnectionProxyAddress": "${DIRECT_CONNECTION_PROXY_ADDRESS}",
        "AutoLoadLatestBackupIfHasBroken": ${auto_load_backup}
    }
}
EOF
else
    log "Patching R5/ServerDescription.json from env vars"
    tmp=$(mktemp)
    jq \
        --arg name "$SERVER_NAME" \
        --arg password "$SERVER_PASSWORD" \
        --argjson protected "$is_password_protected" \
        --argjson maxplayers "$MAX_PLAYERS" \
        --arg p2pproxy "$P2P_PROXY_ADDRESS" \
        --arg region "$USER_SELECTED_REGION" \
        --argjson direct "$use_direct" \
        --argjson directport "$DIRECT_CONNECTION_PORT" \
        --arg directproxy "$DIRECT_CONNECTION_PROXY_ADDRESS" \
        --argjson autoloadbackup "$auto_load_backup" \
        '.ServerDescription_Persistent.ServerName = $name
         | .ServerDescription_Persistent.Password = $password
         | .ServerDescription_Persistent.IsPasswordProtected = $protected
         | .ServerDescription_Persistent.MaxPlayerCount = $maxplayers
         | .ServerDescription_Persistent.P2pProxyAddress = $p2pproxy
         | .ServerDescription_Persistent.UserSelectedRegion = $region
         | .ServerDescription_Persistent.UseDirectConnection = $direct
         | .ServerDescription_Persistent.DirectConnectionServerPort = $directport
         | .ServerDescription_Persistent.DirectConnectionProxyAddress = $directproxy
         | .ServerDescription_Persistent.AutoLoadLatestBackupIfHasBroken = $autoloadbackup' \
        "$SERVER_JSON" > "$tmp" && mv "$tmp" "$SERVER_JSON"
fi

EXE="$SERVER_DIR/WindroseServer.exe"
if [[ ! -f "$EXE" ]]; then
    log "ERROR: $EXE not found after SteamCMD install"
    ls -la "$SERVER_DIR" >&2 || true
    exit 1
fi

cd "$SERVER_DIR"

BACKUP_PID=""
backup_loop() {
    local saves_dir="$SERVER_DIR/R5/Saved/SaveProfiles"
    mkdir -p "$BACKUP_DIR"
    while sleep "$BACKUP_INTERVAL"; do
        [[ -d "$saves_dir" ]] || continue
        local stamp
        stamp=$(date -u +%Y%m%dT%H%M%SZ)
        local out="$BACKUP_DIR/saves-${stamp}.tar.gz"
        log "Creating save backup: $out"
        if tar -czf "$out" -C "$SERVER_DIR/R5/Saved" SaveProfiles 2>/dev/null; then
            find "$BACKUP_DIR" -maxdepth 1 -name 'saves-*.tar.gz' -printf '%T@ %p\n' 2>/dev/null \
                | sort -rn | awk 'NR>'"$BACKUP_KEEP"' {print $2}' \
                | xargs -r rm -f
        else
            log "WARN: backup tar failed (server may be writing); will retry next cycle"
            rm -f "$out" 2>/dev/null || true
        fi
    done
}

if [[ "$BACKUP_INTERVAL" -gt 0 ]]; then
    log "Starting save backup loop (every ${BACKUP_INTERVAL}s, keep ${BACKUP_KEEP}, dir ${BACKUP_DIR})"
    backup_loop &
    BACKUP_PID=$!
fi

WINE_PID=""
shutdown() {
    log "Shutdown signal received, stopping server..."
    if [[ -n "$BACKUP_PID" ]] && kill -0 "$BACKUP_PID" 2>/dev/null; then
        kill -TERM "$BACKUP_PID" 2>/dev/null || true
    fi
    if [[ -n "$WINE_PID" ]] && kill -0 "$WINE_PID" 2>/dev/null; then
        kill -TERM "$WINE_PID" 2>/dev/null || true
        for _ in $(seq 1 30); do
            kill -0 "$WINE_PID" 2>/dev/null || break
            sleep 1
        done
    fi
    wineserver -k || true
    wait 2>/dev/null || true
    exit 0
}
trap shutdown SIGTERM SIGINT

log "Launching Windrose server..."
if [[ "$WINE_HEADLESS" == "1" ]]; then
    xvfb-run -a --server-args="-screen 0 1024x768x24" wine "$EXE" "$@" &
else
    wine "$EXE" "$@" &
fi
WINE_PID=$!
wait "$WINE_PID"
