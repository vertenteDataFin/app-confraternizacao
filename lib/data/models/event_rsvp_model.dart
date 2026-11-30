import 'package:cloud_firestore/cloud_firestore.dart';

class EventRsvpModel {
  final String id; // Geralmente igual à matrícula
  final String registration;
  final String name;
  final String cargo;
  final String sector;
  final String unit;
  final bool isAttending;
  final String? notAttendingReason;
  final bool hasCompanion;
  final String? companionName;
  final int childrenCount;
  final bool needsTransport;
  final String? transportLocation;
  final String? dietaryRestrictions;
  final String? phone;
  final DateTime confirmedAt;
  final bool checkedIn;
  final DateTime? checkedInAt;

  EventRsvpModel({
    required this.id,
    required this.registration,
    required this.name,
    required this.cargo,
    required this.sector,
    required this.unit,
    required this.isAttending,
    this.notAttendingReason,
    this.hasCompanion = false,
    this.companionName,
    this.childrenCount = 0,
    this.needsTransport = false,
    this.transportLocation,
    this.dietaryRestrictions,
    this.phone,
    DateTime? confirmedAt,
    this.checkedIn = false,
    this.checkedInAt,
  }) : confirmedAt = confirmedAt ?? DateTime.now();

  int get totalPartySize {
    if (!isAttending) return 0;
    return 1 + (hasCompanion ? 1 : 0) + childrenCount;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'registration': registration,
      'name': name,
      'cargo': cargo,
      'sector': sector,
      'unit': unit,
      'isAttending': isAttending,
      'notAttendingReason': notAttendingReason,
      'hasCompanion': hasCompanion,
      'companionName': companionName,
      'childrenCount': childrenCount,
      'needsTransport': needsTransport,
      'transportLocation': transportLocation,
      'dietaryRestrictions': dietaryRestrictions,
      'phone': phone,
      'confirmedAt': Timestamp.fromDate(confirmedAt),
      'checkedIn': checkedIn,
      'checkedInAt': checkedInAt != null ? Timestamp.fromDate(checkedInAt!) : null,
    };
  }

  factory EventRsvpModel.fromMap(Map<String, dynamic> map, [String? docId]) {
    DateTime parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      return DateTime.now();
    }

    return EventRsvpModel(
      id: docId ?? map['id']?.toString() ?? map['registration']?.toString() ?? '',
      registration: map['registration']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      cargo: map['cargo']?.toString() ?? '',
      sector: map['sector']?.toString() ?? '',
      unit: map['unit']?.toString() ?? '',
      isAttending: map['isAttending'] as bool? ?? true,
      notAttendingReason: map['notAttendingReason'] as String?,
      hasCompanion: map['hasCompanion'] as bool? ?? false,
      companionName: map['companionName'] as String?,
      childrenCount: (map['childrenCount'] as num?)?.toInt() ?? 0,
      needsTransport: map['needsTransport'] as bool? ?? false,
      transportLocation: map['transportLocation'] as String?,
      dietaryRestrictions: map['dietaryRestrictions'] as String?,
      phone: map['phone'] as String?,
      confirmedAt: parseDate(map['confirmedAt']),
      checkedIn: map['checkedIn'] as bool? ?? false,
      checkedInAt: map['checkedInAt'] != null ? parseDate(map['checkedInAt']) : null,
    );
  }

  factory EventRsvpModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return EventRsvpModel.fromMap(doc.data() ?? {}, doc.id);
  }

  EventRsvpModel copyWith({
    String? id,
    String? registration,
    String? name,
    String? cargo,
    String? sector,
    String? unit,
    bool? isAttending,
    String? notAttendingReason,
    bool? hasCompanion,
    String? companionName,
    int? childrenCount,
    bool? needsTransport,
    String? transportLocation,
    String? dietaryRestrictions,
    String? phone,
    DateTime? confirmedAt,
    bool? checkedIn,
    DateTime? checkedInAt,
  }) {
    return EventRsvpModel(
      id: id ?? this.id,
      registration: registration ?? this.registration,
      name: name ?? this.name,
      cargo: cargo ?? this.cargo,
      sector: sector ?? this.sector,
      unit: unit ?? this.unit,
      isAttending: isAttending ?? this.isAttending,
      notAttendingReason: notAttendingReason ?? this.notAttendingReason,
      hasCompanion: hasCompanion ?? this.hasCompanion,
      companionName: companionName ?? this.companionName,
      childrenCount: childrenCount ?? this.childrenCount,
      needsTransport: needsTransport ?? this.needsTransport,
      transportLocation: transportLocation ?? this.transportLocation,
      dietaryRestrictions: dietaryRestrictions ?? this.dietaryRestrictions,
      phone: phone ?? this.phone,
      confirmedAt: confirmedAt ?? this.confirmedAt,
      checkedIn: checkedIn ?? this.checkedIn,
      checkedInAt: checkedInAt ?? this.checkedInAt,
    );
  }
}
