import '../models/models.dart';

abstract class BlueprintRepository {
  Future<void> saveBlueprint(Blueprint blueprint);
  Future<Blueprint?> getBlueprintById(String id);
  Future<List<Blueprint>> getRevisionsForProject(String projectId);
  Future<List<Blueprint>> getRevisionsForJournal(String journalEntryId);
  Future<Blueprint?> getLatestForProject(String projectId);
}
