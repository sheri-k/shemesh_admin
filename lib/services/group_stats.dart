import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shemesh_admin/config/stat_consts.dart';
import 'package:shemesh_admin/utilities/debug_log.dart';

/// One study group, its number of current members and how many quiz results
/// its members shared with it.
class GroupSummary {
  final String name;
  final int memberCount;

  /// Challenge submissions made today (by `shared_at`).
  final int sharedToday;

  /// Every challenge submission since the group was created.
  final int sharedTotal;

  const GroupSummary({
    required this.name,
    required this.memberCount,
    required this.sharedToday,
    required this.sharedTotal,
  });
}

class GroupStats {
  static const String tag = 'GroupStats';

  /// Largest group first.
  final List<GroupSummary> groups;

  /// Groups created in the last [StatConsts.daysForNewGroups] days, whatever
  /// "count from" date is chosen.
  final int newGroups;

  const GroupStats({
    required this.groups,
    required this.newGroups,
  });

  int get totalGroups => groups.length;

  /// With [from] set, the total and the list hold only groups created since
  /// then. Deleted groups are gone from the database, so are never counted.
  /// Results shared by users in [excludedUids] are left out of the counts.
  static Future<GroupStats> load(
    FirebaseFirestore db, {
    DateTime? from,
    required Future<Set<String>> excludedUids,
  }) async {
    try {
      final snap = await db.collection('groups').get();
      final excluded = await excludedUids;
      final docs = snap.docs.where((doc) {
        return from == null || _createdSince(doc, from);
      }).toList();
      final summaries =
          await Future.wait(docs.map((doc) => _summarize(doc, excluded)));
      summaries.sort((a, b) => b.memberCount.compareTo(a.memberCount));

      final since = DateTime.now()
          .subtract(const Duration(days: StatConsts.daysForNewGroups));
      final newGroups =
          snap.docs.where((doc) => _createdSince(doc, since)).length;

      return GroupStats(groups: summaries, newGroups: newGroups);
    } catch (e) {
      debugLog(name: tag, 'Failed to load group stats: $e');
      rethrow;
    }
  }

  static bool _createdSince(
    QueryDocumentSnapshot<Map<String, dynamic>> group,
    DateTime since,
  ) {
    final createdAt = group.data()['created_at'];
    return createdAt is Timestamp && !createdAt.toDate().isBefore(since);
  }

  static Future<GroupSummary> _summarize(
    QueryDocumentSnapshot<Map<String, dynamic>> group,
    Set<String> excludedUids,
  ) async {
    final results = await Future.wait([
      group.reference.collection('members').get(),
      _loadSubmissions(group),
    ]);
    final members = results[0] as QuerySnapshot<Map<String, dynamic>>;
    final submissions =
        results[1] as List<QueryDocumentSnapshot<Map<String, dynamic>>>;
    final shared = submissions.where((doc) {
      final uid = doc.data()['member_uid'];
      return uid is! String || !excludedUids.contains(uid);
    }).toList();

    // Someone who left or was removed keeps a row stamped with `left_at`. It is
    // filtered here because a query can't match on a field being absent.
    final current =
        members.docs.where((doc) => doc.data()['left_at'] == null).length;

    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final sharedToday = shared.where((doc) {
      final sharedAt = doc.data()['shared_at'];
      return sharedAt is Timestamp && !sharedAt.toDate().isBefore(startOfToday);
    }).length;

    return GroupSummary(
      name: group.data()['name'] as String? ?? '',
      memberCount: current,
      sharedToday: sharedToday,
      sharedTotal: shared.length,
    );
  }

  /// Members share a result by submitting it to one of the group's challenges:
  /// groups/{id}/assignments/{challengeId}/submissions/{uid_page}. (The older
  /// groups/{id}/shared_results path is no longer written by the app.)
  /// Challenges are still stored under their old name, 'assignments'.
  static Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
      _loadSubmissions(
    QueryDocumentSnapshot<Map<String, dynamic>> group,
  ) async {
    final challenges = await group.reference.collection('assignments').get();
    final perChallenge = await Future.wait(challenges.docs.map(
        (challenge) => challenge.reference.collection('submissions').get()));
    return [for (final snap in perChallenge) ...snap.docs];
  }
}
