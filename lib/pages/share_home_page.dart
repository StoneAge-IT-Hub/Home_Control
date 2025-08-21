import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ShareHomePage extends StatefulWidget {
  const ShareHomePage({super.key});

  @override
  State<ShareHomePage> createState() => _ShareHomePageState();
}

class _ShareHomePageState extends State<ShareHomePage> {
  final TextEditingController _emailController = TextEditingController();
  String? _statusMessage;
  bool _loading = false;

  Future<void> _shareHome() async {
    setState(() { _loading = true; _statusMessage = null; });
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) {
      setState(() { _statusMessage = 'Not logged in.'; _loading = false; });
      return;
    }
    final emailToShare = _emailController.text.trim();
    if (emailToShare.isEmpty) {
      setState(() { _statusMessage = 'Please enter an email.'; _loading = false; });
      return;
    }
    try {
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.email).get();
      if (!userDoc.exists || userDoc['homes'] == null || (userDoc['homes'] as List).isEmpty) {
        setState(() { _statusMessage = 'No home found to share.'; _loading = false; });
        return;
      }
      final homeId = (userDoc['homes'] as List).first;
      // Add this homeId to the other user's homes array
      final targetUserRef = FirebaseFirestore.instance.collection('users').doc(emailToShare);
      await targetUserRef.set({
        'homes': FieldValue.arrayUnion([homeId])
      }, SetOptions(merge: true));
      setState(() { _statusMessage = 'Home shared successfully!'; _loading = false; });
    } catch (e) {
      setState(() { _statusMessage = 'Error: $e'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Share Home')),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Share your home with another user by entering their email address:', style: TextStyle(fontSize: 16)),
            const SizedBox(height: 24),
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: 'User Email',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.share),
                label: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Share Home'),
                onPressed: _loading ? null : _shareHome,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: const TextStyle(fontSize: 16),
                ),
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 16),
              Text(_statusMessage!, style: TextStyle(color: _statusMessage!.contains('success') ? Colors.green : Colors.red)),
            ],
          ],
        ),
      ),
    );
  }
}
