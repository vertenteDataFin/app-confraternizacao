import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/event_rsvp_model.dart';

class EventRsvpService {
  static final EventRsvpService _instance = EventRsvpService._internal();
  factory EventRsvpService() => _instance;
  EventRsvpService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _collectionName = 'event_rsvps';

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(_collectionName);

  /// Salva ou atualiza a confirmação de presença do colaborador
  Future<void> submitRsvp(EventRsvpModel rsvp) async {
    final docId = rsvp.registration.trim();
    final docRef = _collection.doc(docId);
    // Sem resposta do servidor o Future nunca completa; o limite evita o
    // carregamento infinito e deixa a tela avisar o colaborador.
    await docRef
        .set(rsvp.toMap(), SetOptions(merge: true))
        .timeout(const Duration(seconds: 20));
  }

  /// Busca confirmação prévia pelo número de matrícula
  Future<EventRsvpModel?> getRsvpByRegistration(String registration) async {
    final clean = registration.trim();
    if (clean.isEmpty) return null;

    try {
      final doc = await _collection.doc(clean).get();
      if (doc.exists && doc.data() != null) {
        return EventRsvpModel.fromFirestore(doc);
      }
    } catch (_) {}

    return null;
  }

  /// Stream em tempo real de todas as respostas para a Organização / RH
  Stream<List<EventRsvpModel>> getAllRsvpsStream() {
    return _collection.snapshots().map((snapshot) {
      final list = snapshot.docs.map((doc) => EventRsvpModel.fromFirestore(doc)).toList();
      list.sort((a, b) => b.confirmedAt.compareTo(a.confirmedAt));
      return list;
    });
  }

  /// Alterna o status de check-in na portaria do evento
  Future<void> toggleCheckIn(String registration, bool checkedIn) async {
    final clean = registration.trim();
    await _collection.doc(clean).update({
      'checkedIn': checkedIn,
      'checkedInAt': checkedIn ? Timestamp.now() : null,
    });
  }

  /// Remove ou cancela uma resposta (caso necessário pela organização)
  Future<void> deleteRsvp(String registration) async {
    await _collection.doc(registration.trim()).delete();
  }
}
