import 'package:dialer_ios_app/features/contacts/ui/active_call_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../providers/providers.dart';
import '../../../core/app_theme.dart';
import 'add_contact_screen.dart';

class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(contactsProvider.notifier).loadContacts(refresh: true);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(contactsProvider.notifier).loadContacts();
    }
  }

  void _onSearchChanged(String query) {
    if (query.isEmpty) {
      ref.read(contactsProvider.notifier).clearSearch();
    } else {
      ref.read(contactsProvider.notifier).search(query);
    }
  }

  // Sanitize contact name to remove non-UTF16 characters
  String _sanitizeName(String name) {
    return name.replaceAll(RegExp(r'[^\u0000-\uFFFF]'), '').trim();
  }

  Future<void> _initiateCall(String clientNumber, String? contactName) async {
    final sanitizedName = contactName != null ? _sanitizeName(contactName) : null;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A2535),
        title: const Text('Initiate Call',
            style: TextStyle(color: Colors.white)),
        content: Text(
          'Call ${sanitizedName ?? clientNumber}?\n\nTwilio will connect you to the client.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Call'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final success = await ref.read(callStateProvider.notifier).initiateCall(
          clientNumber: clientNumber,
          contactName: sanitizedName,
        );

    if (mounted) {
      if (success) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ActiveCallScreen()),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ref.read(callStateProvider).error ?? 'Call failed'),
            backgroundColor: AppColors.callRed,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(contactsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Contacts',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.read(contactsProvider.notifier).loadContacts(refresh: true),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search by name or number...',
                prefixIcon:
                    const Icon(Icons.search, color: AppColors.textMuted),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear,
                            color: AppColors.textMuted),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(contactsProvider.notifier).clearSearch();
                        },
                      )
                    : null,
              ),
            ),
          ),
          if (state.isSearching)
            const LinearProgressIndicator(
                backgroundColor: Colors.transparent,
                color: AppColors.primary),
          const SizedBox(height: 8),
          Expanded(
            child: state.isLoading && state.contacts.isEmpty
                ? const Center(
                    child:
                        CircularProgressIndicator(color: AppColors.primary))
                : state.filtered.isEmpty
                    ? _buildEmptyState(state.contacts.isEmpty)
                    : ListView.builder(
                        controller: _scrollController,
                        itemCount: state.filtered.length +
                            (state.hasMore && state.searchQuery.isEmpty
                                ? 1
                                : 0),
                        padding: const EdgeInsets.only(bottom: 100),
                        itemBuilder: (context, index) {
                          if (index < state.filtered.length) {
                            final contact = state.filtered[index];
                            return _ContactTile(
                              displayName:
                                  _sanitizeName(contact.displayName),
                              phoneNumber: contact.phoneNumber,
                              onCall: () => _initiateCall(
                                contact.phoneNumber,
                                contact.displayName,
                              ),
                            );
                          } else {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 32),
                              child: Center(
                                  child: CircularProgressIndicator(
                                      color: AppColors.primary)),
                            );
                          }
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddContactScreen()),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Add Number'),
      ),
    );
  }

  Widget _buildEmptyState(bool noContacts) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            noContacts ? Icons.contacts_outlined : Icons.search_off,
            size: 64,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: 16),
          Text(
            noContacts
                ? 'No contacts found.\nGrant contacts permission and refresh.'
                : 'No results found',
            textAlign: TextAlign.center,
            style:
                const TextStyle(color: AppColors.textMuted, fontSize: 16),
          ),
        ],
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  final String displayName;
  final String phoneNumber;
  final VoidCallback onCall;

  const _ContactTile({
    required this.displayName,
    required this.phoneNumber,
    required this.onCall,
  });

  Color _avatarColor(String name) {
    const colors = [
      Color(0xFF1A73E8),
      Color(0xFF34A853),
      Color(0xFFFF6B35),
      Color(0xFF8B5CF6),
      Color(0xFFEC4899),
      Color(0xFF06B6D4),
    ];
    return colors[name.isEmpty ? 0 : name.codeUnitAt(0) % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final initials = displayName.isNotEmpty
        ? displayName
            .trim()
            .split(' ')
            .map((p) => p.isNotEmpty ? p[0] : '')
            .take(2)
            .join()
            .toUpperCase()
        : '?';

    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: CircleAvatar(
        backgroundColor: _avatarColor(displayName),
        radius: 24,
        child: Text(
          initials,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
      title: Text(
        displayName,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w500,
          fontSize: 16,
        ),
      ),
      subtitle: Text(
        phoneNumber,
        style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
      ),
      trailing: ElevatedButton.icon(
        onPressed: onCall,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.callGreen,
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          minimumSize: Size.zero,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20)),
          textStyle: const TextStyle(fontSize: 13),
        ),
        icon: const Icon(Icons.call, size: 16),
        label: const Text('Call'),
      ),
    );
  }
}
