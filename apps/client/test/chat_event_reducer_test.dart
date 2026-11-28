import 'package:flutter_test/flutter_test.dart';
import 'package:qingluan/features/chat/chat_detail_merge.dart';
import 'package:qingluan/features/chat/chat_event_reducer.dart';
import 'package:qingluan/features/chat/chat_models.dart';

void main() {
  test('同一工具调用的重复开始事件保留已完成状态', () {
    var state = SessionChatState(
      messages: [
        const TimelineMessageItem(
          id: 'assistant-1',
          role: 'assistant',
          text: '',
          timestamp: '2026-01-01T00:00:00Z',
        ),
      ],
    );
    final start = {
      'type': 'tool.start',
      'messageId': 'assistant-1',
      'toolCall': {
        'id': 'call-1',
        'name': 'read',
        'input': {'path': 'a.txt'},
        'status': 'running',
      },
    };
    state = reduceChatSessionEvent(state, start);
    state = reduceChatSessionEvent(state, {
      'type': 'tool.end',
      'toolCallId': 'call-1',
      'output': 'file content',
      'isError': false,
    });
    state = reduceChatSessionEvent(state, start);

    expect(state.messages.single.toolCalls, hasLength(1));
    expect(state.messages.single.toolCalls.single.status, 'completed');
    expect(state.messages.single.toolCalls.single.output, 'file content');
  });

  test('message.complete 不覆盖流式执行状态，重复 message.start 不重复消息', () {
    final initial = SessionChatState(
      messages: [
        const TimelineMessageItem(
          id: 'assistant-1',
          role: 'assistant',
          text: '',
          timestamp: '2026-01-01T00:00:00Z',
          toolCalls: [
            ToolCallItem(
              id: 'call-1',
              name: 'read',
              input: {'path': 'a.txt'},
              output: 'file content',
              status: 'completed',
            ),
          ],
        ),
      ],
    );
    final withDuplicateStart = reduceChatSessionEvent(initial, {
      'type': 'message.start',
      'message': {
        'id': 'assistant-1',
        'role': 'assistant',
        'text': '',
        'timestamp': '2026-01-01T00:00:00Z',
      },
    });
    final completed = reduceChatSessionEvent(withDuplicateStart, {
      'type': 'message.complete',
      'message': {
        'id': 'assistant-1',
        'role': 'assistant',
        'text': '完成',
        'timestamp': '2026-01-01T00:00:00Z',
        'toolCalls': [
          {
            'id': 'call-1',
            'name': 'read',
            'input': {'path': 'a.txt'},
            'status': 'running',
          },
        ],
      },
    });

    expect(completed.messages, hasLength(1));
    expect(completed.messages.single.toolCalls.single.status, 'completed');
    expect(completed.messages.single.toolCalls.single.output, 'file content');
  });

  test('忙碌详情按消息 ID 保留本地后续消息并合并审批', () {
    const user = TimelineMessageItem(
      id: 'user-1',
      role: 'user',
      text: '读取文件',
      timestamp: '2026-01-01T00:00:00Z',
    );
    const localAssistant = TimelineMessageItem(
      id: 'assistant-1',
      role: 'assistant',
      text: '正在读取',
      timestamp: '2026-01-01T00:00:01Z',
      toolCalls: [
        ToolCallItem(
          id: 'call-1',
          name: 'read',
          input: {'path': 'a.txt'},
          output: '部分输出',
          status: 'running',
        ),
      ],
    );
    const completedAssistant = TimelineMessageItem(
      id: 'assistant-1',
      role: 'assistant',
      text: '文件读取完成',
      timestamp: '2026-01-01T00:00:01Z',
      toolCalls: [
        ToolCallItem(
          id: 'call-1',
          name: 'read',
          input: {'path': 'a.txt'},
          output: '完整输出',
          status: 'completed',
        ),
      ],
    );
    const serverApproval = PendingApprovalItem(
      approvalId: 'approval-1',
      sessionId: 'session-1',
      toolCallId: 'call-1',
      toolName: 'write',
      input: {'path': 'b.txt'},
      summary: '写入 b.txt',
      isHighRisk: true,
      createdAt: '2026-01-01T00:00:01Z',
    );
    const localApproval = PendingApprovalItem(
      approvalId: 'approval-1',
      sessionId: 'session-1',
      toolCallId: 'call-1',
      toolName: 'write',
      input: {'path': 'b.txt'},
      summary: '写入 b.txt',
      isHighRisk: true,
      createdAt: '2026-01-01T00:00:01Z',
    );
    const newerApproval = PendingApprovalItem(
      approvalId: 'approval-2',
      sessionId: 'session-1',
      toolCallId: 'call-2',
      toolName: 'bash',
      input: {'command': 'git status'},
      summary: '执行命令',
      isHighRisk: true,
      createdAt: '2026-01-01T00:00:02Z',
    );

    final messages = mergeBusyTimelineMessages(
      [user, completedAssistant],
      [user, localAssistant],
    );
    final approvals = mergePendingApprovals(
      [serverApproval],
      [localApproval, newerApproval],
    );

    expect(messages.map((message) => message.id), ['user-1', 'assistant-1']);
    expect(messages.last.text, '文件读取完成');
    expect(messages.last.toolCalls.single.status, 'completed');
    expect(messages.last.toolCalls.single.output, '完整输出');
    expect(approvals.map((approval) => approval.approvalId), [
      'approval-1',
      'approval-2',
    ]);
  });
}
