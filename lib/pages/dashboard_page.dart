import 'package:flutter/material.dart';
import 'package:shemesh_admin/config/color_constants.dart';
import 'package:shemesh_admin/config/common_consts.dart';
import 'package:shemesh_admin/config/dashboard_labels.dart';
import 'package:shemesh_admin/services/dashboard_stats.dart';
import 'package:shemesh_admin/services/excluded_users.dart';
import 'package:shemesh_admin/services/firebase_service.dart';
import 'package:shemesh_admin/services/group_stats.dart';
import 'package:shemesh_admin/widgets/group_members_table.dart';
import 'package:shemesh_admin/widgets/quiz_total_stacked_bar_chart.dart';
import 'package:shemesh_admin/widgets/stat_card.dart';
import 'package:shemesh_admin/widgets/user_growth_chart.dart';
import 'package:shemesh_admin/utilities/debug_log.dart';

const double _maxCardWidth = 240; // hard cap on each card's width
const double _maxGridWidth = 1500; // beyond this, groups stay on the right

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  static String tag = 'DashboardPage';
  late Future<DashboardStats> _futureStats;

  // Resolved once per load and shared by the stat cards and the quiz chart so
  // the excluded-user lookup runs only once per dashboard load / refresh.
  late Future<Set<String>> _futureExcludedUids;

  // Only loaded for the (default) database; null while showing production.
  Future<GroupStats>? _futureGroupStats;

  // Bumped on each refresh. Used as the charts' ValueKey so that changing it
  // recreates their State, re-running their initState() -> loadData().
  int _refreshToken = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _futureExcludedUids = ExcludedUsers.loadUids(FirebaseService().firestore);
    _futureStats = DashboardStats.loadStats(excludedUids: _futureExcludedUids);
    _futureGroupStats = FirebaseService().selected == AppDatabase.standard
        ? GroupStats.load(FirebaseService().firestore)
        : null;
  }

  void _selectDatabase(AppDatabase database) {
    debugLog(name: tag, 'Switching to database ${database.databaseId}');
    FirebaseService().selected = database;
    _refreshStats();
  }

  void _refreshStats() {
    setState(() {
      _load();
      _refreshToken++;
    });
  }

  @override
  Widget build(BuildContext context) {
    debugLog('DashboardPage: building...');
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: ColorConstants.secondaryScaffoldBckgrndColor,
        appBar: AppBar(
          title: const Center(
            child: Text(
              CommonConsts.appName,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
          ),
          backgroundColor: ColorConstants.appBarColor,
          actions: [
            _buildDatabaseToggle(),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Keyed so a reload starts empty, never showing the previous
              // database's numbers under the newly selected one.
              FutureBuilder<DashboardStats>(
                key: ValueKey('stats-$_refreshToken'),
                future: _futureStats,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Text('Error: ${snapshot.error}');
                  }
                  if (!snapshot.hasData) {
                    debugLog('LoadStats: waiting for data...');
                    return const Center(child: CircularProgressIndicator());
                  }
                  return _buildStatsSection(snapshot.data!);
                },
              ),
              if (_futureGroupStats != null) ...[
                const SizedBox(height: 24),
                _buildGroupsSection(),
              ],
              const SizedBox(height: 24),
              QuizTotalStackedBarChart(
                key: ValueKey('quiz-chart-$_refreshToken'),
                excludedUids: _futureExcludedUids,
              ),
              const SizedBox(height: 30),
              UserGrowthChart(key: ValueKey('growth-chart-$_refreshToken')),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDatabaseToggle() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Center(
        child: SegmentedButton<AppDatabase>(
          segments: const [
            ButtonSegment(
              value: AppDatabase.production,
              label: Text(DashboardLabels.productionDatabase),
            ),
            ButtonSegment(
              value: AppDatabase.standard,
              label: Text(DashboardLabels.defaultDatabase),
            ),
          ],
          selected: {FirebaseService().selected},
          onSelectionChanged: (selection) => _selectDatabase(selection.first),
          style: SegmentedButton.styleFrom(
            foregroundColor: ColorConstants.primaryTextColor,
            selectedForegroundColor: ColorConstants.primaryTextColor,
            selectedBackgroundColor: ColorConstants.actionButtonColor,
          ),
        ),
      ),
    );
  }

  Widget _buildStatsSection(DashboardStats stats) {
    return Column(
      children: [
        _buildRefreshButton(),
        const SizedBox(height: 16),
        _buildStatCards(stats),
      ],
    );
  }

  Widget _buildRefreshButton() {
    return Align(
      alignment: Alignment.center,
      child: ElevatedButton(
        onPressed: _refreshStats,
        style: ElevatedButton.styleFrom(
          backgroundColor: ColorConstants.actionButtonColor,
          foregroundColor: ColorConstants.primaryTextColor,
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
        child: const Text(
          'רענן נתונים',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: ColorConstants.primaryTextColor,
          ),
        ),
      ),
    );
  }

  Widget _buildStatCards(DashboardStats stats) {
    // Card order is kept parallel between the two sections so that comparable
    // registered/guest metrics line up in the same grid column (e.g. "today"
    // above "guests today", "this month" above "guests this month").
    final registeredCards = [
      StatCard(
          title: DashboardLabels.totalUsers,
          value: stats.totalUsers.toString(),
          color: ColorConstants.registeredUsersColor),
      StatCard(
          title: DashboardLabels.quizzesToday,
          value: stats.quizzesToday.toString(),
          color: ColorConstants.registeredUsersQuizColor),
      StatCard(
          title: DashboardLabels.quizzesThisCalendarMonth,
          value: stats.quizzesThisCalendarMonth.toString(),
          color: ColorConstants.registeredUsersQuizColor),
      StatCard(
          title: DashboardLabels.quizzesThisMonth,
          value: stats.quizzesSubmittedRecently.toString(),
          color: ColorConstants.registeredUsersQuizColor),
      StatCard(
          title: DashboardLabels.activeUsers,
          value: stats.activeUsers.toString(),
          color: ColorConstants.registeredUsersColor),
      StatCard(
          title: DashboardLabels.newUsers,
          value: stats.newUsersNDays.toString(),
          color: ColorConstants.registeredUsersColor),
    ];

    final guestCards = [
      StatCard(
          title: DashboardLabels.totalGuestLogins,
          value: stats.totalGuestLogins.toString(),
          color: ColorConstants.guestsColor),
      StatCard(
          title: DashboardLabels.guestQuizzesToday,
          value: stats.guestQuizzesToday.toString(),
          color: ColorConstants.guestsQuizColor),
      StatCard(
          title: DashboardLabels.guestQuizzesThisMonth,
          value: stats.guestQuizzesThisMonth.toString(),
          color: ColorConstants.guestsQuizColor),
      // Hidden for now — "total quizzes submitted by guests".
      // StatCard(
      //     title: DashboardLabels.totalGuestQuizzes,
      //     value: stats.totalGuestQuizzes.toString(),
      //     color: ColorConstants.guestsQuizColor),
    ];

    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxGridWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildCardGroup(
                DashboardLabels.registeredUsersSection, registeredCards),
            const SizedBox(height: 24),
            _buildCardGroup(DashboardLabels.guestsSection, guestCards),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupsSection() {
    return FutureBuilder<GroupStats>(
      key: ValueKey('groups-$_refreshToken'),
      future: _futureGroupStats,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('Error: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final stats = snapshot.data!;
        final groupCards = [
          StatCard(
              title: DashboardLabels.totalGroups,
              value: stats.totalGroups.toString(),
              color: ColorConstants.groupsColor),
          StatCard(
              title: DashboardLabels.newGroups,
              value: stats.newGroups.toString(),
              color: ColorConstants.groupsColor),
        ];

        return Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxGridWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCardGroup(DashboardLabels.groupsSection, groupCards),
                const SizedBox(height: 12),
                GroupMembersTable(groups: stats.groups),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCardGroup(String title, List<Widget> cards) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: ColorConstants.primaryTextColor,
            ),
          ),
        ),
        const SizedBox(height: 12),
        GridView.extent(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          maxCrossAxisExtent: _maxCardWidth,
          childAspectRatio: 1.5,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          children: cards,
        ),
      ],
    );
  }
}
