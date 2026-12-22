"""Exercise the CI classification boundary."""
import runpy
import subprocess
import sys
import unittest
from pathlib import Path

POLICY = Path(__file__).with_name("ci-scope.py")
requires_macos = runpy.run_path(str(POLICY))["requires_macos"]


class CiScopeTests(unittest.TestCase):
    def test_daily_changes(self):
        for path in (
            "docs/development.md", "README.md",
            "README.en.md", "CONTRIBUTING.md", "SECURITY.md",
            "CODE_OF_CONDUCT.md", "assets/README.md",
            "assets/design/brand-guidelines.md", "assets/marketing/workspace-light.png",
            ".github/ISSUE_TEMPLATE/bug_report.yml", ".github/pull_request_template.md",
            "apps/client/lib/features/chat/message.dart",
            "apps/client/lib/l10n/app_zh.arb",
            "apps/client/windows/runner/main.cpp",
            "apps/client/linux/runner/my_application.cc",
            "apps/runtime/src/settings/provider-service.ts",
            "apps/runtime/src/agent/history-mapper.ts",
            "apps/runtime/test/helpers.ts",
            ".github/workflows/ci.yml",
            ".github/ci-scope.py",
        ):
            with self.subTest(path=path):
                self.assertFalse(requires_macos([path]))

    def test_critical_and_unknown_changes(self):
        for path in (
            "apps/client/macos/Runner/AppDelegate.swift",
            "assets/brand/logo.png", "assets/icons/app-icon.ico",
            "apps/client/pubspec.yaml", "apps/client/pubspec.lock",
            "apps/runtime/package.json", "apps/runtime/bun.lock",
            "apps/runtime/build.mjs", "apps/runtime/entry.mjs",
            "mise.toml", "apps/client/lib/main.dart",
            "apps/client/lib/core/runtime/process_manager.dart",
            "apps/runtime/src/main.ts",
            "apps/runtime/src/agent/tool-risk.ts",
            "apps/runtime/src/fs-utils.ts",
            "scripts/bundle-macos-runtime.sh",
            ".github/workflows/release.yml",
            "new-platform/config",
        ):
            with self.subTest(path=path):
                self.assertTrue(requires_macos([path]))

    def test_empty_mixed_and_renamed_paths(self):
        self.assertTrue(requires_macos([]))
        self.assertTrue(requires_macos([
            "docs/progress.md", "apps/client/macos/Runner/Info.plist",
        ]))
        self.assertTrue(requires_macos([
            "apps/client/macos/Runner/Info.plist", "docs/Info.plist",
        ]))

    def test_nul_delimited_input(self):
        result = subprocess.run(
            [sys.executable, str(POLICY)],
            input=b"docs/a file\nname.md\0apps/client/pubspec.lock\0",
            capture_output=True, check=True,
        )
        self.assertEqual(result.stdout, b"true\n")


if __name__ == "__main__":
    unittest.main()
