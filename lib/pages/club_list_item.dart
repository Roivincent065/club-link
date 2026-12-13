import 'package:flutter/material.dart';
import '../pages/club_detail.dart';

class ClubListItem extends StatelessWidget {
  final int id;
  final String name;
  final String role;
  final String category;
  final bool isPrivate;
  final VoidCallback onRefresh;

  const ClubListItem({
    super.key,
    required this.id,
    required this.name,
    required this.role,
    required this.category,
    required this.isPrivate,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.group)),
        title: Text('$name ($category)'),
        subtitle: Text(role),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ClubDetailPage(
                id: id,
                clubName: name,
                userRole: role,
                category: category,
                isPrivate: isPrivate,
              ),
            ),
          );

          if (result == true) {
            onRefresh();
          }
        },
      ),
    );
  }
}
