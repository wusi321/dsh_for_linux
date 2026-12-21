#!/usr/bin/env python3
"""Restore POSIX modes that the Windows checkout cannot carry to the WSL build copy.

Git records files as 100644 or 100755. A drvfs rsync renders every entry as 0777, which must
never reach a .deb under /opt. This only touches git-tracked files and their parent directories.
"""
import os
import subprocess
import sys

root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.getcwd())
records = subprocess.check_output(["git", "-C", root, "ls-files", "-s", "-z"]).split(b"\0")
directories = {root}
changed = 0
for record in records:
    if not record:
        continue
    meta, path = record.split(b"\t", 1)
    mode = meta.split(b" ", 1)[0]
    name = os.fsdecode(path)
    full = os.path.join(root, name)
    parent = os.path.dirname(full)
    while parent and parent.startswith(root):
        directories.add(parent)
        if parent == root:
            break
        parent = os.path.dirname(parent)
    if mode == b"120000" or os.path.islink(full) or not os.path.exists(full):
        continue
    wanted = 0o755 if mode == b"100755" else 0o644
    if os.stat(full).st_mode & 0o777 != wanted:
        os.chmod(full, wanted)
        changed += 1
for directory in sorted(directories, key=len, reverse=True):
    if os.path.isdir(directory) and os.stat(directory).st_mode & 0o777 != 0o755:
        os.chmod(directory, 0o755)
        changed += 1
print(f"[dsh-deb] normalized modes for {len(records) - 1} tracked files ({changed} changes)")
