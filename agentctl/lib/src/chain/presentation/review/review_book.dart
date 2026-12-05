import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';

class ReviewBook {
  ReviewBook(this._state);

  ReviewState _state;

  ReviewState get state => _state;

  Finding put(Finding f) {
    _state = _state.copyWith(
      findings: <Finding>[
        for (final Finding x in _state.findings)
          if (x.id == f.id) f else x,
      ],
    );
    return f;
  }

  void addFindings(String prefix, AgentOutcome o, String source) {
    final List<Finding> findings = <Finding>[..._state.findings];
    for (final Map<String, Object?> f
        in ((o.structured?['findings'] as List<Object?>?) ?? const <dynamic>[])
            .cast<Map<String, Object?>>()) {
      findings.add(
        Finding(id: '$prefix${findings.length + 1}', data: f, source: source),
      );
    }
    _state = _state.copyWith(findings: findings);
  }

  void markReviewed(String id) {
    _state = _state.copyWith(reviewed: <String>[..._state.reviewed, id]);
  }

  void markComplete() => _state = _state.copyWith(complete: true);

  void markPosted() => _state = _state.copyWith(posted: true);
}
