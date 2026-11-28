import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:iyc/app/data/resources/remote/dio/dio_client.dart';
import 'package:iyc/app/data/resources/remote/dio/logging_interceptor.dart';
import 'package:iyc/app/data/resources/repository/ro_repo.dart';
import 'package:iyc/app/data/resources/urls.dart';
import 'package:iyc/app/modules/ro_access/ro_complaints_webview.dart';
import 'package:iyc/app/widgets/app_bar/appbar_image_1.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/app_export.dart';
import 'package:iyc/app/core/utils/progress_dialog_utils.dart';
import 'package:iyc/app/core/utils/snackbar.dart';
import 'package:iyc/app/routes/routes_management.dart';

/// Fetches getRODetails.php directly (independent of ROAccessController,
/// which isn't bound until the RO Access screen itself is pushed) and
/// returns the RO's own record only if they're actually a registered RO
/// (status SUCCESS, non-empty response, with an ID) — the one shared check
/// both "Nomination" and "Complaints" gate on, so access denial always
/// looks and behaves the same instead of one being a snackbar and the
/// other a separate blank screen.
Future<Map<String, dynamic>?> _fetchAuthorizedRoRecord() async {
  final prefs = await SharedPreferences.getInstance();
  final roRepo = RoRepo();
  roRepo.dioClient = DioClient(Urls.baseUrl, Dio(),
      loggingInterceptor: LoggingInterceptor(), sharedPreferences: prefs);
  final apiResponse = await roRepo.getRoDetails();
  if (apiResponse.response != null &&
      apiResponse.response!.statusCode == 200) {
    final decoded =
        jsonDecode(utf8.decode(base64Decode(apiResponse.response!.data)));
    if (decoded['status'] == 'SUCCESS') {
      final List response = decoded['response'] ?? [];
      if (response.isNotEmpty && response[0]['ID'] != null) {
        return Map<String, dynamic>.from(response[0]);
      }
    }
  }
  return null;
}

void _showNoRoAccessDialog() {
  Get.dialog(
    Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline_rounded,
                color: Color(0xff244974), size: 40),
            const SizedBox(height: 12),
            const Text("You don't have RO Access",
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Color(0xff244974))),
            const SizedBox(height: 6),
            Text("Please contact support if you believe this is a mistake.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[600], fontSize: 13)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff244974),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: Get.back,
                child: const Text('OK',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _openRoNomination() async {
  ProgressDialogUtils.showProgressIndicator();
  final record = await _fetchAuthorizedRoRecord();
  ProgressDialogUtils.closeDialog();
  if (record != null) {
    RoutesManagement.goToROAccessScreen();
  } else {
    _showNoRoAccessDialog();
  }
}

Future<void> _openRoComplaints() async {
  ProgressDialogUtils.showProgressIndicator();
  final record = await _fetchAuthorizedRoRecord();
  ProgressDialogUtils.closeDialog();
  if (record != null && record['STATE_CODE'] != null) {
    final stateCode = record['STATE_CODE'];
    final url =
        'https://api.iyc.in/ycea/ycea-api/service/nsui/api/v1.0/nComplaint.php?st=$stateCode';
    Get.to(() => RoComplaintsWebview(url: url));
  } else {
    _showNoRoAccessDialog();
  }
}


void showRoAccessBottomSheet(){
  mediaQueryData = MediaQuery.of(Get.context!);
  Get.bottomSheet(
    SafeArea(
      child: Container(
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24))
          ),
          width: double.maxFinite,
          height: 340.v,
          child: Column(
            children: [
              Container(
                width: double.maxFinite,
                margin: EdgeInsets.all(20.adaptSize),
                child: Row(
                  children: [
                    Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'RO Access',
                          style: TextStyle(
                              color: Color(0xff244974),
                              fontSize: 16,
                              fontWeight: FontWeight.w500),
                        ),
                        SizedBox(
                          height: 10.v,
                        ),
                        Text(
                          'Ro Access Home',
                          style: TextStyle(
                              color: Color(0xff869DB6),
                              fontSize: 12,
                              fontWeight: FontWeight.w400),
                        )
                      ],
                    ),
                    AppbarImage1(
                      onTap:(){
                        Get.back();
                      },
                      svgPath: ImageConstant.imgEpcircleclose,
                    ),
                  ],
                ),
              ),
              Divider(),
              SizedBox(height: 20,),
              Padding(
                  padding: EdgeInsets.only(left: 20.h, right: 20.h),
                  child: Column(
                    children: [
                      InkWell(
                        onTap: (){
                          Get.back();
                          _openRoNomination();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                          margin: const EdgeInsets.only(bottom: 8),
                          // height: 75,
                          width: mediaQueryData.size.width,
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE6E6E6), width: 1)),
                          child: SizedBox(
                            height: 39,
                            child: Row(
                              children: [
                                Text(
                                  'Nomination',
                                  style: const TextStyle(
                                    color: Color(0xff244974),
                                    fontFamily: 'Roboto',
                                    fontSize: 15.0,
                                    fontStyle: FontStyle.normal,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const Spacer(),
                                const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xff869DB6),)
                              ],
                            ),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: (){
                          Get.back();
                          CustomSnackBar.showAlertSnackBar('Coming soon');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                          margin: const EdgeInsets.only(bottom: 8),
                          // height: 75,
                          width: mediaQueryData.size.width,
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE6E6E6), width: 1)),
                          child: SizedBox(
                            height: 39,
                            child: Row(
                              children: [
                                Text(
                                  'Membership',
                                  style: const TextStyle(
                                    color: Color(0xff244974),
                                    fontFamily: 'Roboto',
                                    fontSize: 15.0,
                                    fontStyle: FontStyle.normal,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const Spacer(),
                                const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xff869DB6),)
                              ],
                            ),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: (){
                          Get.back();
                          _openRoComplaints();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                          margin: const EdgeInsets.only(bottom: 8),
                          width: mediaQueryData.size.width,
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE6E6E6), width: 1)),
                          child: SizedBox(
                            height: 39,
                            child: Row(
                              children: [
                                Text(
                                  'Complaints',
                                  style: const TextStyle(
                                    color: Color(0xff244974),
                                    fontFamily: 'Roboto',
                                    fontSize: 15.0,
                                    fontStyle: FontStyle.normal,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const Spacer(),
                                const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xff869DB6),)
                              ],
                            ),
                          ),
                        ),
                      )
                    ],
                  )),
            ],
          )
      ),
    ),
    ignoreSafeArea: false
  );
}