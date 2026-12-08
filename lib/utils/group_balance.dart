import 'package:splitx/services/splitx_repository.dart';

/// Rebuilds each member's net balance from the group's source records.
/// Positive means the group owes the member; negative means the member owes.
Map<String, double> calculateGroupNetBalances({
  required List<Map<String, dynamic>> expenses,
  required List<Map<String, dynamic>> settlements,
}) {
  final balances = <String, double>{};

  double amountOf(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString().trim() ?? '') ?? 0;
  }

  for (final expense in expenses) {
    final payerId =
        (expense['paidBy'] ?? expense['paidByUserId'] ?? '').toString();
    final amount = amountOf(expense['amount']);
    if (payerId.isNotEmpty) {
      balances[payerId] = (balances[payerId] ?? 0) + amount;
    }

    final splits = expense['splits'];
    if (splits is! List) continue;
    for (final splitRaw in splits) {
      if (splitRaw is! Map) continue;
      final split = Map<String, dynamic>.from(splitRaw);
      final userId = (split['userId'] ?? split['id'] ?? '').toString();
      if (userId.isEmpty) continue;
      balances[userId] = (balances[userId] ?? 0) - amountOf(split['amount']);
    }
  }

  for (final settlement in settlements) {
    final fromUserId = (settlement['fromUserId'] ?? '').toString();
    final toUserId = (settlement['toUserId'] ?? '').toString();
    final amount = amountOf(settlement['amount']);
    if (fromUserId.isNotEmpty) {
      balances[fromUserId] = (balances[fromUserId] ?? 0) + amount;
    }
    if (toUserId.isNotEmpty) {
      balances[toUserId] = (balances[toUserId] ?? 0) - amount;
    }
  }

  return balances;
}

class UserGroupBalanceSnapshot {
  final Map<String, double> netByGroupId;
  final Set<String> settledGroupIds;

  const UserGroupBalanceSnapshot({
    required this.netByGroupId,
    required this.settledGroupIds,
  });

  double get lentAmount => netByGroupId.values
      .where((balance) => balance > 0.005)
      .fold(0, (total, balance) => total + balance);

  double get borrowedAmount => netByGroupId.values
      .where((balance) => balance < -0.005)
      .fold(0, (total, balance) => total + balance.abs());

  double get netAmount => netByGroupId.values.fold(
    0,
    (total, balance) => total + balance,
  );
}

/// Fetches each group's ledger and rebuilds the signed balance for the user.
/// Falls back to the group summary if a group's details cannot be loaded.
Future<UserGroupBalanceSnapshot> loadUserGroupBalanceSnapshot({
  required List<Map<String, dynamic>> groups,
  String? userId,
}) async {
  var resolvedUserId = userId ?? '';
  if (resolvedUserId.isEmpty) {
    final profile = await SplitXRepository.instance.call('profile.get');
    final user = profile['user'];
    resolvedUserId = user is Map ? user['id']?.toString() ?? '' : '';
  }

  double numberValue(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString().replaceAll(',', '').trim() ?? '') ??
        0;
  }

  final netByGroup = <String, double>{};
  final settledGroupIds = <String>{};

  await Future.wait(groups.map((group) async {
    final groupId = (group['id'] ?? '').toString();
    if (groupId.isEmpty) return;

    netByGroup[groupId] = numberValue(group['netAmount']);
    if (resolvedUserId.isEmpty) return;

    try {
      final details = await SplitXRepository.instance.call(
        'groups.get',
        {'groupId': groupId},
      );
      final rawExpenses = details['expenses'];
      final rawSettlements = details['settlements'];
      if (rawExpenses is! List || rawSettlements is! List) return;

      final expenses = rawExpenses
          .whereType<Map>()
          .map((expense) => Map<String, dynamic>.from(expense))
          .toList();
      final settlements = rawSettlements
          .whereType<Map>()
          .map((settlement) => Map<String, dynamic>.from(settlement))
          .toList();

      netByGroup[groupId] =
          calculateGroupNetBalances(
            expenses: expenses,
            settlements: settlements,
          )[resolvedUserId] ??
          0;
      if (settlements.any(
        (settlement) => numberValue(settlement['amount']) > 0,
      )) {
        settledGroupIds.add(groupId);
      }
    } catch (_) {
      // Keep the summary balance if this group's ledger is unavailable.
    }
  }));

  return UserGroupBalanceSnapshot(
    netByGroupId: netByGroup,
    settledGroupIds: settledGroupIds,
  );
}
