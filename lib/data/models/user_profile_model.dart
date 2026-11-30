import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_constants.dart';

class UserProfileModel {
  final String uid;
  final String name;
  final String email;
  final String registration;
  final String department;
  final String role; // 'employee', 'manager', 'admin'
  final String? managerEmail;
  final String? managerName;
  final bool isApproved;
  final bool isProvisional;
  final String? provisionalReason;
  final bool isRejected;
  final String? rejectionReason;
  final String? rejectedBy;
  final DateTime? rejectedAt;
  final String? approvedBy;
  final DateTime? approvedAt;
  final DateTime? createdAt;

  UserProfileModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.registration,
    required this.department,
    required this.role,
    this.managerEmail,
    this.managerName,
    this.isApproved = true,
    this.isProvisional = false,
    this.provisionalReason,
    this.isRejected = false,
    this.rejectionReason,
    this.rejectedBy,
    this.rejectedAt,
    this.approvedBy,
    this.approvedAt,
    this.createdAt,
  });

  bool get isManager => role == AppConstants.roleManager || role == AppConstants.roleAdmin;
  bool get isAdmin => role == AppConstants.roleAdmin;
  bool get isEmployee => role == AppConstants.roleEmployee;
  bool get isPendingApproval => !isApproved && !isRejected;

  String get roleLabel {
    if (isRejected) {
      return 'Cadastro Recusado';
    }
    if (!isApproved) {
      if (isProvisional) {
        return 'Colaborador Novo (Pendente RH)';
      }
      if (role == AppConstants.roleManager) {
        return 'Gestor (Aguardando Validação)';
      }
      return 'Pendente de Aprovação';
    }

    switch (role) {
      case AppConstants.roleAdmin:
        return 'Administrador / RH';
      case AppConstants.roleManager:
        return 'Gestor / Aprovador';
      case AppConstants.roleEmployee:
      default:
        return 'Colaborador';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'registration': registration,
      'department': department,
      'role': role,
      'managerEmail': managerEmail,
      'managerName': managerName,
      'isApproved': isApproved,
      'isProvisional': isProvisional,
      'provisionalReason': provisionalReason,
      'isRejected': isRejected,
      'rejectionReason': rejectionReason,
      'rejectedBy': rejectedBy,
      'rejectedAt': rejectedAt != null ? Timestamp.fromDate(rejectedAt!) : null,
      'approvedBy': approvedBy,
      'approvedAt': approvedAt != null ? Timestamp.fromDate(approvedAt!) : null,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : Timestamp.now(),
    };
  }

  factory UserProfileModel.fromMap(Map<String, dynamic> map, String uid) {
    DateTime? parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    final role = map['role'] as String? ?? AppConstants.roleEmployee;
    final isProvisional = map['isProvisional'] as bool? ?? false;
    final isRejected = map['isRejected'] as bool? ?? false;
    final isApproved = map['isApproved'] as bool? ?? 
        (role != AppConstants.roleManager && !isProvisional && !isRejected ? true : (map.containsKey('isApproved') ? false : true));

    return UserProfileModel(
      uid: uid,
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      registration: map['registration'] as String? ?? '',
      department: map['department'] as String? ?? '',
      role: role,
      managerEmail: map['managerEmail'] as String?,
      managerName: map['managerName'] as String?,
      isApproved: isApproved,
      isProvisional: isProvisional,
      provisionalReason: map['provisionalReason'] as String?,
      isRejected: isRejected,
      rejectionReason: map['rejectionReason'] as String?,
      rejectedBy: map['rejectedBy'] as String?,
      rejectedAt: parseDate(map['rejectedAt']),
      approvedBy: map['approvedBy'] as String?,
      approvedAt: parseDate(map['approvedAt']),
      createdAt: parseDate(map['createdAt']),
    );
  }

  UserProfileModel copyWith({
    String? uid,
    String? name,
    String? email,
    String? registration,
    String? department,
    String? role,
    String? managerEmail,
    String? managerName,
    bool? isApproved,
    bool? isProvisional,
    String? provisionalReason,
    bool? isRejected,
    String? rejectionReason,
    String? rejectedBy,
    DateTime? rejectedAt,
    String? approvedBy,
    DateTime? approvedAt,
    DateTime? createdAt,
  }) {
    return UserProfileModel(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      registration: registration ?? this.registration,
      department: department ?? this.department,
      role: role ?? this.role,
      managerEmail: managerEmail ?? this.managerEmail,
      managerName: managerName ?? this.managerName,
      isApproved: isApproved ?? this.isApproved,
      isProvisional: isProvisional ?? this.isProvisional,
      provisionalReason: provisionalReason ?? this.provisionalReason,
      isRejected: isRejected ?? this.isRejected,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      rejectedBy: rejectedBy ?? this.rejectedBy,
      rejectedAt: rejectedAt ?? this.rejectedAt,
      approvedBy: approvedBy ?? this.approvedBy,
      approvedAt: approvedAt ?? this.approvedAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
