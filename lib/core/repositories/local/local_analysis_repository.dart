import 'package:hive/hive.dart';
import '../../models/models.dart';
import '../../services/storage_service.dart';
import '../analysis_repository.dart';

class LocalAnalysisRepository implements AnalysisRepository {
  final StorageService _storageService;

  LocalAnalysisRepository([StorageService? storageService])
      : _storageService = storageService ?? StorageService.instance;

  Box get _box => _storageService.analysesBox;

  @override
  Future<void> saveAnalysis(AnalysisResult result) async {
    await _box.put(result.id, result.toMap());
  }

  @override
  Future<AnalysisResult?> getAnalysisById(String id) async {
    final raw = _box.get(id);
    if (raw == null) return null;
    try {
      return AnalysisResult.fromMap((raw as Map).cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<AnalysisResult>> getAnalysesForJournal(
      String journalEntryId) async {
    final results = <AnalysisResult>[];
    for (final raw in _box.values) {
      try {
        final item =
            AnalysisResult.fromMap((raw as Map).cast<String, dynamic>());
        if (item.sourceJournalId == journalEntryId) {
          results.add(item);
        }
      } catch (_) {}
    }
    results.sort((a, b) => b.version.compareTo(a.version));
    return results;
  }

  @override
  Future<AnalysisResult?> getLatestForJournal(String journalEntryId) async {
    final all = await getAnalysesForJournal(journalEntryId);
    return all.isNotEmpty ? all.first : null;
  }

  @override
  Future<void> deleteAnalysis(String id) async {
    await _box.delete(id);
  }
}
