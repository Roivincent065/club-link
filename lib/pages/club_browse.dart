import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/database_helper.dart';
import 'club_detail.dart';

class ClubBrowsePage extends StatefulWidget {
  const ClubBrowsePage({super.key});

  @override
  State<ClubBrowsePage> createState() => _ClubBrowsePageState();
}

class _ClubBrowsePageState extends State<ClubBrowsePage> {
  late Future<List<Map<String, dynamic>>> _clubsFuture;
  final _searchController = TextEditingController();
  Timer? _debounce;
  int? _userId;

  @override
  void initState() {
    super.initState();
    _loadUserAndClubs();
  }

  Future<void> _loadUserAndClubs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _userId = prefs.getInt('userId');
      _clubsFuture = DatabaseHelper.instance.getClubs(
        userId: _userId,
        myClubsOnly: false,
      );
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _searchClubs(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      setState(() {
        _clubsFuture = DatabaseHelper.instance.getClubs(
          query: query,
          userId: _userId,
          myClubsOnly: false,
        );
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Discover Clubs')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SearchBar(
              controller: _searchController,
              hintText: 'Search for a club...',
              onChanged: _searchClubs,
              leading: const Icon(Icons.search),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _clubsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                } else if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                final clubs = snapshot.data ?? [];
                if (clubs.isEmpty) {
                  return const Center(
                    child: Text('No clubs found matching your search.'),
                  );
                }

                return ListView.builder(
                  itemCount: clubs.length,
                  itemBuilder: (context, index) {
                    final club = clubs[index];
                    return ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.groups)),
                      title: Text(
                        '${club['name'] ?? 'Unknown Club'} (${club['category'] ?? 'General'})',
                      ),
                      subtitle: Text(club['role'] ?? 'Guest'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ClubDetailPage(
                              id: club['id'],
                              clubName: club['name'] ?? 'Unknown Club',
                              userRole: club['role'] ?? 'Guest',
                              category: club['category'] ?? 'General',
                              isPrivate: club['is_private'] == 1,
                            ),
                          ),
                        );

                        if (result == true) {
                          _searchClubs(_searchController.text);
                        }
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
