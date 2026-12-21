import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:test/test.dart';

void main() {
  const AgentSpec spec = AgentSpec(
    role: 'fixer',
    model: 'm',
    effort: 'low',
    maxTurns: 3,
    sessionId: 's1',
    prompt: 'go',
    systemPrompt: 'sys',
    settingsFile: 'settings.json',
  );

  test('AgentSpec.args starts a session', () {
    expect(spec.args(), containsAllInOrder(<dynamic>['--session-id', 's1']));
  });

  test('AgentSpec.resumed resumes the session', () {
    final List<String> args = spec.resumed('again').args();
    expect(args, containsAllInOrder(<dynamic>['-p', 'again']));
    expect(args, containsAllInOrder(<dynamic>['--resume', 's1']));
  });

  test('AgentOutcome.transient is true only for retryable statuses', () {
    expect(
      const AgentOutcome(sessionId: 's', apiErrorStatus: 529).transient,
      isTrue,
    );
    expect(
      const AgentOutcome(sessionId: 's', apiErrorStatus: 400).transient,
      isFalse,
    );
    expect(const AgentOutcome(sessionId: 's').transient, isFalse);
  });

  test('AgentOutcome.status reads the structured result', () {
    const AgentOutcome outcome = AgentOutcome(
      sessionId: 's',
      structured: <String, Object?>{'status': 'done'},
    );
    expect(outcome.status, 'done');
  });

  test('AgentOutcome has value equality and copyWith', () {
    const AgentOutcome outcome = AgentOutcome(sessionId: 's', turns: 2);
    expect(outcome, const AgentOutcome(sessionId: 's', turns: 2));
    expect(outcome.copyWith(turns: 3).turns, 3);
    expect(outcome.copyWith(turns: 3), isNot(outcome));
  });
}
