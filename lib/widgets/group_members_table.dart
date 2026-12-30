import 'package:flutter/material.dart';
import 'package:shemesh_admin/config/color_constants.dart';
import 'package:shemesh_admin/config/dashboard_labels.dart';
import 'package:shemesh_admin/services/group_stats.dart';

/// Lists every study group with its number of members and shared results.
class GroupMembersTable extends StatelessWidget {
  final List<GroupSummary> groups;

  const GroupMembersTable({
    super.key,
    required this.groups,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      color: ColorConstants.primaryScaffoldBckgrndColor,
      surfaceTintColor: ColorConstants.transparent,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: groups.isEmpty ? _buildEmptyState() : _buildTable(),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Text(
      DashboardLabels.noGroups,
      textAlign: TextAlign.center,
      style: TextStyle(color: ColorConstants.primaryTextColor),
    );
  }

  Widget _buildTable() {
    return DataTable(
      headingTextStyle: const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 18,
        color: ColorConstants.primaryTextColor,
      ),
      columns: const [
        DataColumn(label: Text(DashboardLabels.groupName)),
        DataColumn(
          label: Text(DashboardLabels.groupMembers),
          numeric: true,
        ),
        DataColumn(
          label: Text(DashboardLabels.groupSharedToday),
          numeric: true,
        ),
        DataColumn(
          label: Text(DashboardLabels.groupSharedTotal),
          numeric: true,
        ),
      ],
      rows: groups.map(_buildRow).toList(),
    );
  }

  DataRow _buildRow(GroupSummary group) {
    return DataRow(
      cells: [
        DataCell(Text(group.name)),
        DataCell(Text(group.memberCount.toString())),
        DataCell(Text(group.sharedToday.toString())),
        DataCell(Text(group.sharedTotal.toString())),
      ],
    );
  }
}
