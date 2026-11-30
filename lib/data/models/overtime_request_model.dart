import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/date_time_utils.dart';

class OvertimeRequestModel {
  final String id;
  final String requesterId;
  final String requesterName;
  final String requesterEmail;
  final String employeeName;
  final String employeeRegistration;
  final String department;
  final String date; // YYYY-MM-DD
  final String startTime; // HH:mm
  final String endTime; // HH:mm
  final int totalMinutes;
  final String overtimeType;
  final String reason;
  final String? notes;
  final String? managerId;
  final String? managerName;
  final String? managerEmail;
  final String status; // pending, approved, rejected, cancelled
  final String? rejectionReason;
  final DateTime createdAt;
  final DateTime? decidedAt;
  final String? decidedByName;
  final bool isOfflinePending;

  OvertimeRequestModel({
    required this.id,
    required this.requesterId,
    required this.requesterName,
    required this.requesterEmail,
    required this.employeeName,
    required this.employeeRegistration,
    required this.department,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.totalMinutes,
    required this.overtimeType,
    required this.reason,
    this.notes,
    this.managerId,
    this.managerName,
    this.managerEmail,
    this.status = AppConstants.statusPending,
    this.rejectionReason,
    required this.createdAt,
    this.decidedAt,
    this.decidedByName,
    this.isOfflinePending = false,
  });

  bool get isPending => status == AppConstants.statusPending;
  bool get isApproved => status == AppConstants.statusApproved;
  bool get isRejected => status == AppConstants.statusRejected;
  bool get isCancelled => status == AppConstants.statusCancelled;

  String get formattedDuration => DateTimeUtils.formatMinutes(totalMinutes);
  String get formattedDate => DateTimeUtils.formatIsoDate(date);
  DateTime? get parsedDate => DateTime.tryParse(date);

  String get statusLabel {
    switch (status) {
      case AppConstants.statusApproved:
        return 'Aprovada';
      case AppConstants.statusRejected:
        return 'Reprovada';
      case AppConstants.statusCancelled:
        return 'Cancelada';
      case AppConstants.statusPending:
      default:
        return 'Pendente';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'requesterId': requesterId,
      'requesterName': requesterName,
      'requesterEmail': requesterEmail,
      'employeeName': employeeName,
      'employeeRegistration': employeeRegistration,
      'department': department,
      'date': date,
      'startTime': startTime,
      'endTime': endTime,
      'totalMinutes': totalMinutes,
      'overtimeType': overtimeType,
      'reason': reason,
      'notes': notes,
      'managerId': managerId,
      'managerName': managerName,
      'managerEmail': managerEmail,
      'status': status,
      'rejectionReason': rejectionReason,
      'createdAt': Timestamp.fromDate(createdAt),
      'decidedAt': decidedAt != null ? Timestamp.fromDate(decidedAt!) : null,
      'decidedByName': decidedByName,
    };
  }

  factory OvertimeRequestModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final isPendingWrites = doc.metadata.hasPendingWrites;

    DateTime parseTimestamp(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) {
        return DateTime.tryParse(val) ?? DateTime.now();
      }
      return DateTime.now();
    }

    DateTime? parseOptionalTimestamp(dynamic val) {
      if (val == null) return null;
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    return OvertimeRequestModel(
      id: doc.id,
      requesterId: data['requesterId'] as String? ?? '',
      requesterName: data['requesterName'] as String? ?? 'Colaborador',
      requesterEmail: data['requesterEmail'] as String? ?? '',
      employeeName: data['employeeName'] as String? ?? (data['requesterName'] as String? ?? ''),
      employeeRegistration: data['employeeRegistration'] as String? ?? '',
      department: data['department'] as String? ?? 'Geral',
      date: data['date'] as String? ?? '',
      startTime: data['startTime'] as String? ?? '',
      endTime: data['endTime'] as String? ?? '',
      totalMinutes: (data['totalMinutes'] as num?)?.toInt() ?? 0,
      overtimeType: data['overtimeType'] as String? ?? AppConstants.type50,
      reason: data['reason'] as String? ?? '',
      notes: data['notes'] as String?,
      managerId: data['managerId'] as String?,
      managerName: data['managerName'] as String?,
      managerEmail: data['managerEmail'] as String?,
      status: data['status'] as String? ?? AppConstants.statusPending,
      rejectionReason: data['rejectionReason'] as String?,
      createdAt: parseTimestamp(data['createdAt']),
      decidedAt: parseOptionalTimestamp(data['decidedAt']),
      decidedByName: data['decidedByName'] as String?,
      isOfflinePending: isPendingWrites,
    );
  }

  OvertimeRequestModel copyWith({
    String? id,
    String? requesterId,
    String? requesterName,
    String? requesterEmail,
    String? employeeName,
    String? employeeRegistration,
    String? department,
    String? date,
    String? startTime,
    String? endTime,
    int? totalMinutes,
    String? overtimeType,
    String? reason,
    String? notes,
    String? managerId,
    String? managerName,
    String? managerEmail,
    String? status,
    String? rejectionReason,
    DateTime? createdAt,
    DateTime? decidedAt,
    String? decidedByName,
    bool? isOfflinePending,
  }) {
    return OvertimeRequestModel(
      id: id ?? this.id,
      requesterId: requesterId ?? this.requesterId,
      requesterName: requesterName ?? this.requesterName,
      requesterEmail: requesterEmail ?? this.requesterEmail,
      employeeName: employeeName ?? this.employeeName,
      employeeRegistration: employeeRegistration ?? this.employeeRegistration,
      department: department ?? this.department,
      date: date ?? this.date,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      totalMinutes: totalMinutes ?? this.totalMinutes,
      overtimeType: overtimeType ?? this.overtimeType,
      reason: reason ?? this.reason,
      notes: notes ?? this.notes,
      managerId: managerId ?? this.managerId,
      managerName: managerName ?? this.managerName,
      managerEmail: managerEmail ?? this.managerEmail,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      createdAt: createdAt ?? this.createdAt,
      decidedAt: decidedAt ?? this.decidedAt,
      decidedByName: decidedByName ?? this.decidedByName,
      isOfflinePending: isOfflinePending ?? this.isOfflinePending,
    );
  }
}
