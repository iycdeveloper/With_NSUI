import 'package:flutter/material.dart';
import 'package:iyc/app/core/app_export.dart';
import 'package:iyc/app/modules/ro_access/ro_access_controller.dart';
import 'package:iyc/app/routes/routes_management.dart';
import 'package:iyc/app/widgets/custom_floating_drop_down.dart';
import 'package:iyc/app/widgets/drop_down/state_picker_drop_down.dart';
import 'package:iyc/screens/ui/scrutiny/widgets/scrutiny_theme.dart';

class ROAccessScreen extends StatelessWidget {
  const ROAccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: GetBuilder<ROAccessController>(builder: (logic) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: ScrutinyTheme.appBar(
            context,
            'RO Access',
            actions: [
              InkWell(
                onTap: () =>
                    RoutesManagement.goToMembershipDashBoardScreen('NOMINATION'),
                child: const Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Icon(Icons.dashboard_rounded,
                      size: 26, color: ScrutinyTheme.brand),
                ),
              ),
            ],
          ),
          body: ScrutinyPageBackground(
            child: logic.hasRoAccess == null
                ? const Center(
                    child: CircularProgressIndicator(color: ScrutinyTheme.brand))
                : logic.hasRoAccess == false
                    ? _noAccessState()
                    : ListView(
                        padding: const EdgeInsets.only(bottom: 24),
                        children: [
                          const ScrutinyHero(
                            icon: Icons.how_to_vote_rounded,
                            title: 'RO Access',
                            subtitle:
                                'Pick a ballot to review and verify nominations ✅',
                          ),
                          ScrutinySectionHeader(
                              icon: Icons.filter_list_rounded,
                              title: 'Select Ballot'),
                          _filterCard(logic),
                        ],
                      ),
          ),
        );
      }),
    );
  }

  /// getRODetails.php didn't return this user as a registered RO — block
  /// access to the filter/list UI entirely rather than let them browse with
  /// an empty RO_ID.
  Widget _noAccessState() {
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
              child: const Icon(Icons.lock_outline_rounded,
                  size: 34, color: ScrutinyTheme.brand),
            ),
            const SizedBox(height: 16),
            const Text(
              "You don't have RO Access",
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: ScrutinyTheme.ink),
            ),
            const SizedBox(height: 6),
            Text(
              "Please contact support if you believe this is a mistake.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterCard(ROAccessController logic) {
    return ScrutinyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomFloatingDropDown(
              title: 'Select Ballot',
              defaultMargin: false,
              margin: EdgeInsets.zero,
              titlestyle: const TextStyle(
                  color: ScrutinyTheme.ink, fontWeight: FontWeight.w600),
              border: Border.all(color: ScrutinyTheme.hairline),
              value: logic.selectedCandidature,
              listValues: logic.candidateLevelList,
              onChanged: (value) {
                logic.changeCandidature(value);
              }),
          if (logic.selectedCandidature != null) ...[
            const SizedBox(height: 14),
            StateDropDrown(
                margin: EdgeInsets.zero,
                title: 'State',
                value: logic.selectedState,
                listValues: logic.stateList,
                onChanged: (value) {
                  logic.onChangeState(value);
                }),
          ],
          // District President and College/University President are
          // district-scoped; State President and State Committee are
          // state-wide. Assembly/Mandalam don't apply to any Nomination
          // ballot type, so those pickers were removed.
          if (["DISTRICT PRESIDENT", "COLLEGE"]
              .contains(logic.selectedCandidature)) ...[
            const SizedBox(height: 14),
            CustomFloatingDropDown(
                title: 'District',
                defaultMargin: false,
                margin: EdgeInsets.zero,
                titlestyle: const TextStyle(
                    color: ScrutinyTheme.ink, fontWeight: FontWeight.w600),
                border: Border.all(color: ScrutinyTheme.hairline),
                value: logic.selectedDistrict,
                listValues: logic.districtDropdownItems,
                onChanged: (value) {
                  logic.changeDistrict(value);
                }),
          ],
          // College ballot narrows by one more level: University/College —
          // a single picker, fetched live the same way Nomination collects
          // it, whose code is what gets sent as ASSEMBLY_CODE.
          if (logic.selectedCandidature == "COLLEGE" &&
              logic.selectedDistrict != null) ...[
            const SizedBox(height: 14),
            CustomFloatingDropDown(
                title: 'University/College',
                defaultMargin: false,
                margin: EdgeInsets.zero,
                titlestyle: const TextStyle(
                    color: ScrutinyTheme.ink, fontWeight: FontWeight.w600),
                border: Border.all(color: ScrutinyTheme.hairline),
                value: logic.selectedCollege,
                listValues: logic.collegeDropdownItems,
                onChanged: (value) {
                  logic.changeCollege(value);
                }),
          ],
          if (logic.selectedCandidature != null) ...[
            const SizedBox(height: 16),
            ScrutinyGradientButton(
              label: 'Submit',
              margin: EdgeInsets.zero,
              onTap: () {
                logic.getNomination();
              },
            ),
          ],
        ],
      ),
    );
  }

}
