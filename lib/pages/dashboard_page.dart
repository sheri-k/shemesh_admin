import 'package:flutter/material.dart';
import 'package:shemesh_admin/config/color_constants.dart';
import 'package:shemesh_admin/config/common_consts.dart';
import 'package:shemesh_admin/config/dashboard_labels.dart';
import 'package:shemesh_admin/config/stat_consts.dart';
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

  // The "count from" day picked in the (default) view; null means all data.
  DateTime? _fromDate = StatConsts.defaultCountFromDate;

  // Bumped on each refresh. Used as the charts' ValueKey so that changing it
  // recreates their State, re-running their initState() -> loadData().
  int _refreshToken = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // The date filter is only offered for (default), so production ignores it.
  DateTime? get _activeFromDate =>
      FirebaseService().selected == AppDatabase.standard ? _fromDate : null;

  void _load() {
    _futureExcludedUids = ExcludedUsers.loadUids(FirebaseService().firestore);
    _futureStats = DashboardStats.loadStats(
      excludedUids: _futureExcludedUids,
      from: _activeFromDate,
    );
    _futureGroupStats = FirebaseService().selected == AppDatabase.standard
        ? GroupStats.load(
            FirebaseService().firestore,
            from: _activeFromDate,
            excludedUids: _futureExcludedUids,
          )
        : null;
  }

  void _selectDatabase(AppDatabase database) {
    debugLog(name: tag, 'Switching to database ${database.databaseId}');
    FirebaseService().selected = database;
    _refreshStats();
  }

  void _selectFromDate(DateTime? date) {
    debugLog(name: tag, 'Counting data from ${date ?? 'the beginning'}');
    _fromDate = date;
    _refreshStats();
  }

  Future<void> _pickFromDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _fromDate ?? now,
      firstDate: DateTime(2024),
      lastDate: now,
    );
    if (picked != null && mounted) {
      _selectFromDate(picked);
    }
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
              if (FirebaseService().selected == AppDatabase.standard) ...[
                _buildDateFilter(),
                const SizedBox(height: 16),
              ],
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
                from: _activeFromDate,
              ),
              const SizedBox(height: 30),
              UserGrowthChart(
                key: ValueKey('growth-chart-$_refreshToken'),
                from: _activeFromDate,
              ),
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
            selectedForegroundColor: ColorConstants.selectedTextColor,
            selectedBackgroundColor: ColorConstants.selectedColor,
          ),
        ),
      ),
    );
  }

  Widget _buildDateFilter() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final from = _fromDate;
    final isOtherDate = from != null && from != today;

    // The page is right-to-left, so "end" is the left side of the screen.
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        const Text(
          DashboardLabels.countFrom,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: ColorConstants.primaryTextColor,
          ),
        ),
        _buildDateChip(
          label: DashboardLabels.allData,
          selected: from == null,
          onSelected: () => _selectFromDate(null),
        ),
        _buildDateChip(
          label: DashboardLabels.today,
          selected: from == today,
          onSelected: () => _selectFromDate(today),
        ),
        _buildDateChip(
          label: isOtherDate
              ? '${from.day}/${from.month}/${from.year}'
              : DashboardLabels.pickDate,
          selected: isOtherDate,
          onSelected: _pickFromDate,
          icon: Icons.calendar_today,
        ),
      ],
    );
  }

  Widget _buildDateChip({
    required String label,
    required bool selected,
    required VoidCallback onSelected,
    IconData? icon,
  }) {
    final textColor = selected
        ? ColorConstants.selectedTextColor
        : ColorConstants.primaryTextColor;

    return ChoiceChip(
      avatar: icon == null ? null : Icon(icon, size: 16, color: textColor),
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      backgroundColor: ColorConstants.primaryScaffoldBckgrndColor,
      selectedColor: ColorConstants.selectedColor,
      labelStyle: TextStyle(color: textColor),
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
    // With a "count from" date chosen, the cards describe the time since it.
    final sinceDate = _activeFromDate != null;
    final isDefault = FirebaseService().selected == AppDatabase.standard;

    final totalUsersCard = StatCard(
        title: sinceDate
            ? DashboardLabels.usersSinceDate
            : DashboardLabels.totalUsers,
        value: stats.totalUsers.toString(),
        color: ColorConstants.registeredUsersColor);
    final quizzesTodayCard = StatCard(
        title: DashboardLabels.quizzesToday,
        value: stats.quizzesToday.toString(),
        color: ColorConstants.registeredUsersQuizColor);
    final quizzesThisMonthCard = StatCard(
        title: DashboardLabels.quizzesThisCalendarMonth,
        value: stats.quizzesThisCalendarMonth.toString(),
        color: ColorConstants.registeredUsersQuizColor);
    final recentQuizzesCard = StatCard(
        title: sinceDate
            ? DashboardLabels.quizzesSinceDate
            : DashboardLabels.quizzesThisMonth,
        value: stats.quizzesSubmittedRecently.toString(),
        color: ColorConstants.registeredUsersQuizColor);

    // Card order is kept parallel between the two sections so that comparable
    // registered/guest metrics line up in the same grid column (e.g. "today"
    // above "guests today", "since the date" above "guests since the date").
    final registeredCards = [
      totalUsersCard,
      quizzesTodayCard,
      if (sinceDate) ...[
        recentQuizzesCard,
        quizzesThisMonthCard,
      ] else ...[
        quizzesThisMonthCard,
        recentQuizzesCard,
      ],
      StatCard(
          title: sinceDate
              ? DashboardLabels.activeUsersSinceDate
              : DashboardLabels.activeUsers,
          value: stats.activeUsers.toString(),
          color: ColorConstants.registeredUsersColor),
      if (!isDefault)
        StatCard(
            title: DashboardLabels.newUsers,
            value: stats.newUsersNDays.toString(),
            color: ColorConstants.registeredUsersColor),
    ];

    final guestCards = [
      StatCard(
          title: sinceDate
              ? DashboardLabels.guestLoginsSinceDate
              : DashboardLabels.totalGuestLogins,
          value: stats.totalGuestLogins.toString(),
          color: ColorConstants.guestsColor),
      StatCard(
          title: DashboardLabels.guestQuizzesToday,
          value: stats.guestQuizzesToday.toString(),
          color: ColorConstants.guestsQuizColor),
      StatCard(
          title: sinceDate
              ? DashboardLabels.quizzesSinceDate
              : DashboardLabels.guestQuizzesThisMonth,
          value: (sinceDate
                  ? stats.totalGuestQuizzes
                  : stats.guestQuizzesThisMonth)
              .toString(),
          color: ColorConstants.guestsQuizColor),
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
              title: _activeFromDate == null
                  ? DashboardLabels.totalGroups
                  : DashboardLabels.groupsSinceDate,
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
