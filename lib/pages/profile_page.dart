import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:home_control/pages/share_home_page.dart';

class ProfilePage extends StatefulWidget {
	const ProfilePage({super.key});

	@override
	State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
	int _connectedDevices = 0;
	int _activeRooms = 0;
	String _lastLogin = '';
	List<_ActivityItem> _activities = [];
	bool _isLoading = true;
	String? _error;

	@override
	void initState() {
		super.initState();
		_loadProfileData();
	}

	Future<void> _loadProfileData() async {
		setState(() {
			_isLoading = true;
			_error = null;
		});
		try {
			final user = FirebaseAuth.instance.currentUser;
			if (user == null || user.email == null) throw Exception('User not logged in');
			final firestore = FirebaseFirestore.instance;
			final rtdb = FirebaseDatabase.instance;
			final userDoc = await firestore.collection('users').doc(user.email).get();
			if (!userDoc.exists || userDoc['homes'] == null || (userDoc['homes'] as List).isEmpty) throw Exception('No home found for user');
			final homeId = (userDoc['homes'] as List).first;
			final roomsSnapshot = await firestore.collection('homes').doc(homeId).collection('rooms').get();
			int activeRooms = 0;
			int connectedDevices = 0;
			for (final roomDoc in roomsSnapshot.docs) {
				final boardsSnapshot = await firestore.collection('homes').doc(homeId).collection('rooms').doc(roomDoc.id).collection('boards').get();
				bool roomHasActiveSwitch = false;
				for (final boardDoc in boardsSnapshot.docs) {
					final boardId = boardDoc.id;
					final switchsRef = rtdb.ref('$boardId/switchs');
					final switchsSnap = await switchsRef.get();
					if (switchsSnap.exists && switchsSnap.value is Map) {
						final switchsMap = switchsSnap.value as Map;
						for (final entry in switchsMap.entries) {
							if (entry.value == true) {
								connectedDevices++;
								roomHasActiveSwitch = true;
							}
						}
					}
				}
				if (roomHasActiveSwitch) activeRooms++;
			}
			_activeRooms = activeRooms;
			_connectedDevices = connectedDevices;

			// Load activity history
			final historySnapshot = await firestore.collection('history').orderBy('timestamp', descending: true).limit(3).get();
			if (historySnapshot.docs.isNotEmpty) {
				_activities = historySnapshot.docs.map((doc) {
					final data = doc.data();
					final timestamp = (data['timestamp'] as Timestamp).toDate();
					return _ActivityItem(
						title: data['device'] as String,
						subtitle: data['action'] as String,
						time: _formatTimestamp(timestamp),
					);
				}).toList();
			} else {
				_activities = [];
			}

			// Get last login
			if (user.metadata.lastSignInTime != null) {
				_lastLogin = _formatTimestamp(user.metadata.lastSignInTime!);
			}

			setState(() {
				_isLoading = false;
			});
		} catch (e) {
			setState(() {
				_error = 'Failed to load profile data: $e';
				_isLoading = false;
			});
		}
	}

	String _formatTimestamp(DateTime timestamp) {
		final now = DateTime.now();
		final difference = now.difference(timestamp);
		if (difference.inMinutes < 1) {
			return 'Just now';
		} else if (difference.inHours < 1) {
			return '${difference.inMinutes}m ago';
		} else if (difference.inDays < 1) {
			return '${difference.inHours}h ago';
		} else if (difference.inDays < 7) {
			return '${difference.inDays}d ago';
		} else {
			return '${timestamp.day}/${timestamp.month}/${timestamp.year}';
		}
	}

