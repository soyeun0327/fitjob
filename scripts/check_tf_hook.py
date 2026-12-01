"""Terraform 파일 수정 직후 검사 (하네스 3장, Phase 1).

Claude Code PostToolUse 훅이 표준 입력으로 넘기는 JSON에서 수정한 파일을 보고,
*.tf면 다음을 한다.
    1. terraform fmt <파일>        들여쓰기를 고친다(문법 오류가 있으면 실패)
    2. terraform validate          그 폴더에 .terraform/이 있을 때만(init 전에는 건너뛴다)

사용법 (저장소 루트에서, WSL):
    ... | wsl -e python3 scripts/check_tf_hook.py

문제가 있으면 표준 오류로 내고 종료 코드 2로 끝나 Claude가 바로 고치게 한다.
terraform이 없거나 저장소 밖 파일이면 아무것도 하지 않는다(종료 코드 0).
"""

from __future__ import annotations

import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def to_local(path: str) -> Path:
    """Windows 경로(C:\\...)를 WSL 경로(/mnt/c/...)로 바꾼다."""
    m = re.match(r"^([A-Za-z]):[\\/](.*)$", path)
    if m:
        return Path(f"/mnt/{m.group(1).lower()}/" + m.group(2).replace("\\", "/"))
    return Path(path)


def run(args: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(args, capture_output=True, text=True, timeout=50)


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    try:
        data = json.load(sys.stdin)
    except (json.JSONDecodeError, ValueError):
        return 0
    edited = (data.get("tool_input") or {}).get("file_path") or (data.get("tool_response") or {}).get("filePath") or ""
    if not str(edited).endswith(".tf") or shutil.which("terraform") is None:
        return 0
    path = to_local(str(edited)).resolve()
    try:
        rel = path.relative_to(ROOT)
    except ValueError:
        return 0
    if not path.exists():
        return 0

    fmt = run(["terraform", "fmt", "-no-color", str(path)])
    if fmt.returncode != 0:
        print(fmt.stderr.strip() or fmt.stdout.strip(), file=sys.stderr)
        print(f"terraform fmt 실패: {rel}. 위 문법 오류를 고친 뒤 다시 저장하라.", file=sys.stderr)
        return 2

    folder = path.parent
    if not (folder / ".terraform").is_dir():
        return 0
    val = run(["terraform", f"-chdir={folder}", "validate", "-no-color"])
    if val.returncode != 0:
        print(val.stderr.strip() or val.stdout.strip(), file=sys.stderr)
        print(f"terraform validate 실패: {rel.parent}. 위 오류를 고친 뒤 다시 저장하라.", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
