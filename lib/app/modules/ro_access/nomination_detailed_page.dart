import 'package:flutter/material.dart';
import 'package:iyc/app/core/app_export.dart';
import 'package:iyc/app/core/utils/snackbar.dart';
import 'package:iyc/app/modules/ro_access/ro_access_controller.dart';
import 'package:iyc/screens/ui/scrutiny/widgets/scrutiny_theme.dart';
import 'package:iyc/screens/widgets/custom_button.dart';
import 'package:video_player/video_player.dart';
import 'package:widget_zoom/widget_zoom.dart';

class NominationDetailScreen extends StatelessWidget {
  const NominationDetailScreen();
  @override
  Widget build(BuildContext context) {
    dynamic nominationDetail = Get.arguments;

    return GetBuilder<ROAccessController>(builder: (logic) {
      return SafeArea(
        child: logic.showVideo
            ? VideoPlayerExample(videoUrl: nominationDetail['video'])
            : Scaffold(
                backgroundColor: Colors.transparent,
                appBar: ScrutinyTheme.appBar(
                    context, '${nominationDetail['member_id']}',
                    actions: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: ScrutinyTheme.brand, size: 18),
                        onPressed: Get.back,
                      ),
                    ]),
                bottomSheet: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x1A000000),
                        blurRadius: 14,
                        offset: Offset(0, -4),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: _decisionButton(
                          label: 'Accept',
                          icon: Icons.check_rounded,
                          color: const Color(0xFF2E7D32),
                          onTap: () => showAlertDialog(
                              'Accept', '${nominationDetail['member_id']}'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _decisionButton(
                          label: 'On Hold',
                          icon: Icons.pause_circle_outline_rounded,
                          color: const Color(0xFFB7791F),
                          onTap: () => showAlertDialog(
                              'On Hold', '${nominationDetail['member_id']}'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _decisionButton(
                          label: 'Reject',
                          icon: Icons.close_rounded,
                          color: const Color(0xFFC62828),
                          onTap: () => showAlertDialog(
                              'Reject', '${nominationDetail['member_id']}'),
                        ),
                      ),
                    ],
                  ),
                ),
                body: ScrutinyPageBackground(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(0, 8, 0, 90),
                    children: [
                      ScrutinySectionHeader(
                          icon: Icons.flag_rounded, title: 'Status'),
                      infoCard([
                        MapEntry('Submitted On',
                            '${nominationDetail['created_on'] ?? ''}'),
                        MapEntry(
                            'Remark', '${nominationDetail['remark'] ?? ''}'),
                      ]),
                      ScrutinySectionHeader(
                          icon: Icons.badge_rounded, title: 'Candidate Details'),
                      infoCard([
                        MapEntry('Contesting For',
                            '${nominationDetail['contesting_for'] ?? ''}'),
                        MapEntry('First Name',
                            '${nominationDetail['first_name'] ?? ''}'),
                        MapEntry(
                            'Last Name',
                            (nominationDetail['last_name'] ?? '').toString().isEmpty
                                ? '--'
                                : nominationDetail['last_name']),
                        MapEntry('Mobile', '${nominationDetail['mobile'] ?? ''}'),
                        MapEntry('Email', '${nominationDetail['email'] ?? ''}'),
                        MapEntry('Date of Birth', '${nominationDetail['dob'] ?? ''}'),
                        MapEntry('Gender',
                            nominationDetail['gender'] == null
                                ? ''
                                : (nominationDetail['gender'] == "M"
                                    ? 'Male'
                                    : 'Female')),
                        MapEntry(
                            'State',
                            logic.stateList!
                                    .firstWhere((element) =>
                                        element.stateCode ==
                                        '${nominationDetail['state']}',
                                        orElse: () => logic.stateList!.first)
                                    .name),
                        MapEntry(
                            'District', '${nominationDetail['ds_name'] ?? ''}'),
                        MapEntry('College', '${nominationDetail['as_name'] ?? ''}'),
                        MapEntry(
                            'Category',
                            '${logic.category[nominationDetail['category']] ?? ''}'),
                        MapEntry(
                            'ID Value', '${nominationDetail['id_value'] ?? ''}'),
                        MapEntry('Student ID Value',
                            '${nominationDetail['student_id_value'] ?? ''}'),
                        MapEntry('Course', '${nominationDetail['course'] ?? ''}'),
                        MapEntry('Criminal Case',
                            '${nominationDetail['criminal_cases'] ?? ''}'),
                      ]),
                      ScrutinySectionHeader(
                          icon: Icons.folder_copy_rounded,
                          title: 'Documents'),
                      if (nominationDetail['caste_certificate_doc'] != null &&
                          nominationDetail['caste_certificate_doc'] != "")
                        docTile(
                            '${nominationDetail['caste_certificate_doc'] ?? ''}',
                            'Category Doc'),
                      if (nominationDetail['bpl_certificate_doc'] != null &&
                          nominationDetail['bpl_certificate_doc'] != "")
                        docTile(
                            '${nominationDetail['bpl_certificate_doc'] ?? ''}',
                            'BPL Card Doc'),
                      docTile('${nominationDetail['photo'] ?? ''}', 'Photo'),
                      docTile('${nominationDetail['id_front'] ?? ''}',
                          'ID Front View'),
                      docTile('${nominationDetail['id_back'] ?? ''}',
                          'ID Back View'),
                      if (nominationDetail['student_id_doc'] != null &&
                          nominationDetail['student_id_doc'] != "")
                        docTile('${nominationDetail['student_id_doc']}',
                            'Student ID Front'),
                      if (nominationDetail['student_id_back'] != null &&
                          nominationDetail['student_id_back'] != "")
                        docTile('${nominationDetail['student_id_back']}',
                            'Student ID Back'),
                      docTile('${nominationDetail['video'] ?? ''}', 'Video',
                          isVideo: true),
                      docTile('${nominationDetail['dob_proof_doc'] ?? ''}',
                          'DOB Proof Doc'),
                      if ('${nominationDetail['criminal_cases'] ?? '--'}' ==
                          'Yes')
                        docTile(
                            '${nominationDetail['CriminalCaseDoc'] ?? ''}',
                            'Criminal Case Doc'),
                    ],
                  ),
                ),
              ),
      );
    });
  }

  Widget _decisionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  /// One compact card per section instead of a full ScrutinyCard per field
  /// — cuts the repeated margin/padding/shadow overhead that was leaving a
  /// lot of empty space between single-line fields. Rows with an empty
  /// value are skipped entirely rather than shown as "--".
  Widget infoCard(List<MapEntry<String, String>> rows) {
    final filled = rows.where((e) => e.value.trim().isNotEmpty).toList();
    if (filled.isEmpty) return const SizedBox.shrink();
    return ScrutinyCard(
      child: Column(
        children: [
          for (int i = 0; i < filled.length; i++) ...[
            if (i != 0) Divider(height: 1, color: ScrutinyTheme.hairline),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(filled[i].key,
                        style: TextStyle(
                            color: Colors.grey[600], fontSize: 12.5)),
                  ),
                  Expanded(
                    child: Text(filled[i].value,
                        style: const TextStyle(
                            color: ScrutinyTheme.ink,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget docTile(String url, String title, {bool isVideo = false}) => ScrutinyCard(
        onTap: () {
          if (url.isEmpty) {
            CustomSnackBar.showErrorSnackBar('Doc not available');
            return;
          }
          if (isVideo) {
            Get.find<ROAccessController>().updateShowVideo(true);
            return;
          }
          showModalBottomSheet<void>(
            context: Get.context!,
            isDismissible: false,
            enableDrag: false,
            useRootNavigator: true,
            isScrollControlled: true,
            builder: (BuildContext context) {
              return InteractiveViewer(
                child: Container(
                    margin: const EdgeInsets.only(top: 100),
                    decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(24),
                            topRight: Radius.circular(24))),
                    width: double.maxFinite,
                    height: double.maxFinite,
                    child: ListView(children: [
                      Container(
                          decoration: const BoxDecoration(
                              gradient: ScrutinyTheme.heroGradient,
                              borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(24),
                                  topRight: Radius.circular(24))),
                          width: double.maxFinite,
                          padding:
                              const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 17),
                          child: Text(
                            title,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16),
                          )),
                      WidgetZoom(
                        heroAnimationTag: 'tag',
                        zoomWidget: Image.network(url),
                      ),
                      const SizedBox(height: 15),
                      ScrutinyGradientButton(
                        label: 'Back',
                        margin: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 5),
                        onTap: Get.back,
                      ),
                      const SizedBox(height: 10),
                    ])),
              );
            },
          );
        },
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.insert_drive_file_rounded,
              color: ScrutinyTheme.brand),
          title: Text(
            title,
            style: const TextStyle(
                color: ScrutinyTheme.ink, fontWeight: FontWeight.w600),
          ),
          trailing: const Text('View',
              style: TextStyle(
                  color: ScrutinyTheme.brand, fontWeight: FontWeight.bold)),
        ),
      );

  void showAlertDialog(String title, String memberId) async {
    final actionColor = {
      'Accept': const Color(0xFF2E7D32),
      'On Hold': const Color(0xFFB7791F),
      'Reject': const Color(0xFFC62828),
    }[title]!;
    final actionIcon = {
      'Accept': Icons.check_circle_rounded,
      'On Hold': Icons.pause_circle_rounded,
      'Reject': Icons.cancel_rounded,
    }[title]!;
    return Get.dialog(
      GetBuilder<ROAccessController>(builder: (logic) {
        return Dialog(
          backgroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(actionIcon, color: actionColor, size: 40),
                const SizedBox(height: 12),
                Text(title,
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: ScrutinyTheme.ink)),
                const SizedBox(height: 4),
                Text('Are you sure you want to mark this nomination as $title?',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                const SizedBox(height: 16),
                TextFormField(
                  decoration: InputDecoration(
                    labelText: 'Remark (optional)',
                    filled: true,
                    fillColor: const Color(0xFFF8FAFF),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide:
                          const BorderSide(color: ScrutinyTheme.brand, width: 1.5),
                    ),
                  ),
                  onChanged: (value) {
                    Log.printDLog(value);
                    logic.updateRemark(value);
                  },
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          side: const BorderSide(color: ScrutinyTheme.hairline),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: Get.back,
                        child: const Text('Cancel',
                            style: TextStyle(
                                color: ScrutinyTheme.ink,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: actionColor,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          Get.back();
                          logic.updateNominationStatus(
                              logic.roId,
                              memberId,
                              {
                                'Accept': 'ACCEPT',
                                'On Hold': 'ONHOLD',
                                'Reject': 'REJECT'
                              }[title]!);
                        },
                        child: Text(title,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class VideoPlayerExample extends StatefulWidget {
  const VideoPlayerExample({Key? key, required this.videoUrl})
      : super(key: key);
  final String videoUrl;
  @override
  State<VideoPlayerExample> createState() => _VideoPlayerExampleState();
}

class _VideoPlayerExampleState extends State<VideoPlayerExample> {
  late VideoPlayerController controller;

  @override
  void initState() {
    super.initState();
    controller = VideoPlayerController.network(widget.videoUrl);

    controller.addListener(() {
      setState(() {});
    });
    controller.setLooping(true);
    controller.initialize().then((_) => setState(() {}));
    controller.play();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomSheet: SizedBox(
        height: 60,
        child: CustomButton(
            labelText: 'Back',
            onTap: () {
              Get.find<ROAccessController>().updateShowVideo(false);
            }),
      ),
      body: Center(
        child: InkWell(
          onTap: () {
            if (controller.value.isPlaying) {
              controller.pause();
            } else {
              controller.play();
            }
          },
          child: AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: VideoPlayer(controller),
          ),
        ),
      ),
    );
  }
}
