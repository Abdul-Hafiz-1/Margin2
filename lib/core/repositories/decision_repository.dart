import '../models/models.dart';

abstract class DecisionRepository {
  Future<void> saveDecision(Decision decision);
  Future<List<Decision>> getDecisionsForProject(String projectId);
  Future<void> deleteDecision(String id);
}
