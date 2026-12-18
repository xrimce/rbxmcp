#!/bin/zsh
# Grant StarDesk all TCC permissions in both TCC databases, then restart tccd.
# Run as your normal user (the script sudo's internally) or via sudo:
#   /Volumes/devbox/grant-stardesk-tcc.sh [optional path to StarDesk.app]
# Requires SIP disabled (direct TCC.db writes are SIP-protected otherwise).
# Backups are written to /Volumes/devbox/tcc-backups/<timestamp>/ before any change.
# Grants every TCC service known to this macOS (extracted from tccd itself) to
# StarDesk's signed components: com.stardesk (GUI), com.stardesk.agent (service),
# com.stardesk.daemon, com.stardesk.server, com.stardesk.helper (XPC), both as
# code-identity clients (with csreq) and as executable-path clients. The updater
# (com.stardesk.updater) is deliberately not granted. Does not launch StarDesk;
# the agent/daemon launchd jobs are re-bootstrapped only if they were loaded
# (with plists in place) before the script stopped them.
set -euo pipefail
export PATH="/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

SYS_DB="/Library/Application Support/com.apple.TCC/TCC.db"
BACKUP_DIR="/Volumes/devbox/tcc-backups/$(date +%Y%m%d-%H%M%S)"

# --- who is the logged-in user? (works run as user or via sudo/root) ---
if [ "$(id -u)" -ne 0 ]; then
  TARGET_USER="$(id -un)"
else
  if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
    TARGET_USER="$SUDO_USER"
  else
    TARGET_USER="$(stat -f %Su /dev/console 2>/dev/null || echo root)"
  fi
fi
TARGET_UID="$(id -u "$TARGET_USER")"
echo "Target user: $TARGET_USER (uid $TARGET_UID)"

case "$(uname -s)" in Darwin) ;; *) echo "error: macOS only" >&2; exit 1;; esac
if ! csrutil status 2>/dev/null | grep -q 'status: disabled'; then
  echo "error: SIP is enabled; direct TCC.db writes require SIP disabled (csrutil disable in Recovery)" >&2
  exit 1
fi
command -v python3 >/dev/null && command -v sqlite3 >/dev/null || { echo "error: python3/sqlite3 required" >&2; exit 1; }

# --- locate StarDesk.app (argument, /Applications, devbox symlink, devbox archive) ---
APP="${1:-}"
if [ -z "$APP" ]; then
  for cand in "/Applications/StarDesk.app" "/Volumes/devbox/StarDesk.app" "/Volumes/devbox/StarDesk-data/Applications/StarDesk.app"; do
    [ -d "$cand" ] && { APP="$cand"; break; }
  done
fi
[ -n "$APP" ] && [ -d "$APP" ] || { echo "error: StarDesk.app not found (looked in /Applications and /Volumes/devbox; pass its path as \$1)" >&2; exit 1; }
[ -f "$SYS_DB" ] || { echo "error: system TCC.db not found at $SYS_DB" >&2; exit 1; }

BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
REAL_APP="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$APP")"
echo "App:    $APP ($BUNDLE)"
echo "Real:   $REAL_APP"

COMPONENTS=(
  "Contents/MacOS/StarDesk"
  "Contents/MacOS/StarDeskService"
  "Contents/MacOS/StarDeskDaemon"
  "Contents/Helpers/StarDeskServer"
  "Contents/XPCServices/StarDeskHelper.xpc/Contents/MacOS/StarDeskHelper"
)

