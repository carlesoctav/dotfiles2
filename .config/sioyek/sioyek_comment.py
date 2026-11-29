#!/usr/bin/env python3
"""Manage Sioyek XML review comments for agy (mirrors nvim/lua/comment.lua)."""

import json
import shutil
import subprocess
import sys
import time
from pathlib import Path

BOOKS_DIR = Path("/home/carlesoctav/personal/books")
SCRIPT_PATH = Path(__file__).resolve()


def comments_root(doc_path: str) -> Path:
    p = Path(doc_path)
    if p.is_relative_to(BOOKS_DIR):
        return BOOKS_DIR / ".comments"
    return p.parent / ".comments"


def active_xml_path(comments_dir: Path) -> Path:
    comments_dir.mkdir(parents=True, exist_ok=True)
    marker = comments_dir / ".active"
    if marker.exists():
        candidate = Path(marker.read_text().strip())
        if candidate.parent == comments_dir:
            return candidate
    existing = sorted(comments_dir.glob("*.xml"))
    if existing:
        marker.write_text(str(existing[-1]))
        return existing[-1]
    return create_new_xml(comments_dir)


def create_new_xml(comments_dir: Path) -> Path:
    comments_dir.mkdir(parents=True, exist_ok=True)
    path = comments_dir / f"{time.strftime('%Y-%m-%d_%H-%M-%S')}.xml"
    (comments_dir / ".active").write_text(str(path))
    return path


def copy_clipboard(text: str) -> None:
    subprocess.run(["wl-copy"], input=text, text=True, check=True)


def flash_status(msg: str) -> None:
    subprocess.Popen(
        [
            "bash",
            "-c",
            'sioyek --execute-command set_status_string --execute-command-data "$1" >/dev/null 2>&1; '
            "sleep 2.5; sioyek --execute-command clear_status_string >/dev/null 2>&1",
            "_",
            msg,
        ],
        start_new_session=True,
    )


def format_block(doc_path: str, page: int, quote: str, comment: str, image_path: str | None) -> str:
    attrs = f'file="{doc_path}" page="{page}"'
    if image_path:
        attrs += f' image="{image_path}"'
    lines = ["<comments>", f"  <context {attrs}>"]
    if quote:
        lines.append(f"    <quote>{quote}</quote>")
    lines.extend(["  </context>", f'  <comment from="carlesoctav">{comment}</comment>', "</comments>"])
    return "\n".join(lines)


def cmd_add(data: dict) -> None:
    doc_path = data["document_path"]
    comments_dir = comments_root(doc_path)
    image_path = None
    if "tmp_image" in data:
        tmp_img = Path(data["tmp_image"])
        snaps_dir = comments_dir / "snaps"
        snaps_dir.mkdir(parents=True, exist_ok=True)
        dest_img = snaps_dir / f"{time.strftime('%Y-%m-%d_%H-%M-%S')}.png"
        shutil.move(str(tmp_img), str(dest_img))
        image_path = str(dest_img)

    block = format_block(
        doc_path,
        int(data["page"]),
        data["quote"].strip(),
        data["comment"].strip(),
        image_path,
    )
    xml_path = active_xml_path(comments_dir)
    existing = xml_path.read_text() if xml_path.exists() else ""
    xml_path.write_text(f"{existing}\n\n{block}" if existing else block)
    copy_clipboard(block)
    flash_status(f"Saved comment -> {xml_path.name}")


def cmd_yank(data: dict) -> None:
    comments_dir = comments_root(data["document_path"])
    xml_path = active_xml_path(comments_dir)
    if not xml_path.exists():
        flash_status(f"No comments yet in {xml_path.name}")
        return
    copy_clipboard(xml_path.read_text())
    flash_status(f"Copied {xml_path.name}")


def cmd_new(data: dict) -> None:
    comments_dir = comments_root(data["document_path"])
    xml_path = create_new_xml(comments_dir)
    flash_status(f"New comment file: {xml_path.name}")


def cmd_edit(data: dict) -> None:
    comments_dir = comments_root(data["document_path"])
    xml_path = active_xml_path(comments_dir)
    subprocess.Popen(["ghostty", "-e", "nvim", str(xml_path)], start_new_session=True)


def cmd_clean(data: dict) -> None:
    Path(data["tmp_image"]).unlink(missing_ok=True)


COMMANDS = {
    "add": cmd_add,
    "yank": cmd_yank,
    "new": cmd_new,
    "edit": cmd_edit,
    "clean": cmd_clean,
}

if __name__ == "__main__":
    action = sys.argv[1]
    payload = json.loads(bytes.fromhex(sys.argv[2]).decode("utf-8"))
    COMMANDS[action](payload)
