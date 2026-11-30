import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_constants.dart';
import '../models/overtime_request_model.dart';

class OvertimeService {
  static final OvertimeService _instance = OvertimeService._internal();
  factory OvertimeService() => _instance;
  OvertimeService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collectionPath = 'overtime_requests';

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(_collectionPath);

  /// Cria uma nova solicitação de Hora Extra (funciona 100% offline via Firestore cache)
  Future<OvertimeRequestModel> createRequest(OvertimeRequestModel request) async {
    final docRef = _collection.doc();
    final newRequest = request.copyWith(id: docRef.id);
    
    await docRef.set(newRequest.toMap());
    return newRequest;
  }

  /// Stream em tempo real das solicitações criadas pelo colaborador
  /// Utiliza includeMetadataChanges: true para detectar status offline/online
  Stream<List<OvertimeRequestModel>> getMyRequestsStream(String requesterId) {
    return _collection
        .where('requesterId', isEqualTo: requesterId)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => OvertimeRequestModel.fromFirestore(doc))
          .toList();
      
      // Ordena pelas mais recentes
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Stream em tempo real de solicitações pendentes de aprovação para gestores
  Stream<List<OvertimeRequestModel>> getPendingApprovalsStream({
    String? managerEmail,
    String? department,
  }) {
    return _collection
        .where('status', isEqualTo: AppConstants.statusPending)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
      var list = snapshot.docs
          .map((doc) => OvertimeRequestModel.fromFirestore(doc))
          .toList();

      // Filtro opcional por departamento ou e-mail de gestor
      if (department != null && department.isNotEmpty && department != 'Todos') {
        list = list.where((r) => r.department == department).toList();
      }
      if (managerEmail != null && managerEmail.isNotEmpty) {
        list = list.where((r) => r.managerEmail == null || r.managerEmail!.isEmpty || r.managerEmail == managerEmail).toList();
      }

      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Stream de todas as solicitações (para Administrador / RH / Dashboard)
  Stream<List<OvertimeRequestModel>> getAllRequestsStream() {
    return _collection
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => OvertimeRequestModel.fromFirestore(doc))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Busca lista com todas as solicitações aprovadas (para cruzamento e auditoria com relógio de ponto)
  Future<List<OvertimeRequestModel>> getApprovedRequestsList() async {
    final snapshot = await _collection
        .where('status', isEqualTo: AppConstants.statusApproved)
        .get();
    return snapshot.docs
        .map((doc) => OvertimeRequestModel.fromFirestore(doc))
        .toList();
  }

  /// Aprova uma solicitação de hora extra
  Future<void> approveRequest({
    required String requestId,
    required String approverName,
  }) async {
    await _collection.doc(requestId).update({
      'status': AppConstants.statusApproved,
      'decidedAt': Timestamp.now(),
      'decidedByName': approverName,
      'rejectionReason': null,
    });
  }

  /// Reprova uma solicitação com justificativa obrigatória
  Future<void> rejectRequest({
    required String requestId,
    required String approverName,
    required String reason,
  }) async {
    await _collection.doc(requestId).update({
      'status': AppConstants.statusRejected,
      'decidedAt': Timestamp.now(),
      'decidedByName': approverName,
      'rejectionReason': reason.trim(),
    });
  }

  /// Cancela uma solicitação (pelo próprio solicitante)
  Future<void> cancelRequest(String requestId) async {
    await _collection.doc(requestId).update({
      'status': AppConstants.statusCancelled,
      'decidedAt': Timestamp.now(),
    });
  }

  /// Exclui uma solicitação
  Future<void> deleteRequest(String requestId) async {
    await _collection.doc(requestId).delete();
  }
}
