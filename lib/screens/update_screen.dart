import 'package:material_ui/material_ui.dart';

import '../services/update_logic.dart';
import '../services/update_service.dart';
import '../theme/app_theme.dart';

/// Full-screen forced update: shown instead of the whole app when
/// this version is below the minimum Karim set in Firebase. There
/// is no skip and no way into any section; only the update button.
class ForcedUpdateScreen extends StatelessWidget {
  const ForcedUpdateScreen({super.key, required this.settings, this.onUpdate});

  final UpdateSettings settings;

  /// Test seam; defaults to opening [UpdateSettings.downloadUrl] —
  /// the Firebase-configured link is the button's only source.
  final Future<String?> Function()? onUpdate;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.greenLight,
        body: Stack(
          children: [
            const Positioned(top: -70, left: -70, child: _Circle(size: 190)),
            const Positioned(top: 70, right: 36, child: _Circle(size: 54)),
            const Positioned(
              bottom: -90,
              right: -60,
              child: _Circle(size: 210),
            ),
            const Positioned(bottom: 90, left: 30, child: _Circle(size: 44)),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 40,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 132,
                            height: 132,
                            decoration: const BoxDecoration(
                              color: AppColors.greenDark,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.sync,
                              size: 72,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                        const Text(
                          'في تحديث جديد',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 34,
                            fontWeight: FontWeight.bold,
                            color: AppColors.greenDark,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          settings.message,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 17,
                            height: 1.6,
                            color: AppColors.muted,
                          ),
                        ),
                        if (settings.latestVersionName.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.greenLight,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'الإصدار الجديد ${settings.latestVersionName}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.greenDark,
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 28),
                        FilledButton(
                          onPressed: () async {
                            final error = onUpdate != null
                                ? await onUpdate!()
                                : await UpdateService.instance.openDownload(
                                    settings.downloadUrl,
                                  );
                            if (error != null && context.mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(content: Text(error)));
                            }
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.green,
                            foregroundColor: AppColors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          child: const Text('حدّث الآن'),
                        ),
                        const SizedBox(height: 28),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: AppColors.greenLight,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check,
                                size: 18,
                                color: AppColors.green,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'تقدّمك وحسابك محفوظان،\n'
                                'ومش هتخسر أي حاجة بعد التحديث.',
                                style: TextStyle(
                                  fontSize: 15,
                                  height: 1.6,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: Color(0xFFD8F0E0),
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Optional update notice: dismissible, shown once per session when
/// a newer version exists but this one is still supported.
Future<void> showOptionalUpdateDialog(
  BuildContext context,
  UpdateSettings settings, {
  Future<String?> Function()? onUpdate,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.system_update, color: AppColors.green, size: 40),
      title: const Text('في تحديث جديد'),
      content: Text(settings.message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('بعدين'),
        ),
        FilledButton(
          onPressed: () async {
            Navigator.of(dialogContext).pop();
            final error = onUpdate != null
                ? await onUpdate()
                : await UpdateService.instance.openDownload(
                    settings.downloadUrl,
                  );
            if (error != null && context.mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(error)));
            }
          },
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.green,
            foregroundColor: AppColors.white,
          ),
          child: const Text('حدّث الآن'),
        ),
      ],
    ),
  );
}
