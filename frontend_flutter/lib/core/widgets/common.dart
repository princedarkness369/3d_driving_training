import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/providers.dart';
import '../l10n/strings.dart';

const double wideBreakpoint = 600;

/// Loading, error with retry, and data states of a provider.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.value, required this.onRetry, required this.builder});

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => value.when(
        data: builder,
        error: (error, _) => ErrorRetry(message: '$error', onRetry: onRetry),
        loading: () => const Center(
          child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
        ),
      );
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error, size: 36),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: Text(context.tr('retry')),
              ),
            ],
          ),
        ),
      );
}

/// Scrollable page that lays cards out in 1, 2 or 3 columns by width.
class CardGrid extends StatelessWidget {
  const CardGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 1100 ? 3 : constraints.maxWidth >= wideBreakpoint ? 2 : 1;
          final width = (constraints.maxWidth - 24 - 12 * (columns - 1)) / columns;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [for (final child in children) SizedBox(width: width, child: child)],
            ),
          );
        },
      );
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.icon, required this.child});

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
              ]),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      );
}

class ReadinessGauge extends StatelessWidget {
  const ReadinessGauge({super.key, required this.value, this.size = 160});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Semantics(
        label: '${context.tr('readiness')} ${value.round()}%',
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: (value / 100).clamp(0, 1),
                strokeWidth: 12,
                backgroundColor: colors.surfaceContainerHighest,
                color: colors.primary,
              ),
              Center(
                child: Text('${value.round()}%',
                    style: Theme.of(context).textTheme.headlineMedium),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ScoreBar extends StatelessWidget {
  const ScoreBar({super.key, required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [Expanded(child: Text(label)), Text('${value.round()}%')]),
            const SizedBox(height: 4),
            LinearProgressIndicator(value: (value / 100).clamp(0, 1), minHeight: 8),
          ],
        ),
      );
}

class SettingsActions extends ConsumerWidget {
  const SettingsActions({super.key, this.showLogout = true});

  final bool showLogout;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: context.tr('language'),
            icon: const Icon(Icons.translate),
            onPressed: () => ref.read(settingsProvider.notifier).toggleLanguage(),
          ),
          IconButton(
            tooltip: context.tr('theme'),
            icon: const Icon(Icons.brightness_6_outlined),
            onPressed: () => ref.read(settingsProvider.notifier).toggleTheme(),
          ),
          if (showLogout)
            IconButton(
              tooltip: context.tr('logout'),
              icon: const Icon(Icons.logout),
              onPressed: () => ref.read(authProvider.notifier).logout(),
            ),
        ],
      );
}

class ShellDestination {
  const ShellDestination(this.labelKey, this.icon, this.page);

  final String labelKey;
  final IconData icon;
  final Widget page;
}

/// NavigationBar below 600 px, NavigationRail from 600 px.
class AdaptiveShell extends ConsumerWidget {
  const AdaptiveShell({super.key, required this.destinations});

  final List<ShellDestination> destinations;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(shellTabProvider).clamp(0, destinations.length - 1);
    void select(int i) => ref.read(shellTabProvider.notifier).go(i);
    final wide = MediaQuery.sizeOf(context).width >= wideBreakpoint;
    final page = destinations[index].page;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(destinations[index].labelKey)),
        actions: const [SettingsActions()],
      ),
      body: SafeArea(
        child: wide
            ? Row(children: [
                NavigationRail(
                  selectedIndex: index,
                  onDestinationSelected: select,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final d in destinations)
                      NavigationRailDestination(
                          icon: Icon(d.icon), label: Text(context.tr(d.labelKey))),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: page),
              ])
            : page,
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: select,
              destinations: [
                for (final d in destinations)
                  NavigationDestination(icon: Icon(d.icon), label: context.tr(d.labelKey)),
              ],
            ),
    );
  }
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
