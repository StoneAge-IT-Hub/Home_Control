import 'package:flutter/material.dart';
import 'dart:async';
import '../services/firebase_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HomeControlPage extends StatefulWidget {
  const HomeControlPage({super.key});

  @override
  State<HomeControlPage> createState() => _HomeControlPageState();
}

class _HomeControlPageState extends State<HomeControlPage> {
  final FirebaseService _firebaseService = FirebaseService();

  bool _isOnline = false;
  String? _error;

  List<Map<String, dynamic>> _rooms = [];
  String? _selectedRoom;
  String? _homeId;
  String? _boardName;
  List<Map<String, dynamic>> _boards = [];
  String? _selectedBoardId;
  Map<String, bool> _relayStates = {};

  StreamSubscription? _switchListener;
  StreamSubscription? _onlineListener;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _switchListener?.cancel();
    _onlineListener?.cancel();
    super.dispose();
  }

  Future<void> _initData() async {
    try {
      final user = _firebaseService.getCurrentUser();
      if (user == null) {
        setState(() { _error = 'User not logged in'; });
        return;
      }
      final homes = await _firebaseService.fetchUserHomes(user.email);
      if (homes.isEmpty) {
        setState(() { _error = 'No homes found for user.'; });
        return;
      }
      setState(() { _homeId = homes.first; });
      await _fetchRooms();
    } catch (e) {
      setState(() { _error = e.toString(); });
    }
  }

  Future<void> _fetchRooms() async {
    if (_homeId == null) return;
    try {
      final roomsSnapshot = await FirebaseFirestore.instance
          .collection('homes')
          .doc(_homeId)
          .collection('rooms')
          .get();
      final rooms = roomsSnapshot.docs
          .map((doc) => {'id': doc.id, 'name': doc['name'], 'order': doc['order']})
          .toList();
      rooms.sort((a, b) => (a['order'] ?? 0).compareTo(b['order'] ?? 0));
      setState(() {
        _rooms = rooms;
        if (_rooms.isNotEmpty) {
          _selectedRoom = _rooms.first['id'];
          _fetchBoardsForRoom();
        }
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to fetch rooms: $e';
      });
    }
  }

  Future<void> _fetchBoardsForRoom() async {
    if (_homeId == null || _selectedRoom == null) return;
    try {
      final boards = await _firebaseService.fetchBoardsForRoom(_homeId!, _selectedRoom!);
      setState(() {
        _boards = boards;
        if (_boards.isNotEmpty) {
          _selectedBoardId = _boards.first['id'];
          _boardName = _boards.first['name'];
        }
      });
      _setupSwitchListener();
    } catch (e) {
      setState(() { _error = e.toString(); });
    }
  }

  void _setupSwitchListener() {
    _switchListener?.cancel();
    if (_selectedBoardId == null) return;
    _switchListener = _firebaseService.listenToBoardSwitches(_selectedBoardId!).listen(
      (relayStates) {
        setState(() {
          _relayStates = relayStates;
          _error = null;
        });
      },
      onError: (error) {
        setState(() {
          _relayStates = {};
          _error = error.toString();
        });
      },
    );
    _onlineListener?.cancel();
    _onlineListener = _firebaseService.listenToDeviceOnlineStatus(_selectedBoardId!).listen((online) {
      setState(() { _isOnline = online; });
    });
  }

  Future<void> _toggleRelay(String switchKey, bool value) async {
    if (_selectedBoardId == null) return;
    try {
      await _firebaseService.toggleRelay(_selectedBoardId!, switchKey, value);
      setState(() { _error = null; });
    } catch (e) {
      setState(() { _error = e.toString(); });
    }
  }

  Widget _buildSwitch(String title, String switchKey) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
      child: Container(
        decoration: BoxDecoration(
          color: Color.fromRGBO(33, 150, 243, 0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _toggleRelay(switchKey, !(_relayStates[switchKey] ?? false)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lightbulb,
                    color: (_relayStates[switchKey] ?? false) ? Colors.yellow : Colors.white,
                  ),
                  const SizedBox(width: 16),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white,
                      fontWeight: (_relayStates[switchKey] ?? false) ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  const Spacer(),
                  Switch(
                    value: _relayStates[switchKey] ?? false,
                    onChanged: _isOnline ? (value) => _toggleRelay(switchKey, value) : null,
                    activeColor: Colors.green,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_boardName ?? 'Loading...'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          Icon(
            _isOnline ? Icons.wifi : Icons.wifi_off,
            color: _isOnline ? Colors.green : Colors.red,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              try {
                await _firebaseService.signOut();
                if (!mounted) return;
                // ignore: use_build_context_synchronously
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Signed out successfully.')),
                );
              } catch (e) {
                if (!mounted) return;
                // ignore: use_build_context_synchronously
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error signing out: $e')),
                );
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.blue.shade800,
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: _rooms.map((room) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.meeting_room,
                        color: _selectedRoom == room['id'] ? Colors.yellow : Colors.white,
                      ),
                      onPressed: () {
                        setState(() {
                          _selectedRoom = room['id'];
                        });
                        _fetchBoardsForRoom();
                      },
                    ),
                    Text(
                      room['name'],
                      style: TextStyle(
                        color: _selectedRoom == room['id'] ? Colors.yellow : Colors.white,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
          Container(
            color: Colors.blue.shade700,
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: _boards.map((board) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.electrical_services,
                        color: _selectedBoardId == board['id'] ? Colors.yellow : Colors.white,
                      ),
                      onPressed: () {
                        setState(() {
                          _selectedBoardId = board['id'];
                          _boardName = board['name'];
                        });
                        _setupSwitchListener();
                      },
                    ),
                    Text(
                      board['name'],
                      style: TextStyle(
                        color: _selectedBoardId == board['id'] ? Colors.yellow : Colors.white,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.blue.shade900,
                    Colors.blue.shade500,
                  ],
                ),
              ),
              child: Center(
                child: _error != null
                    ? Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: Colors.white,
                              size: 48,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _error!,
                              style: const TextStyle(color: Colors.white),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () {
                                Navigator.pushNamed(context, '/config');
                              },
                              child: const Text('Config Board'),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (!_isOnline)
                            const Padding(
                              padding: EdgeInsets.all(16.0),
                              child: Card(
                                color: Colors.red,
                                child: Padding(
                                  padding: EdgeInsets.all(8.0),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.warning, color: Colors.white),
                                      SizedBox(width: 8),
                                      Text(
                                        'Device is offline',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ..._relayStates.entries.map((entry) => _buildSwitch(entry.key, entry.key)),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}