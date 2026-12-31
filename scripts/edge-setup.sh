#!/usr/bin/env bash
# One-command setup of the lab edge node (MX Linux / Debian): publishing, backups, idea hub AI, TV showcase, database mirror. Safe to run again.
# See docs/edge-node.md.
#   curl -fsSL https://raw.githubusercontent.com/berlogabob/openlabtwin/main/scripts/edge-setup.sh | bash
#   (or, from a clone:  scripts/edge-setup.sh [--dry-run])
set -euo pipefail
DRY=$([ "${1:-}" = "--dry-run" ] && echo 1 || echo 0)
REPO=git@github.com:berlogabob/openlabtwin.git
DIR=$HOME/openlabtwin
KEY=$HOME/.ssh/openlabtwin
run() { if [ "$DRY" = 1 ]; then echo "  would run: $*"; else "$@"; fi; }
step() { echo; echo "== $*"; }

step "1/10 packages (git, curl, openssh-server) and SSH at boot"
run sudo apt-get update -qq
run sudo apt-get install -y -qq git curl openssh-server cron logrotate
if command -v systemctl >/dev/null && [ -d /run/systemd/system ]; then run sudo systemctl enable --now ssh cron
else run sudo update-rc.d ssh enable; run sudo update-rc.d cron enable; run sudo service ssh start; run sudo service cron start; fi

step "2/10 uv"
command -v uv >/dev/null || [ -x "$HOME/.local/bin/uv" ] || run sh -c 'curl -LsSf https://astral.sh/uv/install.sh | sh'
export PATH="$HOME/.local/bin:$PATH"

step "3/10 deploy key (write access to this repo only)"
if [ ! -f "$KEY" ]; then run ssh-keygen -t ed25519 -f "$KEY" -N "" -C "lab edge node"; fi
# the IADE network blocks outgoing port 22: talk to GitHub over SSH on port 443 (ssh.github.com)
grep -q "IdentityFile $KEY" "$HOME/.ssh/config" 2>/dev/null || run sh -c "printf 'Host github.com\n  Hostname ssh.github.com\n  Port 443\n  User git\n  IdentityFile $KEY\n  StrictHostKeyChecking accept-new\n' >> '$HOME/.ssh/config'"
# ssh -T to GitHub always exits 1 (no shell), which pipefail would pass on: capture the greeting first, then look at it
if [ "$DRY" = 0 ] && ! { ssh -o StrictHostKeyChecking=accept-new -T git@github.com 2>&1 || true; } | grep -q "successfully authenticated"; then
  echo "Add this key at https://github.com/berlogabob/openlabtwin/settings/keys  (tick 'Allow write access'):"
  cat "$KEY.pub"; read -rp "Press Enter once it is added… " _ </dev/tty
fi

step "4/10 clone"
if [ -d "$DIR/.git" ]; then run git -C "$DIR" pull -q --rebase; else run git clone -q "$REPO" "$DIR"; fi
run git -C "$DIR" config user.name "lab edge node"
run git -C "$DIR" config user.email "lab-edge-node@users.noreply.github.com"

step "5/10 secrets (.env, mode 600)"
if [ ! -f "$DIR/.env" ]; then
  if [ "$DRY" = 1 ]; then echo "  would ask for the service role key and write $DIR/.env"
  else read -rsp "Supabase service role key (input hidden): " SK </dev/tty; echo
    umask 077; printf 'SUPABASE_URL=https://ukelqvkanfimiafnomex.supabase.co\nSUPABASE_SERVICE_KEY=%s\n' "$SK" > "$DIR/.env"; fi
fi

step "6/10 local AI for the idea hub (Ollama; ornith only with >= 16 GB RAM)"
command -v ollama >/dev/null || run sh -c 'curl -fsSL https://ollama.com/install.sh | sh'
if ! command -v systemctl >/dev/null || [ ! -d /run/systemd/system ]; then   # sysVinit: start Ollama from cron at boot
  OLLAMA_BOOT="@reboot ollama serve >> \$HOME/ollama.log 2>&1"
  pgrep -x ollama >/dev/null || run sh -c 'nohup ollama serve >> "$HOME/ollama.log" 2>&1 &'
