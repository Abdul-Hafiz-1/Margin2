import 'package:hive/hive.dart';
import '../../models/models.dart';
import '../../services/storage_service.dart';
import '../blueprint_repository.dart';

class LocalBlueprintRepository implements BlueprintRepository {
  final StorageService _storageService;

  LocalBlueprintRepository([StorageService? storageService])
      : _storageService = storageService ?? StorageService.instance;

  Box get _box => _storageService.blueprintsBox;

  @override
  Future<void> saveBlueprint(Blueprint blueprint) async {
    await _box.put(blueprint.id, blueprint.toMap());
  }

  @override
  Future<Blueprint?> getBlueprintById(String id) async {
    final raw = _box.get(id);
    if (raw == null) return null;
    try {
      return Blueprint.fromMap((raw as Map).cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Blueprint>> getRevisionsForProject(String projectId) async {
    final list = <Blueprint>[];
    for (final raw in _box.values) {
      try {
        final bp = Blueprint.fromMap((raw as Map).cast<String, dynamic>());
        if (bp.projectId == projectId) list.add(bp);
      } catch (_) {}
    }
    list.sort((a, b) => b.version.compareTo(a.version));
    return list;
  }

  @override
  Future<List<Blueprint>> getRevisionsForJournal(String journalEntryId) async {
    final list = <Blueprint>[];
    for (final raw in _box.values) {
      try {
        final bp = Blueprint.fromMap((raw as Map).cast<String, dynamic>());
        if (bp.sourceJournalId == journalEntryId) list.add(bp);
      } catch (_) {}
    }
    list.sort((a, b) => b.version.compareTo(a.version));
    return list;
  }

  @override
  Future<Blueprint?> getLatestForProject(String projectId) async {
    final list = await getRevisionsForProject(projectId);
    return list.isNotEmpty ? list.first : null;
  }
}
