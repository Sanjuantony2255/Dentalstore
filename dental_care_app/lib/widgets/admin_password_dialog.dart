import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Displays an admin password prompt dialog requiring password '118022'
/// to transition from Staff to Admin role or confirm destructive admin actions.
Future<bool> promptAdminPassword(
  BuildContext context, {
  String title = 'Admin Password (Dr. Jeswin)',
  String subtitle = 'Enter administrator password to unlock Admin mode.',
  String confirmLabel = 'Unlock Admin',
  Color confirmColor = AppTheme.primaryTeal,
}) async {
  final String? pwd = await promptAdminPasswordValue(
    context,
    title: title,
    subtitle: subtitle,
    confirmLabel: confirmLabel,
    confirmColor: confirmColor,
  );
  return pwd == '118022';
}

/// Prompts for the Admin password and returns the verified password string on confirmation, or null if cancelled.
Future<String?> promptAdminPasswordValue(
  BuildContext context, {
  String title = 'Admin Password (Dr. Jeswin)',
  String subtitle = 'Enter administrator password to confirm.',
  String confirmLabel = 'Confirm',
  Color confirmColor = AppTheme.primaryTeal,
}) async {
  final controller = TextEditingController();
  bool obscure = true;
  String? errorMessage;

  final result = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setDialogState) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFFFEF2F2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_rounded, color: Color(0xFFDC2626), size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                subtitle,
                style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                obscureText: obscure,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Admin Password',
                  hintText: 'Enter admin password',
                  prefixIcon: const Icon(Icons.key_rounded, size: 20),
                  suffixIcon: IconButton(
                    icon: Icon(obscure ? Icons.visibility_off : Icons.visibility, size: 20),
                    onPressed: () => setDialogState(() => obscure = !obscure),
                  ),
                  errorText: errorMessage,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onSubmitted: (val) {
                  if (val.trim() == '118022') {
                    Navigator.pop(ctx, val.trim());
                  } else {
                    setDialogState(() => errorMessage = 'Incorrect password. Admin access denied.');
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: confirmColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () {
                final val = controller.text.trim();
                if (val == '118022') {
                  Navigator.pop(ctx, val);
                } else {
                  setDialogState(() => errorMessage = 'Incorrect password. Admin access denied.');
                }
              },
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    ),
  );
  return result;
}
