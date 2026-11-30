import '../models/models.dart';

abstract class AnalysisRepository {
  Future<void> saveAnalysis(AnalysisResult result);
  Future<AnalysisResult?> getAnalysisById(String id);
  Future<List<AnalysisResult>> getAnalysesForJournal(String journalEntryId);
  Future<AnalysisResult?> getLatestForJournal(String journalEntryId);
  Future<void> deleteAnalysis(String id);
}
