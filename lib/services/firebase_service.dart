import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'dart:async';

class FirebaseService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseDatabase _database = FirebaseDatabase.instance;

  // Get current user
  User? getCurrentUser() => _auth.currentUser;

  // Fetch user homes
  Future<List<String>> fetchUserHomes(String? email) async {
    if (email == null) throw Exception('User not logged in');
    final userDoc = await _firestore.collection('users').doc(email).get();
    if (!userDoc.exists) throw Exception('User data not found');
    return List<String>.from(userDoc['homes'] ?? []);
  }

  // Fetch rooms for a home
  Future<List<Map<String, dynamic>>> fetchRooms(String homeId) async {
    final roomsSnapshot = await _firestore.collection('homes').doc(homeId).collection('rooms').get();
    return roomsSnapshot.docs.map((doc) => {'id': doc.id, 'name': doc['name']}).toList();
  }

  // Fetch boards for a room
  Future<List<Map<String, dynamic>>> fetchBoardsForRoom(String homeId, String roomId) async {
    final boardsSnapshot = await _firestore.collection('homes').doc(homeId).collection('rooms').doc(roomId).collection('boards').get();
    return boardsSnapshot.docs.map((doc) => {'id': doc.id, 'name': doc['name']}).toList();
  }

  // Listen to board switches
  Stream<Map<String, bool>> listenToBoardSwitches(String boardId) {
    return _database.ref('$boardId/switchs').onValue.map((event) {
      if (event.snapshot.value == null) {
        throw Exception('please reconfig the board');
      }
      final data = event.snapshot.value as Map<dynamic, dynamic>?;
      if (data == null) return <String, bool>{};
      return data.map((key, value) => MapEntry(key.toString(), value ?? false));
    });
  }

  // Toggle relay
  Future<void> toggleRelay(String boardId, String switchKey, bool value) async {
    final relayRef = _database.ref('$boardId/switchs/$switchKey');
    final snapshot = await relayRef.get();
    if (!snapshot.exists) throw Exception('Switch key does not exist: $switchKey');
    await relayRef.set(value);
  }

  // Listen to device online status (for a given boardId)
  Stream<bool> listenToDeviceOnlineStatus(String boardId) {
    return _database.ref('$boardId/status').onValue.map((event) {
      return (event.snapshot.value as bool?) ?? false;
    });
  }

  // Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Delete a room by id
  Future<void> deleteRoom(String homeId, String roomId) async {
    await _firestore.collection('homes').doc(homeId).collection('rooms').doc(roomId).delete();
  }

  // Update a room's name
  Future<void> updateRoomName(String homeId, String roomId, String newName) async {
    await _firestore.collection('homes').doc(homeId).collection('rooms').doc(roomId).update({'name': newName});
  }

  // Update a room's order
  Future<void> updateRoomOrder(String homeId, String roomId, int newOrder) async {
    await _firestore.collection('homes').doc(homeId).collection('rooms').doc(roomId).update({'order': newOrder});
  }

  // Add a new room to a home with order
  Future<void> addRoom(String homeId, String name, int order) async {
    await _firestore.collection('homes').doc(homeId).collection('rooms').add({'name': name, 'order': order});
  }
}
