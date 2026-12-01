import '../roster/roster_models.dart';
import 'student_grade.dart';

class StudentDetail {
  static const defaultMotto = '每天都是，更棒的自己！';
  static const _unchanged = Object();
  final Map<String, dynamic>? persistedProfile;
  final String motto;
  String get displayMotto => motto.trim().isEmpty ? defaultMotto : motto.trim();
  final String? id;
  final String name;
  final String classLocation;
  final String locationId;
  final String? enrollmentStartDate;
  final int enrollmentRevision, revision;
  final bool archived, enrollmentStartKnown;
  final String gender;
  final String phone;
  final DateTime birthday;
  final String idNumber;
  final String school;

  /// 老師填寫的年級（1～12）與填寫時的民國學年度（FB-A8）。
  final int? grade, gradeSchoolYear;

  /// 載入時的民國學年度，依管理者設定的開學日計算；不寫進資料庫。
  final int? schoolYear;
  final String email;
  final EconomicStatus economicStatus;

  // 法定代理人或監護人資料
  final String guardianName;
  final String guardianIdNumber;
  final String guardianCompany;
  final String guardianPhone;
  final String guardianEmail;

  // 緊急聯絡人
  final String emergencyContactName;
  final String emergencyContactIdNumber;
  final String emergencyContactCompany;
  final String emergencyContactPhone;
  final String emergencyContactEmail;
  final String description;

  // 其他
  final bool hasSpecialDisease;
  final String? specialDiseaseDescription;
  final bool isSpecialStudent;
  final String? specialStudentDescription;
  final bool needsPickup;
  final String? pickupRequirementDescription;
  final FamilyStatus familyStatus;
  final EthnicStatus ethnicStatus;
  final String interest;
  final String abilityEvaluation;
  final String learningGoals;
  final String resourcesAndScholarships;
  final String talentClass;
  final String specialCourse;
  final String studentIntroduction;
  final String? avatar;
  final String? profileFileName;

  StudentDetail({
    this.motto = '',
    this.persistedProfile,
    this.id,
    this.locationId = '',
    this.enrollmentStartDate,
    this.enrollmentRevision = 0,
    this.revision = 0,
    this.archived = false,
    this.enrollmentStartKnown = true,
    required this.name,
    required this.classLocation,
    required this.gender,
    required this.phone,
    required this.birthday,
    required this.idNumber,
    required this.school,
    required this.email,
    required this.economicStatus,
    required this.guardianName,
    required this.guardianIdNumber,
    required this.guardianCompany,
    required this.guardianPhone,
    required this.guardianEmail,
    required this.emergencyContactName,
    required this.emergencyContactIdNumber,
    required this.emergencyContactCompany,
    required this.emergencyContactPhone,
    required this.emergencyContactEmail,
    required this.hasSpecialDisease,
    this.specialDiseaseDescription,
    required this.isSpecialStudent,
    this.specialStudentDescription,
    required this.needsPickup,
    this.pickupRequirementDescription,
    required this.familyStatus,
    required this.ethnicStatus,
    required this.interest,
    required this.abilityEvaluation,
    required this.learningGoals,
    required this.resourcesAndScholarships,
    required this.talentClass,
    required this.specialCourse,
    required this.studentIntroduction,
    this.avatar,
    this.profileFileName,
    required this.description,
    this.grade,
    this.gradeSchoolYear,
    this.schoolYear,
  });

  /// 現在的年級：每過一個開學日加一。
  int? get currentGrade => StudentGrade.current(
      grade, gradeSchoolYear, schoolYear ?? gradeSchoolYear ?? 0);

  /// 表單選了 [selected] 之後要存的年級欄位。沒有改變時沿用原值，
  /// 避免只是打開、存檔就把填寫學年度改掉。
  ({int? grade, int? gradeSchoolYear}) gradeFieldsFor(int? selected) {
    if (selected == currentGrade) {
      return (grade: grade, gradeSchoolYear: gradeSchoolYear);
    }
    if (selected == null) return (grade: null, gradeSchoolYear: null);
    return (
      grade: selected,
      gradeSchoolYear: schoolYear ??
          StudentGrade.schoolYearOf(
              BusinessDate.today().value, SchoolYearStart.fallback)
    );
  }

