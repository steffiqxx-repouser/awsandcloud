#!/bin/bash
set -euo pipefail

cat > /usr/local/sbin/ec2-memory-check.sh <<'CHECK_SCRIPT'
#!/bin/bash
set -euo pipefail

read -r total_kb available_kb < <(
  awk '
    /^MemTotal:/     { total = $2 }
    /^MemAvailable:/ { available = $2 }
    END {
      if (!total || !available) exit 1
      print total, available
    }
  ' /proc/meminfo
)

used_kb=$((total_kb - available_kb))
used_percent=$((used_kb * 100 / total_kb))
timestamp=$(date --iso-8601=seconds)
threshold=80

if (( used_percent >= threshold )); then
  message="ALERT: memory usage is ${used_percent}% (threshold ${threshold}%)"
else
  message="OK: memory usage is ${used_percent}% (threshold ${threshold}%)"
fi

printf '%s %s; used=%s MiB, available=%s MiB, total=%s MiB\n' \
  "$timestamp" "$message" \
  "$((used_kb / 1024))" "$((available_kb / 1024))" "$((total_kb / 1024))" \
  | tee -a /var/log/ec2-memory-check.log
CHECK_SCRIPT
chmod 0755 /usr/local/sbin/ec2-memory-check.sh

cat > /etc/systemd/system/ec2-memory-check.service <<'SERVICE'
[Unit]
Description=Check EC2 instance memory usage

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/ec2-memory-check.sh
SERVICE

cat > /etc/systemd/system/ec2-memory-check.timer <<'TIMER'
[Unit]
Description=Run EC2 memory check every seven days of uptime

[Timer]
OnBootSec=7d
OnUnitActiveSec=7d
Unit=ec2-memory-check.service

[Install]
WantedBy=timers.target
TIMER

systemctl daemon-reload
systemctl enable --now ec2-memory-check.timer
