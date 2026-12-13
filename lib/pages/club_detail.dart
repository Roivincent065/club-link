import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/database_helper.dart';
import 'admin_requests.dart';
import 'club_settings.dart';
import 'club_chat.dart';

class ClubDetailPage extends StatefulWidget {
  final int id;
  final String clubName;
  final String userRole;
  final String category;
  final bool isPrivate;

  const ClubDetailPage({
    super.key,
    required this.id,
    required this.clubName,
    required this.userRole,
    required this.category,
    required this.isPrivate,
  });

  @override
  State<ClubDetailPage> createState() => _ClubDetailPageState();
}

class _ClubDetailPageState extends State<ClubDetailPage> {
  bool _isRequesting = false;
  String? _requestStatus;
  int _pendingRequestsCount = 0;
  int? _currentUserId;
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _announcements = [];

  @override
  void initState() {
    super.initState();
    _checkRequestStatus();
    _loadPendingRequestsCount();
    _loadMembers();
    _loadAnnouncements();
  }

  Future<void> _checkRequestStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt('userId');
    if (userId == null) return;

    final status = await DatabaseHelper.instance.getMembershipRequestStatus(
      userId,
      widget.id,
    );
    if (mounted) {
      setState(() => _currentUserId = userId);
      setState(() => _requestStatus = status);
    }
  }

  Future<void> _loadPendingRequestsCount() async {
    if (widget.userRole == 'President') {
      final count = await DatabaseHelper.instance.getPendingRequestsCount(
        widget.id,
      );
      if (mounted) {
        setState(() => _pendingRequestsCount = count);
      }
    }
  }

  Future<void> _loadMembers() async {
    if (widget.userRole == 'President') {
      final members = await DatabaseHelper.instance.getClubMembers(widget.id);
      if (mounted) {
        setState(() => _members = members);
      }
    }
  }

  Future<void> _loadAnnouncements() async {
    final announcements = await DatabaseHelper.instance.getAnnouncements(
      widget.id,
    );
    if (mounted) {
      setState(() => _announcements = announcements);
    }
  }

  Future<void> _handleJoinRequest() async {
    setState(() => _isRequesting = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      // Ensure you are saving the 'userId' in SharedPreferences during login
      final userId = prefs.getInt('userId');

      if (userId == null) {
        throw Exception('User session not found. Please log in again.');
      }

      await DatabaseHelper.instance.submitMembershipRequest(userId, widget.id);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Membership request sent successfully!'),
          ),
        );
        setState(() => _requestStatus = 'pending');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error sending request: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isRequesting = false);
      }
    }
  }

  Future<void> _handleCancelRequest() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Request'),
        content: const Text(
          'Are you sure you want to cancel your join request?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Yes, Cancel',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('userId');
      if (userId == null) return;

      await DatabaseHelper.instance.cancelMembershipRequest(userId, widget.id);

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Join request cancelled.')));
      setState(() => _requestStatus = null);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _handleRemoveMember(int memberId, String memberName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Member'),
        content: Text(
          'Are you sure you want to remove $memberName from the club?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await DatabaseHelper.instance.leaveClub(memberId, widget.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$memberName has been removed.')));
      _loadMembers(); // Refresh the member list
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _handleTransferPresidency(
    int newPresidentId,
    String newPresidentName,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Transfer Presidency'),
        content: Text(
          'Are you sure you want to transfer the President role to $newPresidentName? You will become a regular member.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Transfer',
              style: TextStyle(color: Colors.orange),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      if (_currentUserId == null) return;

      await DatabaseHelper.instance.transferPresidency(
        widget.id,
        _currentUserId!,
        newPresidentId,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Presidency transferred to $newPresidentName.')),
      );
      Navigator.pop(context, true); // Refresh parent to reflect role change
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _handleCreateAnnouncement() async {
    final titleController = TextEditingController();
    final contentController = TextEditingController();
    DateTime? selectedDate;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('New Announcement'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  hintText: 'Enter announcement title',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: contentController,
                decoration: const InputDecoration(
                  labelText: 'Content',
                  hintText: 'Enter announcement details',
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  selectedDate == null
                      ? 'Add Event Date (Optional)'
                      : 'Event Date: ${selectedDate!.toLocal().toString().split(' ')[0]}',
                ),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2101),
                  );
                  if (picked != null) {
                    setDialogState(() => selectedDate = picked);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Post'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      final title = titleController.text.trim();
      final content = contentController.text.trim();

      if (title.isEmpty || content.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please fill in all fields')),
        );
      } else {
        try {
          await DatabaseHelper.instance.createAnnouncement(
            widget.id,
            title,
            content,
            selectedDate?.toIso8601String().split('T')[0],
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Announcement posted successfully!'),
              ),
            );
            _loadAnnouncements(); // Refresh list after posting
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('Error: $e')));
          }
        }
      }
    }
    titleController.dispose();
    contentController.dispose();
  }

  void _showAnnouncementsModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        builder: (_, scrollController) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Row(
                  children: [
                    Icon(
                      Icons.campaign,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Announcements',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _announcements.isEmpty
                    ? const Center(child: Text('No announcements yet.'))
                    : ListView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _announcements.length,
                        itemBuilder: (context, index) {
                          final announcement = _announcements[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: Theme.of(
                                  context,
                                ).colorScheme.outlineVariant,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    announcement['title'],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(announcement['content']),
                                  if (announcement['event_date'] != null) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.event,
                                          size: 16,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.primary,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Event Date: ${announcement['event_date']}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Text(
                                    announcement['created_at'].toString().split(
                                      ' ',
                                    )[0],
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Club Details'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        actions: [
          if (widget.userRole != 'Guest')
            IconButton(
              icon: const Icon(Icons.chat_outlined),
              tooltip: 'Club Chat',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ClubChatPage(
                      clubId: widget.id,
                      clubName: widget.clubName,
                    ),
                  ),
                );
              },
            ),
          if (widget.userRole == 'President')
            IconButton(
              icon: Badge(
                isLabelVisible: _pendingRequestsCount > 0,
                child: const Icon(Icons.person_add_alt_1),
              ),
              tooltip: 'Join Requests',
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AdminRequestsPage(
                      clubId: widget.id,
                      clubName: widget.clubName,
                    ),
                  ),
                );
                if (mounted) {
                  _loadPendingRequestsCount(); // Refresh count when coming back
                  _loadMembers(); // Refresh members when coming back
                }
              },
            ),
          if (!(widget.isPrivate && widget.userRole == 'Guest'))
            IconButton(
              icon: Badge(
                isLabelVisible: _announcements.isNotEmpty,
                child: const Icon(Icons.campaign),
              ),
              tooltip: 'Announcements',
              onPressed: _showAnnouncementsModal,
            ),
          if (widget.userRole != 'Guest')
            IconButton(
              icon: const Icon(Icons.settings),
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ClubSettingsPage(
                      clubId: widget.id,
                      clubName: widget.clubName,
                      userRole: widget.userRole,
                      memberCount: _members.length,
                      category: widget.category,
                      isPrivate: widget.isPrivate,
                    ),
                  ),
                );
                if (result == true && mounted) {
                  Navigator.pop(context, true); // Propagate removal to Home
                }
              },
            ),
        ],
      ),
      extendBodyBehindAppBar: false,
      body: Column(
        children: [
          // Header Section
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24.0),
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.primaryContainer.withOpacity(0.3),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(32),
                bottomRight: Radius.circular(32),
              ),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  child: Text(
                    widget.clubName[0].toUpperCase(),
                    style: const TextStyle(
                      fontSize: 32,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  widget.clubName,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Chip(
                      label: Text(widget.category),
                      avatar: const Icon(Icons.category, size: 16),
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.surfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Chip(
                      label: Text(widget.userRole),
                      avatar: const Icon(Icons.person_pin, size: 16),
                      backgroundColor: widget.userRole == 'President'
                          ? Colors.orange.withOpacity(0.2)
                          : Theme.of(context).colorScheme.secondaryContainer,
                    ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 24),
                    if (widget.userRole == 'President') ...[
                      Text(
                        'Club Members',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _members.isEmpty
                            ? const Center(child: Text('No members found.'))
                            : ListView.builder(
                                itemCount: _members.length,
                                itemBuilder: (context, index) {
                                  final member = _members[index];
                                  final bool isPresident =
                                      member['role'] == 'President';

                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      side: BorderSide(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.outlineVariant,
                                      ),
                                    ),
                                    child: ListTile(
                                      contentPadding: const EdgeInsets.all(12),
                                      leading: CircleAvatar(
                                        radius: 24,
                                        backgroundColor: Theme.of(
                                          context,
                                        ).colorScheme.primaryContainer,
                                        foregroundColor: Theme.of(
                                          context,
                                        ).colorScheme.onPrimaryContainer,
                                        backgroundImage:
                                            member['profile_picture'] != null
                                            ? FileImage(
                                                File(member['profile_picture']),
                                              )
                                            : null,
                                        child: member['profile_picture'] == null
                                            ? Text(
                                                member['user_name'][0]
                                                    .toUpperCase(),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              )
                                            : null,
                                      ),
                                      title: Row(
                                        children: [
                                          Text(
                                            member['user_name'],
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          if (isPresident) ...[
                                            const SizedBox(width: 4),
                                            const Icon(
                                              Icons.verified,
                                              size: 16,
                                              color: Colors.blue,
                                            ),
                                          ],
                                        ],
                                      ),
                                      subtitle: Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Wrap(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: isPresident
                                                    ? Colors.orange.withOpacity(
                                                        0.1,
                                                      )
                                                    : Theme.of(context)
                                                          .colorScheme
                                                          .secondaryContainer,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                member['role'],
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: isPresident
                                                      ? Colors.orange[900]
                                                      : Theme.of(context)
                                                            .colorScheme
                                                            .onSecondaryContainer,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      trailing:
                                          member['user_id'] != _currentUserId
                                          ? Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  icon: const Icon(
                                                    Icons.stars_outlined,
                                                    color: Colors.orange,
                                                  ),
                                                  tooltip:
                                                      'Transfer Presidency',
                                                  onPressed: () =>
                                                      _handleTransferPresidency(
                                                        member['user_id'],
                                                        member['user_name'],
                                                      ),
                                                ),
                                                IconButton(
                                                  icon: const Icon(
                                                    Icons
                                                        .person_remove_outlined,
                                                    color: Colors.red,
                                                  ),
                                                  tooltip: 'Remove Member',
                                                  onPressed: () =>
                                                      _handleRemoveMember(
                                                        member['user_id'],
                                                        member['user_name'],
                                                      ),
                                                ),
                                              ],
                                            )
                                          : null,
                                    ),
                                  );
                                },
                              ),
                      ),
                    ] else ...[
                      const Spacer(),
                    ],
                    if (widget.isPrivate && widget.userRole == 'Guest')
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed:
                              (_isRequesting || _requestStatus == 'pending')
                              ? null
                              : _handleJoinRequest,
                          icon: _isRequesting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  _requestStatus == 'pending'
                                      ? Icons.hourglass_empty
                                      : Icons.send,
                                ),
                          label: Text(
                            _requestStatus == 'pending'
                                ? 'Pending Approval'
                                : 'Request to Join',
                          ),
                        ),
                      ),
                    if (_requestStatus == 'pending')
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: TextButton.icon(
                          onPressed: _handleCancelRequest,
                          icon: const Icon(Icons.close, color: Colors.red),
                          label: const Text(
                            'Cancel Request',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: widget.userRole == 'President'
          ? FloatingActionButton.extended(
              onPressed: _handleCreateAnnouncement,
              label: const Text('Announcement'),
              icon: const Icon(Icons.campaign),
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
            )
          : null,
    );
  }
}
