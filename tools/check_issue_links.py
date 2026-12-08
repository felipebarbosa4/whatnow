#!/usr/bin/env python3
"""Check PR-to-Issue traceability; does not change Issues or repository settings."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import sys
import urllib.error
import urllib.request


def linked_issues(body: str, repository: str) -> set[int]:
    """Ignore template comments and code samples; accept explicit local references."""
    body = re.sub(r"<!--[\s\S]*?-->", "", body)
    body = re.sub(r"```[\s\S]*?```|~~~[\s\S]*?~~~|`[^`]*`", "", body)
    url = re.escape(f"https://github.com/{repository}/issues/")
    pattern = rf"\b(?:refs|closes?|fix(?:es)?|resolves?)\s+(?:#([1-9]\d*)|{url}([1-9]\d*))(?!\d)\b"
    return {int(a or b) for a, b in re.findall(pattern, body, re.IGNORECASE)}


def validate_metadata(event: dict) -> tuple[str, set[int]]:
    repository = event["repository"]["full_name"]
    if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository):
        raise ValueError("Invalid repository identity in the PR event")
    pr = event["pull_request"]
    issues = linked_issues(pr.get("body") or "", repository)
    if not issues:
        raise ValueError("PR body needs an explicit same-repository Issue reference, such as Refs #12 or Closes #12")
    branch = pr["head"]["ref"]
    numbers = {int(n) for n in re.findall(r"(?:^|[/_-])([1-9]\d*)(?=$|[/_-])", branch)}
    if not (numbers & issues):
        raise ValueError("Branch must contain a referenced Issue number, for example fix/12-eligibility")
    return repository, issues


def validate_issue_payload(payload: dict, number: int) -> None:
    if payload.get("number") != number or "pull_request" in payload:
        raise ValueError(f"#{number} must be an existing Issue, not a pull request")


def check_remote(repository: str, numbers: set[int]) -> None:
    headers = {"Accept": "application/vnd.github+json", "User-Agent": "WhatNow-issue-workflow"}
    token = os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    for number in sorted(numbers):
        url = f"https://api.github.com/repos/{repository}/issues/{number}"
        request = urllib.request.Request(url, headers=headers)
        with urllib.request.urlopen(request, timeout=20) as response:
            validate_issue_payload(json.load(response), number)


def self_test() -> None:
    def event(body: str, branch: str = "chore/1-foundation") -> dict:
        return {"repository": {"full_name": "example/whatnow"}, "pull_request": {"body": body, "head": {"ref": branch}}}

    cases = [
        (event("Closes #1\nRefs #2"), {1, 2}),
        (event("Refs https://github.com/example/whatnow/issues/1"), {1}),
        (event("<!-- Refs #99 -->\n```\nCloses #70\n```\nRefs #1\n`Refs #8`"), {1}),
        (event("Closes #1\nRefs #1\nRefs #13", "fix/13-preview"), {1, 13}),
    ]
    for fixture, expected in cases:
        _, actual = validate_metadata(fixture)
        assert actual == expected, (actual, expected)
    rejected = [
        event("No linked Issue"),
        event("Refs https://github.com/another/project/issues/1"),
        event("<!-- Closes #1 -->\n`Refs #1`"),
        event("Refs #2"),
        event("Refs #1", "feature/no-issue-number"),
    ]
    for fixture in rejected:
        try:
            validate_metadata(fixture)
        except ValueError:
            pass
        else:
            raise AssertionError("Invalid metadata was accepted")
    validate_issue_payload({"number": 1, "state": "open"}, 1)
    try:
        validate_issue_payload({"number": 1, "pull_request": {}}, 1)
    except ValueError:
        pass
    else:
        raise AssertionError("A PR was accepted as an Issue")
    print("Issue workflow: 11 cases passed (remote API not used in self-test)")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    try:
        if args.self_test:
            self_test()
            return 0
        event_path = os.environ.get("GITHUB_EVENT_PATH")
        if not event_path:
            raise ValueError("GITHUB_EVENT_PATH is required outside --self-test")
        event = json.loads(Path(event_path).read_text(encoding="utf-8"))
        repository, numbers = validate_metadata(event)
        check_remote(repository, numbers)
        print("Issue workflow: verified " + ", ".join(f"#{n}" for n in sorted(numbers)))
        return 0
    except (AssertionError, KeyError, TypeError, ValueError, OSError, urllib.error.URLError) as error:
        print(f"Issue workflow failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
