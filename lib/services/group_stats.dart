import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shemesh_admin/config/stat_consts.dart';
import 'package:shemesh_admin/utilities/debug_log.dart';

/// One study group and its number of current members.
class GroupSummary {
  final String name;
  final int memberCount;

  const GroupSummary({
    required this.name,
    required this.memberCount,
  });
}

class GroupStats {
  static const String tag = 'GroupStats';

  /// Largest group first.
  final List<GroupSummary> groups;

  /// Groups created in the last [StatConsts.daysForNewUsers] days.
  final int newGroups;

  const GroupStats({
    required this.groups,
    required this.newGroups,
  });

  int get totalGroups => groups.length;

  static Future<GroupStats> load(FirebaseFirestore db) async {
    try {
      final snap = await db.collection('groups').get();
      final summaries = await Future.wait(snap.docs.map(_summarize));
      summaries.sort((a, b) => b.memberCount.compareTo(a.memberCount));

      final since = DateTime.now()
          .subtract(const Duration(days: StatConsts.daysForNewUsers));
      final newGroups = snap.docs.where((doc) {
        final createdAt = doc.data()['created_at'];
        return createdAt is Timestamp && !createdAt.toDate().isBefore(since);
      }).length;

      return GroupStats(groups: summaries, newGroups: newGroups);
    } catch (e) {
      debugLog(name: tag, 'Failed to load group stats: $e');
      rethrow;
    }
  }

  static Future<GroupSummary> _summarize(
    QueryDocumentSnapshot<Map<String, dynamic>> group,
  ) async {
    final members = await group.reference.collection('members').get();

    // Someone who left or was removed keeps a row stamped with `left_at`. It is
    // filtered here because a query can't match on a field being absent.
    final current =
        members.docs.where((doc) => doc.data()['left_at'] == null).length;

    return GroupSummary(
      name: group.data()['name'] as String? ?? '',
      memberCount: current,
    );
  }
}
