import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'workbench/workbench_test_support.dart';

void main() {
  testWidgets('添加工作区弹窗提供本地、Git 克隆与 Git Worktree，不含 SSH 占位入口', (tester) async {
    final fake = FakeRuntimeState();
    await pumpWorkbench(tester, fake, size: const Size(1280, 800));

    await tester.tap(find.byTooltip('添加工作区'));
    await tester.pumpAndSettle();

    expect(find.text('本地目录'), findsOneWidget);
    expect(find.text('Git 克隆'), findsOneWidget);
    expect(find.text('Git Worktree'), findsOneWidget);
    expect(find.textContaining('SSH'), findsNothing);

    await tester.tap(find.text('Git 克隆'));
    await tester.pumpAndSettle();
    expect(find.text('Git 仓库地址'), findsOneWidget);

    await tester.tap(find.text('Git Worktree'));
    await tester.pumpAndSettle();
    expect(find.text('主仓库本地路径'), findsOneWidget);
    expect(find.text('创建新分支'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('设置-数据管理页展示上下文压缩、缓存预热、传输模式与代理配置', (tester) async {
    final fake = FakeRuntimeState();
    await pumpWorkbench(tester, fake, size: const Size(1280, 800));

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('数据管理'));
    await tester.pumpAndSettle();

    expect(find.text('上下文、缓存与网络'), findsOneWidget);
    expect(find.text('自动上下文压缩'), findsOneWidget);
    expect(find.text('Prompt 缓存预热'), findsOneWidget);
    expect(find.text('模型传输方式'), findsOneWidget);
    expect(find.text('HTTP/HTTPS 代理地址（留空直连）'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
