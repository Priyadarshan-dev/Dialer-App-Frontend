import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../providers/providers.dart';
import '../../../core/app_theme.dart';
import '../../../models/call_history_model.dart';
import 'call_detail_screen.dart';

class CallHistoryScreen extends ConsumerStatefulWidget {
  const CallHistoryScreen({super.key});

  @override
  ConsumerState<CallHistoryScreen> createState() => _CallHistoryScreenState();
}

class _CallHistoryScreenState extends ConsumerState<CallHistoryScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(callHistoryProvider.notifier).load(refresh: true);
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= 
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(callHistoryProvider.notifier).load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(callHistoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Call History',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(callHistoryProvider.notifier).load(refresh: true),
          ),
        ],
      ),
      body: state.isLoading && state.records.isEmpty
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : state.records.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.history, size: 64, color: AppColors.textMuted),
                      const SizedBox(height: 16),
                      const Text(
                        'No call history yet.\nMake calls and they\'ll appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textMuted, fontSize: 16),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  itemCount: state.records.length + (state.hasMore ? 1 : 0),
                  padding: const EdgeInsets.only(bottom: 24),
                  itemBuilder: (context, index) {
                    if (index < state.records.length) {
                      final record = state.records[index];
                      return _CallHistoryTile(
                        record: record,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CallDetailScreen(record: record),
                          ),
                        ).then((_) => ref.read(callHistoryProvider.notifier).load(refresh: true)),
                        onDelete: () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              backgroundColor: const Color(0xFF1A2535),
                              title: const Text('Delete Record', style: TextStyle(color: Colors.white)),
                              content: const Text('Delete this call record?', style: TextStyle(color: Colors.white70)),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.callRed),
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Delete'),
                                ),
                              ],
                            ),
                          );
                          if (confirm == true) {
                            await ref.read(callHistoryProvider.notifier).deleteRecord(record.id);
                          }
                        },
                      );
                    } else {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                      );
                    }
                  },
                ),
    );
  }
}

class _CallHistoryTile extends StatelessWidget {
  final CallHistoryModel record;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _CallHistoryTile({
    required this.record,
    required this.onTap,
    required this.onDelete,
  });

  IconData get _statusIcon {
    switch (record.status.toLowerCase()) {
      case 'completed':
        return Icons.call_made_rounded;
      case 'missed':
        return Icons.call_missed_rounded;
      case 'incoming':
        return Icons.call_received_rounded;
      default:
        return Icons.call_rounded;
    }
  }

  Color get _statusColor {
    switch (record.status.toLowerCase()) {
      case 'completed':
        return AppColors.callGreen;
      case 'missed':
        return AppColors.callRed;
      case 'incoming':
        return AppColors.callIncoming;
      default:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat('MMM d, h:mm a').format(record.timestamp);

    return Dismissible(
      key: Key(record.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: AppColors.callRed,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => onDelete(),
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _statusColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Icon(_statusIcon, color: _statusColor, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.contactName ?? record.phoneNumber,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      if (record.contactName != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          record.phoneNumber,
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.access_time, size: 12, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Text(timeStr, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                          const SizedBox(width: 12),
                          Icon(Icons.timer_outlined, size: 12, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Text(record.formattedDuration,
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                        ],
                      ),
                      if (record.notes != null && record.notes!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          record.notes!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
