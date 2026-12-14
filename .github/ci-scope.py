"""Conservative platform selection for Qingluan CI."""
import sys

DAILY_PREFIXES = (
    "docs/",
    "assets/marketing/",
    ".github/ISSUE_TEMPLATE/",
    "apps/client/lib/features/",
    "apps/client/lib/l10n/",
    "apps/client/test/",
    "apps/client/linux/",
    "apps/client/windows/",
    "apps/runtime/test/",
    "apps/runtime/spikes/",
    "apps/runtime/src/settings/",
)

DAILY_FILES = frozenset({
    "README.md", "README.en.md", "AGENTS.md", "LICENSE",
    "CONTRIBUTING.md", "SECURITY.md", "CODE_OF_CONDUCT.md",
    "assets/README.md", "assets/design/brand-guidelines.md",
    ".github/pull_request_template.md",
    ".github/actionlint.yaml",
    ".github/ci-scope.py",
    ".github/test-ci-scope.py",
    ".github/workflows/ci.yml",
    ".github/workflows/auto-merge.yml",
    "apps/client/lib/app/alert_dialog.dart",
    "apps/client/lib/app/component_theme.dart",
    "apps/client/lib/app/copy_feedback_button.dart",
    "apps/client/lib/app/icons.dart",
    "apps/client/lib/app/select.dart",
    "apps/client/lib/app/surface_colors.dart",
    "apps/client/lib/app/theme.dart",
    "apps/client/lib/app/tokens.dart",
    "apps/client/lib/app/windows_frame_theme.dart",
    "apps/runtime/src/agent/history-mapper.ts",
    "apps/runtime/src/agent/session-event-activity.ts",
    "apps/runtime/src/agent/session-event-content.ts",
    "apps/runtime/src/agent/session-queries.ts",
    "apps/runtime/src/agent/session-queue.ts",
    "scripts/build-windows-installer.ps1",
    "scripts/bundle-linux-runtime.sh",
    "scripts/smoke-linux-desktop.sh",
})


def requires_macos(paths):
    return not paths or any(
        path not in DAILY_FILES and not path.startswith(DAILY_PREFIXES)
        for path in paths
    )


if __name__ == "__main__":
    # NUL separators preserve filenames containing whitespace or newlines.
    paths = [p.decode("utf-8", "surrogateescape")
             for p in sys.stdin.buffer.read().split(b"\0") if p]
    print("true" if requires_macos(paths) else "false")
