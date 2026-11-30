import 'package:hive/hive.dart';
import '../../models/models.dart';
import '../../services/storage_service.dart';
import '../decision_repository.dart';

class LocalDecisionRepository implements DecisionRepository {
  final StorageService _storageService;

  LocalDecisionRepository([StorageService? storageService])
      : _storageService = storageService ?? StorageService.instance;

  Box get _box => _storageService.decisionsBox;

  @override
  Future<void> saveDecision(Decision decision) async {
    await _box.put(decision.id, decision.toMap());
  }

  @override
  Future<List<Decision>> getDecisionsForProject(String projectId) async {
    final list = <Decision>[];
    for (final raw in _box.values) {
      try {
        final d = Decision.fromMap((raw as Map).cast<String, dynamic>());
        if (d.projectId == projectId) list.add(d);
      } catch (_) {}
    }
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<void> deleteDecision(String id) async {
    await _box.delete(id);
  }
}
