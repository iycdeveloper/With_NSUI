import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:iyc/app/core/utils/logger.dart';
import 'package:iyc/app/core/utils/progress_dialog_utils.dart';
import 'package:iyc/app/core/utils/snackbar.dart';
import 'package:iyc/app/data/resources/remote/dio/dio_client.dart';
import 'package:iyc/app/data/resources/remote/dio/logging_interceptor.dart';
import 'package:iyc/app/data/resources/repository/constant_repo.dart';
import 'package:iyc/app/data/resources/repository/ro_repo.dart';
import 'package:iyc/app/data/resources/services/db_services.dart';
import 'package:iyc/app/data/resources/urls.dart';
import 'package:iyc/app/modules/ro_access/ro_nomination_list_screen.dart';
import 'package:iyc/app/widgets/bottom_sheet/new_success_bottomshhet.dart';
import 'package:iyc/model/api_model/base/api_response.dart';
import 'package:iyc/model/data_model/dropdown_item.dart';
import 'package:iyc/model/offline_model/database/assembly.dart';
import 'package:iyc/model/offline_model/database/category.dart';
import 'package:iyc/model/offline_model/database/districts.dart';
import 'package:iyc/model/offline_model/database/states.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ROAccessController extends GetxController {
  TextEditingController mobileId = TextEditingController();

