"""Check generated rotation policy without running setup. Run: uv run python tests/test_edge_setup.py"""
import re
import shlex
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parent.parent
setup = (root / "scripts/edge-setup.sh").read_text()
# Evaluate only the policy assignment: no setup command or system writes are executed.
assignment = setup[setup.index('LOGROTATE='):setup.index('if [ "$DRY" = 1 ]; then echo "  would install /etc/logrotate')]
policy = subprocess.check_output(['bash', '-c', 'HOME=/tmp/example; USER=example; ' + assignment + '\nprintf "%s" "$LOGROTATE"'], text=True)
paths, options = policy.split('{', 1)
logs = {Path(p).name for p in shlex.split(paths)}
cron = setup[setup.index('CRON='):setup.index('if [ "$DRY" = 1 ]; then echo "  would install (replacing')]
assert set(re.findall(r'HOME/([a-z_]+\.log)', cron)) <= logs
assert 'scripts/archive_ocr.py' not in cron
assert {'daily', 'rotate 7', 'compress', 'delaycompress', 'missingok', 'notifempty', 'copytruncate'} <= {line.strip() for line in options.splitlines()}
assert all(p.startswith('/tmp/example/') for p in shlex.split(paths))
print('ok')