# --- locate the logged-in user's TCC.db (protected container, hidden from ~/Library) ---
find_user_db() {
  local pid db_path f
  pid="$(pgrep -u "$TARGET_UID" -x tccd 2>/dev/null | head -n 1 || true)"
  if [ -n "$pid" ]; then
    db_path="$(sudo lsof -a -p "$pid" -F n 2>/dev/null | sed -n 's/^n\(.*\/com\.apple\.TCC\/TCC\.db\)$/\1/p' | head -n 1 || true)"
    if [ -n "$db_path" ] && [ -f "$db_path" ]; then echo "$db_path"; return; fi
  fi
  for f in /private/var/containers/Data/ProtectedSystem/*/Data/Library/Application\ Support/com.apple.TCC/TCC.db; do
    [ -f "$f" ] || continue
    [ "$(stat -f %u "$f")" = "$TARGET_UID" ] && { echo "$f"; return; }
  done
}
USER_DB="$(find_user_db || true)"
[ "$USER_DB" = "$SYS_DB" ] && USER_DB=""
[ -n "$USER_DB" ] && echo "User DB:  $USER_DB" || echo "warning: user TCC.db not found; granting system DB only"

[ "$(id -u)" -ne 0 ] && sudo -v || true

# --- stop StarDesk so tccd/app caches cannot overwrite the edits ---
AGENT_WAS_LOADED=0; DAEMON_WAS_LOADED=0
if launchctl list 2>/dev/null | grep -q "com.stardesk.agent"; then
  AGENT_WAS_LOADED=1
  launchctl bootout "gui/$TARGET_UID/com.stardesk.agent" 2>/dev/null || launchctl stop "com.stardesk.agent" 2>/dev/null || true
fi
if sudo launchctl list 2>/dev/null | grep -q "com.stardesk.daemon"; then
  DAEMON_WAS_LOADED=1
  sudo launchctl bootout "system/com.stardesk.daemon" 2>/dev/null || true
fi
sleep 1
for base in "$APP" "$REAL_APP"; do
  for rel in "${COMPONENTS[@]}"; do
    pkill -f "$base/$rel" 2>/dev/null || true
  done
done
sleep 1

# --- backup both DBs ---
mkdir -p "$BACKUP_DIR"
sudo sqlite3 "$SYS_DB" ".backup '$BACKUP_DIR/TCC-system.db'"
sudo sqlite3 "/Library/Application Support/com.apple.TCC/REG.db" ".backup '$BACKUP_DIR/REG-system.db'" 2>/dev/null || true
[ -n "$USER_DB" ] && sudo sqlite3 "$USER_DB" ".backup '$BACKUP_DIR/TCC-user.db'" || true
sudo chown -R "${TARGET_UID}:staff" "$BACKUP_DIR" 2>/dev/null || true
echo "Backup: $BACKUP_DIR"

# --- grant: insert auth_value=2 rows for every service, reusing each client's
#     existing csreq from the DBs when present, otherwise extracting the embedded
#     designated-requirement blob from that executable's code signature. All csreqs are resolved before
#     any write; the script aborts untouched if one cannot be obtained. ---
user_db_arg="${USER_DB:-}"
sudo python3 - "$BUNDLE" "$APP" "$REAL_APP" "$SYS_DB" "$user_db_arg" "${COMPONENTS[@]}" <<'PY'
import sqlite3, subprocess, re, sys, os, tempfile

bundle, app_path, real_app, sys_db = sys.argv[1:5]
user_dbs = [d for d in sys.argv[5:] if d.endswith("TCC.db")]
rels = [a for a in sys.argv[5:] if not a.endswith("TCC.db")]
dbs = list(dict.fromkeys([sys_db] + user_dbs))
print("DBs:", dbs)

out = subprocess.run(
    ["strings", "/System/Library/PrivateFrameworks/TCC.framework/Support/tccd"],
    capture_output=True, text=True, check=True).stdout
services = sorted({m for m in re.findall(r"^kTCCService[A-Za-z0-9]+$", out, re.M)
                   if m not in ("kTCCService", "kTCCServiceAll")})
if "kTCCServiceLocalNetwork" not in services:
    services.append("kTCCServiceLocalNetwork")
    services.sort()
print(f"{len(services)} services")

def code_identifier(exe):
    r = subprocess.run(["codesign", "-dv", exe], capture_output=True, text=True)
    m = re.search(r"^Identifier=(.+)$", r.stdout + r.stderr, re.M)
    return m.group(1).strip() if m else None

def embedded_csreq(exe):
    # Extract the designated-requirement blob (CSMAGIC_REQUIREMENT, fade0c00)
    # from the executable's code-signature superblob (slot 2). Verified on
    # com.stardesk: byte-identical to the csreq tccd itself stored in TCC.db.
    # (The `csreq -r` tool route rejects StarDesk's designated requirements.)
    import struct
    try:
        with open(exe, "rb") as fh:
            data = fh.read()
    except OSError:
        return None
    found = []
    def scan(buf):
        if len(buf) < 4:
            return
        if struct.unpack_from(">I", buf, 0)[0] == 0xCAFEBABE:  # fat binary
            nfat = struct.unpack_from(">I", buf, 4)[0]
            for i in range(nfat):
                off, size = struct.unpack_from(">II", buf, 8 + i * 20 + 8)
                scan(buf[off:off + size])
            return
        en = "<" if struct.unpack_from("<I", buf, 0)[0] in (0xFEEDFACE, 0xFEEDFACF) else ">"
        is64 = struct.unpack_from(en + "I", buf, 0)[0] == 0xFEEDFACF
        ncmds = struct.unpack_from(en + "I", buf, 16)[0]
        off = 32 if is64 else 28
        sig = None
        for _ in range(ncmds):
            if off + 8 > len(buf):
                break
            cmd, cmdsize = struct.unpack_from(en + "II", buf, off)
            if cmd == 0x1D:  # LC_CODE_SIGNATURE
                sig = struct.unpack_from(en + "II", buf, off + 8)
            off += cmdsize
        if not sig:
            return
        sb = buf[sig[0]:sig[0] + sig[1]]
        if len(sb) < 12 or struct.unpack_from(">I", sb, 0)[0] != 0xFADE0CC0:
            return
        count = struct.unpack_from(">I", sb, 8)[0]
        for i in range(count):
            typ, offset = struct.unpack_from(">II", sb, 12 + i * 8)
            if typ != 2 or offset + 8 > len(sb):  # slot 2 = requirements
                continue
            bm, bl = struct.unpack_from(">II", sb, offset)
            if bm != 0xFADE0C01:  # CSMAGIC_REQUIREMENTS collection
                continue
            coll = sb[offset:offset + bl]
            idx = coll.find(b"\xfa\xde\x0c\x00")
            if idx >= 0 and idx + 8 <= len(coll):
                ilen = struct.unpack_from(">I", coll, idx + 4)[0]
                if 0 < ilen <= len(coll) - idx:
                    found.append(coll[idx:idx + ilen])
    scan(data)
    uniq = set(found)
    return uniq.pop() if len(uniq) == 1 else None

def existing_csreq(client):
    for db in dbs:
        try:
            con = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
            try:
                for svc in ("kTCCServiceScreenCapture", None):
                    if svc:
                        row = con.execute("SELECT csreq FROM access WHERE client=? AND service=?",
                                          (client, svc)).fetchone()
                    else:
                        row = con.execute("SELECT csreq FROM access WHERE client=? AND csreq IS NOT NULL LIMIT 1",
                                          (client,)).fetchone()
                    if row and row[0]:
                        return row[0]
            finally:
                con.close()
        except sqlite3.Error:
            continue
    return None

# components: identifier clients (with csreq) + executable-path clients (no csreq)
clients = {}   # identifier -> csreq blob
paths = set()  # executable paths for client_type=1
for rel in rels:
    exe = os.path.join(app_path, rel)
    if not os.path.exists(exe):
        exe = os.path.join(real_app, rel)
    if not os.path.exists(exe):
        sys.exit(f"ERROR: component executable not found: {rel}")
    ident = code_identifier(exe)
    if not ident:
        sys.exit(f"ERROR: could not read code identifier for {exe}")
    paths.add(os.path.join(app_path, rel))
    paths.add(os.path.join(real_app, rel))
    if ident not in clients:
        clients[ident] = existing_csreq(ident) or embedded_csreq(exe)
        if not clients[ident]:
            sys.exit(f"ERROR: could not obtain/generate a csreq for {ident} ({exe}); aborting before changes")
        print(f"client {ident}: csreq {len(clients[ident])} bytes")
if bundle not in clients:
    sys.exit(f"ERROR: main bundle {bundle} not among component identifiers {sorted(clients)}; aborting")
print("clients:", sorted(clients))
print("path clients:", len(paths))

targets = {"com.apple.systemevents", "com.apple.finder", "com.apple.Safari", "com.apple.Terminal"}
for db in dbs:
    con = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
    try:
        for (t,) in con.execute(
                "SELECT DISTINCT indirect_object_identifier FROM access "
                "WHERE service='kTCCServiceAppleEvents' AND indirect_object_identifier!='UNUSED'"):
            targets.add(t)
    except sqlite3.Error:
        pass
    finally:
        con.close()
print("AppleEvents targets:", sorted(targets))

for db in dbs:
    con = sqlite3.connect(db)
    try:
        cur = con.cursor()
        cur.execute("BEGIN IMMEDIATE")
        sql = ("INSERT OR REPLACE INTO access "
               "(service, client, client_type, auth_value, auth_reason, auth_version, "
               " csreq, policy_id, indirect_object_identifier_type, "
               " indirect_object_identifier, flags) "
               "VALUES (?, ?, ?, 2, 4, 1, ?, NULL, NULL, ?, 0)")
        n = 0
        for svc in services:
            for ident, blob in clients.items():
                cur.execute(sql, (svc, ident, 0, blob, "UNUSED")); n += 1
            for p in sorted(paths):
                cur.execute(sql, (svc, p, 1, None, "UNUSED")); n += 1
            if svc == "kTCCServiceAppleEvents":
                for t in sorted(targets):
                    for ident, blob in clients.items():
                        cur.execute(sql, (svc, ident, 0, blob, t)); n += 1
                    for p in sorted(paths):
                        cur.execute(sql, (svc, p, 1, None, t)); n += 1
        con.commit()
        for ident in sorted(clients):
            cnt, distinct = con.execute(
                "SELECT count(*), count(DISTINCT service) FROM access WHERE client=? AND auth_value=2",
                (ident,)).fetchone()
            sc = con.execute("SELECT auth_value FROM access WHERE client=? AND service='kTCCServiceScreenCapture'",
                             (ident,)).fetchone()
            print(f"{db}: {ident}: distinct_services={distinct} ScreenCapture={sc[0] if sc else 'MISSING'}")
            if not sc or sc[0] != 2:
                sys.exit(f"ERROR: ScreenCapture grant not in effect in {db} for {ident}")
        print(f"{db}: wrote {n} rows")
    finally:
        con.close()
print("GRANT OK")
PY

# --- restart tccd (SIGTERM is ignored; -9 forces reload from DB) ---
sudo killall -9 tccd 2>/dev/null || sudo pkill -9 -x tccd 2>/dev/null || true
for _ in {1..10}; do pgrep -x tccd >/dev/null 2>&1 && break; sleep 1; done

# --- restore launchd jobs only if they were loaded before and plists are in place ---
if [ "$AGENT_WAS_LOADED" -eq 1 ] && [ -f "/Library/LaunchAgents/com.stardesk.agent.plist" ]; then
  launchctl bootstrap "gui/$TARGET_UID" "/Library/LaunchAgents/com.stardesk.agent.plist" 2>/dev/null || true
fi
if [ "$DAEMON_WAS_LOADED" -eq 1 ] && [ -f "/Library/LaunchDaemons/com.stardesk.daemon.plist" ]; then
  sudo launchctl bootstrap "system" "/Library/LaunchDaemons/com.stardesk.daemon.plist" 2>/dev/null || true
fi

echo "--- verify ---"
for id_client in "$BUNDLE" "com.stardesk.agent" "com.stardesk.daemon" "com.stardesk.server" "com.stardesk.helper"; do
  for db in "$SYS_DB" ${USER_DB:+"$USER_DB"}; do
    sudo sqlite3 "$db" "SELECT '$id_client', '$db', count(DISTINCT service), sum(auth_value=2)
                        FROM access WHERE client='$id_client';"
  done
done
echo "Done. Backup at $BACKUP_DIR"
echo "StarDesk was not launched by this script; start it manually when ready."
