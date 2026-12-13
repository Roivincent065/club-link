import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/database_helper.dart';

class ClubSettingsPage extends StatefulWidget {
  final int clubId;
  final String clubName;
  final String userRole;
  final int memberCount;
  final String category;
  final bool isPrivate;

  const ClubSettingsPage({
    super.key,
    required this.clubId,
    required this.clubName,
    required this.userRole,
    required this.memberCount,
    required this.category,
    required this.isPrivate,
  });

  @override
  State<ClubSettingsPage> createState() => _ClubSettingsPageState();
}

class _ClubSettingsPageState extends State<ClubSettingsPage> {
  late String _currentName;
  late String _currentCategory;
  late bool _currentIsPrivate;
  bool _isEdited = false;

  @override
  void initState() {
    super.initState();
    _currentName = widget.clubName;
    _currentCategory = widget.category;
    _currentIsPrivate = widget.isPrivate;
  }

  Future<void> _handleLeaveClub(BuildContext context) async {
    if (widget.userRole == 'President' && widget.memberCount > 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please transfer presidency to another member before leaving.',
          ),
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave Club'),
        content: Text('Are you sure you want to leave $_currentName?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('userId');
      if (userId == null) return;

      await DatabaseHelper.instance.leaveClub(userId, widget.clubId);

      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('You have left the club.')));
      Navigator.pop(context, true); // Return true to trigger home refresh
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _handleDeleteClub(BuildContext context) async {
    if (widget.memberCount > 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot delete club while other members are present.'),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Club'),
        content: Text(
          'Are you sure you want to permanently delete $_currentName? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await DatabaseHelper.instance.deleteClub(widget.clubId);
      if (!context.mounted) return;
      Navigator.pop(context, true); // Return true to trigger home refresh
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _showEditDetailsDialog() async {
    final nameController = TextEditingController(text: _currentName);
    String selectedCategory = _currentCategory;
    bool isPrivate = _currentIsPrivate;
    final categories = ['Tech', 'Art', 'Sports', 'Music', 'Other'];

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit Club Details'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Club Name'),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: selectedCategory,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: categories
                      .map(
                        (cat) => DropdownMenuItem(value: cat, child: Text(cat)),
                      )
                      .toList(),
                  onChanged: (val) =>
                      setDialogState(() => selectedCategory = val!),
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  title: const Text('Private Club'),
                  value: isPrivate,
                  onChanged: (val) => setDialogState(() => isPrivate = val),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      try {
        await DatabaseHelper.instance.updateClub(
          widget.clubId,
          nameController.text.trim(),
          selectedCategory,
          isPrivate ? 1 : 0,
        );
        setState(() {
          _currentName = nameController.text.trim();
          _currentCategory = selectedCategory;
          _currentIsPrivate = isPrivate;
          _isEdited = true;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Club updated successfully')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error updating club: $e')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Club Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context, _isEdited),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.userRole == 'President') ...[
            const Text(
              'General',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Edit Club Details'),
              subtitle: const Text('Change name, category, or privacy'),
              onTap: _showEditDetailsDialog,
            ),
            const SizedBox(height: 24),
          ],
          const Text(
            'Danger Zone',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.red,
            ),
          ),
          const Divider(),
          if (widget.userRole == 'President')
            ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.red),
              title: const Text(
                'Delete Club',
                style: TextStyle(color: Colors.red),
              ),
              subtitle: const Text(
                'Permanently remove this club and all its data',
              ),
              onTap: () => _handleDeleteClub(context),
            ),
          if (widget.userRole != 'Guest')
            ListTile(
              leading: const Icon(Icons.exit_to_app, color: Colors.red),
              title: const Text(
                'Leave Club',
                style: TextStyle(color: Colors.red),
              ),
              subtitle: const Text('Exit the club and remove your membership'),
              onTap: () => _handleLeaveClub(context),
            ),
        ],
      ),
    );
  }
}
