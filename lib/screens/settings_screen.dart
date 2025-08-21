import 'package:flutter/material.dart';
import 'package:home_control/services/firebase_helpers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';


class SettingsScreen extends StatefulWidget {
  final String homeId;
  const SettingsScreen({super.key, required this.homeId});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}


class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _addRoomDialog(int order) async {
    String roomName = '';
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add Room'),
          content: TextField(
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Room Name'),
            onChanged: (value) => roomName = value,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                if (roomName.trim().isNotEmpty && _homeId != null) {
                  final roomsRef = FirebaseFirestore.instance
                      .collection('homes')
                      .doc(_homeId)
                      .collection('rooms');
                  await roomsRef.add({
                    'name': roomName.trim(),
                    'order': order,
                  });
                }
                Navigator.pop(context);
                setState(() {});
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addBoardDialog() async {
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add Board'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text('Instructions:'),
              SizedBox(height: 8),
              Text('1. Make sure your board is powered and connected.'),
              Text('2. Follow the on-screen steps in the next page.'),
              SizedBox(height: 16),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, '/config');
              },
              child: const Text('Go to Config Board'),
            ),
          ],
        );
      },
    );
  }
  final FirebaseHelpers _firebaseHelpers = FirebaseHelpers();
  String? _homeId;
  final List<String> _expandedRoomIds = [];
  final Map<String, bool> _editingBoard = {};

  Future<String?> _getHomeId() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) return null;
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.email).get();
    if (!userDoc.exists || userDoc['homes'] == null || (userDoc['homes'] as List).isEmpty) return null;
    final homeId = (userDoc['homes'] as List).first;
    debugPrint('SettingsScreen: homeId from user doc = $homeId');
    return homeId;
  }

  Future<List<Map<String, dynamic>>> _fetchBoards(String roomId) async {
    if (_homeId == null) return [];
    final boardsSnapshot = await FirebaseFirestore.instance
        .collection('homes')
        .doc(_homeId)
        .collection('rooms')
        .doc(roomId)
        .collection('boards')
        .get();
    return boardsSnapshot.docs.map((doc) => {
      'id': doc.id,
      'name': doc['name'] ?? 'Unnamed Board',
    }).toList();
  }

  Future<List<Map<String, dynamic>>> _fetchRooms() async {
    _homeId ??= await _getHomeId();
    if (_homeId == null) return [];
    final roomsRef = FirebaseFirestore.instance
        .collection('homes')
        .doc(_homeId)
        .collection('rooms');
    final snapshot = await roomsRef.get();
    final rooms = snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        'name': data['name'],
        'order': data['order'] ?? 0,
      };
    }).toList();
    rooms.sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));
    debugPrint('SettingsScreen: rooms sorted = $rooms');
    return rooms;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _fetchRooms(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: \\${snapshot.error}'));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No rooms found.'));
          } else {
            final rooms = snapshot.data!;
            return Stack(
              children: [
                ReorderableListView(
                  padding: const EdgeInsets.all(16),
                  onReorder: (oldIndex, newIndex) async {
                    if (newIndex > oldIndex) newIndex--;
                    final movedRoom = rooms.removeAt(oldIndex);
                    rooms.insert(newIndex, movedRoom);
                    for (int i = 0; i < rooms.length; i++) {
                      final room = rooms[i];
                      await FirebaseFirestore.instance
                          .collection('homes')
                          .doc(_homeId)
                          .collection('rooms')
                          .doc(room['id'])
                          .update({'order': i + 1});
                    }
                    setState(() {});
                  },
                  children: [
                    for (int index = 0; index < rooms.length; index++)
                      Card(
                        key: ValueKey(rooms[index]['id']),
                        margin: const EdgeInsets.only(bottom: 16.0),
                        child: ListTile(
                          leading: const Icon(Icons.drag_handle, color: Colors.grey),
                          title: GestureDetector(
                            onTap: () async {
                              final newName = await showDialog<String>(
                                context: context,
                                builder: (context) {
                                  String tempName = rooms[index]['name'] ?? '';
                                  return AlertDialog(
                                    title: const Text('Edit Room Name'),
                                    content: TextField(
                                      controller: TextEditingController(text: tempName),
                                      onChanged: (value) => tempName = value,
                                      decoration: const InputDecoration(labelText: 'Room Name'),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('Cancel'),
                                      ),
                                      TextButton(
                                        onPressed: () => Navigator.pop(context, tempName),
                                        child: const Text('Save'),
                                      ),
                                    ],
                                  );
                                },
                              );
                              if (newName != null && newName.trim().isNotEmpty) {
                                await FirebaseFirestore.instance
                                    .collection('homes')
                                    .doc(_homeId)
                                    .collection('rooms')
                                    .doc(rooms[index]['id'])
                                    .update({'name': newName});
                                setState(() {
                                  rooms[index]['name'] = newName;
                                });
                              }
                            },
                            child: Text(rooms[index]['name'] ?? 'Unnamed Room', style: const TextStyle(fontWeight: FontWeight.bold)),
                          ),
                          subtitle: Text('Order: \\${rooms[index]['order'] ?? '-'}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.memory, color: Colors.blue),
                                onPressed: () async {
                                  final roomId = rooms[index]['id'];
                                  final boards = await _fetchBoards(roomId);
                                  showModalBottomSheet(
                                    context: context,
                                    builder: (context) {
                                      return ListView(
                                        padding: const EdgeInsets.all(16),
                                        children: boards.map((board) {
                                          return ListTile(
                                            title: Text(board['name']),
                                            trailing: IconButton(
                                              icon: const Icon(Icons.delete, color: Colors.red),
                                              onPressed: () async {
                                                await FirebaseFirestore.instance
                                                    .collection('homes')
                                                    .doc(_homeId)
                                                    .collection('rooms')
                                                    .doc(roomId)
                                                    .collection('boards')
                                                    .doc(board['id'])
                                                    .delete();
                                                Navigator.pop(context);
                                                setState(() {});
                                              },
                                            ),
                                            onTap: () async {
                                              final newBoardName = await showDialog<String>(
                                                context: context,
                                                builder: (context) {
                                                  String tempBoardName = board['name'];
                                                  return AlertDialog(
                                                    title: const Text('Edit Board Name'),
                                                    content: TextField(
                                                      controller: TextEditingController(text: tempBoardName),
                                                      onChanged: (value) => tempBoardName = value,
                                                      decoration: const InputDecoration(labelText: 'Board Name'),
                                                    ),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () => Navigator.pop(context),
                                                        child: const Text('Cancel'),
                                                      ),
                                                      TextButton(
                                                        onPressed: () => Navigator.pop(context, tempBoardName),
                                                        child: const Text('Save'),
                                                      ),
                                                    ],
                                                  );
                                                },
                                              );
                                              if (newBoardName != null && newBoardName.trim().isNotEmpty) {
                                                await FirebaseFirestore.instance
                                                    .collection('homes')
                                                    .doc(_homeId)
                                                    .collection('rooms')
                                                    .doc(roomId)
                                                    .collection('boards')
                                                    .doc(board['id'])
                                                    .update({'name': newBoardName});
                                                setState(() {});
                                              }
                                            },
                                          );
                                        }).toList(),
                                      );
                                    },
                                  );
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () async {
                                  await FirebaseFirestore.instance
                                      .collection('homes')
                                      .doc(_homeId)
                                      .collection('rooms')
                                      .doc(rooms[index]['id'])
                                      .delete();
                                  setState(() {
                                    rooms.removeAt(index);
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                Positioned(
                  right: 24,
                  bottom: 24,
                  child: FloatingActionButton(
                    onPressed: () async {
                      await showDialog(
                        context: context,
                        builder: (context) {
                          String selected = 'room';
                          String roomName = '';
                          return StatefulBuilder(
                            builder: (context, setState) {
                              return AlertDialog(
                                title: const Text('Choose what to add'),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    DropdownButton<String>(
                                      value: selected,
                                      items: const [
                                        DropdownMenuItem(
                                          value: 'room',
                                          child: Text('Add Room'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'board',
                                          child: Text('Add Board'),
                                        ),
                                      ],
                                      onChanged: (value) {
                                        if (value != null) setState(() => selected = value);
                                      },
                                    ),
                                    const SizedBox(height: 16),
                                    if (selected == 'room') ...[
                                      TextField(
                                        autofocus: true,
                                        decoration: const InputDecoration(labelText: 'Room Name'),
                                        onChanged: (value) => roomName = value,
                                      ),
                                    ] else ...[
                                      const Text('Instructions:'),
                                      SizedBox(height: 8),
                                      Text('1. Make sure your board is powered and connected.'),
                                      Text('2. Follow the on-screen steps in the next page.'),
                                    ],
                                  ],
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('Cancel'),
                                  ),
                                  if (selected == 'room')
                                    TextButton(
                                      onPressed: () async {
                                        if (roomName.trim().isNotEmpty && _homeId != null) {
                                          final rooms = await _fetchRooms();
                                          final roomsRef = FirebaseFirestore.instance
                                              .collection('homes')
                                              .doc(_homeId)
                                              .collection('rooms');
                                          await roomsRef.add({
                                            'name': roomName.trim(),
                                            'order': rooms.length + 1,
                                          });
                                        }
                                        Navigator.pop(context);
                                        setState(() {});
                                      },
                                      child: const Text('Add Room'),
                                    )
                                  else
                                    ElevatedButton(
                                      onPressed: () {
                                        Navigator.pop(context);
                                        Navigator.pushNamed(context, '/config');
                                      },
                                      child: const Text('Go to Config Board'),
                                    ),
                                ],
                              );
                            },
                          );
                        },
                      );
                    },
                    child: const Icon(Icons.add),
                  ),
                ),
              ],
            );
          }
        },
      ),
    );
  }
}