  factory StudentDetail.fromJson(Map<String, dynamic> input) {
    final json = {...StudentDetail.empty().toJson(), ...input};
    return StudentDetail(
      persistedProfile: Map<String, dynamic>.unmodifiable(input),
      motto: json['motto'] as String? ?? '',
      id: json['id'],
      locationId: json['locationId'] as String? ?? '',
      enrollmentStartDate: json['enrollmentStartDate'] as String?,
      enrollmentRevision: json['enrollmentRevision'] as int? ?? 0,
      revision: json['revision'] as int? ?? 0,
      archived: json['archived'] as bool? ?? false,
      enrollmentStartKnown: json['enrollmentStartKnown'] as bool? ?? true,
      name: json['name'],
      classLocation: json['classLocation'],
      gender: json['gender'],
      phone: json['phone'],
      birthday: json['birthday'] is DateTime
          ? json['birthday']
          : DateTime.parse(json['birthday']),
      idNumber: json['idNumber'],
      school: json['school'],
      email: json['email'],
      economicStatus: EconomicStatus.values[json['economicStatus']],
      guardianName: json['guardianName'],
      guardianIdNumber: json['guardianIdNumber'],
      guardianCompany: json['guardianCompany'],
      guardianPhone: json['guardianPhone'],
      guardianEmail: json['guardianEmail'],
      emergencyContactName: json['emergencyContactName'],
      emergencyContactIdNumber: json['emergencyContactIdNumber'],
      emergencyContactCompany: json['emergencyContactCompany'],
      emergencyContactPhone: json['emergencyContactPhone'],
      emergencyContactEmail: json['emergencyContactEmail'],
      hasSpecialDisease: json['hasSpecialDisease'],
      specialDiseaseDescription: json['specialDiseaseDescription'],
      isSpecialStudent: json['isSpecialStudent'],
      specialStudentDescription: json['specialStudentDescription'],
      needsPickup: json['needsPickup'],
      pickupRequirementDescription: json['pickupRequirementDescription'],
      familyStatus: FamilyStatus.values[json['familyStatus']],
      ethnicStatus: EthnicStatus.values[json['ethnicStatus']],
      interest: json['interest'],
      abilityEvaluation: json['abilityEvaluation'],
      learningGoals: json['learningGoals'],
      resourcesAndScholarships: json['resourcesAndScholarships'],
      talentClass: json['talentClass'],
      specialCourse: json['specialCourse'],
      studentIntroduction: json['studentIntroduction'],
      avatar: json['avatar'],
      profileFileName: json['profileFileName'],
      description: json['description'],
      grade: (json['grade'] as num?)?.toInt(),
      gradeSchoolYear: (json['gradeSchoolYear'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'motto': motto.trim(),
      'id': id,
      'locationId': locationId,
      'enrollmentStartDate': enrollmentStartDate,
      'enrollmentRevision': enrollmentRevision,
      'revision': revision,
      'archived': archived,
      'enrollmentStartKnown': enrollmentStartKnown,
      'name': name,
      'classLocation': classLocation,
      'gender': gender,
      'phone': phone,
      'birthday': birthday,
      'idNumber': idNumber,
      'school': school,
      'email': email,
      'economicStatus': economicStatus.index,
      'guardianName': guardianName,
      'guardianIdNumber': guardianIdNumber,
      'guardianCompany': guardianCompany,
      'guardianPhone': guardianPhone,
      'guardianEmail': guardianEmail,
      'emergencyContactName': emergencyContactName,
      'emergencyContactIdNumber': emergencyContactIdNumber,
      'emergencyContactCompany': emergencyContactCompany,
      'emergencyContactPhone': emergencyContactPhone,
      'emergencyContactEmail': emergencyContactEmail,
      'hasSpecialDisease': hasSpecialDisease,
      'specialDiseaseDescription': specialDiseaseDescription,
      'isSpecialStudent': isSpecialStudent,
      'specialStudentDescription': specialStudentDescription,
      'needsPickup': needsPickup,
      'pickupRequirementDescription': pickupRequirementDescription,
      'familyStatus': familyStatus.index,
      'ethnicStatus': ethnicStatus.index,
      'interest': interest,
      'abilityEvaluation': abilityEvaluation,
      'learningGoals': learningGoals,
      'resourcesAndScholarships': resourcesAndScholarships,
      'talentClass': talentClass,
      'specialCourse': specialCourse,
      'studentIntroduction': studentIntroduction,
      'avatar': avatar,
      'profileFileName': profileFileName,
      'description': description,
      'grade': grade,
      'gradeSchoolYear': gradeSchoolYear,
    };
  }

  /// 興趣、能力評估、學習目標、物資及獎助學金以前是下拉選單，只有 FlutterFlow
  /// 留下的假選項（FB-A11）。改成文字欄位後，這些假值當成空白顯示，資料不改寫。
  static const placeholderOptions = {'選項1', '選項2', '選項3'};

  static bool isPlaceholder(String? value) =>
      value != null && placeholderOptions.contains(value.trim());

  /// 表單與檢視頁要顯示的文字：假選項與 null 都當成空白。
  static String freeText(String? value) =>
      value == null || isPlaceholder(value) ? '' : value;

  /// 表單儲存的值：老師沒填新內容時，保留原本的假選項，不產生多餘的寫入。
  static String savedFreeText(String? original, String? input) {
    final text = input ?? '';
    return text.trim().isEmpty && isPlaceholder(original) ? original! : text;
  }

  static StudentDetail empty() {
    return StudentDetail(
      id: null,
      name: "",
      classLocation: "",
      gender: "男",
      phone: "",
      birthday: DateTime(DateTime.now().year - 15, 01, 01),
      idNumber: "",
      school: "",
      email: "",
      economicStatus: EconomicStatus.normal,
      guardianName: "",
      guardianIdNumber: "",
      guardianCompany: "",
      guardianPhone: "",
      guardianEmail: "",
      emergencyContactName: "",
      emergencyContactIdNumber: "",
      emergencyContactCompany: "",
      emergencyContactPhone: "",
      emergencyContactEmail: "",
      hasSpecialDisease: false,
      specialDiseaseDescription: null,
      isSpecialStudent: false,
      specialStudentDescription: null,
      needsPickup: false,
      pickupRequirementDescription: null,
      familyStatus: FamilyStatus.bothParents,
      ethnicStatus: EthnicStatus.none,
      interest: "",
      abilityEvaluation: "",
      learningGoals: "",
      resourcesAndScholarships: "",
      talentClass: "",
      specialCourse: "",
      studentIntroduction: "",
      avatar: null,
      profileFileName: null,
      description: "",
    );
  }

  StudentDetail copyWith({
    Map<String, dynamic>? persistedProfile,
    String? locationId,
    String? enrollmentStartDate,
    int? enrollmentRevision,
    int? revision,
    bool? archived,
    bool? enrollmentStartKnown,
    String? motto,
    String? id,
    String? name,
    String? classLocation,
    String? gender,
    String? phone,
    DateTime? birthday,
    String? idNumber,
    String? school,
    String? email,
    EconomicStatus? economicStatus,
    String? guardianName,
    String? guardianIdNumber,
    String? guardianCompany,
    String? guardianPhone,
    String? guardianEmail,
    String? emergencyContactName,
    String? emergencyContactIdNumber,
    String? emergencyContactCompany,
    String? emergencyContactPhone,
    String? emergencyContactEmail,
    bool? hasSpecialDisease,
    String? specialDiseaseDescription,
    bool? isSpecialStudent,
    String? specialStudentDescription,
    bool? needsPickup,
    String? pickupRequirementDescription,
    FamilyStatus? familyStatus,
    EthnicStatus? ethnicStatus,
    String? interest,
    String? abilityEvaluation,
    String? learningGoals,
    String? resourcesAndScholarships,
    String? talentClass,
    String? specialCourse,
    String? studentIntroduction,
    Object? avatar = _unchanged,
    Object? profileFileName = _unchanged,
    String? description,
    Object? grade = _unchanged,
    Object? gradeSchoolYear = _unchanged,
    int? schoolYear,
  }) {
    return StudentDetail(
      persistedProfile: persistedProfile ?? this.persistedProfile,
      locationId: locationId ?? this.locationId,
      enrollmentStartDate: enrollmentStartDate ?? this.enrollmentStartDate,
      enrollmentRevision: enrollmentRevision ?? this.enrollmentRevision,
      revision: revision ?? this.revision,
      archived: archived ?? this.archived,
      enrollmentStartKnown: enrollmentStartKnown ?? this.enrollmentStartKnown,
      motto: motto ?? this.motto,
      id: id ?? this.id,
      name: name ?? this.name,
      classLocation: classLocation ?? this.classLocation,
      gender: gender ?? this.gender,
      phone: phone ?? this.phone,
      birthday: birthday ?? this.birthday,
      idNumber: idNumber ?? this.idNumber,
      school: school ?? this.school,
      email: email ?? this.email,
      economicStatus: economicStatus ?? this.economicStatus,
      guardianName: guardianName ?? this.guardianName,
      guardianIdNumber: guardianIdNumber ?? this.guardianIdNumber,
      guardianCompany: guardianCompany ?? this.guardianCompany,
      guardianPhone: guardianPhone ?? this.guardianPhone,
      guardianEmail: guardianEmail ?? this.guardianEmail,
      emergencyContactName: emergencyContactName ?? this.emergencyContactName,
      emergencyContactIdNumber:
          emergencyContactIdNumber ?? this.emergencyContactIdNumber,
      emergencyContactCompany:
          emergencyContactCompany ?? this.emergencyContactCompany,
      emergencyContactPhone:
          emergencyContactPhone ?? this.emergencyContactPhone,
      emergencyContactEmail:
          emergencyContactEmail ?? this.emergencyContactEmail,
      hasSpecialDisease: hasSpecialDisease ?? this.hasSpecialDisease,
      specialDiseaseDescription:
          specialDiseaseDescription ?? this.specialDiseaseDescription,
      isSpecialStudent: isSpecialStudent ?? this.isSpecialStudent,
      specialStudentDescription:
          specialStudentDescription ?? this.specialStudentDescription,
      needsPickup: needsPickup ?? this.needsPickup,
      pickupRequirementDescription:
          pickupRequirementDescription ?? this.pickupRequirementDescription,
      familyStatus: familyStatus ?? this.familyStatus,
      ethnicStatus: ethnicStatus ?? this.ethnicStatus,
      interest: interest ?? this.interest,
      abilityEvaluation: abilityEvaluation ?? this.abilityEvaluation,
      learningGoals: learningGoals ?? this.learningGoals,
      resourcesAndScholarships:
          resourcesAndScholarships ?? this.resourcesAndScholarships,
      talentClass: talentClass ?? this.talentClass,
      specialCourse: specialCourse ?? this.specialCourse,
      studentIntroduction: studentIntroduction ?? this.studentIntroduction,
      avatar: identical(avatar, _unchanged) ? this.avatar : avatar as String?,
      profileFileName: identical(profileFileName, _unchanged)
          ? this.profileFileName
          : profileFileName as String?,
      description: description ?? this.description,
      grade: identical(grade, _unchanged) ? this.grade : grade as int?,
      gradeSchoolYear: identical(gradeSchoolYear, _unchanged)
          ? this.gradeSchoolYear
          : gradeSchoolYear as int?,
      schoolYear: schoolYear ?? this.schoolYear,
    );
  }
}

enum FamilyStatus {
  bothParents, // 雙親
  singleParentWithFather, // 單親與父同住
  singleParentWithMother, // 單親與母同住
  grandparentCare, // 隔代教養
}

enum EthnicStatus {
  none, // 非原住民/新住民
  indigenous, // 原住民
  newResident, // 新住民
}

enum EconomicStatus {
  normal, // 一般
  mediumLowIncome, // 中低收入戶
  lowIncome, // 低收入戶
}
