#!/usr/bin/env python3
"""Create, inspect, check, and archive per-task working memory."""

from __future__ import annotations

import argparse
import re
import shutil
import sys
from datetime import datetime
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent
TASKS = ROOT / "docs" / "tasks"
ACTIVE = TASKS / "active"
ARCHIVE = TASKS / "archive"
STATUSES = {"planning", "in_progress", "blocked", "review", "done"}
SLUG = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")

for stream in (sys.stdout, sys.stderr):
    if hasattr(stream, "reconfigure"):
        stream.reconfigure(encoding="utf-8")


def fail(message: str) -> int:
    print(f"错误：{message}", file=sys.stderr)
    return 1


def task_id(slug: str) -> str:
    return f"{datetime.now():%Y-%m-%d}-{slug}"


def find_task(identifier: str) -> Path | None:
    for base in (ACTIVE, ARCHIVE):
        exact = base / identifier
        if exact.is_dir():
            return exact
        matches = sorted(path for path in base.glob(f"*{identifier}*") if path.is_dir())
        if len(matches) == 1:
            return matches[0]
        if len(matches) > 1:
            names = "、".join(path.name for path in matches)
            raise ValueError(f"任务 ID 不唯一：{names}")
    return None


def read_front_matter(path: Path) -> dict[str, str]:
    lines = path.read_text(encoding="utf-8").splitlines()
    if not lines or lines[0].strip() != "---":
        return {}
    result: dict[str, str] = {}
    for line in lines[1:]:
        if line.strip() == "---":
            break
        if ":" in line:
            key, value = line.split(":", 1)
            result[key.strip()] = value.strip()
    return result


def first_heading(path: Path) -> str:
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("# "):
            return line[2:].strip()
    return ""


def new_task(args: argparse.Namespace) -> int:
    if not SLUG.fullmatch(args.slug):
        return fail("slug 只能包含小写英文字母、数字和单个连字符，例如 daily-run。")
    identifier = task_id(args.slug)
    destination = ACTIVE / identifier
    if destination.exists() or (ARCHIVE / identifier).exists():
        return fail(f"任务 {identifier} 已存在。")
    destination.mkdir(parents=True)
    now = datetime.now()
    acceptance = args.accept or ["待补：写出用户可观察的验收结果。"]
    acceptance_text = "\n".join(f"{index}. {item}" for index, item in enumerate(acceptance, 1))
    brief = f"""# {args.title}

## 用户要的结果

{args.goal}

## 验收标准

{acceptance_text}

## 明确不做

- 待补：列出容易顺手扩张、但不属于这次结果的内容。

## 约束与已知风险

- 待补：从用户要求、现有实现和兼容性中提炼。
"""
    state = f"""---
id: {identifier}
status: planning
updated: {now:%Y-%m-%d}
---

# 当前快照

任务已建立，尚未开始实现。下一步先核对实际代码与用户要求。

## 已验证事实

- 尚无实现或行为经过验证。

## 已做决定

- 尚无。

## 下一步

1. 阅读 brief 和相关代码，确认真实入口及第一个可独立验证的切片。

## 阻塞与待确认

- 无。

## 工作集

- `docs/tasks/active/{identifier}/brief.md`

## 验收对照

- 尚未验证。

## 最近验证

- 尚未运行验证。
"""
    log = f"""# 工作日志

> 只追加。恢复任务时默认只读最近 40 行；完整历史需要查证时再搜。

## {now:%Y-%m-%d %H:%M} | 建立任务

- 结果：创建 brief、state 和日志。
- 验证：未运行。
- 下一步：确认范围与第一个可验证切片。
"""
    (destination / "brief.md").write_text(brief, encoding="utf-8", newline="\n")
    (destination / "state.md").write_text(state, encoding="utf-8", newline="\n")
    (destination / "log.md").write_text(log, encoding="utf-8", newline="\n")
    print(destination.relative_to(ROOT))
    print(f"任务 ID：{identifier}")
    return 0


def list_tasks(_: argparse.Namespace) -> int:
    found = False
    for title, base in (("进行中", ACTIVE), ("已归档", ARCHIVE)):
        rows = []
        for folder in sorted(path for path in base.iterdir() if path.is_dir()):
            state = folder / "state.md"
            brief = folder / "brief.md"
            if not state.is_file() or not brief.is_file():
                rows.append((folder.name, "invalid", "-", "缺少 brief.md 或 state.md"))
                continue
            fields = read_front_matter(state)
            rows.append((folder.name, fields.get("status", "?"), fields.get("updated", "?"), first_heading(brief)))
        if rows:
            found = True
            print(f"{title}：")
            for identifier, status, updated, heading in rows:
                print(f"  {identifier}  [{status}]  {updated}  {heading}")
    if not found:
        print("还没有任务。用 python tools/workflow.py new ... 建立第一个。")
    return 0


