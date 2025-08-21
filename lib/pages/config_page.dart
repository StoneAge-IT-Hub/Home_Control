import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ConfigPage extends StatefulWidget {
  const ConfigPage({super.key});

  @override
  State<ConfigPage> createState() => _ConfigPageState();
}

class _ConfigPageState extends State<ConfigPage> {
  final TextEditingController _wifiNameController = TextEditingController();
  final TextEditingController _wifiPasswordController = TextEditingController();
  final TextEditingController _boardNameController = TextEditingController();
  String? _selectedRoomId;
  List<Map<String, dynamic>> _rooms = [];

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  Future<void> _loadRooms() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) return;
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.email).get();
    if (!userDoc.exists || userDoc['homes'] == null || (userDoc['homes'] as List).isEmpty) return;
    final homeId = (userDoc['homes'] as List).first;
    final roomsSnapshot = await FirebaseFirestore.instance
        .collection('homes')
        .doc(homeId)
        .collection('rooms')
        .get();
    setState(() {
      _rooms = roomsSnapshot.docs.map((doc) => {
        'id': doc.id,
        'name': doc['name'] ?? 'Unnamed Room',
      }).toList();
      if (_rooms.isNotEmpty) {
        _selectedRoomId ??= _rooms.first['id'];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Configure Board')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('WiFi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextFormField(
              controller: _wifiNameController,
              decoration: const InputDecoration(
                labelText: 'WiFi Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _wifiPasswordController,
              decoration: const InputDecoration(
                labelText: 'WiFi Password',
                border: OutlineInputBorder(),
              ),
              obscureText: true,
            ),
            const SizedBox(height: 32),
            const Text('Home', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedRoomId,
              items: _rooms.map((room) => DropdownMenuItem<String>(
                value: room['id'] as String,
                child: Text(room['name'] as String),
              )).toList(),
              onChanged: (value) {
                setState(() { _selectedRoomId = value; });
              },
              decoration: const InputDecoration(
                labelText: 'Select Room',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _boardNameController,
              decoration: const InputDecoration(
                labelText: 'Name your Board',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 32),
            const Text('Configuration Steps', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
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
            const SizedBox(height: 32),
            Center(
              child: ElevatedButton(
                onPressed: () async {
                  final wifiName = _wifiNameController.text.trim();
                  final wifiPassword = _wifiPasswordController.text.trim();
                  final boardName = _boardNameController.text.trim();
                  if (wifiName.isEmpty || wifiPassword.isEmpty || boardName.isEmpty || _selectedRoomId == null) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please fill all fields.')),
                    );
                    return;
                  }
                  try {
                    final uri = Uri.parse('http://192.168.4.1/save');
                    final response = await http.post(
                      uri,
                      body: {'ssid': wifiName, 'password': wifiPassword, 'boardName': boardName, 'roomId': _selectedRoomId!},
                    );
                    if (!mounted) return;
                    if (response.statusCode == 200) {
                      if (!mounted) return;
                      // ignore: use_build_context_synchronously
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('WiFi credentials sent to board!')),
                      );
                    } else {
                      if (!mounted) return;
                      // ignore: use_build_context_synchronously
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to send credentials: ${response.statusCode}')),
                      );
                    }
                  } catch (e) {
                    if (!mounted) return;
                    // ignore: use_build_context_synchronously
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: $e')),
                    );
                  }
                },
                child: const Text('Configure'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
