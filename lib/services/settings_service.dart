import 'package:cloud_firestore/cloud_firestore.dart';


class SettingsService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Top bar room navigation (horizontal list of room names)
  Stream<List<String>> streamRoomNames(String homeId) {
    return _firestore
        .collection('homes')
        .doc(homeId)
        .collection('rooms')
        .orderBy('order')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.data()['name'] as String).toList());
  }

  /// Load all rooms and their devices
  Future<Map<String, List<String>>> loadRooms(String homeId) async {
    final roomsRef = _firestore.collection('homes').doc(homeId).collection('rooms');
    final snapshot = await roomsRef.get();

    final result = <String, List<String>>{};
    for (var doc in snapshot.docs) {
      final data = doc.data();
      final devices = List<String>.from(data['devices'] ?? []);
      result[doc.id] = devices;
    }
    return result;
  }

  /// Save or update a room with its device list
  Future<void> saveRoom(String homeId, String roomId, {
    required String name,
    required List<String> devices,
    int? order,
  }) async {
    final roomRef = _firestore.collection('homes').doc(homeId).collection('rooms').doc(roomId);
    await roomRef.set({
      'name': name,
      'devices': devices,
      'updatedAt': FieldValue.serverTimestamp(),
      if (order != null) 'order': order,
    }, SetOptions(merge: true));
  }

  /// Delete a room completely
  Future<void> deleteRoom(String homeId, String roomId) async {
    final roomRef = _firestore.collection('homes').doc(homeId).collection('rooms').doc(roomId);
    await roomRef.delete();
  }

  /// Add a new board to a room
  Future<void> addBoard(String homeId, String roomId, String boardId, {
    required String name,
    required int relayCount,
    String type = 'master',
    String connectedTo = 'self',
  }) async {
    final boardRef = _firestore
        .collection('homes')
        .doc(homeId)
        .collection('rooms')
        .doc(roomId)
        .collection('boards')
        .doc(boardId);

    await boardRef.set({
      'boardId': boardId,
      'name': name,
      'relayCount': relayCount,
      'type': type,
      'connectedTo': connectedTo,
      'madeAt': FieldValue.serverTimestamp(),
    });
  }

  /// Delete a board
  Future<void> deleteBoard(String homeId, String roomId, String boardId) async {
    final boardRef = _firestore
        .collection('homes')
        .doc(homeId)
        .collection('rooms')
        .doc(roomId)
        .collection('boards')
        .doc(boardId);

    await boardRef.delete();
  }

  /// Add or update a relay under a board
  Future<void> addOrUpdateRelay(String homeId, String roomId, String boardId, int relayIndex, String relayName) async {
    final relayRef = _firestore
        .collection('homes')
        .doc(homeId)
        .collection('rooms')
        .doc(roomId)
        .collection('boards')
        .doc(boardId)
        .collection('relays')
        .doc('relay$relayIndex');

    await relayRef.set({
      'relayId': relayIndex,
      'name': relayName,
    }, SetOptions(merge: true));
  }

  /// Delete a relay
  Future<void> deleteRelay(String homeId, String roomId, String boardId, int relayIndex) async {
    final relayRef = _firestore
        .collection('homes')
        .doc(homeId)
        .collection('rooms')
        .doc(roomId)
        .collection('boards')
        .doc(boardId)
        .collection('relays')
        .doc('relay$relayIndex');

    await relayRef.delete();
  }

  /// Get all relays of a board
  Future<Map<int, String>> getRelays(String homeId, String roomId, String boardId) async {
    final relaysRef = _firestore
        .collection('homes')
        .doc(homeId)
        .collection('rooms')
        .doc(roomId)
        .collection('boards')
        .doc(boardId)
        .collection('relays');

    final snapshot = await relaysRef.get();
    final result = <int, String>{};
    for (var doc in snapshot.docs) {
      final data = doc.data();
      final id = data['relayId'] as int;
      final name = data['name'] as String;
      result[id] = name;
    }
    return result;
  }
}
