#!/usr/bin/env python3
"""Static regression checks for the example backup systemd units."""
from configparser import ConfigParser
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
UNITS = ROOT / "ops" / "systemd"

EXPECTED = {
    "vpn-backup": {
        "script": "${VPNTOOL_ROOT}/vpn-stack/scripts/backup-vpn.sh",
        "timer": "*-*-* 02:15:00",
    },
    "intake-backup": {
        "script": "${VPNTOOL_ROOT}/bbp-vdp-program/intake-tool/scripts/backup-intake-db.sh",
        "timer": "*-*-* 02:45:00",
    },
}

REQUIRED_SERVICE_SETTINGS = {
    "type": "oneshot",
    "user": "root",
    "umask": "0077",
    "nonewprivileges": "true",
    "protectsystem": "full",
    "protecthome": "read-only",
    "privatedevices": "true",
    "privatetmp": "true",
    "protectkerneltunables": "true",
    "protectkernelmodules": "true",
    "protectcontrolgroups": "true",
    "lockpersonality": "true",
    "restrictrealtime": "true",
    "restrictsuidsgid": "true",
}


def parse_unit(path: Path) -> ConfigParser:
    parser = ConfigParser(interpolation=None, strict=False, delimiters=("=",))
    parser.optionxform = str.lower
    with path.open(encoding="utf-8") as unit_file:
        parser.read_file(unit_file)
    return parser


def main() -> None:
    for name, expected in EXPECTED.items():
        service = parse_unit(UNITS / f"{name}.service.example")
        timer = parse_unit(UNITS / f"{name}.timer.example")

        assert service.has_section("Unit"), f"{name}: missing [Unit]"
        assert service["Unit"].get("onfailure") == f"backup-alert@{name}.service"
        assert service.has_section("Service"), f"{name}: missing [Service]"
        settings = service["Service"]
        for key, value in REQUIRED_SERVICE_SETTINGS.items():
            assert settings.get(key) == value, (
                f"{name}: expected {key}={value}, got {settings.get(key)!r}"
            )

        assert settings.get("environmentfile") == f"/etc/vpntool/{name}.env"
        assert settings.get("execstart", "").endswith(expected["script"])
        post = settings.get("execstartpost", "")
        assert "${BACKUP_DIR}" in post and "${RCLONE_REMOTE}" in post
        assert "upload-encrypted-backups.sh" in post

        assert timer.has_section("Timer"), f"{name}: missing [Timer]"
        timer_settings = timer["Timer"]
        assert timer_settings.get("oncalendar") == expected["timer"]
        assert timer_settings.get("persistent") == "true"
        assert timer_settings.get("unit") == f"{name}.service"

    alert = parse_unit(UNITS / "backup-alert@.service.example")
    assert alert.has_section("Service"), "backup alert handler missing [Service]"
    alert_settings = alert["Service"]
    assert alert_settings.get("type") == "oneshot"
    assert "logger" in alert_settings.get("execstart", "")
    assert "backup-alert" in alert_settings.get("execstart", "")
    assert alert_settings.get("execstartpost", "").startswith("-/usr/local/sbin/")

    print("Backup systemd unit examples passed static validation.")


if __name__ == "__main__":
    main()
