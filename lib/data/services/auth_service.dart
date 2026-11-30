import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/constants/app_constants.dart';
import '../models/user_profile_model.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Obtém o perfil do usuário logado
  Future<UserProfileModel?> getCurrentUserProfile() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists && doc.data() != null) {
        return UserProfileModel.fromMap(doc.data()!, user.uid);
      } else {
        final profile = UserProfileModel(
          uid: user.uid,
          name: user.displayName ?? user.email?.split('@').first ?? 'Colaborador',
          email: user.email ?? '',
          registration: 'MAT-${user.uid.substring(0, 5).toUpperCase()}',
          department: AppConstants.departments.first,
          role: AppConstants.roleEmployee,
        );
        await saveUserProfile(profile);
        return profile;
      }
    } catch (e) {
      return UserProfileModel(
        uid: user.uid,
        name: user.displayName ?? user.email?.split('@').first ?? 'Colaborador',
        email: user.email ?? '',
        registration: 'MAT-${user.uid.substring(0, 5).toUpperCase()}',
        department: AppConstants.departments.first,
        role: AppConstants.roleEmployee,
      );
    }
  }

  /// Stream em tempo real do perfil do usuário logado
  Stream<UserProfileModel?> userProfileStream() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(null);

    return _firestore.collection('users').doc(user.uid).snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        return UserProfileModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    });
  }

  /// Salva ou atualiza os dados do perfil
  Future<void> saveUserProfile(UserProfileModel profile) async {
    await _firestore.collection('users').doc(profile.uid).set(
          profile.toMap(),
          SetOptions(merge: true),
        );
  }

  /// Login com E-mail e Senha
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    return await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password.trim(),
    );
  }

  /// Cadastro de novo usuário (com suporte a colaboradores provisórios/recém-admitidos)
  Future<UserProfileModel> registerWithEmailAndPassword({
    required String name,
    required String email,
    required String password,
    required String registration,
    required String department,
    required String role,
    String? managerEmail,
    bool isProvisional = false,
    String? provisionalReason,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password.trim(),
    );

    await cred.user?.updateDisplayName(name.trim());

    final isApproved = (role != AppConstants.roleManager) && !isProvisional;

    final profile = UserProfileModel(
      uid: cred.user!.uid,
      name: name.trim(),
      email: email.trim(),
      registration: registration.trim(),
      department: department,
      role: role,
      managerEmail: managerEmail?.trim(),
      isApproved: isApproved,
      isProvisional: isProvisional,
      provisionalReason: provisionalReason,
      isRejected: false,
      createdAt: DateTime.now(),
    );

    await saveUserProfile(profile);
    return profile;
  }

  /// Stream em tempo real de todos os cadastros pendentes de aprovação pelo RH
  Stream<List<UserProfileModel>> getPendingApprovalsUsersStream() {
    return _firestore
        .collection('users')
        .where('isApproved', isEqualTo: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => UserProfileModel.fromMap(doc.data(), doc.id))
          .where((u) => !u.isRejected)
          .toList();
    });
  }

  /// Stream em tempo real de gestores pendentes de autorização (para compatibilidade)
  Stream<List<UserProfileModel>> getPendingManagersStream() {
    return _firestore
        .collection('users')
        .where('role', isEqualTo: AppConstants.roleManager)
        .where('isApproved', isEqualTo: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => UserProfileModel.fromMap(doc.data(), doc.id))
          .where((u) => !u.isRejected)
          .toList();
    });
  }

  /// Stream em tempo real de todos os usuários (para gestão de acessos pelo RH)
  Stream<List<UserProfileModel>> getAllUsersStream() {
    return _firestore.collection('users').snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => UserProfileModel.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  /// Aprova/Valida o cadastro de um usuário (Colaborador Provisório ou Gestor)
  Future<void> approveUser({
    required String uid,
    required String approvedByName,
    String? updatedDepartment,
    String? updatedRole,
  }) async {
    final Map<String, dynamic> updates = {
      'isApproved': true,
      'isRejected': false,
      'approvedBy': approvedByName,
      'approvedAt': Timestamp.now(),
    };
    if (updatedDepartment != null) updates['department'] = updatedDepartment;
    if (updatedRole != null) updates['role'] = updatedRole;

    await _firestore.collection('users').doc(uid).update(updates);
  }

  /// Recusa o cadastro de um usuário com justificativa
  Future<void> rejectUser({
    required String uid,
    required String rejectedByName,
    String? reason,
  }) async {
    await _firestore.collection('users').doc(uid).update({
      'isApproved': false,
      'isRejected': true,
      'rejectionReason': reason?.trim() ?? 'Cadastro não validado pelo Administrador / RH.',
      'rejectedBy': rejectedByName,
      'rejectedAt': Timestamp.now(),
    });
  }

  /// Aprova/Valida o cadastro de um gestor
  Future<void> approveManager({
    required String managerUid,
    required String approvedByName,
  }) async {
    await approveUser(uid: managerUid, approvedByName: approvedByName);
  }

  /// Rebaixa para colaborador ou altera permissões
  Future<void> updateUserRoleAndApproval({
    required String uid,
    required String newRole,
    required bool isApproved,
  }) async {
    await _firestore.collection('users').doc(uid).update({
      'role': newRole,
      'isApproved': isApproved,
      'isRejected': false,
    });
  }

  /// Lista todos os gestores cadastrados e autorizados para preenchimento fácil
  Future<List<UserProfileModel>> getManagersList() async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .where('role', whereIn: [AppConstants.roleManager, AppConstants.roleAdmin])
          .get();

      return snapshot.docs
          .map((doc) => UserProfileModel.fromMap(doc.data(), doc.id))
          .where((u) => u.isApproved && !u.isRejected)
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Recuperação de senha
  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// Exclui o cadastro do usuário no Firestore
  Future<void> deleteUser(String uid) async {
    await _firestore.collection('users').doc(uid).delete();
  }

  /// Logout
  Future<void> signOut() async {
    await _auth.signOut();
  }
}