fi
# wait until Ollama answers (a slow PC can take a while to start it)
if [ "$DRY" = 0 ]; then for _ in $(seq 1 30); do ollama list >/dev/null 2>&1 && break; sleep 2; done; fi
run ollama pull nomic-embed-text
RAM_GB=$(awk '/MemTotal/ {print int($2/1048576)}' /proc/meminfo 2>/dev/null || echo 0)
if [ "$RAM_GB" -ge 16 ]; then run ollama pull ornith-1.5:9b
else echo "  only ${RAM_GB} GB RAM: ornith (about 8 GB) won't fit comfortably. In $DIR/.env set IDEAS_MODEL to a small model"
     echo "  (e.g. IDEAS_MODEL=qwen2.5:3b after: ollama pull qwen2.5:3b) or OLLAMA_URL to a machine that runs ornith."; fi

step "7/10 first run (sync deps, scrape, export, push if changed, backup)"
run sh -c "cd '$DIR' && uv sync -q && scripts/publish.sh --scrape && set -a && . ./.env && set +a && uv run python scripts/backup.py && { uv run python scripts/ideas_ai.py || echo '  idea AI not reachable now; cron retries every hour'; }"

step "8/10 cron (publish every 30 min, scrape every 6 h, idea AI hourly, TV playlist every 5 min, twin feed a minute after it, backup, mirror and storage metrics nightly)"
CRON="*/30 * * * *  cd $DIR && scripts/publish.sh          >> \$HOME/publish.log 2>&1
45 */6 * * *  cd $DIR && scripts/publish.sh --scrape >> \$HOME/publish.log 2>&1
5 * * * *  cd $DIR && set -a && . ./.env && set +a && $HOME/.local/bin/uv run python scripts/ideas_ai.py >> \$HOME/ideas_ai.log 2>&1
*/5 * * * *  cd $DIR && set -a && . ./.env && set +a && $HOME/.local/bin/uv run python scripts/tv.py > /dev/null 2>> \$HOME/tv.log
1-59/5 * * * *  cd $DIR && set -a && . ./.env && set +a && $HOME/.local/bin/uv run python scripts/twin.py > /dev/null 2>> \$HOME/twin.log
30 3 * * *    cd $DIR && set -a && . ./.env && set +a && $HOME/.local/bin/uv run python scripts/backup.py >> \$HOME/backup.log 2>&1
45 3 * * *    cd $DIR && $HOME/.local/bin/uv run python scripts/mirror.py >> \$HOME/mirror.log 2>&1
0 4 * * *      cd $DIR && set -a && . ./.env && set +a && $HOME/.local/bin/uv run python scripts/storage_snapshot.py --out $HOME/storage_metrics.jsonl >> \$HOME/storage_metrics.log 2>&1${OLLAMA_BOOT:+
$OLLAMA_BOOT}"
if [ "$DRY" = 1 ]; then echo "  would install (replacing older openlabtwin lines):"; echo "$CRON" | sed 's/^/    /'
else { crontab -l 2>/dev/null | grep -v openlabtwin || true; echo "PATH=$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin"; echo "$CRON"; } \
  | awk '!seen[$0]++' | crontab -; crontab -l; fi

# copytruncate keeps long-running writers (including Ollama) on the same file.
LOGROTATE="\"$HOME/publish.log\" \"$HOME/ideas_ai.log\" \"$HOME/tv.log\" \"$HOME/twin.log\" \"$HOME/backup.log\" \"$HOME/mirror.log\" \"$HOME/storage_metrics.log\" \"$HOME/ollama.log\" \"$HOME/archive_ocr.log\" {
    su $USER $(id -gn)
    daily
    rotate 7
    compress
    delaycompress
    missingok
    notifempty
    copytruncate
}"
if [ "$DRY" = 1 ]; then echo "  would install /etc/logrotate.d/openlabtwin:"; echo "$LOGROTATE"
else printf '%s\n' "$LOGROTATE" | sudo tee /etc/logrotate.d/openlabtwin >/dev/null; fi

