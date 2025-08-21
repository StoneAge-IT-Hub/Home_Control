import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String? _homeId;
  final List<String> _expandedRoomIds = [];
  final Map<String, bool> _editingBoard = {};

  Future<String?> _getHomeId() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) return null;
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.email).get();
    if (!userDoc.exists || userDoc['homes'] == null || (userDoc['homes'] as List).isEmpty) return null;
    final homeId = (userDoc['homes'] as List).first;
    debugPrint('SettingsPage: homeId from user doc = $homeId');
    return homeId;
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
    debugPrint('SettingsPage: rooms sorted = $rooms');
    return rooms;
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

  Future<List<Map<String, dynamic>>> _fetchUserBoards() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) return [];
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.email).get();
    if (!userDoc.exists || userDoc['boards'] == null) return [];
    final boardsArr = userDoc['boards'] as List;
    return boardsArr.map((b) => {'name': b.toString()}).toList();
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
            return Center(child: Text('Error: ${snapshot.error}'));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No rooms found.'));
          } else {
            final rooms = snapshot.data!;
            return Stack(
              children: [
                ReorderableListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (int index = 0; index < rooms.length; index++)
                      Card(
                        key: ValueKey(rooms[index]['id']),
                        margin: const EdgeInsets.only(bottom: 16.0),
                        shape: _expandedRoomIds.contains(rooms[index]['id'])
                            ? RoundedRectangleBorder(
                                side: const BorderSide(color: Colors.blue, width: 2),
                                borderRadius: BorderRadius.circular(8),
                              )
                            : null,
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.drag_handle, color: Colors.grey),
                              title: EditableRoomName(
                                initialName: rooms[index]['name'] ?? 'Unnamed Room',
                                onNameChanged: (newName) async {
                                  rooms[index]['name'] = newName;
                                  await FirebaseFirestore.instance
                                      .collection('homes')
                                      .doc(_homeId)
                                      .collection('rooms')
                                      .doc(rooms[index]['id'])
                                      .update({'name': newName});
                                  setState(() {});
                                },
                              ),
                              subtitle: Text('order: ${rooms[index]['order']}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ActionChip(
                                    label: const Text('Boards'),
                                    avatar: const Icon(Icons.memory, size: 18, color: Colors.blue),
                                    onPressed: () async {
                                      final roomId = rooms[index]['id'];
                                      if (_expandedRoomIds.contains(roomId)) {
                                        setState(() {
                                          _expandedRoomIds.remove(roomId);
                                        });
                                      } else {
                                        setState(() {
                                          _expandedRoomIds.add(roomId);
                                        });
                                      }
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
                                      rooms.removeAt(index);
                                      setState(() {});
                                    },
                                  ),
                                ],
                              ),
                            ),
                            if (_expandedRoomIds.contains(rooms[index]['id']))
                              FutureBuilder<List<Map<String, dynamic>>>(
                                future: _fetchBoards(rooms[index]['id']),
                                builder: (context, boardSnapshot) {
                                  if (boardSnapshot.connectionState == ConnectionState.waiting) {
                                    return const Padding(
                                      padding: EdgeInsets.all(8.0),
                                      child: Center(child: CircularProgressIndicator()),
                                    );
                                  } else if (boardSnapshot.hasError) {
                                    return Padding(
                                      padding: const EdgeInsets.all(8.0),
                                      child: Text('Error loading boards'),
                                    );
                                  } else if (!boardSnapshot.hasData || boardSnapshot.data!.isEmpty) {
                                    return const Padding(
                                      padding: EdgeInsets.all(8.0),
                                      child: Text('No boards found.'),
                                    );
                                  } else {
                                    final boards = boardSnapshot.data!;
                                    return FutureBuilder<List<Map<String, dynamic>>>(
                                      future: _fetchUserBoards(),
                                      builder: (context, userBoardsSnapshot) {
                                        return Padding(
                                          padding: const EdgeInsets.all(8.0),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: boards.map((board) {
                                              final isEditing = _editingBoard[board['id']] ?? false;
                                              return Row(
                                                children: [
                                                  Expanded(
                                                    child: isEditing
                                                        ? EditableBoardName(
                                                            initialName: board['name'],
                                                            onNameChanged: (newName) async {
                                                              await FirebaseFirestore.instance
                                                                  .collection('homes')
                                                                  .doc(_homeId)
                                                                  .collection('rooms')
                                                                  .doc(rooms[index]['id'])
                                                                  .collection('boards')
                                                                  .doc(board['id'])
                                                                  .update({'name': newName});
                                                              setState(() {
                                                                board['name'] = newName;
                                                                _editingBoard[board['id']] = false;
                                                              });
                                                            },
                                                          )
                                                        : GestureDetector(
                                                            onTap: () {
                                                              setState(() {
                                                                _editingBoard[board['id']] = true;
                                                              });
                                                            },
                                                            child: Chip(
                                                              label: Text(board['name']),
                                                              avatar: const Icon(Icons.memory, size: 18, color: Colors.blue),
                                                            ),
                                                          ),
                                                  ),
                                                ],
                                              );
                                            }).toList(),
                                          ),
                                        );
                                      },
                                    );
                                  }
                                },
                              ),
                          ],
                        ),
                      ),
                  ],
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
                ),
                Positioned(
                  right: 24,
                  bottom: 24,
                  child: FloatingActionButton(
                    onPressed: () async {
                      await showDialog(
                        context: context,
                        builder: (context) {
                          String selectedType = 'Room';
                          String roomName = '';
                          return StatefulBuilder(
                            builder: (context, setState) {
                              return AlertDialog(
                                title: const Text('Add Room or Board'),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    DropdownButton<String>(
                                      value: selectedType,
                                      items: const [
                                        DropdownMenuItem(value: 'Room', child: Text('Room')),
                                        DropdownMenuItem(value: 'Board', child: Text('Board')),
                                      ],
                                      onChanged: (value) {
                                        if (value != null) setState(() { selectedType = value; });
                                      },
                                    ),
                                    if (selectedType == 'Room') ...[
                                      const SizedBox(height: 16),
                                      TextFormField(
                                        decoration: const InputDecoration(labelText: 'Room Name'),
                                        onChanged: (value) => roomName = value,
                                      ),
                                    ],
                                    if (selectedType == 'Board') ...[
                                      const SizedBox(height: 16),
                                      Row(
                                        children: [
                                          const Icon(Icons.restart_alt, color: Colors.orange),
                                          const SizedBox(width: 8),
                                          const Expanded(child: Text('Reset the board to enter config mode.')),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          const Icon(Icons.wifi, color: Colors.blue),
                                          const SizedBox(width: 8),
                                          const Expanded(child: Text('Connect to board WiFi: StoneAgeSmartSwitch(xyz)')),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          const Icon(Icons.login, color: Colors.green),
                                          const SizedBox(width: 8),
                                          const Expanded(child: Text('Login with your WiFi details to configure.')),
                                        ],
                                      ),
                                      const SizedBox(height: 20),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: ElevatedButton.icon(
                                          icon: const Icon(Icons.settings),
                                          label: const Text('Config'),
                                          onPressed: () {
                                            Navigator.of(context).pop();
                                            Navigator.of(context).pushNamed('/config');
                                          },
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(context).pop(),
                                    child: const Text('Cancel'),
                                  ),
                                  if (selectedType == 'Room')
                                    ElevatedButton(
                                      onPressed: () async {
                                        if (roomName.trim().isEmpty) return;
                                        // Get current number of rooms
                                        final roomsSnapshot = await FirebaseFirestore.instance
                                            .collection('homes')
                                            .doc(_homeId)
                                            .collection('rooms')
                                            .get();
                                        final nextOrder = roomsSnapshot.docs.length + 1;
                                        final newRoomRef = FirebaseFirestore.instance
                                            .collection('homes')
                                            .doc(_homeId)
                                            .collection('rooms')
                                            .doc();
                                        await newRoomRef.set({
                                          'name': roomName.trim(),
                                          'order': nextOrder,
                                        });
                                        // ignore: use_build_context_synchronously
                                        Navigator.of(context).pop();
                                        setState(() {});
                                      },
                                      child: const Text('Add'),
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

class EditableRoomName extends StatefulWidget {
  const EditableRoomName({required this.initialName, required this.onNameChanged, super.key});

  final String initialName;
  final ValueChanged<String> onNameChanged;

  @override
  State<EditableRoomName> createState() => _EditableRoomNameState();
}

class _EditableRoomNameState extends State<EditableRoomName> {
  late TextEditingController _controller;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void didUpdateWidget(covariant EditableRoomName oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialName != widget.initialName) {
      _controller.text = widget.initialName;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return Row(
        children: [
          Expanded(
            child: TextFormField(
              controller: _controller,
              autofocus: true,
              onFieldSubmitted: (value) {
                setState(() { _editing = false; });
                if (value.trim().isNotEmpty && value != widget.initialName) {
                  widget.onNameChanged(value.trim());
                }
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: () {
              setState(() { _editing = false; });
              final value = _controller.text.trim();
              if (value.isNotEmpty && value != widget.initialName) {
                widget.onNameChanged(value);
              }
            },
          ),
        ],
      );
    } else {
      return GestureDetector(
        onTap: () => setState(() { _editing = true; }),
        child: Text(
          widget.initialName,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
      );
    }
  }
}

class EditableBoardName extends StatefulWidget {
  const EditableBoardName({required this.initialName, required this.onNameChanged, super.key});

  final String initialName;
  final ValueChanged<String> onNameChanged;

  @override
  State<EditableBoardName> createState() => _EditableBoardNameState();
}

class _EditableBoardNameState extends State<EditableBoardName> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void didUpdateWidget(covariant EditableBoardName oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialName != widget.initialName) {
      _controller.text = widget.initialName;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextFormField(
            controller: _controller,
            autofocus: true,
            onFieldSubmitted: (value) {
              if (value.trim().isNotEmpty && value != widget.initialName) {
                widget.onNameChanged(value.trim());
              }
            },
          ),
        ),
        IconButton(
          icon: const Icon(Icons.check),
          onPressed: () {
            final value = _controller.text.trim();
            if (value.isNotEmpty && value != widget.initialName) {
              widget.onNameChanged(value);
            }
          },
        ),
      ],
    );
  }
}
