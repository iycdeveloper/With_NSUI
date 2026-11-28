import 'package:flutter/material.dart';
import 'package:iyc/app/core/app_export.dart';
import 'package:iyc/app/modules/ro_access/ro_access_controller.dart';
import 'package:iyc/app/routes/routes_management.dart';
import 'package:iyc/screens/ui/scrutiny/widgets/scrutiny_theme.dart';

/// Search results for a ballot, pushed as its own page instead of being
/// appended below the filter form — keeps the filter screen reusable for
/// the next search instead of growing endlessly.
class RoNominationListScreen extends StatelessWidget {
  const RoNominationListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ROAccessController>(builder: (logic) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: ScrutinyTheme.appBar(context, 'Nomination list'),
        body: ScrutinyPageBackground(
          child: logic.nominationDetails.isEmpty
              ? _emptyState()
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  itemCount: logic.nominationDetails.length,
                  itemBuilder: (context, index) =>
                      _nominationCard(logic, index),
                ),
        ),
      );
    });
  }

  Widget _nominationCard(ROAccessController logic, int index) {
    final nomination = logic.nominationDetails[index];
    final status = '${nomination['nomination_status']}';
    return ScrutinyCard(
      onTap: () => RoutesManagement.goToNominationDetailScreen(nomination),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${nomination['first_name']} ${nomination['last_name']}',
                  style: const TextStyle(
                      color: ScrutinyTheme.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text('${nomination['mobile']}',
                    style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                const SizedBox(height: 8),
                ScrutinyChip(
                  label: status,
                  color: logic.getStatusColor(status),
                  icon: Icons.circle,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded,
              color: ScrutinyTheme.brand, size: 22),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: ScrutinyTheme.brand.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.how_to_vote_outlined,
                  size: 34, color: ScrutinyTheme.brand),
            ),
            const SizedBox(height: 16),
            const Text(
              "No RO Access List",
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: ScrutinyTheme.ink),
            ),
          ],
        ),
      ),
    );
  }
}
