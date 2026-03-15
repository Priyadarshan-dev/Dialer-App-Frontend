import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../providers/providers.dart';
import '../../../core/app_theme.dart';

class NotesDialog extends ConsumerStatefulWidget {
  final Map<String, dynamic> callEvent;

  const NotesDialog({super.key, required this.callEvent});

  @override
  ConsumerState<NotesDialog> createState() => _NotesDialogState();
}

class _NotesDialogState extends ConsumerState<NotesDialog> {
  final _notesController = TextEditingController();
  bool _saving = false;

  String get _phoneNumber =>
      widget.callEvent['phoneNumber']?.toString() ??
      ref.read(callStateProvider).lastDialedNumber ??
      '';

  String? get _contactName =>
      widget.callEvent['contactName']?.toString() ??
      ref.read(callStateProvider).lastDialedContactName;

  String get _duration {
    final d = (widget.callEvent['duration'] as num?)?.toInt() ?? 0;
    final m = d ~/ 60;
    final s = d % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);

    final callSid = widget.callEvent['callSid']?.toString();

    // Update notes in Hive for this call record
    if (callSid != null) {
      await ref.read(callHistoryProvider.notifier).updateNotes(
            callSid,
            _notesController.text,
          );
    } else {
      // Find recent record by phone number
      final records = ref.read(callHistoryProvider).records;
      if (records.isNotEmpty) {
        final recent = records.first;
        await ref.read(callHistoryProvider.notifier).updateNotes(
              recent.id,
              _notesController.text,
            );
      }
    }

    ref.read(callStateProvider.notifier).dismissNotesDialog();
    ref.read(notesProvider.notifier).reset();

    setState(() => _saving = false);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF1A2535),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.callGreen.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.check_circle, color: AppColors.callGreen, size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Call Notes',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Call completed',
                        style: TextStyle(color: AppColors.callGreen, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Call info chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_contactName != null)
                  _InfoChip(icon: Icons.person, label: _contactName!),
                _InfoChip(icon: Icons.phone, label: _phoneNumber),
                _InfoChip(icon: Icons.timer, label: _duration),
                _InfoChip(
                  icon: Icons.circle,
                  label: (widget.callEvent['status'] ?? 'completed').toString(),
                  color: AppColors.callGreen,
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Notes field
            const Text(
              'Add Notes',
              style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesController,
              maxLines: 5,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'What was this call about? Next steps?',
                hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
                filled: true,
                fillColor: const Color(0xFF0F1923),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.primary, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white24),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      ref.read(callStateProvider.notifier).dismissNotesDialog();
                      Navigator.of(context).pop();
                    },
                    child: const Text('Cancel', style: TextStyle(color: Colors.white60)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    icon: _saving
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(_saving ? 'Saving...' : 'Save Notes'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _saving ? null : _save,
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

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.label,
    this.color = AppColors.textMuted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1923),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF2D3E55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: color, fontSize: 13)),
        ],
      ),
    );
  }
}
