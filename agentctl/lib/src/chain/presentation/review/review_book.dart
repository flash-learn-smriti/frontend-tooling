import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';

/// Holds one stage's [ReviewState] while its review runs.
class ReviewBook {
  ReviewBook(this._state);

  ReviewState _state;

  ReviewState get state => _state;

  /// Replaces the finding with [f]'s id and returns [f].
  Finding put(Finding f) {
    _state = _state.copyWith(
      findings: [for (final x in _state.findings) x.id == f.id ? f : x],
    );
    return f;
  }

  void addFindings(String prefix, AgentOutcome o, String source) {
    final findings = [..._state.findings];
    for (final f
        in ((o.structured?['findings'] as List?) ?? const [])
            .cast<Map<String, Object?>>()) {
      findings.add(
        Finding(id: '$prefix${findings.length + 1}', data: f, source: source),
      );
    }
    _state = _state.copyWith(findings: findings);
  }

  void markReviewed(String id) {
    _state = _state.copyWith(reviewed: [..._state.reviewed, id]);
  }

  void markComplete() => _state = _state.copyWith(complete: true);

  void markPosted() => _state = _state.copyWith(posted: true);
}