	@override
	Widget build(BuildContext context) {
		final user = FirebaseAuth.instance.currentUser;
		return Scaffold(
			appBar: AppBar(
				title: const Text('Profile'),
				backgroundColor: Colors.blue,
				foregroundColor: Colors.white,
			),
			body: _isLoading
					? const Center(child: CircularProgressIndicator())
					: _error != null
							? Center(
									child: Column(
										mainAxisAlignment: MainAxisAlignment.center,
										children: [
											Text(
												_error!,
												textAlign: TextAlign.center,
												style: const TextStyle(color: Colors.red),
											),
											const SizedBox(height: 16),
											ElevatedButton(
												onPressed: _loadProfileData,
												child: const Text('Retry'),
											),
										],
									),
								)
							: RefreshIndicator(
									onRefresh: _loadProfileData,
									child: SingleChildScrollView(
										physics: const AlwaysScrollableScrollPhysics(),
										child: Column(
											children: [
												Container(
													width: double.infinity,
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
													child: Column(
														children: [
															const SizedBox(height: 20),
															CircleAvatar(
																radius: 50,
																backgroundColor: Colors.white,
																child: Icon(
																	Icons.person,
																	size: 50,
																	color: Colors.blue.shade900,
																),
															),
															const SizedBox(height: 10),
															Text(
																user?.email ?? 'User',
																style: const TextStyle(
																	fontSize: 20,
																	fontWeight: FontWeight.bold,
																	color: Colors.white,
																),
															),
															const SizedBox(height: 20),
														],
													),
												),
												_StatCard(
													title: 'Connected Devices',
													value: _connectedDevices.toString(),
													icon: Icons.devices,
												),
												_StatCard(
													title: 'Active Rooms',
													value: _activeRooms.toString(),
													icon: Icons.room,
												),
												_StatCard(
													title: 'Last Login',
													value: _lastLogin,
													icon: Icons.access_time,
												),
												// Sample Button above Device History
												Padding(
													padding: const EdgeInsets.symmetric(horizontal: 16.0),
													child: SizedBox(
														width: double.infinity,
														child: ElevatedButton(
															onPressed: () {
																ScaffoldMessenger.of(context).showSnackBar(
																	const SnackBar(content: Text('Button pressed!')),
																);
															},
															child: const Text('Sample Button'),
														),
													),
												),
												const SizedBox(height: 16),
												Padding(
													padding: const EdgeInsets.symmetric(horizontal: 16.0),
													child: SizedBox(
														width: double.infinity,
														child: ElevatedButton.icon(
															icon: const Icon(Icons.share),
															label: const Text('Share Home'),
															style: ElevatedButton.styleFrom(
																padding: const EdgeInsets.symmetric(vertical: 14),
																textStyle: const TextStyle(fontSize: 16),
															),
															onPressed: () {
																Navigator.push(
																	context,
																	MaterialPageRoute(builder: (context) => const ShareHomePage()),
																);
															},
														),
													),
												),
												const SizedBox(height: 16),
												Padding(
													padding: const EdgeInsets.all(16.0),
													child: Column(
														crossAxisAlignment: CrossAxisAlignment.start,
														children: [
															Row(
																mainAxisAlignment: MainAxisAlignment.spaceBetween,
																children: [
																	const Text(
																		'Device History',
																		style: TextStyle(
																			fontSize: 18,
																			fontWeight: FontWeight.bold,
																		),
																	),
																	IconButton(
																		icon: const Icon(Icons.refresh),
																		onPressed: _loadProfileData,
																	),
																],
															),
															const SizedBox(height: 8),
															if (_activities.isEmpty)
																const Center(
																	child: Padding(
																		padding: EdgeInsets.all(16.0),
																		child: Text('No recent activity'),
																	),
																)
															else
																..._activities,
														],
													),
												),
												const SizedBox(height: 16),
												Padding(
													padding: const EdgeInsets.symmetric(horizontal: 16.0),
													child: SizedBox(
														width: double.infinity,
														child: ElevatedButton(
															onPressed: () async {
																try {
																	await FirebaseAuth.instance.signOut();
																} catch (e) {
																	if (mounted) {
																		// ignore: use_build_context_synchronously
																		ScaffoldMessenger.of(context).showSnackBar(
																			SnackBar(content: Text('Error signing out: $e')),
																		);
																	}
																}
															},
															style: ElevatedButton.styleFrom(
																backgroundColor: Colors.red,
																foregroundColor: Colors.white,
																padding: const EdgeInsets.symmetric(vertical: 16),
															),
															child: const Text('Sign Out'),
														),
													),
												),
												const SizedBox(height: 16),
											],
										),
									),
								),
		);
	}
}

class _StatCard extends StatelessWidget {
	final String title;
	final String value;
	final IconData icon;

	const _StatCard({
		required this.title,
		required this.value,
		required this.icon,
	});

	@override
	Widget build(BuildContext context) {
		return Card(
			margin: const EdgeInsets.all(8.0),
			child: Padding(
				padding: const EdgeInsets.all(16.0),
				child: Row(
					children: [
						Icon(icon, size: 32, color: Colors.blue),
						const SizedBox(width: 16),
						Column(
							crossAxisAlignment: CrossAxisAlignment.start,
							children: [
								Text(
									title,
									style: const TextStyle(
										fontSize: 14,
										color: Colors.grey,
									),
								),
								Text(
									value,
									style: const TextStyle(
										fontSize: 20,
										fontWeight: FontWeight.bold,
									),
								),
							],
						),
					],
				),
			),
		);
	}
}

class _ActivityItem extends StatelessWidget {
	final String title;
	final String subtitle;
	final String time;

	const _ActivityItem({
		required this.title,
		required this.subtitle,
		required this.time,
	});

	@override
	Widget build(BuildContext context) {
		return Container(
			margin: const EdgeInsets.only(bottom: 8),
			decoration: BoxDecoration(
				color: Theme.of(context).cardColor,
				borderRadius: BorderRadius.circular(12),
				boxShadow: [
					BoxShadow(
						color: Colors.black.withOpacity(0.1),
						blurRadius: 4,
						offset: const Offset(0, 2),
					),
				],
			),
			child: ListTile(
				contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
				leading: CircleAvatar(
					backgroundColor: Colors.blue.withOpacity(0.1),
					child: Icon(
						subtitle.toLowerCase().contains('on') ? Icons.power : Icons.power_off,
						color: subtitle.toLowerCase().contains('on') ? Colors.green : Colors.red,
					),
				),
				title: Text(
					title,
					style: const TextStyle(fontWeight: FontWeight.bold),
				),
				subtitle: Text(subtitle),
				trailing: Column(
					mainAxisAlignment: MainAxisAlignment.center,
					crossAxisAlignment: CrossAxisAlignment.end,
					children: [
						Text(
							time,
							style: TextStyle(
								color: Colors.grey.shade600,
								fontSize: 12,
							),
						),
					],
				),
			),
		);
	}
}