//for edit
  GlobalKey<FormState> firstFormKey = GlobalKey<FormState>();
  TextEditingController usernameController = TextEditingController();
  TextEditingController lastNameController = TextEditingController();
  bool disableFields = false;
  String? selectedGender;
  String? selectedDate;
  DateTime eventDate = DateTime.now();
  bool enableDOBEdit = false;
  List<DropdownItem> genders = [
    DropdownItem("Male", "M"),
    DropdownItem("Female", "F"),
    DropdownItem("Other", "O"),
  ];
  String? selectedCategory;
  List<Category>? categoryList;

  Districts? selectedEditDistrict;
  Assembly? selectedEditAssembly;
  String? selectedEditMandalam;
  List<Districts>? districtListEditScreen;
  getDistrictListeditScreen() async {
    // districtList = await DbServices.db.getDistrict(selectedState!);
    districtListEditScreen =
        await DbServices.db.getAllDistrict(nominationEditDetails['state']);
    Log.printILog(selectedState!.stateCode);
    Log.printILog(districtListEditScreen!.length);
    update();
    return true;
  }

  Completer<void>? updateDialogCompleter;

  void handleUpdateBox() {
    if (updateDialogCompleter != null) return;

    updateDialogCompleter = Completer();
    CustomSnackBar.showUpdateAppBox();
  }

  changeSelectedDistrict(Districts district) {
    selectedEditDistrict = district;
    // selectedDisName = district.name;

    // clearAssembly();
    selectedEditAssembly = null;
    selectedEditMandalam = null;
    assemblyListeditScreen = [];
    mandalamListEditDropDown = [];
    update();
    getAssemblyListEditScreen();
  }

  getMandalamListEditScreen() async {
    var mandalamList = await DbServices.db.getAllMandalams(
        selectedEditAssembly!,
        stateCode: nominationEditDetails['state']);
    if (mandalamList.isNotEmpty) {
      mandalamListEditDropDown = List.generate(
          mandalamList.length,
          (index) => DropdownItem(mandalamList[index].mandalamName,
              mandalamList[index].mandalamCode));
    }
    update();
  }

  clearAssembly() {
    // selectedAssemblyName = defaultAssembly;
    selectedEditAssembly = null;
    update();
  }

  List<DropdownItem>? mandalamListEditDropDown;

  List<Assembly>? assemblyListeditScreen;

  getAssemblyListEditScreen() async {
    assemblyListeditScreen = await DbServices.db.getAllAssembly(
        selectedEditDistrict!,
        stateCode: nominationEditDetails['state'].toString());
    update();
    return true;
  }

  changeSelectedAssemblyEditScreen(Assembly assembly) {
    selectedEditAssembly = assembly;
    // selectedAssemblyName = assembly.name;
    selectedEditMandalam = null;
    getMandalamListEditScreen();
    update();
  }

  changeGender(String val) {
    selectedGender = val;
    update();
  }

  changeCategory(String val) {
    selectedCategory = val;
    update();
  }

  changeDate(DateTime timeData) {
    selectedDate = "${timeData.day}-${timeData.month}-${timeData.year}";
    eventDate = timeData;
    update();
  }

  dynamic nominationEditDetails;
  clearAllEditScreen() {
    selectedEditAssembly = null;
    selectedEditCandidature = null;
    selectedEditDistrict = null;
    selectedEditMandalam = null;
    // mandalamListEditDropDown!.clear();
  }

  editInitcall(dynamic nominationDetails2) async {
    clearAllEditScreen();
    nominationEditDetails = nominationDetails2;

    // District is the only one of the old generic hierarchy fields that can
    // meaningfully apply to a Nomination record (real place names);
    // Assembly/Mandalam never match — a college name or an empty string for
    // a State-level nomination isn't a real Assembly/Mandalam constituency —
    // so those are intentionally not looked up or shown here any more.
    var districtList =
        await DbServices.db.getAllDistrict(nominationEditDetails['state']);
    for (var i in districtList) {
      if (i.name == nominationEditDetails['ds_name']) {
        selectedEditDistrict = i;
      }
    }

    getDistrictListeditScreen();
    usernameController.text = nominationDetails2['first_name'] ?? '';
    lastNameController.text = nominationDetails2['last_name'] ?? '';
    if (nominationDetails2['gender'] != null) {
      final matches = genders
          .where((test) => test.value == nominationDetails2['gender']);
      if (matches.isNotEmpty) selectedGender = matches.first.value;
    }
    if (nominationDetails2['dob'] != null &&
        nominationDetails2['dob'].toString().isNotEmpty) {
      try {
        DateTime date =
            DateFormat("dd/MM/yyyy").parse(nominationDetails2['dob']);
        selectedDate = "${date.day}-${date.month}-${date.year}";
        eventDate = date;
      } catch (_) {}
    }

    if (nominationDetails2['category'] != null && categoryList != null) {
      final matches = categoryList!.where(
          (test) => nominationDetails2['category'] == test.categoryCode);
      if (matches.isNotEmpty) selectedCategory = matches.first.categoryCode;
    }
    if (nominationDetails2['contesting_for'] != null) {
      final matches = candidateLevelList.where((test) =>
          test.name.toLowerCase() ==
          nominationDetails2['contesting_for'].toString().toLowerCase());
      if (matches.isNotEmpty) selectedEditCandidature = matches.first.value;
    }
    update();
  }

  bool validateEditpage() {
    if (firstFormKey.currentState!.validate()) {
    } else {
      return false;
    }
    if (selectedGender == null) {
      CustomSnackBar.showErrorSnackBar('Select Gender');
      return false;
    }
    if (selectedCategory == null) {
      CustomSnackBar.showErrorSnackBar('Select Category');
      return false;
    }
    if (selectedDate == null) {
      CustomSnackBar.showErrorSnackBar('Select DOB');
      return false;
    }

    if (selectedEditCandidature == null) {
      CustomSnackBar.showErrorSnackBar('Select Ballot');
      return false;
    }

    if (selectedEditDistrict == null) {
      CustomSnackBar.showErrorSnackBar('Select District');
      return false;
    }
    if (selectedEditAssembly == null) {
      CustomSnackBar.showErrorSnackBar('Select Assembly');
      return false;
    }
    if (selectedEditMandalam == null) {
      CustomSnackBar.showErrorSnackBar('Select Mandalam');
      return false;
    }

    return true;
  }

  void onEditSubmit(BuildContext context) {
    if (validateEditpage()) {
      editValidate(context);
    }
  }

  editValidate(BuildContext context) async {
    // selectedEditCandidature holds the BALLOT text (e.g. "COLLEGE"), but
    // MASTER_LEVEL_ID needs the real Nomination LEVEL code sent at
    // submission time (nominations_provider.dart / _phase2.dart).
    String memberlevelid = '';
    if (selectedEditCandidature == 'STATE PRESIDENT') {
      memberlevelid = '10';
    } else if (selectedEditCandidature == 'DISTRICT PRESIDENT') {
      memberlevelid = '20';
    } else if (selectedEditCandidature == 'COLLEGE') {
      memberlevelid = '30';
    } else if (selectedEditCandidature == 'STATE COMMITTEE') {
      memberlevelid = '50';
    }
    update();

    // String assemblycode = '';
    // String districcode = '';
    // Assembly? assemblyList2;
    // String mandalamcode = '';

    // var assemblyList = await DbServices.db
    //     .getAllAssemblyByState(nominationEditDetails['state']);
    // for (var i in assemblyList) {
    //   if (i.name == nominationEditDetails['as_name']) {
    //     assemblyList2 = i;
    //   }
    // }
    // var districtList =
    //     await DbServices.db.getAllDistrict(nominationEditDetails['state']);
    // for (var i in districtList) {
    //   if (i.name == nominationEditDetails['ds_name']) {
    //     districcode = i.districtCode;
    //   }
    // }

    // var mandalamList = await DbServices.db.getAllMandalams(assemblyList2!,
    //     stateCode: nominationEditDetails['state']);
    // for (var i in mandalamList) {
    //   if (i.mandalamName == nominationEditDetails['mandalam_name']) {
    //     mandalamcode = i.mandalamCode;
    //   }
    // }

    Map<String, String> data = {
      "RO_ID": roId,
      "MEMBER_ID": nominationEditDetails['member_id'],
      "STATE_CODE": nominationEditDetails['state'],
      "DISTRICT_CODE": selectedEditDistrict!.districtCode,
      "ASSEMBLY_CODE": selectedEditAssembly!.assemblyCode,
      "MANDALAM_CODE": selectedEditMandalam!,
      "CONTESTING_FOR": selectedEditCandidature!,
      "MASTER_LEVEL_ID": "$memberlevelid",
      "FIRST_NAME": usernameController.text,
      "LAST_NAME": lastNameController.text,
      "DOB": "${eventDate.day}/${eventDate.month}/${eventDate.year}",
      "GENDER": "$selectedGender",
      "CATEGORY": selectedCategory!
    };
    Log.printELog(data);
    ProgressDialogUtils.showProgressIndicator();
    ApiResponse apiResponse = await roRepo.editNominationDetails(data);
    if (apiResponse.response != null &&
        apiResponse.response!.statusCode == 200) {
      final responseDecoded =
          jsonDecode(utf8.decode(base64Decode(apiResponse.response!.data)));
      if (responseDecoded['status'] == "SUCCESS") {
        ProgressDialogUtils.closeDialog();
        Get.back();
        await newSuccessBotttomSheet(
            'Ro Edit', 'Assignment added successfully', '', ' Back');
      } else {
        Get.back();
        if (responseDecoded['error_code'] == 1001) {
          handleUpdateBox();
        } else if (responseDecoded['error_code'] == 9999) {
          CustomSnackBar.showErrorSnackBar(responseDecoded['response']);
        } else {}
      }
    } else {
      Get.back();
      CustomSnackBar.showErrorSnackBar(apiResponse.error);
    }
  }
