import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseHelpers {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> addHome(String userId, String homeName, String address) async {
    final homeRef = _firestore.collection('homes').doc();
    await homeRef.set({
      'name': homeName,
      'address': address,
      'ownerId': userId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addRoom(String homeId, String roomName, int order) async {
    final roomRef = _firestore.collection('homes').doc(homeId).collection('rooms').doc();
    await roomRef.set({
      'name': roomName,
      'order': order,
    });
  }

  Future<void> addBoard(String homeId, String roomId, String boardName, int relayCount) async {
    final boardRef = _firestore
        .collection('homes')
        .doc(homeId)
        .collection('rooms')
        .doc(roomId)
        .collection('boards')
        .doc();
    await boardRef.set({
      'name': boardName,
      'relayCount': relayCount,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addSwitch(String homeId, String roomId, String boardId, String switchName) async {
    final switchRef = _firestore
        .collection('homes')
        .doc(homeId)
        .collection('rooms')
        .doc(roomId)
        .collection('boards')
        .doc(boardId)
        .collection('switchs')
        .doc();
    await switchRef.set({
      'name': switchName,
    });
  }

  Future<List<Map<String, dynamic>>> getHomes(String userId) async {
    final querySnapshot = await _firestore
        .collection('homes')
        .where('ownerId', isEqualTo: userId)
        .get();
    return querySnapshot.docs.map((doc) => doc.data()).toList();
  }

  Future<List<Map<String, dynamic>>> getRooms(String homeId) async {
    final querySnapshot = await _firestore
        .collection('homes')
        .doc(homeId)
        .collection('rooms')
        .get();
    return querySnapshot.docs.map((doc) => doc.data()).toList();
  }

  Future<List<Map<String, dynamic>>> getBoards(String homeId, String roomId) async {
    final querySnapshot = await _firestore
        .collection('homes')
        .doc(homeId)
        .collection('rooms')
        .doc(roomId)
        .collection('boards')
        .get();
    return querySnapshot.docs.map((doc) => doc.data()).toList();
  }

  Future<List<Map<String, dynamic>>> getSwitches(String homeId, String roomId, String boardId) async {
    final querySnapshot = await _firestore
        .collection('homes')
        .doc(homeId)
        .collection('rooms')
        .doc(roomId)
        .collection('boards')
        .doc(boardId)
        .collection('switchs')
        .get();
    return querySnapshot.docs.map((doc) => doc.data()).toList();
  }
}
