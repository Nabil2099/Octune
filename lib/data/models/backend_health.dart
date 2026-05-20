class BackendHealth {
  const BackendHealth({
    required this.status,
    required this.version,
    required this.upstream,
    required this.streaming,
    required this.discovery,
    required this.latencyMs,
  });

  final String status;
  final String version;
  final HealthComponent upstream;
  final HealthComponent streaming;
  final HealthComponent discovery;
  final int latencyMs;

  factory BackendHealth.fromJson(Map<String, dynamic> json) {
    return BackendHealth(
      status: json['status'] as String? ?? 'unknown',
      version: json['version'] as String? ?? '',
      upstream: HealthComponent.fromJson(
        json['upstream'] as Map<String, dynamic>? ?? const {},
      ),
      streaming: HealthComponent.fromJson(
        json['streaming'] as Map<String, dynamic>? ?? const {},
      ),
      discovery: HealthComponent.fromJson(
        json['discovery'] as Map<String, dynamic>? ?? const {},
      ),
      latencyMs: (json['latency_ms'] as num?)?.toInt() ?? 0,
    );
  }
}

class HealthComponent {
  const HealthComponent({required this.status, this.detail, this.latencyMs});

  final String status;
  final String? detail;
  final int? latencyMs;

  bool get isOk => status == 'ok';

  factory HealthComponent.fromJson(Map<String, dynamic> json) {
    return HealthComponent(
      status: json['status'] as String? ?? 'unknown',
      detail: json['detail'] as String?,
      latencyMs: (json['latency_ms'] as num?)?.toInt(),
    );
  }
}