//

  bool loadingPage = false;
  bool showVideo = false;

  /// null = still checking getRODetails.php; true/false = checked.
  bool? hasRoAccess;

  List<dynamic> batchMapList = [];
  SharedPreferences? sharedPreferences;
  late final RoRepo roRepo;

  States? selectedState;
  String? selectedDistrict;
  Districts? selectedDistrict1;
  String? selectedAssembly;
  String? selectedMandalamBlockWard;
  String? selectedCandidature;
  String? selectedEditCandidature;

  List<States>? stateList;
  List<DropdownItem> districtDropdownItems = [];
  List<DropdownItem> assemblyDropdownItems = [];
  List<DropdownItem> mandalamDropdownItems = [];
  List<DropdownItem> candidatureDropdownItems = [];

  /// Single "University/College" level for the "COLLEGE" ballot — same
  /// field Nomination itself submits as ASSEMBLY_CODE, fetched live via
  /// ConstantApiRepo since the generic offline Assembly/Mandalam DB this
  /// module otherwise uses has no concept of colleges.
  late final ConstantApiRepo constantApiRepo;
  String? selectedCollege;
  List<DropdownItem> collegeDropdownItems = [];

  List<dynamic> nominationDetails = [];

  dynamic selectedNomination;

  Map<String, String> category = {
    'G': 'General',
    'B': 'MBC/EBC',
    'M': 'Minority',
    'V': 'NT/VJNT',
    'O': 'OBC',
    'S': 'SC',
    'ST': 'T',
    'EBC': 'EBC'
  };

  /// Only the ballot types that actually exist in Nomination (Phase 1 +
  /// Phase 2 simplified form) — not the generic IYC org-hierarchy levels
  /// (State/District GS, Assembly, Mandalam) this list was copied from.
  /// Values are the literal "BALLOT" name strings getNomination.php expects
  /// (confirmed against a live request/response), NOT the numeric LEVEL
  /// code nominations_provider.dart sends at submission time — those are
  /// two different conventions on the backend.
  List<DropdownItem> candidateLevelList = [
    DropdownItem("State President", "STATE PRESIDENT"),
    DropdownItem("District President", "DISTRICT PRESIDENT"),
    DropdownItem("College/University President", "COLLEGE"),
    DropdownItem("State Committee", "STATE COMMITTEE"),
  ];

  String roId = '';

  void updateRemark(String value) {
    remarkText = value;
    update();
  }

  Color getStatusColor(String status) {
    if (status == "ACCEPT") return Colors.green;
    if (status == "ONHOLD") return Colors.yellow;
    if (status == 'REJECT') return Colors.red;
    return Colors.black;
  }

  @override
  void onInit() async {
    sharedPreferences = await SharedPreferences.getInstance();
    roRepo = RoRepo();
    roRepo.dioClient = DioClient(Urls.baseUrl, Dio(),
        loggingInterceptor: LoggingInterceptor(),
        sharedPreferences: sharedPreferences!);
    constantApiRepo = ConstantApiRepo(
        dioClient: DioClient(Urls.baseUrl, Dio(),
            loggingInterceptor: LoggingInterceptor(),
            sharedPreferences: sharedPreferences!));
    await getStatesList();
    categoryList = await DbServices.db.getAllCategory();

    roId = await getRoDetails();
    update();
    super.onInit();
  }

  void updateShowVideo(bool value) {
    showVideo = value;
    update();
  }

  Future<void> getStatesList() async {
    var tempStateList = await DbServices.db.getAllStates(true);
    stateList = [];
    for (var i in tempStateList) {
      if (['TS', 'U1', 'U2', 'U3'].contains(i.stateCode)) {
      } else {
        stateList!.add(i);
      }
    }
    update();
  }

  Future<void> getDistrictList() async {
    districtDropdownItems.clear();
    var districtList =
        await DbServices.db.getAllDistrict(selectedState!.stateCode);

    for (var i in districtList) {
      districtDropdownItems.add(DropdownItem(i.name, i.districtCode));
    }
    update();
  }

  Future<void> getAssemblyList() async {
    assemblyDropdownItems.clear();
    var assemblyList = await DbServices.db.getAllAssembly(
      Districts(
          id: 0,
          districtCode: selectedDistrict!,
          name: 'name',
          stateCode: selectedState!.stateCode,
          isEnabled: 'isEnabled'),
    );
    for (var i in assemblyList) {
      assemblyDropdownItems.add(DropdownItem(i.name, i.assemblyCode));
    }
    update();
  }

  Future<void> getMandalamList() async {
    mandalamDropdownItems.clear();
    var assemblyList = await DbServices.db.getAllMandalams(
      Assembly(
          id: 0,
          districtCode: selectedDistrict!,
          name: 'name',
          stateCode: selectedState!.stateCode,
          isEnabled: 'isEnabled',
          assemblyCode: selectedAssembly!),
    );
    for (var i in assemblyList) {
      mandalamDropdownItems.add(DropdownItem(i.mandalamName, i.mandalamCode));
    }
    update();
  }

  void onChangeState(States value) async {
    Log.printDLog('Selected state ${value.stateCode}');
    selectedState = value;
    selectedDistrict = null;
    selectedAssembly = null;
    selectedMandalamBlockWard = null;
    districtDropdownItems.clear();
    assemblyDropdownItems.clear();
    mandalamDropdownItems.clear();
    await getDistrictList();
    update();
  }

  void changeDistrict(String district) async {
    selectedDistrict = district;
    selectedAssembly = null;
    selectedMandalamBlockWard = null;
    mandalamDropdownItems.clear();
    assemblyDropdownItems.clear();
    selectedCollege = null;
    collegeDropdownItems.clear();
    var assemblyList = await DbServices.db.getAllAssembly(
        Districts(
            id: 0,
            districtCode: selectedDistrict!,
            name: 'name',
            stateCode: selectedState!.stateCode,
            isEnabled: 'isEnabled'),
        stateCode: selectedState!.stateCode);
    for (var i in assemblyList) {
      assemblyDropdownItems.add(DropdownItem(i.name, i.assemblyCode));
    }
    if (selectedCandidature == "COLLEGE") {
      await getCollegeList();
    }
    update();
  }

  void changeAssembly(String assembly) async {
    selectedAssembly = assembly;
    selectedMandalamBlockWard = null;
    await getMandalamList();
    update();
  }

  /// Single "University/College" level for the "COLLEGE" ballot — same live
  /// API (ConstantApiRepo.getUniversityBallotApi) and response fields
  /// (college_code/college_name) Nomination itself uses to populate
  /// ASSEMBLY_CODE/ASSEMBLY_NAME at submission time.
  Future<void> getCollegeList() async {
    collegeDropdownItems.clear();
    selectedCollege = null;
    ApiResponse apiResponse = await constantApiRepo.getUniversityBallotApi(
        selectedState?.stateCode, selectedDistrict);
    if (apiResponse.response != null &&
        apiResponse.response!.statusCode == 200) {
      final responseDecoded =
          jsonDecode(utf8.decode(base64Decode(apiResponse.response!.data)));
      if (responseDecoded['status'] == "SUCCESS") {
        for (var i in responseDecoded["response"]) {
          collegeDropdownItems
              .add(DropdownItem(i['college_name'], i['college_code']));
        }
      }
    }
    update();
  }

  void changeCollege(String college) {
    selectedCollege = college;
    update();
  }

  void changeMandalameditscreen(value) {
    selectedEditMandalam = value;
    update();
  }

  void changeMandalam(String mandalam) async {
    selectedMandalamBlockWard = mandalam;
    update();
  }

  void changeCandidature(String candidature) async {
    if (selectedCandidature == candidature) return;
    selectedCandidature = candidature;
    // selectedState = null;
    selectedDistrict = null;
    selectedAssembly = null;
    selectedMandalamBlockWard = null;
    selectedCollege = null;
    collegeDropdownItems.clear();
    update();
  }

  void changeEditCandidature(String candidature) async {
    if (selectedEditCandidature == candidature) return;
    selectedEditCandidature = candidature;
    update();
  }

  void showNominationDetail(dynamic nominationDetail) {
    selectedNomination = nominationDetail;
    update();
  }

  /// getRODetails.php now returns a list of RO records, e.g.
  /// {"status":"SUCCESS","response":[{"ID":"2","FIRST_NAME":"Spurthi","STATE_CODE":"BR"}]}
  /// rather than the RO_ID as a bare string. Only a SUCCESS status with a
  /// non-empty list means this user is actually a registered RO — anything
  /// else (error status, or an empty list) must block access entirely
  /// rather than let them browse the filter screen with an empty RO_ID.
  Future<String> getRoDetails() async {
    loadingPage = true;
    ApiResponse apiResponse = await roRepo.getRoDetails();

    if (apiResponse.response != null &&
        apiResponse.response!.statusCode == 200) {
      final responseDecoded =
          jsonDecode(utf8.decode(base64Decode(apiResponse.response!.data)));
      print(responseDecoded);
      if (responseDecoded['status'] == "SUCCESS") {
        final List response = responseDecoded['response'] ?? [];
        if (response.isNotEmpty && response[0]['ID'] != null) {
          hasRoAccess = true;
          loadingPage = true;
          update();
          return '${response[0]['ID']}';
        }
        hasRoAccess = false;
        loadingPage = false;
        update();
        return '';
      } else {
        hasRoAccess = false;
        loadingPage = false;
        update();
        if (responseDecoded['error_code'] == 1001) {
          handleUpdateBox();
        } else if (responseDecoded['error_code'] == 9999) {
          CustomSnackBar.showErrorSnackBar(responseDecoded['response']);
        } else {}
        return '';
      }
    }
    hasRoAccess = false;
    return '';
  }

  Future<void> getNomination() async {
    nominationDetails.clear();
    update();
    if (selectedState == null) {
      CustomSnackBar.showErrorSnackBar('Select state');
      return;
    }
    ProgressDialogUtils.showProgressIndicator();
    ApiResponse apiResponse = await roRepo.getNomination(
        roId: roId,
        ballot: selectedCandidature,
        state: selectedState!.stateCode,
        district: selectedDistrict,
        // The selected College is sent as ASSEMBLY_CODE — selectedAssembly
        // is the old generic-hierarchy field, unused by any Nomination
        // ballot type now.
        assembly: selectedCollege,
        mandalam: selectedMandalamBlockWard);
    if (apiResponse.response != null &&
        apiResponse.response!.statusCode == 200) {
      final responseDecoded =
          jsonDecode(utf8.decode(base64Decode(apiResponse.response!.data)));
      if (responseDecoded['status'] == "SUCCESS") {
        nominationDetails = responseDecoded["response"];
        ProgressDialogUtils.closeDialog();
        update();
        if (nominationDetails.isNotEmpty) {
          Get.to(() => const RoNominationListScreen());
        } else {
          _showNoDataDialog();
        }
      } else {
        ProgressDialogUtils.closeDialog();
        if (responseDecoded['error_code'] == 1001) {
          handleUpdateBox();
        } else if (responseDecoded['error_code'] == 9999) {
          CustomSnackBar.showErrorSnackBar(responseDecoded['response']);
        } else {
          // e.g. error_code 1000 "No data found" for this ballot/filter.
          _showNoDataDialog();
        }
      }
    }
  }

  void _showNoDataDialog() {
    Get.dialog(
      AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('No data'),
        content: const Text(
            'No nominations were found for the selected ballot and filters.'),
        actions: [
          TextButton(
            onPressed: Get.back,
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  String remarkText = '';

  Future<void> updateNominationStatus(
      String roId, String memberId, String nominationStatus) async {
    ProgressDialogUtils.showProgressIndicator();
    ApiResponse apiResponse = await roRepo.updateNominationStatus(
        roId, memberId, nominationStatus, remarkText);
    if (apiResponse.response != null &&
        apiResponse.response!.statusCode == 200) {
      final responseDecoded =
          jsonDecode(utf8.decode(base64Decode(apiResponse.response!.data)));
      if (responseDecoded['status'] == "SUCCESS") {
        ProgressDialogUtils.closeDialog();
        getNomination();
        Get.back();
        Get.back();
        CustomSnackBar.showSuccessSnackBar(responseDecoded['response']);
      } else {
        ProgressDialogUtils.closeDialog();
        getNomination();
        Get.back();
        Get.back();
        if (responseDecoded['error_code'] == 1001) {
          handleUpdateBox();
        } else if (responseDecoded['error_code'] == 9999) {
          CustomSnackBar.showErrorSnackBar(responseDecoded['response']);
        } else {}
      }
    }
  }

  Future<void> searchRoPaymentStatus(String str) async {
    ProgressDialogUtils.showProgressIndicator();
    ApiResponse apiResponse = await roRepo.checkRoPayment(str);
    if (apiResponse.response != null &&
        apiResponse.response!.statusCode == 200) {
      final responseDecoded =
          jsonDecode(utf8.decode(base64Decode(apiResponse.response!.data)));
      print(responseDecoded);
      if (responseDecoded['status'] == "SUCCESS") {
        Get.back();
        batchMapList = responseDecoded["response"];
        update();
      } else {
        Get.back();
        update();
        if (responseDecoded['error_code'] == 1001) {
          handleUpdateBox();
        } else if (responseDecoded['error_code'] == 9999) {
          CustomSnackBar.showErrorSnackBar(responseDecoded['response']);
        } else {}
      }
    }
  }
}
