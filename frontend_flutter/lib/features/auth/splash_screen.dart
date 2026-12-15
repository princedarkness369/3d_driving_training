import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/widgets/common.dart';

/// S-01: shown while the stored token is being validated.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, this.error, this.onRetry});

  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.directions_car, size: 72, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              Text(context.tr('appName'), style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 24),
              if (error == null)
                const CircularProgressIndicator()
              else
                ErrorRetry(message: error!, onRetry: onRetry!),
            ],
          ),
        ),
      );
}