def resume_task(args: argparse.Namespace) -> int:
    try:
        folder = find_task(args.identifier)
    except ValueError as error:
        return fail(str(error))
    if folder is None:
        return fail(f"找不到任务：{args.identifier}")
    for name in ("brief.md", "state.md"):
        path = folder / name
        if not path.is_file():
            return fail(f"任务缺少 {name}：{folder.name}")
        print(f"\n===== {name} =====\n")
        print(path.read_text(encoding="utf-8").rstrip())
    log = folder / "log.md"
    print("\n===== log.md（最近 40 行）=====\n")
    if log.is_file():
        print("\n".join(log.read_text(encoding="utf-8").splitlines()[-40:]))
    else:
        print("（没有日志）")
    return 0


def check_task(args: argparse.Namespace) -> int:
    try:
        folder = find_task(args.identifier)
    except ValueError as error:
        return fail(str(error))
    if folder is None:
        return fail(f"找不到任务：{args.identifier}")
    errors: list[str] = []
    warnings: list[str] = []
    expected = {"brief.md": 100, "state.md": 140}
    contents: dict[str, str] = {}
    for name, limit in expected.items():
        path = folder / name
        if not path.is_file():
            errors.append(f"缺少 {name}")
            continue
        content = path.read_text(encoding="utf-8")
        contents[name] = content
        line_count = len(content.splitlines())
        if line_count > limit:
            warnings.append(f"{name} 有 {line_count} 行，建议压到 {limit} 行以内；旧过程移到 log.md")
        markers = [marker for marker in ("待补", "待定义") if marker in content]
        for marker in markers:
            warnings.append(f"{name} 还含有“{marker}”")
    log = folder / "log.md"
    if not log.is_file():
        errors.append("缺少 log.md")
    if "brief.md" in contents:
        if not first_heading(folder / "brief.md"):
            errors.append("brief.md 缺少一级标题")
        for heading in ("## 用户要的结果", "## 验收标准", "## 明确不做"):
            if heading not in contents["brief.md"]:
                errors.append(f"brief.md 缺少“{heading}”")
    if "state.md" in contents:
        fields = read_front_matter(folder / "state.md")
        if fields.get("id") != folder.name:
            errors.append("state.md 的 id 与目录名不一致")
        status = fields.get("status", "")
        if status not in STATUSES:
            errors.append(f"state.md 的 status 必须是：{', '.join(sorted(STATUSES))}")
        if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", fields.get("updated", "")):
            errors.append("state.md 的 updated 必须是 YYYY-MM-DD")
        for heading in ("## 下一步", "## 最近验证"):
            if heading not in contents["state.md"]:
                errors.append(f"state.md 缺少“{heading}”")
        unfinished_markers = ("尚无实现或行为经过验证", "尚未验证", "尚未运行验证", "还没有验证")
        if status == "done" and any(marker in contents["state.md"] for marker in unfinished_markers):
            errors.append("状态是 done，但 state.md 仍记录未验证")
    print(f"检查 {folder.name}")
    for warning in warnings:
        print(f"  提醒：{warning}")
    for error in errors:
        print(f"  错误：{error}")
    if errors:
        print(f"未通过：{len(errors)} 个错误，{len(warnings)} 个提醒")
        return 1
    print(f"结构检查通过；{len(warnings)} 个提醒。它不能代替行为验证。")
    return 0


def close_task(args: argparse.Namespace) -> int:
    try:
        folder = find_task(args.identifier)
    except ValueError as error:
        return fail(str(error))
    if folder is None:
        return fail(f"找不到任务：{args.identifier}")
    if folder.parent == ARCHIVE:
        return fail(f"任务已经归档：{folder.name}")
    if check_task(args) != 0:
        return fail("先修正检查错误再归档。")
    state = read_front_matter(folder / "state.md")
    if state.get("status") != "done":
        return fail("只有 state.md 的 status 为 done 才能归档；未完成项需要先写清结果或用户豁免。")
    destination = ARCHIVE / folder.name
    if destination.exists():
        return fail(f"归档目录已存在同名任务：{destination.name}")
    ARCHIVE.mkdir(parents=True, exist_ok=True)
    shutil.move(str(folder), str(destination))
    print(f"已归档：{destination.relative_to(ROOT)}")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="LAST ENCORE 长任务记录工具")
    commands = parser.add_subparsers(dest="command", required=True)
    create = commands.add_parser("new", help="建立任务")
    create.add_argument("slug", help="小写英文短名，例如 daily-run")
    create.add_argument("--title", required=True, help="任务标题")
    create.add_argument("--goal", required=True, help="用户要的结果")
    create.add_argument("--accept", action="append", help="一条验收标准，可重复")
    create.set_defaults(handler=new_task)
    listing = commands.add_parser("list", help="列出进行中和已归档任务")
    listing.set_defaults(handler=list_tasks)
    resume = commands.add_parser("resume", help="打印恢复任务所需的最小内容")
    resume.add_argument("identifier", help="任务 ID 或唯一的一段")
    resume.set_defaults(handler=resume_task)
    check = commands.add_parser("check", help="检查任务记录是否完整、短小")
    check.add_argument("identifier", help="任务 ID 或唯一的一段")
    check.set_defaults(handler=check_task)
    close = commands.add_parser("close", help="归档标记为 done 的任务")
    close.add_argument("identifier", help="任务 ID 或唯一的一段")
    close.set_defaults(handler=close_task)
    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()
    return args.handler(args)


if __name__ == "__main__":
    sys.exit(main())

