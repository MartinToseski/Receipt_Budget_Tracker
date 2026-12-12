import os
from pathlib import Path
import shutil
import subprocess
import sys
import threading
import time

from django.conf import settings
from django.contrib.staticfiles.management.commands.runserver import (
    Command as StaticFilesRunserver,
)


PORT_MAPPING = "tcp:8000"


def find_adb():
    sdk_roots = [os.getenv("ANDROID_HOME"), os.getenv("ANDROID_SDK_ROOT")]
    if local_app_data := os.getenv("LOCALAPPDATA"):
        sdk_roots.append(Path(local_app_data) / "Android" / "Sdk")

    for root in filter(None, sdk_roots):
        executable = Path(root) / "platform-tools" / "adb.exe"
        if executable.is_file():
            return executable
    return shutil.which("adb.exe")


def restore_forwarding(adb):
    def run_adb(*args):
        return subprocess.run(
            [adb, "-d", "reverse", *args],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=3,
            creationflags=subprocess.CREATE_NO_WINDOW,
        )

    try:
        mappings = run_adb("--list")
        # ADB reports an error while the phone is disconnected or unauthorized.
        if mappings.returncode != 0:
            return False
        if any(
            line.split()[-2:] == [PORT_MAPPING, PORT_MAPPING]
            for line in mappings.stdout.splitlines()
        ):
            return False
        return run_adb(PORT_MAPPING, PORT_MAPPING).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


class Command(StaticFilesRunserver):
    def on_bind(self, server_port):
        super().on_bind(server_port)
        if sys.platform == "win32" and settings.DEBUG and int(server_port) == 8000:
            if adb := find_adb():
                threading.Thread(
                    target=self._maintain_android_forwarding,
                    args=(adb,),
                    name="android-usb-forwarding",
                    daemon=True,
                ).start()

    def _maintain_android_forwarding(self, adb):
        while True:
            if restore_forwarding(adb):
                self.stdout.write("Android USB forwarding is ready on port 8000.")
            time.sleep(3)