step "9/10 TV showcase (nginx serves http://<ip>/tv/, Samba shares ~/tv-media as smb://<ip>/tv)"
run sudo apt-get install -y -qq nginx-light samba ffmpeg
run mkdir -p "$HOME/tv-media" "$HOME/tv-out/qr" "$HOME/twin-out"
run chmod o+x "$HOME"   # nginx (www-data) may pass through home, and reads only what the site file names
run sh -c "sed 's#/home/TechLAB#$HOME#g' '$DIR/scripts/tv-nginx.conf' | sudo tee /etc/nginx/sites-available/tv >/dev/null"
run sudo ln -sf /etc/nginx/sites-available/tv /etc/nginx/sites-enabled/tv
run sudo rm -f /etc/nginx/sites-enabled/default
run sudo nginx -t
if command -v systemctl >/dev/null && [ -d /run/systemd/system ]; then run sudo systemctl enable --now nginx smbd; run sudo systemctl reload nginx
else run sudo service nginx reload; run sudo service smbd start; fi
if ! grep -q '^\[tv\]' /etc/samba/smb.conf 2>/dev/null; then
  run sh -c "printf '\n[tv]\n   path = $HOME/tv-media\n   valid users = $USER\n   read only = no\n   create mask = 0644\n   directory mask = 0755\n' | sudo tee -a /etc/samba/smb.conf >/dev/null"
  run sudo service smbd restart
fi
run mkdir -p "$HOME/archive/inbox" "$HOME/archive/originals" "$HOME/archive/copies"
if ! grep -q '^\[archive\]' /etc/samba/smb.conf 2>/dev/null; then  # loan sheet photos: smb://<ip>/archive (scripts/archive_ocr.py)
  run sh -c "printf '\n[archive]\n   path = $HOME/archive/inbox\n   valid users = $USER\n   read only = no\n   create mask = 0644\n   directory mask = 0755\n   veto files = /._*/.DS_Store/\n   delete veto files = yes\n' | sudo tee -a /etc/samba/smb.conf >/dev/null"
  run sudo service smbd restart
fi
if ! grep -q 'veto files = /._\*/.DS_Store/' /etc/samba/smb.conf 2>/dev/null; then  # no Mac litter (._name, .DS_Store) in the share
  run sudo sed -i '/^\[tv\]/a\   veto files = /._*/.DS_Store/\n   delete veto files = yes' /etc/samba/smb.conf
  run sudo service smbd restart
fi
if [ "$DRY" = 0 ] && ! sudo pdbedit -L 2>/dev/null | grep -q "^$USER:"; then
  echo "  Samba password for $USER (used to connect to smb://<ip>/tv):"; sudo smbpasswd -a "$USER" </dev/tty
fi
if command -v ufw >/dev/null; then for net in 192.168.1.0/24 10.208.16.0/23; do
  run sudo ufw allow from "$net" to any port 80 proto tcp; run sudo ufw allow from "$net" to any port 445 proto tcp; done; fi

step "10/10 read-only database mirror (local Postgres, localhost only, loaded nightly from the backup)"
run sudo apt-get install -y -qq postgresql
if command -v systemctl >/dev/null && [ -d /run/systemd/system ]; then run sudo systemctl enable --now postgresql
else run sudo update-rc.d postgresql enable; run sudo service postgresql start; fi
if [ "$DRY" = 0 ] && ! sudo -u postgres psql -tAc "select 1 from pg_roles where rolname = '$USER'" | grep -q 1; then
  run sudo -u postgres createuser --createdb "$USER"; fi
if [ "$DRY" = 0 ] && ! psql -lqt 2>/dev/null | cut -d'|' -f1 | grep -qw openlabtwin; then run createdb openlabtwin; fi
run sh -c "cd '$DIR' && uv run python scripts/mirror.py"

step "done: tail -f ~/publish.log   ·   ip: $(hostname -I 2>/dev/null | cut -d' ' -f1)"
