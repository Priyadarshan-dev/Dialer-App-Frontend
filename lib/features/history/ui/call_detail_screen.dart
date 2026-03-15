import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../providers/providers.dart';
import '../../../core/app_theme.dart';
import '../../../models/call_history_model.dart';

class CallDetailScreen extends ConsumerStatefulWidget {
  final CallHistoryModel record;

  const CallDetailScreen({super.key, required this.record});

  @override
  ConsumerState<CallDetailScreen> createState() => _CallDetailScreenState();
}

class _CallDetailScreenState extends ConsumerState<CallDetailScreen> {
  late TextEditingController _notesController;
  bool _editingNotes = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController(text: widget.record.notes ?? '');
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _saveNotes() async {
    setState(() => _saving = true);
    await ref.read(callHistoryProvider.notifier).updateNotes(
          widget.record.id,
          _notesController.text,
        );
    setState(() {
      _saving = false;
      _editingNotes = false;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notes saved'),
          backgroundColor: AppColors.callGreen,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final timeStr = DateFormat('MMMM d, yyyy — h:mm a').format(record.timestamp);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Call Details'),
        actions: [
          IconButton(
            icon: Icon(_editingNotes ? Icons.close : Icons.edit_note),
            onPressed: () {
              setState(() => _editingNotes = !_editingNotes);
              if (!_editingNotes) {
                _notesController.text = record.notes ?? '';
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, Color(0xFF4FC3F7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: Colors.white.withOpacity(0.2),
                    child: Text(
                      (record.contactName ?? record.phoneNumber).isNotEmpty
                          ? (record.contactName ?? record.phoneNumber)[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    record.contactName ?? 'Unknown',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    record.phoneNumber,
                    style: const TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Details grid
            _DetailRow(icon: Icons.access_time, label: 'Date & Time', value: timeStr),
            _DetailRow(
              icon: Icons.timer,
              label: 'Duration',
              value: record.formattedDuration,
            ),
            _DetailRow(
              icon: Icons.info_outline,
              label: 'Status',
              value: record.status.toUpperCase(),
              valueColor: record.status == 'completed'
                  ? AppColors.callGreen
                  : AppColors.callRed,
            ),
            if (record.callSid != null)
              _DetailRow(icon: Icons.tag, label: 'Call SID', value: record.callSid!),
            const SizedBox(height: 28),

            // Notes section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Call Notes',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                if (_editingNotes)
                  ElevatedButton.icon(
                    icon: const Icon(Icons.save, size: 16),
                    label: Text(_saving ? 'Saving...' : 'Save'),
                    onPressed: _saving ? null : _saveNotes,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _editingNotes
                ? TextFormField(
                    controller: _notesController,
                    maxLines: 6,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      hintText: 'Add call notes here...',
                    ),
                  )
                : Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A2535),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF2D3E55)),
                    ),
                    child: Text(
                      record.notes?.isNotEmpty == true
                          ? record.notes!
                          : 'No notes yet. Tap the edit icon to add notes.',
                      style: TextStyle(
                        color: record.notes?.isNotEmpty == true
                            ? Colors.white
                            : AppColors.textMuted,
                        fontSize: 15,
                        height: 1.6,
                        fontStyle: record.notes?.isNotEmpty == true
                            ? FontStyle.normal
                            : FontStyle.italic,
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    color: valueColor ?? Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
