import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models/backend_health.dart';
import '../../../data/repositories/backend_health_repository.dart';
import '../../../features/diagnostics/application/diagnostics_bloc.dart';
import '../../../features/diagnostics/application/diagnostics_event.dart';
import '../../../features/diagnostics/application/diagnostics_state.dart';

class BackendHealthPage extends StatefulWidget {
  const BackendHealthPage({super.key});

  @override
  State<BackendHealthPage> createState() => _BackendHealthPageState();
}

class _BackendHealthPageState extends State<BackendHealthPage> {
  @override
  void initState() {
    super.initState();
    context.read<DiagnosticsBloc>().add(const BackendReadinessRequested());
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      DiagnosticsBloc,
      DiagnosticsState,
      LoadState<BackendReadiness>
    >(
      selector: (state) => state.readiness,
      builder: (context, readiness) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Backend Health'),
            actions: [
              IconButton(
                tooltip: 'Run checks again',
                onPressed:
                    () => context.read<DiagnosticsBloc>().add(
                      const BackendReadinessRequested(),
                    ),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: readiness.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error:
                (error, _) => _HealthMessage(
                  icon: Icons.cloud_off_rounded,
                  title: 'Backend unavailable',
                  message: '$error',
                ),
            data:
                (result) => ListView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 120),
                  children: [
                    _HealthSummary(result: result),
                    const SizedBox(height: 12),
                    _ComponentTile(
                      title: 'API',
                      component: result.health.upstream,
                      fallbackMs: result.searchMs,
                    ),
                    _ComponentTile(
                      title: 'Streaming',
                      component: result.health.streaming,
                    ),
                    _ComponentTile(
                      title: 'Discovery',
                      component: result.health.discovery,
                      fallbackMs: result.discoveryMs,
                    ),
                  ],
                ),
          ),
        );
      },
    );
  }
}

class _HealthSummary extends StatelessWidget {
  const _HealthSummary({required this.result});

  final BackendReadiness result;

  @override
  Widget build(BuildContext context) {
    final ok = result.health.status == 'ok';
    return Card(
      child: ListTile(
        leading: Icon(
          ok ? Icons.verified_rounded : Icons.warning_amber_rounded,
          color:
              ok
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.error,
        ),
        title: Text('Backend ${result.health.status}'),
        subtitle: Text(
          'v${result.health.version} • health ${result.healthMs}ms • total ${result.health.latencyMs}ms',
        ),
      ),
    );
  }
}

class _ComponentTile extends StatelessWidget {
  const _ComponentTile({
    required this.title,
    required this.component,
    this.fallbackMs,
  });

  final String title;
  final HealthComponent component;
  final int? fallbackMs;

  @override
  Widget build(BuildContext context) {
    final ok = component.isOk;
    final latency = component.latencyMs ?? fallbackMs;
    return Card(
      child: ListTile(
        leading: Icon(
          ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
          color:
              ok
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.error,
        ),
        title: Text(title),
        subtitle: Text(
          [
            component.detail ?? component.status,
            if (latency != null) '${latency}ms',
          ].join(' • '),
        ),
      ),
    );
  }
}

class _HealthMessage extends StatelessWidget {
  const _HealthMessage({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
