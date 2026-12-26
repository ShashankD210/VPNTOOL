#!/usr/bin/env python3
"""Send a minimal backup-failure event to an HTTPS webhook.

Install as /usr/local/sbin/vpntool-backup-alert. Configuration is supplied by
systemd from /etc/vpntool/backup-alert.env; never place credentials in Git.
"""
import json
import os
import sys
import urllib.error
import urllib.request


def main() -> int:
    if len(sys.argv) != 2 or not sys.argv[1].strip():
        print("usage: vpntool-backup-alert FAILED_UNIT", file=sys.stderr)
        return 2

    endpoint = os.environ.get("BACKUP_ALERT_WEBHOOK_URL", "").strip()
    if not endpoint.startswith("https://"):
        print("backup alert: HTTPS webhook is not configured", file=sys.stderr)
        return 2

    payload = json.dumps({
        "event": "vpntool_backup_failed",
        "failed_unit": sys.argv[1][:200],
        "host": os.uname().nodename[:200],
        "message": "A VPNTOOL backup or encrypted upload unit failed; inspect the host journal.",
    }).encode("utf-8")
    request = urllib.request.Request(
        endpoint,
        data=payload,
        headers={"Content-Type": "application/json", "User-Agent": "VPNTOOL-backup-alert/1"},
        method="POST",
    )
    timeout = float(os.environ.get("BACKUP_ALERT_TIMEOUT_SECONDS", "10"))
    if not 1 <= timeout <= 30:
        print("backup alert: timeout must be between 1 and 30 seconds", file=sys.stderr)
        return 2

    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            if not 200 <= response.status < 300:
                print(f"backup alert: webhook returned HTTP {response.status}", file=sys.stderr)
                return 1
    except (urllib.error.URLError, TimeoutError, ValueError) as exc:
        # Do not print the URL or request headers: the URL may contain a secret.
        reason = getattr(exc, "reason", "request failed")
        print(f"backup alert: delivery failed ({type(reason).__name__})", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
