import '../models/cash_flow.dart';

abstract class CashFlowRepository {
  Future<List<CashFlow>> fetchAll(String accountId);
  Future<void> add(String accountId, CashFlow flow);
  Future<void> delete(String id);
}
