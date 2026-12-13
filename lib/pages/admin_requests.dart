import 'package:flutter/material.dart';
import '../services/database_helper.dart';

class AdminRequestsPage extends StatefulWidget {
  final int clubId;
  final String clubName;

  const AdminRequestsPage({
    super.key,
    required this.clubId,
    required this.clubName,
  });

  @override
  State<AdminRequestsPage> createState() => _AdminRequestsPageState();
}

class _AdminRequestsPageState extends State<AdminRequestsPage> {
  late Future<List<Map<String, dynamic>>> _requestsFuture;

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  void _loadRequests() {
    setState(() {
      _requestsFuture = DatabaseHelper.instance.getMembershipRequests(
        widget.clubId,
      );
    });
  }

  Future<void> _handleStatusUpdate(int requestId, String status) async {
    await DatabaseHelper.instance.updateRequestStatus(requestId, status);

    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Membership request $status.')));

    _loadRequests();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Join Requests: ${widget.clubName}')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _requestsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final requests = snapshot.data ?? [];
          if (requests.isEmpty) {
            return const Center(child: Text('No pending requests found.'));
          }

          return ListView.builder(
            itemCount: requests.length,
            itemBuilder: (context, index) {
              final req = requests[index];
              return ListTile(
                title: Text(req['user_name'] ?? 'Unknown User'),
                subtitle: const Text('Wants to join this club'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.check_circle, color: Colors.green),
                      onPressed: () =>
                          _handleStatusUpdate(req['id'], 'approved'),
                      tooltip: 'Approve',
                    ),
                    IconButton(
                      icon: const Icon(Icons.cancel, color: Colors.red),
                      onPressed: () =>
                          _handleStatusUpdate(req['id'], 'rejected'),
                      tooltip: 'Reject',
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
